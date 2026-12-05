extends Node
## Tardi under the 4B bed (slice E2, order w0457191f3831; ruling p4b_tardi_behaviour: "Peeks out after you wake, ducks
## back when you look, then comes out to the bells when you ring one"). In the production V2 world at the prologue's
## bedroom phase: Tardi is born under the bed; with the player awake and looking away it creeps out and peeks; looking
## straight at it makes it startle and duck back under; a real bell ring brings it out to that bell, after which it is
## the ordinary companion again. Outside the prologue the den is never armed. Windowed, it writes frames for Lily from
## the player's own eye, set low beside the bed.

const Hand := preload("res://tests/fixed_gesture_patrol_hand.gd")
const State := preload("res://scripts/game/prologue_state.gd")
const Den := preload("res://scripts/dream/critters/tardi_den.gd")

var failures: Array[String] = []
var checks := 0
var world: OrisonV2RuntimeRoot
var player: PlayerController
var controller: DreamCritterController
var patch: Node3D
var bed: Node3D
var den: RefCounted
var hand: Node
var eye := Vector3.ZERO
var directory := ""


func check(ok: bool, label: String) -> bool:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)
	return ok


func _ready() -> void:
	directory = OS.get_environment("SHOT_DIR")
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _tardi() -> Dictionary:
	for c: Dictionary in controller.critters:
		if int(c.id) == int(controller.companion.specimen_id):
			return c
	return {}


func _pos() -> Vector3:
	var c := _tardi()
	return c.pos if not c.is_empty() else Vector3.INF


## Wait until the den reaches `wanted`, up to `seconds`. Saves a frame every `every` frames when given a prefix.
func _until(wanted: Array, seconds: float, prefix := "", every := 6) -> bool:
	var frames := 0
	var limit := int(seconds * 60.0)
	while frames < limit:
		await get_tree().process_frame
		frames += 1
		if not prefix.is_empty() and frames % every == 0:
			_save("%s_%03d.png" % [prefix, frames / every])
		if den.state in wanted:
			return true
	print("  diagnostic: den stayed %s (wanted %s) at %s" % [den.state, str(wanted), str(_pos())])
	return false


func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	# Awake in 4B: the prologue's bedroom phase, after the dream.
	RealityState.data.prologue = State.advance(State.advance(State.initial(), "awakening"), "bedroom_exploration")
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var selector := preload("res://scripts/building/building_root_selector.gd")
	selector.reset_for_tests("v2")
	world = (load(selector.scene_path()) as PackedScene).instantiate() as OrisonV2RuntimeRoot
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	if not check(not world.startup_failed and world.player != null, "the production V2 world starts with its player"):
		_finish()
		return
	player = world.player
	player.set_physics_process(false)
	player.call_locked = false
	player.set_mouse_released(false)
	for child: Node in world.get_children():
		if child is DreamCritterController and (child as DreamCritterController).companion != null:
			controller = child
	patch = world.get_node_or_null("P4BBellPatch") as Node3D
	bed = world.find_child("4B_wake_bed", true, false) as Node3D
	if not check(controller != null and patch != null and bed != null, "Tardi, the bell patch and the 4B bed are mounted"):
		_finish()
		return
	den = controller.companion.den
	for i in 240:
		await get_tree().physics_frame
		if not _tardi().is_empty():
			break
	print("  diagnostic: den %s home %s lip %s failure '%s' morph %s" % [den.state, str(den.home), str(den.lip), den.failure,
			str(_tardi().get("morph", {}).duplicate().keys().filter(func(k): return k in ["tall", "length", "wide", "speed"]).map(func(k): return "%s=%.3f" % [k, float(_tardi().morph[k])]))])
	if not check(not _tardi().is_empty() and den.state == "hidden", "Tardi is born under the bed, hidden (%s)" % den.state):
		_finish()
		return
	var at := _pos()
	var flat := at - bed.global_position
	flat.y = 0.0
	check(den._overhead(Vector3(at.x, den.home.y, at.z)) < 0.9 and flat.length() < 1.0, "its birthplace is under the bed, not beside the player")
	# The player stands up beside the bed, past the bells, looking out into the room and away from the bed.
	var side: Vector3 = den.side
	var along := side.cross(Vector3.UP).normalized()
	player.global_position = den.home + side * 2.4 + Vector3.UP * 0.05
	# The player's own eye, low beside the bed, looking just aside of where Tardi comes out: in view, not looked at.
	eye = den.lip + side * 1.3 + along * 0.7 + Vector3.UP * 0.32
	_aside()
	await _frames(10)
	_save("den_00_hidden.png")

	# It peeks.
	check(await _until(["creep"], 12.0), "awake and unwatched, it sets out to peek")
	check(await _until(["peek"], 30.0, "den_10_creep", 20), "it creeps to the bed's edge and peeks (%d)" % den.peeks)
	var peek_at := _pos()
	var past: float = (peek_at - den.home).dot(side)
	check(den.peeks == 1 and past > 0.1, "the peek brings it out to the edge, %.2f m from where it hid" % past)
	await _frames(40)
	_save("den_20_peek.png")

	# Looking at it: it ducks.
	player.camera.look_at(_pos() + Vector3.UP * 0.05)
	var looked := 0
	while den.state == "peek" and looked < 12:
		await get_tree().process_frame
		looked += 1
	check(den.state == "duck" and den.ducks == 1, "looking straight at it makes it duck within %d frames" % looked)
	for i in 30:
		await get_tree().process_frame
		if i % 2 == 0:
			_save("den_30_duck_%02d.png" % (i / 2))
	check(controller.companion.toon.last_take == "startle", "the duck is the startle take (%s)" % controller.companion.toon.last_take)
	_aside()
	check(await _until(["hidden"], 15.0), "and it scuttles back under the bed")
	var back := _pos()
	check(back.distance_to(Vector3(den.home.x, back.y, den.home.z)) < 0.1, "back where it hid")
	_save("den_40_hidden_again.png")

	# It tries again.
	check(await _until(["peek"], 40.0), "a while later it peeks again (%d)" % den.peeks)

	# A real bell ring brings it out.
	hand = Hand.new()
	hand.player = player
	add_child(hand)
	var bells: Array = patch.bells
	var bell: Node3D = bells[bells.size() - 1]
	var rang := false
	if check(await _approach(bell), "a real click takes a bell"):
		await hand.move_to(0.7)
		await _frames(3)
		player._unhandled_input(_press())
		await _frames(2)
		rang = patch.rings >= 1
	check(rang and den.state == "to_bell", "ringing it calls Tardi out to that bell (%s, rings %d)" % [den.state, patch.rings])
	var middle: Vector3 = (den.lip + bell.global_position) * 0.5
	player.camera.global_position = middle + side * 1.4 + Vector3.UP * 0.5
	player.camera.look_at(middle + Vector3.UP * 0.08)
	check(await _until(["at_bell"], 40.0, "den_50_to_bell", 12), "it comes out to the bell")
	var by: float = Vector2(_pos().x - bell.global_position.x, _pos().z - bell.global_position.z).length()
	check(den.bells_answered == 1 and by < 0.5, "it stops beside the bell it heard (%.2f m)" % by)
	check(controller.companion.toon.last_take == "bell", "and greets it with a take (%s)" % controller.companion.toon.last_take)
	for i in 20:
		await _frames(3)
		_save("den_60_at_bell_%02d.png" % i)
	check(await _until(["done"], 8.0), "then the den lets go")
	await _frames(30)
	check(controller.companion.state != "hidden" and not den.active(), "and it is the ordinary companion again (%s)" % controller.companion.state)

	# Outside the prologue there is no den; the prologue ending releases one.
	var opening: Variant = RealityState.data.prologue
	var fresh := Den.new()
	fresh.try_bind(world, player)
	var armed: bool = fresh.state == "armed"
	var space := world.get_world_3d().direct_space_state
	fresh.spawn_ray(space, player.global_position)
	var hid: bool = fresh.state == "hidden"
	RealityState.data.prologue = {"schema_version": 1, "phase": "prologue_complete"}
	var held: bool = fresh.steer({}, controller, 0.016)
	check(armed and hid and not held and fresh.state == "done", "the prologue ending lets a hidden Tardi out")
	var never := Den.new()
	never.try_bind(world, player)
	check(never.state == "", "outside the prologue the den is never armed")
	RealityState.data.prologue = opening
	_finish()


func _press() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


## Stand before the bell, look at its touch target and click. True when the grab holds that bell.
func _approach(bell: Node3D) -> bool:
	var aim := bell.global_position + Vector3.UP * 0.5
	for angle: float in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var feet := bell.global_position + out * 0.75
		feet.y = bell.global_position.y
		player.global_position = feet
		for i in 6:
			player.camera.look_at(aim)
			await get_tree().process_frame
		await get_tree().physics_frame
		var target: Dictionary = player._grab.find_target()
		if target.get("part") == bell:
			player._unhandled_input(_press())
			await _frames(2)
			if player._grab.active() and player._grab.target.part == bell:
				return true
	return false


## The low eye, turned about 24 degrees aside of the bed's edge: Tardi stays in the frame but outside the look cone.
func _aside() -> void:
	player.camera.global_position = eye
	var to: Vector3 = den.lip + Vector3.UP * 0.06 - eye
	# Turn away from where it hides too, so neither the hiding place nor the creep out crosses the look cone.
	var home: Vector3 = (den.home + Vector3.UP * 0.06 - eye).normalized()
	var left := to.rotated(Vector3.UP, 0.42)
	var right := to.rotated(Vector3.UP, -0.42)
	player.camera.look_at(eye + (left if left.normalized().dot(home) < right.normalized().dot(home) else right))


func _save(name: String) -> void:
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png(directory.path_join(name))


func _finish() -> void:
	print("[TARDI DEN] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	if world != null:
		world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
