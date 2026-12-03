class_name DeskZone
extends Area3D
## Interact target at the 4B workstation: E sits the player down into
## whichever case is currently on the line. The prompt is the only place the
## queue is visible from the room, so it names what is waiting.

var call_interface: CallInterface
var seated_player: PlayerController
## V1 keeps its existing footprint; composed roots may bind an authored use area.
var interaction_footprint := Vector2(1.6, 1.8)


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(interaction_footprint.x, 1.6, interaction_footprint.y)
	shape.shape = box
	shape.position = Vector3(0, 0.8, 0)
	add_child(shape)


## The hand's ray meets this reservation before anything standing on the desk
## inside it (the manual-save dater, 2026-12-01). An operable part there stays
## reachable: the same ray, taken on past this area, decides. With nothing
## operable behind it, the zone answers as it always has (no hand target).
func manipulation_target(hit: Dictionary) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not hit.has("position") or not is_inside_tree():
		return {"legacy": true}
	var origin := camera.global_position
	var to_hit: Vector3 = hit.position - origin
	if to_hit.length() < 0.001:
		return {"legacy": true}
	var exclude: Array[RID] = [get_rid()]
	var player := get_tree().get_first_node_in_group("player_controller") as CollisionObject3D
	if player != null:
		exclude.append(player.get_rid())
	var query := PhysicsRayQueryParameters3D.create(origin, origin + to_hit.normalized() * 2.1)
	query.collide_with_areas = true
	query.exclude = exclude
	var behind := get_world_3d().direct_space_state.intersect_ray(query)
	var node: Node = behind.get("collider")
	while node != null:
		if node != self and node.has_method("manipulation_target"):
			var result: Dictionary = node.call("manipulation_target", behind)
			return result if not result.is_empty() and not result.get("legacy", false) else {"legacy": true}
		node = node.get_parent()
	return {"legacy": true}


func interact_prompt() -> String:
	if seated_player:
		return "[E]  Stand up from the support desk"
	if call_interface == null:
		return "[E]  Sit at the support desk"
	if call_interface.flags.has("desk_double"):
		# Case 03's price, collected at the player's own chair.
		return "[E]  Someone is already taking a call in your voice"
	if call_interface.case_index >= CaseLibrary.count():
		return "[E]  The line is quiet"
	return "[E]  %s" % CaseLibrary.desk_prompt(call_interface.case_index)


func interact(player: Node) -> void:
	if call_interface == null or not player is PlayerController:
		return
	var controller := player as PlayerController
	if seated_player == controller:
		call_interface.leave()
		return
	if seated_player != null:
		return
	seated_player = controller
	controller.begin_seated_interaction(self)
	call_interface.enter(controller, self)


## Called by CallInterface for both E and Esc exits, so its modal state and the
## physical chair can never disagree about whether the player has stood up.
func release_player(player: PlayerController) -> void:
	if seated_player != player:
		return
	seated_player = null
	player.end_seated_interaction(self)
