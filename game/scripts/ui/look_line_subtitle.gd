class_name LookLineSubtitle
extends CanvasLayer
## Lily's look line: what she makes of the thing in front of her, in her own first-person voice (ruling
## prologue_object_descriptions_20261202). It is her thought, so it carries no speaker name. It is drawn in the
## residents' line face, italic, just above where Vantry's subtitle and the caption rows sit, so the three never
## overlap. Always shown; the service card is the part that needs the carried set.

const DialoguePanel := preload("res://scripts/ui/case_dialogue_panel.gd")
const MIN_SECONDS := 2.2
const CHARACTERS_PER_SECOND := 13.0
## Logical pixels at SUBTITLE SIZE 100%.
const LINE_SIZE := 24

var _line: Label
var _left := 0.0


func _init() -> void:
	layer = 58
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("look_line_subtitle")
	var column := VBoxContainer.new()
	column.name = "LookLineColumn"
	column.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	column.offset_left = 200.0
	column.offset_right = -200.0
	column.offset_top = -236.0
	column.offset_bottom = -156.0
	# A long line at a large SUBTITLE SIZE wraps upward, away from the caption rows.
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_line = Label.new()
	_line.name = "Line"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_override("font", DialoguePanel.SERIF_ITALIC)
	# It follows SUBTITLE SIZE like every other spoken line, a step above the
	# dialogue's size because it stands on the bare world with no panel behind
	# it; the heavier outline keeps the thin italic off pale walls.
	TextScale.size(_line, LINE_SIZE, TextScale.SUBTITLE)
	_line.add_theme_color_override("font_color", DialoguePanel.INK)
	_line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_line.add_theme_constant_override("shadow_offset_x", 1)
	_line.add_theme_constant_override("shadow_offset_y", 2)
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_line.add_theme_constant_override("outline_size", 8)
	SubtitleStyle.style_label(_line)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_line)
	visible = false


func show_line(words: String) -> void:
	if words.strip_edges().is_empty():
		return
	SubtitleStyle.style_label(_line)
	_line.text = words
	_left = maxf(MIN_SECONDS, words.length() / CHARACTERS_PER_SECOND + 1.0)
	visible = true


func text() -> String:
	return _line.text if visible else ""


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0:
		visible = false
