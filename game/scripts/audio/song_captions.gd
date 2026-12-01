class_name SongCaptions
extends RefCounted
## Lyric captions for a sung record (Lily's ruling access_song_captions_20261201: "Full lyric captions"). The owner
## that plays the record calls update() with its playback position and whether the player can hear it; the line sung
## at that moment goes to the caption layer once, held until its cue ends. Words and timing come only from
## data/song_captions/<song>.json, built by tools/build_song_captions.py from Lily's lyrics and the show score's
## mouth rows. Shown only when the player has captions on (the caption layer's own setting), and never during the
## solo, the applause or the silence between phrases.

const SOURCES := {"pull_up_a_chair": "res://data/song_captions/pull_up_a_chair.json"}
const MARK := "♪ "
## A cue of more lines than this is shown two lines to a row, so it fits the layer's rows.
const ROW_LINES := 2

var song := ""
var cues: Array = []
## The caption layer to speak through; the game's own (AudioPolicy's) unless a test supplies one.
var layer: Node = null
var _shown := -1


func _init(song_id := "pull_up_a_chair") -> void:
	song = song_id
	var path: String = SOURCES.get(song_id, "")
	if path.is_empty() or not FileAccess.file_exists(path):
		push_warning("SongCaptions: no captions for " + song_id)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or int((data as Dictionary).get("schema_version", 0)) != 1 \
			or str((data as Dictionary).get("song", "")) != song_id:
		push_warning("SongCaptions: %s is not a schema-1 caption file for %s" % [path, song_id])
		return
	cues = (data as Dictionary).get("cues", [])


## The cue sung at `seconds`, or -1 between phrases, in the solo or after the song.
func cue_at(seconds: float) -> int:
	for i in cues.size():
		var cue: Dictionary = cues[i]
		if seconds >= float(cue.start) and seconds < float(cue.end):
			return i
	return -1


## The caption rows for a cue: one line a row, or two lines a row for a long block.
func rows_for(index: int) -> PackedStringArray:
	var out := PackedStringArray()
	if index < 0 or index >= cues.size():
		return out
	var lines: Array = cues[index].text
	var per := 1 if lines.size() <= 3 else ROW_LINES
	for at in range(0, lines.size(), per):
		out.append(MARK + " / ".join(PackedStringArray(lines.slice(at, at + per))))
	return out


func update(seconds: float, heard := true) -> void:
	var target := _layer()
	if not heard or target == null or not bool(target.get("enabled")):
		_shown = -1
		return
	var index := cue_at(seconds)
	if index == _shown:
		return
	_shown = index
	if index < 0:
		return
	var hold := maxf(0.5, float(cues[index].end) - seconds)
	for row in rows_for(index):
		target.call("speak", row, hold)


func reset() -> void:
	_shown = -1


func _layer() -> Node:
	if layer != null and is_instance_valid(layer):
		return layer
	var tree := Engine.get_main_loop() as SceneTree
	var policy := tree.root.get_node_or_null("AudioPolicy") if tree != null else null
	return policy.call("caption_layer") if policy != null and policy.has_method("caption_layer") else null
