extends RefCounted
## Avoidance proposals only. Owns private RIDs, never actors or route targets.
## Caller snapshots every actual public body BEFORE ordinary route motors.
## No navmesh, physics substitute, movement callback, or progress guarantee.
var map: RID
var _active_requested := false
var agents: Dictionary = {}
var _static_obstacles: Array[RID] = []
var errors: Array[String] = []

func open() -> void:
	if map.is_valid():
		return
	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_up(map, Vector3.UP)
	set_active(true)


## Navigation commands are deferred. The requested state is the pause/close owner.
func set_active(active: bool) -> void:
	if not map.is_valid() or _active_requested == active:
		return
	_active_requested = active
	NavigationServer3D.map_set_active(map, active)

## Called once per fitted post in the public controller's registered bounds.
func add_static_cylinder(base: Vector3, radius: float, height: float) -> void:
	const SIDES := 16
	var outline := PackedVector3Array()
	var outline_radius := radius / cos(PI / SIDES)
	for index in range(SIDES):
		var angle := TAU * float(index) / SIDES
		outline.append(Vector3(cos(angle), 0.0, sin(angle)) * outline_radius)
	var obstacle := NavigationServer3D.obstacle_create()
	NavigationServer3D.obstacle_set_use_3d_avoidance(obstacle, false)
	NavigationServer3D.obstacle_set_avoidance_layers(obstacle, 1)
	NavigationServer3D.obstacle_set_height(obstacle, height)
	NavigationServer3D.obstacle_set_position(obstacle, base)
	NavigationServer3D.obstacle_set_vertices(obstacle, outline)
	NavigationServer3D.obstacle_set_map(obstacle, map)
	NavigationServer3D.obstacle_set_avoidance_enabled(obstacle, true)
	_static_obstacles.append(obstacle)

## Complete snapshot rows: id, feet, preferred, steer, player.
## For unsteered bodies preferred MUST be observed actual velocity (zero if parked).
## steer is only for the approved public motor seam, never shop local transactions.
func submit(rows: Array[Dictionary]) -> bool:
	if not map.is_valid():
		errors.append("Map not opened")
		return false
	var seen: Dictionary = {}
	for row in rows:
		var key: int = int(row["id"])
		var feet: Vector3 = row["feet"]
		var wanted: Vector3 = row["preferred"]
		if seen.has(key) or not feet.is_finite() or not wanted.is_finite():
			errors.append("Invalid or duplicate body snapshot")
			return false
		seen[key] = true
		if not agents.has(key):
			var rid := NavigationServer3D.agent_create()
			agents[key] = {"rid": rid, "velocity": Vector3.ZERO, "frame": -1, "max_speed": 1.05}
			NavigationServer3D.agent_set_map(rid, map)
			NavigationServer3D.agent_set_use_3d_avoidance(rid, false)
			NavigationServer3D.agent_set_avoidance_layers(rid, 1)
			NavigationServer3D.agent_set_neighbor_distance(rid, 4.0)
			NavigationServer3D.agent_set_time_horizon_agents(rid, 1.5)
			NavigationServer3D.agent_set_time_horizon_obstacles(rid, 1.0)
			NavigationServer3D.agent_set_height(rid, 1.65)
			NavigationServer3D.agent_set_avoidance_callback(rid, _computed.bind(key))
			NavigationServer3D.agent_set_avoidance_enabled(rid, true)
		var rid: RID = agents[key]["rid"]
		var steer: bool = bool(row["steer"])
		wanted.y = 0.0
		var limit: float=float(row.get("max_speed",1.05))
		if not is_finite(limit) or limit<=0.0: errors.append("Invalid requested speed"); return false
		agents[key]["max_speed"]=limit
		# Soft planning envelopes match existing .60/.65 courtesy, not body changes.
		var radius: float = float(row.get("radius", 0.35 if bool(row["player"]) else 0.30))
		var height: float = float(row.get("height", 1.65))
		if not is_finite(radius) or not is_finite(height) or radius <= 0.0 or height <= 0.0:
			errors.append("Invalid standing envelope"); return false
		NavigationServer3D.agent_set_radius(rid, radius)
		NavigationServer3D.agent_set_height(rid, height)
		NavigationServer3D.agent_set_max_neighbors(rid, rows.size())
		NavigationServer3D.agent_set_avoidance_mask(rid, 1 if steer else 0)
		NavigationServer3D.agent_set_avoidance_priority(rid, 0.5 if steer else 1.0)
		NavigationServer3D.agent_set_max_speed(rid, limit if steer else wanted.length())
		NavigationServer3D.agent_set_position(rid, feet)
		NavigationServer3D.agent_set_velocity(rid, wanted.limit_length(limit) if steer else wanted)
	for key in agents.keys():
		if not seen.has(key):
			_remove(key)
	return true

## Consume once, before next submit. Empty means HOLD, never use preferred fallback.
## Caller rejects changed target/eligibility and native/floor/peer/bounds failure.
func take(key: int) -> Dictionary:
	if not agents.has(key):
		return {}
	var entry: Dictionary = agents[key]
	var age: int = Engine.get_physics_frames() - int(entry["frame"])
	if age < 0 or age > 1 or int(entry["frame"]) < 0:
		return {}
	entry["frame"] = -1
	return {"velocity": Vector3(entry["velocity"]).limit_length(float(entry["max_speed"])), "age": age}

func _computed(velocity: Vector3, key: int) -> void:
	if agents.has(key) and velocity.is_finite():
		agents[key]["velocity"] = velocity
		agents[key]["frame"] = Engine.get_physics_frames()

func _remove(key: int) -> void:
	var rid: RID = agents[key]["rid"]
	NavigationServer3D.agent_set_avoidance_callback(rid, Callable())
	NavigationServer3D.agent_set_map(rid, RID())
	NavigationServer3D.free_rid(rid)
	agents.erase(key)

## Mandatory on owner retirement AND preview cleanup; SceneTree pause is insufficient.
func close() -> void:
	for key in agents.keys():
		_remove(key)
	for obstacle: RID in _static_obstacles:
		NavigationServer3D.obstacle_set_map(obstacle, RID())
		NavigationServer3D.free_rid(obstacle)
	_static_obstacles.clear()
	if map.is_valid():
		set_active(false)
		NavigationServer3D.free_rid(map)
		map = RID()
