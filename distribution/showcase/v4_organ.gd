extends "v4_walk.gd"
## Native pack and game. Advance only the cabinet's clock between handoffs.


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 240.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.errands.pennies = 5
	await organ(demo.parked_bar.post.resident_hall)
	if failures:
		await shot("organ-failure")
	_save_checks()
	quit(failures)


func pad(code):
	for down in [true, false]:
		var e = InputEventJoypadButton.new()
		e.device = 5
		e.button_index = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await create_timer(.25).timeout


func organ(hall):
	var c = hall.counter
	var m = c.hush
	var mark = hall.MARKS[c.HUSH]
	await place(hall, Vector3(14., .06, mark.z), mark + Vector3.UP * 1.31)
	await press(KEY_E)
	verify(c.mode == c.HUSH and is_instance_valid(m.shell), "organ boot")
	if failures:
		return
	if m.shell.state == "notice":
		await press(KEY_TAB)
		verify(m.seats == 1 and c.notice.visible, "no roster on warning")
		await press(KEY_ENTER)
	verify(m.shell.state == "title" and m.seats == 1, "solo title")
	await press(KEY_TAB)
	verify(m.seats == 2, "2P keyboard")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	verify(m.seats == 3, "3P controller")
	await press(KEY_TAB)
	verify(m.seats == 4 and "4P" in c.guide.text, "4P")
	await press(KEY_ENTER)
	verify(await until(func(): return m.seconds < 24.7, 5.), "25s clock ticks in match")
	if failures:
		return
	await shot("organ-active")
	await press(KEY_ESCAPE)
	var left = m.seconds
	m.advance(25.)
	verify(m.seconds == left and m.shell.state == "paused", "native pause holds clock")
	await press(KEY_ENTER)
	for person in [1, 2, 3, 0]:
		m.advance(25.)
		await create_timer(.25).timeout
		verify(m.passing and m.seat == person and m.shell.state == "paused", "pass %d" % person)
		if failures:
			return
		if person == 1:
			await shot("organ-pass")
			await press(KEY_E)
			await press(KEY_E)
			verify(m.passing and m.seat == 1 and m.shell.state == "paused", "hold + return")
		await press(KEY_ENTER)
		verify(m.shell.state == "playing" and not m.passing, "resume %d" % person)
	await press(KEY_ESCAPE)
	await press(KEY_TAB)
	verify(m.seats == 1, "opt out")
	await press(KEY_ENTER)
	m.advance(30.)
	verify(m.shell.state == "playing" and not m.passing, "solo uninterrupted")
	await press(KEY_E)
	verify(c.mode < 0, "leave organ")
