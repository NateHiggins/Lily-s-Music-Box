extends Node
## Mouse look under the canvas_items stretch (text-scale stage 1, PR 773). Godot
## divides a motion event's `relative` by the window's stretch, so a look that
## read it turned less in any window above 1280x720 (two thirds at 1080p, half at
## 1440p). With the pointer captured the player turns by the mouse's own travel,
## `screen_relative`: the same hand movement turns the same angle at any window.

var failures := 0


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	RealityState.persistence_enabled = false
	_run.call_deferred()


func _turn_by(player: PlayerController, event: InputEventMouseMotion, through_viewport: bool) -> float:
	var before := player.rotation.y
	if through_viewport:
		get_viewport().push_input(event)
	else:
		player._unhandled_input(event)
	await get_tree().process_frame
	return absf(angle_difference(before, player.rotation.y))


class DeltaRecorder extends Node:
	var applied := 0.0
	func _process(delta: float) -> void:
		applied += delta


## Turn rate from the right stick held fully right, by a real joypad event.
func _pad_rate(player: PlayerController) -> float:
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_RIGHT_X
	push.axis_value = 1.0
	Input.parse_input_event(push)
	await get_tree().process_frame
	await get_tree().process_frame
	# The player turns by each frame's applied process delta. Sum those deltas
	# (a recorder that processes after the player), not wall-clock time: the
	# pad-rate diagnostic on the motion engine measured 2.4500 rad/s per applied
	# delta at 720p and 1440p alike, while wall time ran up to 9 ms ahead of the
	# applied deltas and skewed a wall-clock rate by more than 5%.
	var recorder := DeltaRecorder.new()
	recorder.process_priority = 1000
	add_child(recorder)
	await get_tree().process_frame
	var start := player.rotation.y
	recorder.applied = 0.0
	for frame in 12:
		await get_tree().process_frame
	var seconds := recorder.applied
	var turned := absf(angle_difference(start, player.rotation.y))
	recorder.queue_free()
	push.axis_value = 0.0
	Input.parse_input_event(push)
	await get_tree().process_frame
	return turned / maxf(seconds, 0.001)


## A part on a 20 cm slide with a fixed 200 px gesture, held with the pointer
## captured, dragged 40 window pixels up: how far it moved.
func _grab_drag(player: PlayerController) -> float:
	var owner := Node3D.new()
	add_child(owner)
	owner.global_position = player.camera.global_position - player.camera.global_basis.z * 0.6
	var value := [0.0]
	var candidate := {"owner": owner, "part": owner, "frame": owner, "kind": "slide", "axis": Vector3.UP,
		"minimum": 0.0, "maximum": 0.2, "gesture_travel_px": 200.0, "gesture_screen_axis": Vector2.UP,
		"unobstructed_hold": true, "hit_position": owner.global_position,
		"read": func(): return value[0], "write": func(v: float): value[0] = v}
	if not player._grab.acquire(candidate):
		owner.queue_free()
		return -1.0
	var drag := InputEventMouseMotion.new()
	drag.screen_relative = Vector2(0, -40)
	drag.relative = Vector2(0, -40)
	get_viewport().push_input(drag)
	await get_tree().process_frame
	player._grab.release()
	owner.queue_free()
	return value[0]


func _motion(window_px: Vector2, canvas_px: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.screen_relative = window_px
	event.relative = canvas_px
	return event


func _run() -> void:
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	var sensitivity := clampf(float(GameBoot.settings.get("look_sensitivity", 1.0)), 0.25, 2.0)
	var expected := 100.0 * PlayerController.MOUSE_SENS * sensitivity
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await get_tree().process_frame
	check(player.pointer_captured(), "the pointer is captured for looking")
	# The event a 1280x720 window delivers, and the one a 2560x1440 window
	# delivers for the same 100 px of hand travel (its canvas share is halved).
	var at_720 := await _turn_by(player, _motion(Vector2(100, 0), Vector2(100, 0)), false)
	var at_1440 := await _turn_by(player, _motion(Vector2(100, 0), Vector2(50, 0)), false)
	check(is_equal_approx(at_720, expected), "100 px of travel turns %.4f rad at 720p (expected %.4f)" % [at_720, expected])
	check(is_equal_approx(at_1440, at_720), "and the same at 1440p (%.4f), not half" % at_1440)
	# The look sensitivity setting scales the screen travel as it scaled relative.
	var saved_sensitivity: Variant = GameBoot.settings.get("look_sensitivity", 1.0)
	GameBoot.settings.look_sensitivity = 2.0
	var doubled := await _turn_by(player, _motion(Vector2(100, 0), Vector2(50, 0)), false)
	check(is_equal_approx(doubled, 2.0 * 100.0 * PlayerController.MOUSE_SENS),
			"LOOK SENSITIVITY 200%% turns twice as far for the same travel (%.4f)" % doubled)
	GameBoot.settings.look_sensitivity = saved_sensitivity
	var synthetic := InputEventMouseMotion.new()
	synthetic.relative = Vector2(100, 0)
	check(is_equal_approx(await _turn_by(player, synthetic, false), expected),
			"an event carrying only relative (a synthetic one) still turns")
	if DisplayServer.get_name() != "headless":
		# The real path: window pixels pushed into the viewport, the stretch
		# applied by Godot, the turn read by the player.
		for shape: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			get_window().size = shape
			for frame in 4:
				await get_tree().process_frame
			var real := _motion(Vector2(100, 0), Vector2(100, 0))
			var turned := await _turn_by(player, real, true)
			check(is_equal_approx(turned, expected), "%dx%d: 100 window px turns %.4f rad" % [shape.x, shape.y, turned])
			# The fallback: an event carrying only relative (as many test drivers
			# build) turns exactly as it did before this fix, by the canvas share
			# of its travel that Godot leaves it.
			var legacy := InputEventMouseMotion.new()
			legacy.relative = Vector2(100, 0)
			var canvas_share := 100.0 / (float(shape.y) / 720.0)
			var legacy_turn := await _turn_by(player, legacy, true)
			check(is_equal_approx(legacy_turn, canvas_share * PlayerController.MOUSE_SENS * sensitivity),
					"%dx%d: a relative-only event turns as before the fix (%.4f rad)" % [shape.x, shape.y, legacy_turn])
		var rates := []
		var drags := []
		for shape: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
			get_window().size = shape
			for frame in 4:
				await get_tree().process_frame
			rates.append(await _pad_rate(player))
			drags.append(await _grab_drag(player))
		check(rates[0] > 0.5 and absf(rates[1] - rates[0]) <= rates[0] * 0.05,
				"the right stick turns at the same rate at 720p and 1440p (%.3f, %.3f rad/s)" % rates)
		check(drags[0] > 0.0 and is_equal_approx(drags[0], drags[1]),
				"a held part moves as far for the same mouse travel at 720p and 1440p (%.4f, %.4f)" % drags)
		get_window().size = Vector2i(1280, 720)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("LOOK STRETCH: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
