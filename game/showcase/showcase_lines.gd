extends RefCounted
## Authored patron and Vantry lines for the showcase (RUL-015: every line is
## written, none generated). Text and stable ids live in
## patron_vantry_lines.json; a recording, when the voice workshop has baked
## one, is res://showcase/bar_voice/<id>.ogg. Without it the line is a subtitle.
const LINES := "res://showcase/patron_vantry_lines.json"
const VOICE := "res://showcase/bar_voice/%s.ogg"

static var _rows: Dictionary = {}


static func row(id: String) -> Dictionary:
	if _rows.is_empty():
		var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES))
		if document is Dictionary:
			for entry: Dictionary in document.get("lines", []):
				_rows[str(entry.id)] = entry
	return _rows.get(id, {})


static func text(id: String) -> String:
	return str(row(id).get("text", ""))


static func voice(id: String) -> AudioStream:
	var path := VOICE % id
	if not FileAccess.file_exists(path):
		return null
	return AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))


## A subtitle strip in Vantry's established style, with another speaker's name.
static func subtitle(speaker: String) -> CanvasLayer:
	var strip := VantrySubtitle.new()
	strip.remove_from_group("vantry_subtitle")
	var name_label := strip.find_child("Speaker", true, false) as Label
	if name_label != null:
		name_label.text = speaker
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("100f19cf")
	backing.set_corner_radius_all(5)
	strip._line.add_theme_stylebox_override("normal",backing)
	strip._speaker.add_theme_stylebox_override("normal",backing)
	return strip
