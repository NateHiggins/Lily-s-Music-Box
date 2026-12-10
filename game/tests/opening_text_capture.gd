extends Node
## INERT appearance capture for the opening's 2D text (opening polish, slice B):
## the title with its lyric caption and gamepad focus, its BUILDING SERVICES
## sheet, and the loading veil's field slip, each at TEXT SIZE and SUBTITLE
## SIZE 100% and 200%. Writes PNGs and measure.json to SHOT_DIR: every shown
## text control's rect, whether its words fit it, and the overlaps between the
## cover, the menu card and the captions. Settings change in memory only;
## nothing is saved.

const Slip := preload("res://scripts/ui/loading_slip.gd")
const SLIP_STAGES: Array[String] = ["start", "layout_wayfinding_acoustics_ready",
	"domestic_doors_bathroom_and_fittings_ready", "exterior_begin"]

var report := {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	var before := {}
	for key in ["text_scale", "subtitle_scale", "gameplay_sound_captions"]:
		before[key] = GameBoot.settings.get(key)
	report["window"] = [get_tree().root.size.x, get_tree().root.size.y]
	report["canvas"] = [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]
	GameBoot.settings.gameplay_sound_captions = true
	var captions := _captions()
	if captions != null:
		captions.call("refresh_setting")
	for scale: float in [1.0, 2.0]:
		var tag := str(roundi(scale * 100.0))
		GameBoot.settings.text_scale = scale
		GameBoot.settings.subtitle_scale = scale
		TextScale.refresh(get_tree())
		var screen: OrisonTitleScreen = load("res://scenes/ui/title_screen.tscn").instantiate()
		add_child(screen)
		await get_tree().create_timer(1.2).timeout
		# The longest lyric row the title's record can show, spoken as the record would.
		var song: SongCaptions = screen._song_captions
		var longest := 0
		for index in song.cues.size():
			var width := 0
			for row in song.rows_for(index):
				width = maxi(width, row.length())
			if width > _row_width(song, longest):
				longest = index
		song.reset()
		song.update(float(song.cues[longest].start) + 0.05, true)
		await get_tree().create_timer(0.4).timeout
		report["title_" + tag] = _measure_title(screen)
		await _capture("title_" + tag)
		screen._open_settings()
		await get_tree().create_timer(0.3).timeout
		report["services_" + tag] = _measure_texts(screen._settings_panel)
		report["services_" + tag]["captions_over_sheet"] = _shown_captions().size()
		await _capture("services_" + tag)
		screen._close_settings()
		# BEGIN pressed: the chosen button lit, the title half-way to black.
		await get_tree().create_timer(0.2).timeout
		screen._primary_button.grab_focus()
		screen._leave(func() -> bool: return false)
		await get_tree().create_timer(0.35).timeout
		report["begin_" + tag] = {"modulate": screen.modulate.v, "chosen_lit": screen._primary_button.has_theme_stylebox_override("disabled"),
			"captions_while_leaving": _shown_captions().size()}
		await _capture("begin_" + tag)
		await get_tree().create_timer(0.6).timeout
		report["begin_" + tag]["restored"] = screen.modulate == Color.WHITE and not screen._primary_button.has_theme_stylebox_override("disabled")
		screen.queue_free()
		if captions != null:
			for row: Dictionary in captions._live:
				captions._retire(row.label)
			captions._live.clear()
		await get_tree().create_timer(0.3).timeout
		# The look line over the baseline film's own frame (rough spot 11).
		var backdrop := TextureRect.new()
		var frame := Image.load_from_file(OS.get_environment("LOOK_BACKDROP"))
		if frame != null:
			backdrop.texture = ImageTexture.create_from_image(frame)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(backdrop)
		var look := LookLineSubtitle.new()
		add_child(look)
		look.show_line("Bedroom walls, close enough to hear the building breathe.")
		await get_tree().create_timer(0.2).timeout
		var look_label: Label = look.get_node("LookLineColumn/Line")
		report["look_" + tag] = {"px": look_label.get_theme_font_size("font_size"), "rect": _rect(look_label),
			"on_screen": get_viewport().get_visible_rect().encloses(look_label.get_global_rect())}
		await _capture("look_" + tag)
		look.queue_free()
		backdrop.queue_free()
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		var slip: Node = Slip.new()
		layer.add_child(slip)
		for stage in SLIP_STAGES:
			slip.call("reached", stage)
		await get_tree().process_frame
		report["slip_" + tag] = {"lines": slip.call("shown_lines")}
		await _capture("slip_" + tag)
		layer.queue_free()
		await get_tree().process_frame
	for key in before:
		if before[key] == null:
			GameBoot.settings.erase(key)
		else:
			GameBoot.settings[key] = before[key]
	TextScale.refresh(get_tree())
	var out := OS.get_environment("SHOT_DIR").path_join("measure.json")
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("[OPENING TEXT CAPTURE] ", JSON.stringify(_summary()))
	get_tree().quit(0)


func _row_width(song: SongCaptions, index: int) -> int:
	var width := 0
	for row in song.rows_for(index):
		width = maxi(width, row.length())
	return width


func _shown_captions() -> Array[Label]:
	var out: Array[Label] = []
	var captions := _captions()
	if captions != null:
		for node: Node in captions.find_children("*", "Label", true, false):
			var label := node as Label
			if label.is_visible_in_tree() and not label.text.is_empty():
				out.append(label)
	return out


func _captions() -> Node:
	var policy := get_tree().root.get_node_or_null("AudioPolicy")
	return policy.call("caption_layer") if policy != null and policy.has_method("caption_layer") else null


func _rect(control: Control) -> Array:
	var r := control.get_global_rect()
	return [snappedf(r.position.x, .1), snappedf(r.position.y, .1), snappedf(r.size.x, .1), snappedf(r.size.y, .1)]


## Every visible Label or Button under `root`: its rect, and whether its words
## fit the width it was given (a button's words plus its stylebox margins).
func _measure_texts(root: Control) -> Dictionary:
	var screen := get_viewport().get_visible_rect()
	var rows := []
	var overflow := []
	var off_screen := []
	for node: Node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		var text: String = control.text
		if text.is_empty():
			continue
		var font := control.get_theme_font("font")
		var size := control.get_theme_font_size("font_size")
		var need := 0.0
		for line in text.split("\n"):
			need = maxf(need, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		var have := control.size.x
		if control is Button:
			var box := control.get_theme_stylebox("normal")
			have -= box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
		var wraps: bool = control is Label and (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF
		var fits := wraps or need <= have + 0.5
		var on_screen := screen.encloses(control.get_global_rect().grow(-0.5))
		rows.append({"name": str(control.name), "text": text.left(48), "px": size, "rect": _rect(control),
			"need_w": snappedf(need, .1), "have_w": snappedf(have, .1), "fits": fits, "on_screen": on_screen})
		if not fits:
			overflow.append(text.left(48))
		if not on_screen:
			off_screen.append(text.left(48))
	return {"texts": rows, "overflow": overflow, "off_screen": off_screen}


func _measure_title(screen: OrisonTitleScreen) -> Dictionary:
	var out := _measure_texts(screen)
	var card := screen.get_node("TitleSafeArea").find_child("TitleCard", true, false) as Control
	var art: TextureRect = screen._hero_art
	# The cover as drawn: its keep-aspect picture inside the rect, with the breathing scale.
	var art_rect := art.get_global_rect()
	var tex := art.texture.get_size()
	var drawn_w := art_rect.size.y * tex.x / tex.y
	var cover := Rect2(art_rect.position + Vector2((art_rect.size.x - drawn_w) * .5, 0), Vector2(drawn_w, art_rect.size.y))
	var scroll: ScrollContainer = screen._menu_scroll
	var bar := scroll.get_v_scroll_bar()
	var focus := get_viewport().gui_get_focus_owner()
	out["card"] = _rect(card)
	out["cover"] = [snappedf(cover.position.x, .1), snappedf(cover.position.y, .1), snappedf(cover.size.x, .1), snappedf(cover.size.y, .1)]
	out["card_overlaps_cover_px"] = snappedf(maxf(0.0, cover.end.x - card.get_global_rect().position.x), .1)
	out["menu_scrolls"] = bar.visible and bar.max_value > bar.page + 0.5
	out["menu_content_h"] = snappedf(bar.max_value, .1)
	out["menu_page_h"] = snappedf(bar.page, .1)
	out["focus"] = str(focus.name) if focus != null else ""
	out["focus_text"] = (focus as Button).text if focus is Button else ""
	out["focus_in_view"] = focus != null and scroll.get_global_rect().encloses(focus.get_global_rect().grow(-0.5))
	var captions := _captions()
	var shown := []
	if captions != null:
		for node: Node in captions.find_children("*", "Label", true, false):
			var label := node as Label
			if label.is_visible_in_tree() and not label.text.is_empty():
				var r := label.get_global_rect()
				shown.append({"text": label.text, "rect": _rect(label), "px": label.get_theme_font_size("font_size"),
					"over_card": r.intersects(card.get_global_rect()), "over_cover": r.intersects(cover),
					"on_screen": get_viewport().get_visible_rect().encloses(r.grow(-0.5))})
	out["captions"] = shown
	return out


func _summary() -> Dictionary:
	var out := {}
	for key in report:
		if report[key] is Dictionary and report[key].has("overflow"):
			out[key] = {"overflow": report[key].overflow.size(), "off_screen": report[key].off_screen.size()}
			if report[key].has("card_overlaps_cover_px"):
				out[key]["card_over_cover"] = report[key].card_overlaps_cover_px
				out[key]["menu_scrolls"] = report[key].menu_scrolls
				out[key]["focus"] = report[key].focus
				out[key]["focus_in_view"] = report[key].focus_in_view
				out[key]["captions"] = report[key].captions.size()
				out[key]["captions_over_card"] = report[key].captions.filter(func(c): return c.over_card).size()
				out[key]["captions_off_screen"] = report[key].captions.filter(func(c): return not c.on_screen).size()
			if report[key].has("captions_over_sheet"):
				out[key]["captions_over_sheet"] = report[key].captions_over_sheet
	return out


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var out_dir := OS.get_environment("SHOT_DIR")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
