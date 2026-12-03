extends "res://scripts/characters/orison_v2_resident_route.gd"
## During an authored visit, yield to real neighboring bodies before the
## existing route motor takes a step. Keep its geometry, doors and collision
## work in the parent; never move around a person by cutting a new corner.

var _sewing_seat: RefCounted
var _appraisal: RefCounted
var _yard_kneeling := false

var _bar_identities: Dictionary[int, String] = {}


func _point(identity: String, point: Vector3) -> int:
	var id := super._point(identity, point)
	if identity.begins_with("bar_"):
		_bar_identities[id] = identity
	return id


func _is_bar_point(id: int) -> bool:
	var identity: String = _bar_identities.get(id, "")
	# A rebuilt graph can reuse an old numeric point ID.
	return not identity.is_empty() and identities.get(identity, -1) == id


func _route_step_allowed(next: Vector3) -> bool:
	# A new itinerary can be selected within the parent's tick. Protect the
	# first step as well as subsequent ticks while the planted knee rises.
	if _yard_kneeling:
		actor.call("request_yard_kneel", false)
		if not bool(actor.call("yard_kneel_released")): return false
		_yard_kneeling = false
	if not is_instance_valid(world) or world.get("loop_performances") == null:
		return true
	# The independently owned bar route keeps its measured seat/aisle clearance.
	if destination == "harukiya_bar" or _is_bar_point(current_id) \
			or (not path.is_empty() and _is_bar_point(path[0])):
		return true
	return bool(world.loop_performances.allow_step(resident, next))


func _physics_process(delta: float) -> void:
	if _appraisal != null:
		if is_instance_valid(world) and is_instance_valid(world.loop_performances):
			var performances: Node = world.loop_performances
			var active: bool = performances.appraisal_active()
			if _appraisal.tick(delta, active, active and performances.appraisal_cue()): return
		else:
			_appraisal.close()
		_appraisal = null
	if _sewing_seat != null and _sewing_seat.active() and _sewing_seat.tick(delta): return
	super._physics_process(delta)


func begin_appraisal() -> void:
	if _appraisal != null: return
	var appraisal := preload("res://scripts/characters/mae_appraisal.gd").new()
	if appraisal.begin(self): _appraisal = appraisal


func appraisal_admitted() -> bool:
	return _appraisal != null and _appraisal.destination == destination


func frame_appraisal(player: PlayerController, delta: float) -> void:
	if _appraisal != null: _appraisal.frame_player(player,delta)


func sewing_seat_active() -> bool:
	return _sewing_seat != null and _sewing_seat.active()


func sewing_seat_arrived() -> bool:
	return sewing_seat_active() and _sewing_seat.arrived()


func _exit_tree() -> void:
	if _appraisal != null: _appraisal.close()
	if _yard_kneeling and is_instance_valid(actor): actor.call("request_yard_kneel", false)
	if _sewing_seat != null: _sewing_seat.close()
	super._exit_tree()


func _at_nurse_mark() -> bool:
	return destination == "visit:yard_nurse" and world.get("loop_performances") != null \
			and world.loop_performances.witness_present(resident)


func _route_tick(delta: float) -> void:
	if _yard_kneeling and bool(actor.call("yard_kneel_released")):
		_yard_kneeling = false
	if _yard_kneeling and not _at_nurse_mark():
		actor.call("request_yard_kneel", false)
		if not bool(actor.call("yard_kneel_released")): return
		_yard_kneeling = false
	super._route_tick(delta)
	if resident == "teresa_vale" and not _yard_kneeling and _at_nurse_mark() and actor.has_method("request_yard_kneel"):
		_yard_kneeling = bool(actor.call("request_yard_kneel", true))
	# Restore the work-facing stance after a caller releases Lena. The base
	# motor still owns all movement and refuses dialogue/player locks first.
	if resident != "lena_ortiz" or destination != "unit:sewing" or actor == null: return
	if _talking() or _player_lock_holds_route() or world.get("loop_performances") == null: return
	var machine: Node3D = world.loop_performances.sewing_work_target(resident)
	if machine == null: return
	if _sewing_seat == null: _sewing_seat = preload("res://scripts/characters/sewing_seat_route.gd").new()
	if _sewing_seat.begin(self): return
	if not face_sewing_station(actor, machine, delta): _parked = false


static func face_sewing_station(body: Node3D, machine: Node3D, delta: float) -> bool:
	var toward := (machine.global_position - body.global_position).slide(Vector3.UP)
	if toward.is_zero_approx(): return true
	var yaw := atan2(toward.x, toward.z)
	return Momentum.turn_body(body, yaw, maxf(0.0, delta), .2, deg_to_rad(120.0))
