extends Node
## A door and a drawer operated by hand in the production V2 world, at a pace a camera can follow (RUL-013 direct
## manipulation). The production player takes hold with a real click, moves the part with real mouse-motion events
## (the fixed-gesture hand), and lets go with a second click, and the world renders every frame between, so the run
## can be recorded with --write-movie. Checks that each part is taken, travels, stays where it is left once released,
## and is restored afterwards. Windowed; the player and camera are placed by the test, the hand is the game's own.

const Hand := preload("res://tests/fixed_gesture_patrol_hand.gd")
## Steps of travel, one rendered frame each, so the motion reads on film.
const TRAVEL_STEPS := 36
const HOLD_FRAMES := 18
const TURN_FRAMES := 14

var failures: Array[String] = []
var checks := 0
var world: OrisonV2RuntimeRoot
var player: PlayerController
var hand: Node


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("DIRECT MANIPULATION FILM: needs a window; nothing run")
		get_tree().quit(0)
		return
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
	print("FILM CHECK: ", label, " = ", ok)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	player._unhandled_input(event)


func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var selector := preload("res://scripts/building/building_root_selector.gd")
	selector.reset_for_tests("v2")
	world = (load(selector.scene_path()) as PackedScene).instantiate() as OrisonV2RuntimeRoot
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	check(not world.startup_failed and world.player != null, "the production V2 world starts with its player")
	if world.startup_failed or world.player == null:
		_finish()
		return
	player = world.player
	player.set_physics_process(false)
	player.call_locked = false
	player.set_mouse_released(false)
	hand = Hand.new()
	hand.player = player
	add_child(hand)
	await _frames(30)

	var cabinet := _pick("MedicineCabinetProp") as MedicineCabinetProp
	check(cabinet != null, "a medicine cabinet door is installed (%s)" % (str(cabinet.name) if cabinet != null else "none"))
	if cabinet != null:
		var saved_swing: float = cabinet._swing
		var taken := await _approach(cabinet, cabinet._door, _centre(cabinet._door))
		check(taken, "a real click takes hold of the cabinet door")
		if taken:
			var start: float = player._grab.target.read.call()
			var goal: float = float(player._grab.target.maximum) * 0.85 + float(player._grab.target.minimum) * 0.15
			await _travel(start, goal)
			var swung: float = cabinet._swing
			check(swung - saved_swing > 0.4, "real mouse travel swings the door open (%.2f of its travel)" % swung)
			await _frames(HOLD_FRAMES)
			_click()
			await _frames(HOLD_FRAMES)
			check(not player._grab.active() and absf(cabinet._swing - swung) < 0.05, "let go, the door stays where the hand left it")
		cabinet.restore_travel(saved_swing)
		await _frames(6)

	var stove := _pick("StoveProp") as StoveProp
	check(stove != null, "a range with a broiler drawer is installed (%s)" % (str(stove.name) if stove != null else "none"))
	if stove != null:
		var saved: Dictionary = stove.mechanism_snapshot()
		# The drawer's own Bakelite handle, as the direct-manipulation bench aims (its pivot lies below the front).
		var taken := await _approach(stove, stove._broiler, Vector3(0.0, 0.055, -0.045))
		check(taken, "a real click takes hold of the broiler drawer")
		if taken:
			var before := float(saved.broiler)
			var start: float = player._grab.target.read.call()
			var goal: float = float(player._grab.target.maximum) * 0.9
			await _travel(start, goal)
			var pulled := float(stove.mechanism_snapshot().broiler)
			check(pulled - before > 0.08, "real mouse travel pulls the drawer out (%.3f m)" % (pulled - before))
			await _frames(HOLD_FRAMES)
			_click()
			await _frames(HOLD_FRAMES)
			check(not player._grab.active() and absf(float(stove.mechanism_snapshot().broiler) - pulled) < 0.01,
					"let go, the drawer stays where the hand left it")
		stove.restore_mechanism(saved)
		await _frames(6)
	_finish()


## Prefer 4B, the player's flat; otherwise the first in the building.
func _in_4b(node: Node3D) -> bool:
	return world.unit_at_world(node.global_position) == "4B"


func _pick(class_label: String) -> Node:
	var found: Array = []
	for node: Node in get_tree().root.find_children("*", "", true, false):
		if not node is Node3D or not (node as Node3D).is_visible_in_tree():
			continue
		if (class_label == "MedicineCabinetProp" and node is MedicineCabinetProp) or (class_label == "StoveProp" and node is StoveProp):
			found.append(node)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _in_4b(a) and not _in_4b(b))
	if not found.is_empty():
		print("FILM PART: %s %s in %s" % [class_label, found[0].name, world.unit_at_world((found[0] as Node3D).global_position)])
	return found[0] if not found.is_empty() else null


## The floor under a point (the first upward-facing surface below it), or `fallback`.
func _floor_below(point: Vector3, fallback: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 3.0)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() and (hit.normal as Vector3).y > 0.7 else fallback


## The middle of what a part draws, in the part's own space.
func _centre(part: Node3D) -> Vector3:
	var box := AABB()
	var first := true
	for draw: Node in part.find_children("*", "VisualInstance3D", true, false) + ([part] if part is VisualInstance3D else []):
		var visual := draw as VisualInstance3D
		var piece: AABB = (part.global_transform.affine_inverse() * visual.global_transform) * visual.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return Vector3.ZERO if first else box.get_center()


## Stand the player before `part`, turn the camera onto it over a few frames, and click. True when the grab holds it.
func _approach(holder: Node3D, part: Node3D, local_point: Vector3) -> bool:
	var aim := part.to_global(local_point)
	for side: float in [1.0, -1.0]:
		for distance: float in [0.85, 0.55, 0.4]:
			var front := (holder.global_basis.z * side).normalized()
			front.y = 0.0
			var feet := aim + front.normalized() * distance
			feet.y = _floor_below(feet + Vector3.UP * 0.3, holder.global_position.y)
			player.global_position = feet
			var from := aim + Vector3(0.6, 0.35, 0.0)
			for i in TURN_FRAMES:
				player.camera.look_at(from.lerp(aim, float(i + 1) / TURN_FRAMES))
				await get_tree().process_frame
			await get_tree().physics_frame
			var target: Dictionary = player._grab.find_target()
			var hit: Dictionary = player._grab.last_hit
			print("FILM AIM: %s side %+.0f at %.2f m; ray hit %s; target part %s" % [part.name, side, distance,
					str((hit.get("collider") as Node).get_path()) if not hit.is_empty() else "nothing", str(target.get("part", "none"))])
			if target.get("part") == part:
				_click()
				await _frames(2)
				if player._grab.active() and player._grab.target.part == part:
					return true
			if not hit.is_empty() and not (hit.get("collider") as Node).get_path().get_concatenated_names().contains(str(holder.name)):
				break
	return false


## Move the held part from `start` to `goal` in TRAVEL_STEPS rendered steps of real mouse motion.
func _travel(start: float, goal: float) -> void:
	for step in TRAVEL_STEPS:
		var t := float(step + 1) / TRAVEL_STEPS
		var eased := t * t * (3.0 - 2.0 * t)
		await hand.move_to(lerpf(start, goal, eased))
		await get_tree().process_frame


func _finish() -> void:
	print("DIRECT MANIPULATION FILM: %s; %d checks; %d failures %s" % [
			"PASS" if failures.is_empty() else "FAIL", checks, failures.size(), JSON.stringify(failures)])
	if world != null:
		world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
