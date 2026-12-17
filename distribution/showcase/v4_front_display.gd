extends "v4_walk.gd"

func story_scope():
	return ["v4_front_display", "New profile, F11, two window sizes, guide, network preview isolation and quit cancellation"]

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 280.), "menu ready")
	if not failures:
		await create_timer(.6).timeout
		verify(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "fullscreen default")
		await press(KEY_F11)
		verify(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "F11 to window")
	if not failures:
		for pixels in [Vector2i(1280,720), Vector2i(1920,1080)]:
			DisplayServer.window_set_size(pixels)
			await create_timer(.55).timeout
			var label = str(pixels.y) + "-"
			var size = DisplayServer.window_get_size()
			print("DISPLAY actual ", size, " root ", root.size, " content ", demo.bill.size)
			verify(size == pixels and root.size == pixels, label + "client size")
			await shot(label + "title")
			await press(KEY_SLASH)
			var book = demo.park_guide
			verify(book.is_visible_in_tree() and paused, label + "book visible")
			if not book.is_visible_in_tree(): break
			var first = book.page
			await shot(label + "book")
			await press(KEY_RIGHT)
			verify(book.page == first + 1, label + "turn page")
			await press(KEY_LEFT)
			await press(KEY_ESCAPE)
			verify(not paused and not book.is_visible_in_tree() and book.page == first, label + "back to title")
			await press(KEY_TAB)
			verify(demo.bill.network_page and not demo.table.net, label + "preview is separate")
			await shot(label + "preview")
			await press(KEY_ESCAPE)
			verify(not demo.bill.network_page and not demo.table.net, label + "leave preview offline")
			await press(KEY_F2)
			verify(demo.pause_card.controls.is_visible_in_tree(), label + "settings")
			await shot(label + "settings")
			await press(KEY_ESCAPE)
			if demo.pause_card.visible: await press(KEY_ESCAPE)
			verify(not paused and not demo.pause_card.visible, label + "close settings")
			await press(KEY_ESCAPE)
			verify(demo.pause_card.confirming and demo.pause_card.visible, label + "quit confirmation")
			await press(KEY_ESCAPE)
			verify(not paused and not demo.pause_card.visible, label + "cancel quit")
		await press(KEY_F11)
		verify(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "fullscreen restored")
		verify(demo.negative.fresh and not demo.table.net, "no story started or room joined")
	_save_checks()
	quit(failures)
