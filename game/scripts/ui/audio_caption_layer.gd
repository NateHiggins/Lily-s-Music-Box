class_name AudioCaptionLayer
extends CanvasLayer
## Accessibility parity for the bounded semantic cue catalog. Raw ambience,
## music and dialogue are not pretended to be captioned by this layer. Sung
## records with lyrics on record speak through it from SongCaptions, each line
## held for its own cue (access_song_captions_20261201).

const SETTING_KEY := "gameplay_sound_captions"
const HOLD_S := 2.6
const FADE_S := 0.45
const MAX_LINES := 3

var enabled := false
var _rows: VBoxContainer
var _margin: MarginContainer
var _style_stamp := ""
var _live: Array[Dictionary] = []


func _ready() -> void:
	layer = 59
	refresh_setting()
	var margin := MarginContainer.new()
	_margin = margin
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_rows = VBoxContainer.new()
	# Empty caption rows still cover the bottom of the viewport.
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override("separation", 6)
	margin.add_child(_rows)
	_restyle()


## SUBTITLE POSITION and BACKGROUND (G8): the strip sits 54-190 px in from the
## bottom or the top edge and grows away from it (larger subtitle sizes never
## leave the screen); each row carries the background band.
func _restyle() -> void:
	_style_stamp = SubtitleStyle.stamp()
	_place()
	_rows.alignment = BoxContainer.ALIGNMENT_BEGIN if SubtitleStyle.at_top() else BoxContainer.ALIGNMENT_END
	for row in _live:
		SubtitleStyle.style_label(row.label)


## The strip's place, and at the bottom, clear of an open call desk: rows
## rise to sit above it instead of printing over its controls. Any visible
## Control in the "caption_obstacles" group counts.
func _place() -> void:
	SubtitleStyle.place_strip(_margin, 54.0, 190.0)
	if SubtitleStyle.at_top():
		return
	var view := get_viewport().get_visible_rect().size.y
	var lowest_clear := view
	for node: Node in get_tree().get_nodes_in_group("caption_obstacles"):
		var control := node as Control
		if control != null and control.is_visible_in_tree():
			lowest_clear = minf(lowest_clear, control.get_global_rect().position.y)
	if lowest_clear < view - 54.0:
		_margin.offset_bottom = -(view - lowest_clear + 8.0)
		_margin.offset_top = _margin.offset_bottom - 136.0


## The bottom edge of the rows when they sit at the top: the lowest row still
## showing, or the strip's top edge when none is. Vantry's line sits below it.
func occupied_bottom() -> float:
	var bottom := -INF
	for row in _live:
		var label: Label = row.label
		if is_instance_valid(label) and label.visible and label.modulate.a > 0.01:
			bottom = maxf(bottom, label.get_global_rect().end.y)
	if bottom == -INF and _margin != null:
		bottom = _margin.get_global_rect().position.y
	return bottom


## The top edge, in viewport pixels, of the band the caption rows occupy: the
## topmost row still showing, or the stack's bottom edge when none is. Text that
## shares the bottom of the screen (Vantry's subtitle) sits above this.
func occupied_top() -> float:
	var top := INF
	for row in _live:
		var label: Label = row.label
		if is_instance_valid(label) and label.visible and label.modulate.a > 0.01:
			top = minf(top, label.get_global_rect().position.y)
	if top == INF and _margin != null:
		top = _margin.get_global_rect().end.y
	return top


func refresh_setting() -> void:
	enabled = bool(GameBoot.settings.get(SETTING_KEY, false))


func listen_to(policy: Node) -> void:
	if policy != null and not policy.cue_presented.is_connected(_on_cue):
		policy.cue_presented.connect(_on_cue)


func _on_cue(_cue_id: StringName, record: Dictionary) -> void:
	if not enabled:
		return
	var words := str(record.get("caption", "")).strip_edges()
	var sector := str(record.get("sector", "")).strip_edges()
	if words.is_empty():
		return
	speak("%s%s" % [words, " — " + sector if not sector.is_empty() else ""])


func speak(text: String, hold := HOLD_S) -> void:
	# A repeating physical source sustains one fact. Reset its hold instead of
	# printing the same clock beat or machinery state into every available row.
	for row in _live:
		var existing: Label = row.label
		if is_instance_valid(existing) and existing.text == text:
			row.age = 0.0
			row.hold = maxf(float(row.get("hold", HOLD_S)), hold)
			existing.modulate.a = 1.0
			return
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TextScale.apply(label, TextScale.SUBTITLE)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.88))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The row is as wide as its words, so a background band hugs them.
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	SubtitleStyle.style_label(label)
	_rows.add_child(label)
	_live.append({"label":label, "age":0.0, "hold":hold})
	while _live.size() > MAX_LINES:
		_retire(_live.pop_front().label)


func _process(delta: float) -> void:
	if SubtitleStyle.stamp() != _style_stamp:
		_restyle()
	else:
		_place()
	var keep: Array[Dictionary] = []
	for row in _live:
		var label: Label = row.label
		if not is_instance_valid(label):
			continue
		row.age = float(row.age) + delta
		var hold := float(row.get("hold", HOLD_S))
		if float(row.age) >= hold + FADE_S:
			_retire(label)
			continue
		if float(row.age) > hold:
			label.modulate.a = 1.0 - (float(row.age) - hold) / FADE_S
		keep.append(row)
	_live = keep


func _retire(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()
