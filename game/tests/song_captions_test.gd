extends Node3D
## Lyric captions for "Pull Up a Chair" (Lily's ruling access_song_captions_20261201: "Full lyric captions"). The
## data holds Lily's words in order and only score-derived times; the driver shows each line once, at its time, held to
## its end, through the caption layer and only with captions on and the song within earshot; the house radio, the
## show transport and AudioPolicy carry the hook. Headless.

const DATA := "res://data/song_captions/pull_up_a_chair.json"
const SCORE := "res://data/orison_v2/harukiya_show_score.json"
const Layer := preload("res://scripts/ui/audio_caption_layer.gd")
const Transport := preload("res://scripts/characters/harukiya_show_transport.gd")

var checks := 0
var failures: Array[String] = []


func check(ok: bool, text: String) -> void:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + text)
	if not ok:
		failures.append(text)


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var cues: Array = data.cues
	var lyrics_path := ProjectSettings.globalize_path("res://").path_join("../art/audio/Pull_Up_A_Chair.lyrics.txt").simplify_path()
	var sung: Array[String] = []
	for line in FileAccess.get_file_as_string(lyrics_path).replace("\r\n", "\n").split("\n"):
		if not line.strip_edges().is_empty():
			sung.append(line.strip_edges())
	var shown: Array[String] = []
	for cue: Dictionary in cues:
		for line: String in cue.text:
			shown.append(line)
	check(sung.size() == 24 and shown == sung, "the captions carry Lily's lyrics word for word and in order (%d lines)" % shown.size())

	var starts := {}
	var score: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCORE))
	for row: Dictionary in score.voices.adela_voss:
		starts[snappedf(float(row.start), 0.001)] = true
	var on_rows := true
	var ordered := true
	var last_end := 0.0
	for cue: Dictionary in cues:
		on_rows = on_rows and starts.has(snappedf(float(cue.start), 0.001))
		ordered = ordered and float(cue.start) >= last_end - 0.0005 and float(cue.end) > float(cue.start)
		last_end = float(cue.end)
	check(on_rows, "every caption starts on one of Adela's sung mouth rows in the show score: no time is invented")
	check(ordered and last_end <= float(score.duration), "the captions run in order, never overlap and end inside the song")
	var blocks := cues.filter(func(c: Dictionary) -> bool: return (c.text as Array).size() > 1)
	check(blocks.size() == 1 and absf(float(blocks[0].start) - 36.8) < 0.05 and (blocks[0].text as Array).size() == 4,
			"only the first refrain, sung in fewer breaths than lines, is shown as a block for its phrase")

	var captions := SongCaptions.new("pull_up_a_chair")
	check(captions.cue_at(10.0) == -1 and captions.cue_at(135.0) == -1 and captions.cue_at(178.0) == -1,
			"nothing is captioned before the first phrase, during the piano solo or in the applause")

	var layer: Node = Layer.new()
	add_child(layer)
	captions.layer = layer
	GameBoot.settings[Layer.SETTING_KEY] = false
	layer.call("refresh_setting")
	captions.update(19.0, true)
	check(_rows(layer).is_empty(), "with captions off, no lyric is shown")
	GameBoot.settings[Layer.SETTING_KEY] = true
	layer.call("refresh_setting")
	captions.update(19.0, false)
	check(_rows(layer).is_empty(), "out of earshot, no lyric is shown")
	captions.update(19.0, true)
	captions.update(19.4, true)
	var rows := _rows(layer)
	check(rows == ["♪ They say a thing that rarely shows"], "in earshot, the line being sung appears once (%s)" % str(rows))
	var live: Array = layer.get("_live")
	check(not live.is_empty() and absf(float(live[0].hold) - (float(cues[0].end) - 19.0)) < 0.01,
			"held until its line ends (%.2f s)" % (float(live[0].hold) if not live.is_empty() else -1.0))
	layer.call("_process", 2.5)
	check(_rows(layer).size() == 1, "still up after the cue layer's usual 2.6 s would have faded it")
	layer.call("_process", 2.0)
	check(_rows(layer).is_empty(), "and gone once its own hold and fade are over")
	captions.update(40.0, true)
	rows = _rows(layer)
	check(rows.size() == 2 and rows[0] == "♪ Once in a blue moon / the pianist finds the proper key;",
			"the first refrain shows as two rows of two lines (%s)" % str(rows))
	captions.update(135.0, true)
	check(_rows(layer).size() == 2, "the solo adds nothing")

	# The house radio: a set playing the record within its own reach is captioned; one out of reach is not.
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	var radio := AudioStreamPlayer3D.new()
	radio.stream = load("res://assets/audio/music/title/pull_up_a_chair.ogg")
	radio.max_distance = 1.6
	add_child(radio)
	radio.global_position = Vector3(0.0, 0.0, -1.0)
	radio.set_meta("broadcast_on", true)
	radio.set_meta("broadcast_record", "pull_up_a_chair")
	OrisonV2Broadcast._on_air.append(weakref(radio))
	radio.play(160.8)
	var policy := get_node_or_null("/root/AudioPolicy")
	var watch := policy.get_node_or_null("RadioSongCaptions") if policy != null else null
	check(watch != null and policy.call("caption_layer") != null, "AudioPolicy carries the radio's lyric watch and lends its caption layer")
	var heard := false
	if watch != null:
		var game_layer: Node = policy.call("caption_layer")
		game_layer.call("refresh_setting")
		for i in 6:
			await get_tree().process_frame
		heard = _rows(game_layer).any(func(t: String) -> bool: return t.contains("and when it's a blue moon"))
		radio.global_position = Vector3(0.0, 0.0, -5.0)
		radio.play(165.0)
		for i in 6:
			await get_tree().process_frame
		check(heard and not _rows(game_layer).any(func(t: String) -> bool: return t.contains("pull up a chair")),
				"a set within earshot playing the record is captioned; out of reach it is not")
	radio.stop()

	var transport: Node = Transport.new()
	add_child(transport)
	var held: Variant = transport.get("_captions")
	check(held is SongCaptions and not (held as SongCaptions).cues.is_empty(), "the Harukiya show transport (show and finale) carries the song's captions")
	transport.queue_free()

	GameBoot.settings[Layer.SETTING_KEY] = false
	print("[SONG CAPTIONS] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _rows(layer: Node) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in layer.get("_live"):
		var label: Label = row.label
		if is_instance_valid(label):
			out.append(label.text)
	return out
