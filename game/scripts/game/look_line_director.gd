class_name LookLineDirector
extends Node
## Lily's look lines for the things in 4B (data/p4b_descriptions.json, the batches Lily approved:
## p4b_desc_batch1_20261203 to p4b_desc_batch5_20261203; batch 5 is the walls, floors and ceilings). When the player rests the reticle on a described object for a
## moment, within reach and in plain sight, its line shows once; it shows again only after REPEAT_SECONDS. Many of
## these objects have no collision of their own, so the object is found by how close its middle sits to the reticle,
## then confirmed by a clear line of sight. It only presents; it never touches the object or any game state.

const DATA := "res://data/p4b_descriptions.json"
## How long the reticle rests on a thing before her line comes.
const DWELL_SECONDS := 0.7
## Within this angle of the reticle (degrees) and this distance (metres) an object counts as looked at.
const AIM_DEGREES := 5.5
const REACH_METRES := 3.2
const REPEAT_SECONDS := 180.0
const POLL_SECONDS := 0.1
## Walls, floors and ceilings are everywhere, so their lines wait a little longer for a deliberate look.
const SURFACE_DWELL_SECONDS := 1.4
## Heights above the floor and below the ceiling that read as the skirting and the cornice, from orison_v2_millwork.gd's
## profiles; and the bathroom wainscot's top.
const SKIRTING_TOP := 0.18
const CORNICE_DEPTH := 0.14
const WAINSCOT_TOP := 1.25
## How steeply up the gaze must point (the sine of its elevation) to be read as looking at the ceiling.
const CEILING_GAZE := 0.75

var world: Node
var subtitle: LookLineSubtitle
## object id -> {look, nodes: Array[Node3D], centres: Array[Vector3] (local to each node)}
var objects: Dictionary = {}
var unresolved: Array[String] = []
## Surface lines (batch 5) whose material key confirms the finish they name: id -> {look, room, part, nodes}.
var surfaces: Dictionary = {}
## Surface lines kept out: held for rewording, or no node with a confirming material key.
var surfaces_out: Array[String] = []
var _surface_of: Dictionary = {}
var _rooms: Dictionary = {}
var _bound := false
var _poll := 0.0
var _candidate := ""
var _dwell := 0.0
var _shown_at: Dictionary = {}
var last_shown := ""


func configure(runtime_world: Node) -> void:
	world = runtime_world
	subtitle = LookLineSubtitle.new()
	subtitle.name = "LookLineSubtitle"
	add_child(subtitle)


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	if not _bound:
		if float(world.get("startup_ms")) <= 0.0 or world.get("player") == null:
			return
		_bind()
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL_SECONDS
	var looked := _looked_at()
	if looked.is_empty():
		looked = _surface_looked_at()
	if looked.is_empty() or looked != _candidate:
		_candidate = looked
		_dwell = 0.0
		return
	_dwell += POLL_SECONDS
	if _dwell < (SURFACE_DWELL_SECONDS if surfaces.has(looked) else DWELL_SECONDS):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _shown_at.has(looked) and now - float(_shown_at[looked]) < REPEAT_SECONDS:
		return
	_shown_at[looked] = now
	last_shown = looked
	subtitle.show_line(str((objects[looked] if objects.has(looked) else surfaces[looked]).look))


## Resolves each object's nodes in the composed world, once. Rows whose node is not built are kept out and listed.
func _bind() -> void:
	_bound = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary or int((data as Dictionary).get("schema_version", 0)) != 1:
		push_warning("LookLineDirector: %s is not a schema-1 description file" % DATA)
		return
	# Only lines from a batch Lily approved show (rulings p4b_desc_batch1_20261203 to p4b_desc_batch5_20261203).
	var approved: Array = (data as Dictionary).get("approved_batches", [])
	for id: String in (data as Dictionary).get("lines", {}):
		var row: Dictionary = data.lines[id]
		if not approved.has(row.get("batch")):
			unresolved.append(id)
			continue
		var nodes: Array[Node3D] = []
		var centres: Array[Vector3] = []
		for path: String in row.get("nodes", []):
			var node := _resolve(path)
			if node != null:
				nodes.append(node)
				centres.append(_local_centre(node))
		if nodes.is_empty():
			unresolved.append(id)
			continue
		objects[id] = {"look": str(row.look), "nodes": nodes, "centres": centres}
	for id: String in (data as Dictionary).get("surfaces", {}):
		var row: Dictionary = data.surfaces[id]
		if not approved.has(row.get("batch")):
			surfaces_out.append(id + " (batch not approved)")
			continue
		if bool(row.get("held", false)):
			surfaces_out.append(id + " (held for rewording)")
			continue
		var nodes := _surface_nodes(str(row.room), str(row.part), row.get("keys", []))
		if nodes.is_empty():
			surfaces_out.append(id + " (no node confirms the finish)")
			continue
		surfaces[id] = {"look": str(row.look), "room": str(row.room), "part": str(row.part), "nodes": nodes}
		for node: Node in nodes:
			if not _surface_of.has(node.get_instance_id()):
				_surface_of[node.get_instance_id()] = id


## The room's own surface pieces for `part`, each confirmed by its material key when `keys` names any.
func _surface_nodes(room_id: String, part: String, keys: Array) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var room := _room(room_id)
	if room == null:
		return found
	var pieces: Array[Node] = room.get_children()
	if part == "Wear":
		# Wear decals are laid by the blockout's PositionalWear, each named for its room.
		var adapter: Variant = world.get("adapter")
		var root: Node = adapter.root if adapter != null else world
		var wear: Node = root.find_child("PositionalWear", true, false)
		if wear != null:
			for decal: Node in wear.get_children():
				if str(decal.name).begins_with(room_id + "_WEAR"):
					pieces.append(decal)
	for child: Node in pieces:
		var piece := str(child.name)
		var wanted := false
		match part:
			"Wall": wanted = piece.begins_with("Wall") and not piece.contains("_Sill") and not piece.contains("_Head")
			"Floor": wanted = piece == "Floor"
			"Ceiling": wanted = piece == "Ceiling"
			"Sill": wanted = piece.contains("_Sill")
			"Wainscot": wanted = piece in ["BathroomTileWainscot", "BathroomTileEdging"]
			"Grout": wanted = piece == "BathroomGroutJoints"
			"Skirting", "Millwork": wanted = piece == "HistoricMillwork"
			"Wear": wanted = piece.begins_with(room_id + "_WEAR")
		if not wanted or not child is Node3D:
			continue
		var key := str(child.get_meta("v2_material_key", child.get_meta("material_key", "")))
		if not keys.is_empty() and not keys.has(key):
			continue
		found.append(child as Node3D)
	return found


## The ceiling line of the room whose floor the eye stands over, if that room has one attached.
func _ceiling_over(eye: Vector3) -> String:
	for id: String in surfaces:
		var row: Dictionary = surfaces[id]
		if str(row.part) != "Ceiling":
			continue
		var floor_node := _room(str(row.room)).get_node_or_null("Floor") as VisualInstance3D if _room(str(row.room)) != null else null
		if floor_node == null:
			continue
		var box: AABB = floor_node.global_transform * floor_node.get_aabb()
		if eye.x >= box.position.x and eye.x <= box.end.x and eye.z >= box.position.z and eye.z <= box.end.z and eye.y > box.position.y:
			return id
	return ""


func _room(room_id: String) -> Node3D:
	if not _rooms.has(room_id):
		var adapter: Variant = world.get("adapter")
		var root: Node = adapter.root if adapter != null else world
		_rooms[room_id] = root.find_child(room_id, true, false)
	return _rooms[room_id] as Node3D


## The surface line for what the gaze ray actually meets: a wall low down reads as its skirting, high up as its
## cornice (the ceiling's line, which names it where it does), and a bathroom wall below the tile line as the wainscot.
func _surface_looked_at() -> String:
	if surfaces.is_empty():
		return ""
	var player: Node = world.get("player")
	if player == null or bool(player.get("call_locked")):
		return ""
	var camera := player.get("camera") as Camera3D
	if camera == null:
		return ""
	var eye := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(eye, eye - camera.global_basis.z * REACH_METRES)
	query.exclude = [(player as CollisionObject3D).get_rid()] if player is CollisionObject3D else []
	var hit := (player as Node3D).get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		# Blockout ceilings carry no collision. Looking steeply up inside a room is looking at its ceiling.
		return _ceiling_over(eye) if -camera.global_basis.z.y > CEILING_GAZE else ""
	var node := hit.get("collider") as Node
	var id := ""
	while node != null and id.is_empty():
		id = str(_surface_of.get(node.get_instance_id(), ""))
		node = node.get_parent()
	if id.is_empty():
		# Something with collision but no line of its own overhead (a light's fitting): still the ceiling behind it.
		return _ceiling_over(eye) if -camera.global_basis.z.y > CEILING_GAZE else ""
	var row: Dictionary = surfaces[id]
	if str(row.part) != "Wall":
		return id
	var room := str(row.room)
	var floor_node := _room(room).get_node_or_null("Floor") as Node3D if _room(room) != null else null
	var ceiling_node := _room(room).get_node_or_null("Ceiling") as Node3D if _room(room) != null else null
	var y: float = (hit.position as Vector3).y
	if floor_node != null and y - floor_node.global_position.y < SKIRTING_TOP:
		for other: String in surfaces:
			if str(surfaces[other].room) == room and str(surfaces[other].part) in ["Skirting", "Millwork"]:
				return other
	if ceiling_node != null and ceiling_node.global_position.y - y < CORNICE_DEPTH:
		for other: String in surfaces:
			if str(surfaces[other].room) == room and str(surfaces[other].part) == "Ceiling":
				return other
	if floor_node != null and y - floor_node.global_position.y < WAINSCOT_TOP:
		for other: String in surfaces:
			if str(surfaces[other].room) == room and str(surfaces[other].part) == "Wainscot":
				return other
	return id


func _resolve(path: String) -> Node3D:
	var head := path.get_slice("/", 0)
	var found := world.find_child(head, true, false)
	if found == null:
		return null
	var node: Node = found
	for step: String in (path.substr(head.length() + 1) if path.contains("/") else "").split("/", false):
		# A step with a wildcard names a part anywhere below, as a builder that numbers its pieces names them.
		var next: Node = null
		if step.contains("*"):
			var matches := node.find_children(step, "", true, false)
			next = matches[0] if not matches.is_empty() else null
		else:
			next = node.get_node_or_null(step)
		if next == null:
			return null
		node = next
	return node as Node3D


func _local_centre(node: Node3D) -> Vector3:
	var box := AABB()
	var first := true
	for draw: Node in node.find_children("*", "VisualInstance3D", true, false) + ([node] if node is VisualInstance3D else []):
		var visual := draw as VisualInstance3D
		var piece: AABB = (node.global_transform.affine_inverse() * visual.global_transform) * visual.get_aabb()
		if piece.size.length() < 0.001:
			continue
		box = piece if first else box.merge(piece)
		first = false
	return Vector3.ZERO if first else box.get_center()


## The described object nearest the reticle, within reach and in plain sight; "" if none.
func _looked_at() -> String:
	var player: Node = world.get("player")
	if player == null or bool(player.get("call_locked")):
		return ""
	var camera := player.get("camera") as Camera3D
	if camera == null:
		return ""
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	var best := ""
	var best_angle := deg_to_rad(AIM_DEGREES)
	var best_point := Vector3.ZERO
	var best_nodes: Array = []
	for id: String in objects:
		var row: Dictionary = objects[id]
		for i in (row.nodes as Array).size():
			var node: Node3D = row.nodes[i]
			if not is_instance_valid(node) or not node.is_visible_in_tree():
				continue
			var point: Vector3 = node.global_transform * (row.centres[i] as Vector3)
			var to := point - eye
			var distance := to.length()
			if distance > REACH_METRES or distance < 0.05:
				continue
			var angle := forward.angle_to(to / distance)
			if angle < best_angle:
				best_angle = angle
				best = id
				best_point = point
				best_nodes = row.nodes
	if best.is_empty() or not _in_sight(player, eye, best_point, best_nodes):
		return ""
	return best


## Nothing that is not the object itself stands between the eye and the object's middle.
func _in_sight(player: Node, eye: Vector3, point: Vector3, nodes: Array) -> bool:
	var query := PhysicsRayQueryParameters3D.create(eye, point)
	query.collide_with_areas = false
	query.exclude = [(player as CollisionObject3D).get_rid()] if player is CollisionObject3D else []
	var hit := (player as Node3D).get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider := hit.get("collider") as Node
	for node: Node in nodes:
		if collider == node or node.is_ancestor_of(collider):
			return true
	# A hit just short of the middle is the object's own surface, or a part of it the table names on another row.
	return (hit.position as Vector3).distance_to(point) < 0.35
