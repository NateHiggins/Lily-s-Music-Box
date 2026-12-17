extends "v4_walk.gd"

func story_scope():
	return ["v4_ride_controls", "First-ride movement and pause guard, explicit skip and replay walk-away"]


func stick(axis, amount):
	var motion = InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = amount
	Input.parse_input_event(motion)
	await process_frame
	await process_frame


func button(code):
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await create_timer(.16).timeout


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 270.), "menu ready")
	if not failures:
		await examine()
	_save_checks()
	quit(1 if failures else 0)


func examine():
	var film = demo.negative
	verify(film.fresh and not FileAccess.file_exists(film.FILE), "unwatched profile")
	verify(await until(func(): return demo.bill.is_visible_in_tree() and demo.bill.menu and film.is_inside_tree(), 10.), "welcome painted")
	await RenderingServer.frame_post_draw
	await press(KEY_ENTER)
	await create_timer(.65).timeout
	print("RIDE ENTRY ", demo.table.mode, " menu ", demo.bill.menu, " scene ", film.beat)
	verify(film.visible and film.beat == "car", "ride starts")
	if failures: return
	await press(KEY_P)
	verify(film.paused_reel, "paused in car")
	var at = film.t
	await press(KEY_W)
	verify(film.visible and film.fresh and film.t == at and not FileAccess.file_exists(film.FILE),
		"walking while paused cannot save a skipped first ride")
	if failures: return
	await stick(JOY_AXIS_LEFT_Y, -.96)
	await stick(JOY_AXIS_LEFT_Y, 0.)
	verify(film.visible and film.paused_reel and film.t == at, "paused stick cannot leave")
	await button(JOY_BUTTON_START)
	verify(film.visible and not film.paused_reel, "resume on controller")
	for key in [KEY_A,KEY_S,KEY_D,KEY_W]:
		await press(key)
	await stick(JOY_AXIS_LEFT_X, .93)
	await stick(JOY_AXIS_LEFT_X, 0.)
	verify(film.visible and film.fresh and film.beat == "car", "movement does not skip the first ride")
	if failures: return
	await press(KEY_SPACE)
	verify(film.beat == "mirror", "Next advances just one scene")
	await button(JOY_BUTTON_DPAD_RIGHT)
	verify(film.visible and film.beat == "mirror" and not film.stamped, "mirror stays interactive")
	await button(JOY_BUTTON_B)
	verify(not film.visible and not film.fresh and FileAccess.file_exists(film.FILE), "B skips intentionally")
	verify(demo.player.is_physics_processing(), "walking resumes")
	await press(KEY_F4)
	await press(KEY_7)
	verify(film.visible, "ride reopens")
	await press(KEY_W)
	verify(not film.visible and demo.player.is_physics_processing(), "walk away from replay")
	await press(KEY_F4)
	await press(KEY_7)
	await press(KEY_P)
	await press(KEY_ESCAPE)
	verify(not film.visible and demo.player.is_physics_processing(), "Esc exits even when paused")
