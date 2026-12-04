extends Node
## The researched service cards for 4B's fittings, printed after the hand moves one (slice F2 of the 4B prologue
## work, order w900c267cb96c). Each fitting's card fills from its own live state with no token left unfilled; the
## kitchen sink is not given the bathroom basin's card. In the production V2 world, a real click takes the 4B
## medicine cabinet's door, real mouse travel swings it and a second click lets go: with the carried set on, the
## cabinet's card prints and names the open leaf; with the set off, the same act prints nothing. Headless.

const Hand := preload("res://tests/fixed_gesture_patrol_hand.gd")
const ServiceCards := preload("res://scripts/ui/prop_service_cards.gd")
const TRAVEL_STEPS := 24
## 4B fittings and the researched card each must print.
const CARDS := [["F04_4B_SHOWER_01", "shower"], ["F04_4B_SINK_01", "basin"], ["F04_4B_MIRROR_01", "medicine_cabinet"],
	["F04_B_STOVE_01", "gas_range"], ["F04_B_FRIDGE_01", "icebox"], ["F04_B_RADIATOR_01", "radiator"],
	["F04_B_BATH_DOOR_Leaf", "door"], ["F04_B_BATH_SWITCH", "light_switch"], ["4B_wc", "toilet"],
	["F04_B_TOASTER_01", "toaster"], ["F04_B_LAMP_01", "lamp"]]

var failures: Array[String] = []
var checks := 0
var world: OrisonV2RuntimeRoot
var player: PlayerController
var hand: Node


func check(ok: bool, label: String) -> void:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)


func _ready() -> void:
	_run.call_deferred()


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
	await _frames(20)

	for row: Array in CARDS:
		var node := world.find_child(str(row[0]), true, false)
		if node == null:
			check(false, "%s is in the world" % row[0])
			continue
		var card: Dictionary = ServiceCards.card_for(node)
		var condition := str(card.get("condition", ""))
		check(str(card.get("card_id", "")) == str(row[1]) and not condition.is_empty() and not condition.contains("{"),
				"%s prints the %s card from its own state (%s)" % [row[0], row[1], condition])
	var kitchen := world.find_child("F04_4B_KITCHEN_SINK_01", true, false)
	check(kitchen != null and ServiceCards.card_for(kitchen).is_empty(),
			"the kitchen sink is not given the bathroom basin's card")

	var cabinet := world.find_child("F04_4B_MIRROR_01", true, false) as MedicineCabinetProp
	var device := player.carried_device
	check(cabinet != null and device != null and player.telegram_hud != null,
			"the 4B cabinet, the carried set and the service-wire slip are all present")
	if cabinet == null or device == null or player.telegram_hud == null:
		_finish()
		return
	hand = Hand.new()
	hand.player = player
	add_child(hand)
	var saved_swing: float = cabinet._swing

	device.call("set_radio_powered", true)
	await _frames(4)
	var serial: int = player.telegram_hud.serial
	await _swing_and_release(cabinet)
	var slip: Dictionary = player.telegram_hud.last_card
	check(player.telegram_hud.serial == serial + 1 and str(slip.get("card_id", "")) == "medicine_cabinet"
			and str(slip.get("condition", "")).contains("MIRROR LEAF OPEN"),
			"set on: letting go of the swung door prints the cabinet's card with the leaf open (%s)" % str(slip.get("condition", "")))
	cabinet.restore_travel(saved_swing)
	await _frames(6)

	device.call("set_radio_powered", false)
	await _frames(4)
	serial = player.telegram_hud.serial
	await _swing_and_release(cabinet)
	check(player.telegram_hud.serial == serial, "set off: the same act prints nothing")
	cabinet.restore_travel(saved_swing)
	_finish()


func _swing_and_release(cabinet: MedicineCabinetProp) -> void:
	var taken := await _approach(cabinet, cabinet._door)
	check(taken, "a real click takes hold of the cabinet door")
	if not taken:
		return
	var start: float = player._grab.target.read.call()
	var goal: float = float(player._grab.target.maximum) * 0.85 + float(player._grab.target.minimum) * 0.15
	for step in TRAVEL_STEPS:
		await hand.move_to(lerpf(start, goal, float(step + 1) / TRAVEL_STEPS))
		await get_tree().process_frame
	await _frames(4)
	_click()
	await _frames(6)
	check(not player._grab.active() and cabinet.is_door_open(), "let go, the door stays open")


## Stand before the part, turn the camera onto its middle and click. True when the grab holds it.
func _approach(holder: Node3D, part: Node3D) -> bool:
	var aim := part.to_global(_centre(part))
	for side: float in [1.0, -1.0]:
		for distance: float in [0.85, 0.55, 0.4]:
			var front := holder.global_basis.z * side
			front.y = 0.0
			var feet := aim + front.normalized() * distance
			feet.y = _floor_below(feet + Vector3.UP * 0.3, holder.global_position.y)
			player.global_position = feet
			for i in 6:
				player.camera.look_at(aim)
				await get_tree().process_frame
			await get_tree().physics_frame
			var target: Dictionary = player._grab.find_target()
			if target.get("part") == part:
				_click()
				await _frames(2)
				if player._grab.active() and player._grab.target.part == part:
					return true
	return false


func _floor_below(point: Vector3, fallback: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 3.0)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() and (hit.normal as Vector3).y > 0.7 else fallback


func _centre(part: Node3D) -> Vector3:
	var box := AABB()
	var first := true
	for draw: Node in part.find_children("*", "VisualInstance3D", true, false) + ([part] if part is VisualInstance3D else []):
		var visual := draw as VisualInstance3D
		var piece: AABB = (part.global_transform.affine_inverse() * visual.global_transform) * visual.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return Vector3.ZERO if first else box.get_center()


func _finish() -> void:
	print("[SERVICE CARDS] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	if world != null:
		world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
