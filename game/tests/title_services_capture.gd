extends Node
## Appearance capture only: the title, then its BUILDING SERVICES sheet at
## four scroll positions, for before/after review of the sheet's controls.
## No settings are changed or saved.


func _ready() -> void:
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	get_tree().root.size = Vector2i(1280, 720)
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(screen)
	await get_tree().create_timer(1.2).timeout
	await _capture("title")
	screen._open_settings()
	var scroll: ScrollContainer = screen._settings_scroll
	for step in 4:
		await get_tree().process_frame
		var bar := scroll.get_v_scroll_bar()
		scroll.scroll_vertical = int(roundf(bar.max_value * step / 3.0))
		await get_tree().create_timer(0.2).timeout
		await _capture("services_%d" % step)
	print("[TITLE SERVICES CAPTURE] title and four sheet positions saved")
	get_tree().quit(0)


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var out_dir := OS.get_environment("SHOT_DIR")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
