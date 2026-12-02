extends Node
## The bottom of the screen carries three kinds of text at once: sound captions,
## sung lines (both through AudioCaptionLayer) and Vantry's subtitle. They must
## never overprint. Shown together at 720p and 1440p; their rectangles must not
## intersect, and frames go to SHOT_DIR for review when it is set.

var failures := 0


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var directory := OS.get_environment("SHOT_DIR")
	if not directory.is_empty():
		DirAccess.make_dir_recursive_absolute(directory)
	var keep := GameBoot.settings.duplicate(true)
	GameBoot.settings.gameplay_sound_captions = true
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		get_window().size = size
		get_tree().root.size = size
		var layer := AudioCaptionLayer.new()
		add_child(layer)
		var subtitle := VantrySubtitle.new()
		subtitle.caption_layer = layer
		add_child(subtitle)
		await get_tree().process_frame
		layer.refresh_setting()
		layer.speak("Door knock — behind")
		var song := SongCaptions.new("pull_up_a_chair")
		song.layer = layer
		if not song.cues.is_empty():
			song.update(float(song.cues[0].start) + 0.1)
		subtitle.show_words("Hello. I am here. I can help.")
		for frame in 6: await get_tree().process_frame
		var words := subtitle.find_child("Line", true, false) as Label
		var speaker := subtitle.find_child("Speaker", true, false) as Label
		var sub_rect := speaker.get_global_rect().merge(words.get_global_rect())
		var rows := layer.find_children("*", "Label", true, false)
		var clear := true
		for row: Label in rows:
			if row.modulate.a > 0.01 and row.get_global_rect().intersects(sub_rect):
				clear = false
		var tag := "%dp" % size.y
		check(rows.size() >= 2, "%s: a sound caption and a sung line are showing (%d rows)" % [tag, rows.size()])
		check(clear, "%s: Vantry's subtitle does not overprint the caption rows" % tag)
		check(sub_rect.end.y <= float(size.y), "%s: Vantry's subtitle stays on screen" % tag)
		if not directory.is_empty():
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(directory.path_join("stack_%s.png" % tag))
		layer.queue_free()
		subtitle.queue_free()
		await get_tree().process_frame
	GameBoot.settings = keep
	print("CAPTION SUBTITLE STACK: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
