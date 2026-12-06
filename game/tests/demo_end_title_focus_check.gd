extends "res://tests/demo_end_test.gd"
## INERT check (opening polish slice B, PR 836): the title after the demo's end,
## reached by DemoEndTest's own real loop, save and end card, read at the
## player's saved TEXT SIZE (run it with a 200% profile). When DemoEndTest checks
## the BEGIN-only menu, this also checks that controller focus starts on BEGIN
## THE NIGHT, that the button sits inside the menu's visible area, and that the
## menu text is at the saved size, and saves the frame to SHOT_DIR.


func check(ok: bool, label: String) -> void:
	super(ok, label)
	if not label.begins_with("the title offers BEGIN THE NIGHT"):
		return
	var title: OrisonTitleScreen = null
	for child in get_children():
		if child is OrisonTitleScreen:
			title = child
	super(title != null, "focus check: the title is up")
	if title == null:
		return
	var focus := get_viewport().gui_get_focus_owner()
	var scroll: ScrollContainer = title._menu_scroll
	super(GameBoot.settings.get("text_scale", 1.0) == 2.0, "focus check: TEXT SIZE is 200%% from the saved profile (%s)" % str(GameBoot.settings.get("text_scale")))
	super(title._primary_button.get_theme_font_size("font_size") == TextScale.px(16), "focus check: BEGIN THE NIGHT is drawn at the 200%% size (%d px)" % title._primary_button.get_theme_font_size("font_size"))
	super(focus == title._primary_button, "focus check: controller focus starts on BEGIN THE NIGHT (%s)" % (str(focus.name) if focus != null else "none"))
	super(focus != null and scroll.get_global_rect().encloses(focus.get_global_rect().grow(-0.5)),
			"focus check: BEGIN THE NIGHT is inside the menu's visible area (button %s, menu %s)" % [
				str(focus.get_global_rect()) if focus != null else "-", str(scroll.get_global_rect())])
	var out := OS.get_environment("SHOT_DIR")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		get_viewport().get_texture().get_image().save_png(out.path_join("demo_end_title_200.png"))
