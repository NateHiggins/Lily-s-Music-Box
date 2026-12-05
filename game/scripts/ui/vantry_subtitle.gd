class_name VantrySubtitle
extends CanvasLayer
## Vantry's spoken words as subtitles, always on (Lily, ruling
## access_vantry_subtitles_20261201). Drawn as resident lines are drawn: the
## speaker in CaseDialoguePanel's italic speaker face, the words in its line
## face, size and ink. The text is the authored caption of the cue he speaks,
## so what he says and when he says it do not change; only that it is shown.

const DialoguePanel := preload("res://scripts/ui/case_dialogue_panel.gd")
const SPEAKER_NAME := "Vantry"
## Reading time: a floor for one word, then the residents' pace.
const MIN_SECONDS := 1.6
const CHARACTERS_PER_SECOND := 14.0

## The caption stack it sits above; by default the game's (AudioPolicy).
var caption_layer: Node = null
## Clearance above the caption rows, in pixels.
const ABOVE_CAPTIONS := 8.0
const STRIP_HEIGHT := 86.0
const BOTTOM := -64.0
## The nearest any subtitle comes to a screen edge.
const EDGE := 8.0
var _column: VBoxContainer
var _speaker: Label
var _line: Label
var _left := 0.0
var _style_stamp := ""


func _init() -> void:
	layer = 58
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("vantry_subtitle")
	# The caption layer leaves room for his line (stack_height).
	add_to_group("caption_stack_peers")
	var column := VBoxContainer.new()
	column.name = "VantrySubtitleColumn"
	column.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	column.offset_left = 160.0
	column.offset_right = -160.0
	column.offset_top = -150.0
	column.offset_bottom = -64.0
	column.alignment = BoxContainer.ALIGNMENT_END
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_column = column
	_speaker = Label.new()
	_speaker.name = "Speaker"
	_speaker.text = SPEAKER_NAME
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker.add_theme_font_override("font", DialoguePanel.SERIF_ITALIC)
	TextScale.size(_speaker, DialoguePanel.SPEAKER_SIZE, TextScale.SUBTITLE)
	_speaker.add_theme_color_override("font_color", DialoguePanel.SPEAKER)
	_speaker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_speaker.add_theme_constant_override("outline_size", 5)
	_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_speaker)
	_line = Label.new()
	_line.name = "Line"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_override("font", DialoguePanel.SERIF)
	TextScale.size(_line, DialoguePanel.LINE_SIZE, TextScale.SUBTITLE)
	_line.add_theme_color_override("font_color", DialoguePanel.INK)
	_line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_line.add_theme_constant_override("outline_size", 5)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_line)
	visible = false


## The words of a cue's authored caption, without its "Vantry: " source tag,
## or "" for a cue that is not his speech.
static func words_for_caption(caption: String) -> String:
	var tag := SPEAKER_NAME + ": "
	return caption.substr(tag.length()).strip_edges() if caption.begins_with(tag) else ""


func show_words(words: String) -> void:
	if words.is_empty():
		return
	_line.text = words
	_left = maxf(MIN_SECONDS, words.length() / CHARACTERS_PER_SECOND + 1.0)
	visible = true
	_restyle()
	_stack_above_captions()


func shown_text() -> String:
	return _line.text if visible else ""


func clear() -> void:
	_left = 0.0
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0:
		visible = false
		return
	if SubtitleStyle.stamp() != _style_stamp:
		_restyle()
	_stack_above_captions()


## His name and line's height while they show, else 0.
func stack_height() -> float:
	return _column.size.y if visible else 0.0


## SUBTITLE BACKGROUND (G8): the band behind his name and his line.
func _restyle() -> void:
	_style_stamp = SubtitleStyle.stamp()
	SubtitleStyle.style_label(_speaker)
	SubtitleStyle.style_label(_line)


## Sound captions and sung lines share the bottom of the screen. Rise above
## whatever rows they are showing so the three never overprint; with none
## showing, keep the usual place.
func _stack_above_captions() -> void:
	var captions := caption_layer
	if captions == null or not is_instance_valid(captions):
		var policy := get_node_or_null("/root/AudioPolicy")
		captions = policy.call("caption_layer") if policy != null and policy.has_method("caption_layer") else null
	if SubtitleStyle.at_top():
		# SUBTITLE POSITION top (G8): the same strip mirrored, below whatever
		# caption rows sit at the top.
		var below := -BOTTOM
		if captions != null and is_instance_valid(captions) and captions.has_method("occupied_bottom"):
			var edge := float(captions.call("occupied_bottom"))
			if edge > -INF:
				below = maxf(-BOTTOM, edge + ABOVE_CAPTIONS)
		# And below the call line when a call shows it at the top.
		for strip: Node in get_tree().get_nodes_in_group("top_subtitle_strips"):
			var control := strip as Control
			if control != null and control.is_visible_in_tree():
				below = maxf(below, control.get_global_rect().end.y + ABOVE_CAPTIONS)
		_column.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_column.offset_left = 160.0
		_column.offset_right = -160.0
		_column.alignment = BoxContainer.ALIGNMENT_BEGIN
		_column.grow_vertical = Control.GROW_DIRECTION_END
		# Never off the bottom of the screen.
		var room := get_viewport().get_visible_rect().size.y - EDGE - _column.size.y
		below = minf(below, maxf(EDGE, room))
		_column.offset_top = below
		_column.offset_bottom = below + STRIP_HEIGHT
		return
	_column.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_column.offset_left = 160.0
	_column.offset_right = -160.0
	_column.alignment = BoxContainer.ALIGNMENT_END
	_column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var height := get_viewport().get_visible_rect().size.y
	var bottom := BOTTOM
	if captions != null and is_instance_valid(captions) and captions.has_method("occupied_top"):
		var top := float(captions.call("occupied_top"))
		if top < INF:
			bottom = minf(BOTTOM, top - ABOVE_CAPTIONS - height)
	# Never off the top of the screen.
	bottom = maxf(bottom, EDGE + _column.size.y - height)
	_column.offset_bottom = bottom
	_column.offset_top = bottom - STRIP_HEIGHT
