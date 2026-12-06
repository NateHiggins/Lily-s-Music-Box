extends Node
## The guide-bell critters by the 4B wake bed (slice E3, order w0457191f3831; ruling p4b_bells). In the production V2
## world: three bells grow on the 4B floor beside the bed and stay; the route director does not own them. A real
## click takes a bell, real mouse travel tips it, and a second click lets go: it rings once, chimes, announces `rung`
## and springs back to rest. A nudge too small to ring does not. Windowed, it writes stills and a ring strip.

const Hand := preload("res://tests/fixed_gesture_patrol_hand.gd")
const Bell = preload("res://scripts/dream/critters/guide_bell.gd")
## Game seconds a bell may live before it must stand: its 1.3 s growth with room to spare.
const GROWTH_GRACE_S := 4.0

var failures: Array[String] = []
var checks := 0
var world: OrisonV2RuntimeRoot
var player: PlayerController
var patch: Node3D
var hand: Node
var directory := ""
var heard: Array = []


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


## Wait until `done` holds, at most `seconds` of real time. The caller still asserts the condition afterwards.
func _until(done: Callable, seconds: float) -> void:
	var limit := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call() and Time.get_ticks_msec() < limit:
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
	if not check(not world.startup_failed and world.player != null, "the production V2 world starts with its player"):
		_finish()
		return
	player = world.player
	player.set_physics_process(false)
	player.call_locked = false
	player.set_mouse_released(false)
	patch = world.get_node_or_null("P4BBellPatch") as Node3D
	var bed := world.find_child("4B_wake_bed", true, false) as Node3D
	if not check(patch != null and bed != null, "the bell patch and the 4B wake bed are mounted"):
		_finish()
		return
	# Growth runs on game time (1.3 s), and the first frames after startup can take 250 ms or more each with
	# delta capped, so a wall-clock wait alone runs out while the bells are still growing. Wait on the bells'
	# own clocks instead: until all three stand, or each has lived GROWTH_GRACE_S of game time, with a wide
	# wall cap only as a backstop. A bell still germinating after that much game time is a real failure.
	var waited_from := Time.get_ticks_msec()
	var frames_from := Engine.get_process_frames()
	await _until(func() -> bool:
		if patch.bells.size() != 3:
			return false
		return patch.bells.all(func(b: Node3D) -> bool: return b.state == Bell.State.INDICATING) \
				or patch.bells.all(func(b: Node3D) -> bool: return float(b.age) >= GROWTH_GRACE_S), 90.0)
	var bells: Array = patch.bells
	var grown := bells.filter(func(b: Node3D) -> bool: return b.state == Bell.State.INDICATING)
	# What the wait saw: the bells' own growth clocks against wall time and frames, so a slow grow says why.
	var growth := {"wall_s": (Time.get_ticks_msec() - waited_from) / 1000.0,
			"frames": Engine.get_process_frames() - frames_from,
			"bell_elapsed": bells.map(func(b: Node3D) -> float: return snappedf(float(b.elapsed), 0.01)),
			"bell_age": bells.map(func(b: Node3D) -> float: return snappedf(float(b.age), 0.01))}
	print("[BELL PATCH] growth %s" % JSON.stringify(growth))
	check(bells.size() == 3 and grown.size() == 3, "three bells grow and stand by the bed (%s)" % str(patch.census()))
	var near := bells.filter(func(b: Node3D) -> bool:
		var flat := b.global_position - bed.global_position
		flat.y = 0.0
		return flat.length() < 2.0 and absf(b.global_position.y - bed.global_position.y) < 0.4)
	check(near.size() == bells.size(), "each stands on the 4B floor within reach of the bed")
	var director := world.get_node_or_null("MaintenanceGuideBells")
	check(director != null and bells.all(func(b: Node3D) -> bool: return not (director.bells as Array).has(b)),
			"the route director does not own them; its behaviour is untouched")
	if bells.size() < 2:
		_finish()
		return
	patch.rung.connect(func(index: int, at: Vector3) -> void: heard.append([index, at]))
	hand = Hand.new()
	hand.player = player
	add_child(hand)

	# A nudge too small to ring.
	var first: Node3D = bells[0]
	if check(await _approach(first), "a real click takes the first bell"):
		await hand.move_to(0.05)
		await _frames(3)
		_click()
		await _frames(6)
		check(patch.rings == 0 and heard.is_empty(), "a nudge too small to ring stays silent")

	# A real tip rings it.
	if check(await _approach(first), "a real click takes it again"):
		await hand.move_to(0.7)
		await _frames(3)
		var tipped := float(patch._state[0].tip)
		check(tipped > 0.5, "real mouse travel swings the bell about its base (%.2f)" % tipped)
		if not directory.is_empty():
			_save("bell_held_tipped.png")
		_click()
		await _frames(2)
		var chime := first.get_node_or_null("Chime") as AudioStreamPlayer3D
		check(patch.rings == 1 and heard.size() == 1 and int(heard[0][0]) == 0 and chime != null and chime.playing,
				"letting go rings it: the chime sounds and rung names the bell")
		for i in 12:
			await _frames(3)
			if not directory.is_empty():
				_save("bell_ring_%02d.png" % i)
		# The spring relaxes on delta time too: wait on the tip itself (up to 10 s).
		await _until(func() -> bool: return absf(float(patch._state[0].tip)) < 0.03, 10.0)
		check(absf(float(patch._state[0].tip)) < 0.03, "and it springs back to rest")
	if not directory.is_empty() and DisplayServer.get_name() != "headless":
		await _close_frames(first)
	_finish()


## Frames for Lily at the bells' own height: all three at rest, then the first rung from a tip and wobbling back.
func _close_frames(bell: Node3D) -> void:
	var middle := Vector3.ZERO
	for b: Node3D in patch.bells:
		middle += b.global_position / patch.bells.size()
	var bed := world.find_child("4B_wake_bed", true, false) as Node3D
	var away := middle - bed.global_position
	away.y = 0.0
	player.global_position = middle + away.normalized() * 2.6
	var camera := player.camera
	camera.global_position = middle + away.normalized() * 1.2 + Vector3.UP * 0.55
	camera.look_at(middle + Vector3.UP * 0.35, Vector3.UP)
	await _frames(20)
	_save("close_bells_rest.png")
	# One bell close: its foot, stalk and head fill the frame, so the skin and the ink read.
	var lone := bell.global_position
	camera.global_position = lone + away.normalized() * 0.62 + Vector3.UP * 0.42
	camera.look_at(lone + Vector3.UP * 0.3, Vector3.UP)
	await _frames(20)
	_save("close_bell_detail.png")
	camera.global_position = middle + away.normalized() * 1.2 + Vector3.UP * 0.55
	camera.look_at(middle + Vector3.UP * 0.35, Vector3.UP)
	await _frames(4)
	patch._state[0].tip = 0.9
	patch._state[0].velocity = 0.0
	patch.ring(0)
	for i in 16:
		await _frames(2)
		_save("close_ring_%02d.png" % i)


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
			_click()
			await _frames(2)
			if player._grab.active() and player._grab.target.part == bell:
				if not directory.is_empty() and not FileAccess.file_exists(directory.path_join("bells_rest.png")):
					_save("bells_rest.png")
				return true
	return false


func _save(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png(directory.path_join(name))


func _finish() -> void:
	print("[BELL PATCH] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	if world != null:
		world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
