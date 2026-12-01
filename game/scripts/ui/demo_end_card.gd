extends CanvasLayer
## The demo's end card: the title and "End of the prologue", nothing else
## (Lily, demo_end_card_20261130). It holds, then returns to the title, which
## offers a fresh BEGIN THE NIGHT (demo_after_end_20261130). A click or key
## after the first two seconds returns at once.

const DemoBuild := preload("res://scripts/game/demo_build.gd")

signal finished

const HOLD_SECONDS := 8.0
const SKIP_AFTER := 2.0

var shown := 0.0
var _done := false
## Tests replace the scene change; the default goes to the project's title.
var return_to_title: Callable


func _ready() -> void:
	name = "DemoEndCard"
	layer = 260
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.0, 0.0, 0.0, 1.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 28)
	center.add_child(column)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Garamond", "Georgia", "Times New Roman"])
	font.font_weight = 500
	column.add_child(_line("Title", DemoBuild.END_TITLE, 46, Color(0.93, 0.86, 0.72), font))
	column.add_child(_line("Line", DemoBuild.END_LINE, 18, Color(0.72, 0.66, 0.55), font))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _line(node_name: String, copy: String, size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = copy
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _process(delta: float) -> void:
	shown += delta
	if shown >= HOLD_SECONDS:
		finish()


func _input(event: InputEvent) -> void:
	if shown < SKIP_AFTER or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		finish()


## Back to the title. The ended save is already written.
func finish() -> void:
	if _done:
		return
	_done = true
	get_tree().paused = false
	finished.emit()
	if return_to_title.is_valid():
		return_to_title.call()
	else:
		get_tree().change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	queue_free()
