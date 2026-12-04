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
		get_window().size = Vector2i(1280, 720)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("LOOK STRETCH: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
