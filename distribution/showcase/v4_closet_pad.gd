extends "v4_walk.gd"

func story_scope():
	return ["v4_closet_pad", "Synthetic pad, from the title through preview, cancel and wear"]


func tap(button):
	for down in [true, false]:
		var e = InputEventJoypadButton.new()
		e.device = 0
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 280.), "menu ready")
	if not failures:
		await RenderingServer.frame_post_draw
		await create_timer(.65).timeout
		verify(demo.bill.is_visible_in_tree() and demo.bill.menu and demo.bill.pick_row == 0, "solo highlighted")
		await tap(JOY_BUTTON_DPAD_DOWN)
		print("CLOSET selected ", demo.bill.pick_row, " pad ", demo.bill.Device.is_pad())
		verify(demo.bill.pick_row == 1, "select My look")
		await tap(JOY_BUTTON_A)
		var room = demo.atelier
		verify(room.visible and paused, "entered closet")
		if room.visible:
			var initial = room.look.duplicate()
			var worn = room.book.outfit.duplicate()
			await tap(JOY_BUTTON_DPAD_DOWN)
			await tap(JOY_BUTTON_DPAD_RIGHT)
			verify(room.row == 2 and room.look[1] != initial[1], "change height")
			await tap(JOY_BUTTON_RIGHT_SHOULDER)
			verify(room.spin > .3, "turn mirror")
			await shot("preview")
			await tap(JOY_BUTTON_B)
			verify(not room.visible and not paused and demo.bill.menu, "back to menu")
			verify(room.book.outfit == worn, "cancel leaves outfit alone")
			if not failures:
				await tap(JOY_BUTTON_A)
				verify(room.visible and room.look == initial, "clean reopen")
				await tap(JOY_BUTTON_DPAD_DOWN)
				await tap(JOY_BUTTON_DPAD_LEFT)
				var desired = room.look.duplicate()
				await tap(JOY_BUTTON_A)
				verify(not room.visible and not paused and desired != initial and room.book.outfit == desired, "wear")
				verify(demo.bill.menu and demo.table.mode == 0 and demo.negative.fresh, "no accidental start")
				await press(KEY_F5)
				verify(room.visible and room.look == desired, "keyboard reopens saved outfit")
				await shot("keyboard")
			if room.visible:
				await press(KEY_ESCAPE)
			verify(not room.visible and not paused, "keyboard exit")
	_save_checks()
	quit(failures)
