extends CanvasLayer
## One modal shared by the show, the street, and the credits.
var title: Label
var resume_button: Button
var roof_button: Button
var quit_button: Button
var curtain_button: Button
var curtain_call := Callable()
var curtain_label := "Curtain call"
var previous_focus: Control
var previous_mouse: Input.MouseMode
var confirming := false
var quit_only := false
var veil := ColorRect.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 210
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	center.add_child(stack)
	stack.add_theme_constant_override("separation", 12)
	stack.custom_minimum_size.x = 340
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", preload("res://assets/fonts/limelight/Limelight-Regular.ttf"))
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color("#ffced2"))
	stack.add_child(title)
	resume_button = _button(stack, "Resume", _back)
	curtain_button = _button(stack, "Curtain call", _curtain_call)
	curtain_button.tooltip_text = "Leave the bar for the credits."
	roof_button = _button(stack, "Reload rooftop", _return_roof)
	roof_button.tooltip_text = "Rebuild the city and return to the rooftop."
	quit_button = _button(stack, "Quit showcase", _quit_or_confirm)
	hide()

func _button(stack: Control, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	stack.add_child(button)
	return button

func present(only_quit := false, credits := Callable(), credits_label := "Curtain call") -> void:
	if visible:
		return
	curtain_call = credits
	curtain_label = credits_label
	previous_focus = get_viewport().gui_get_focus_owner()
	previous_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	quit_only = only_quit
	show()
	_layout(only_quit)

func _layout(ask: bool) -> void:
	veil.color = Color("#110e19") if ask else Color("#110e19ed")
	confirming = ask
	title.text = "Leave the Orison?" if ask else "Intermission"
	resume_button.text = "Stay here" if ask else "Resume"
	roof_button.visible = not ask
	curtain_button.visible = not ask and curtain_call.is_valid()
	curtain_button.text = curtain_label
	curtain_button.tooltip_text = "Leave the performance for the credits." if curtain_label != "Curtain call" else "Leave the bar for the credits."
	quit_button.text = "Quit to desktop" if ask else "Quit showcase"
	resume_button.grab_focus()

func _back() -> void:
	if confirming and not quit_only:
		_layout(false)
	else:
		dismiss()

func dismiss() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = previous_mouse
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()

func _curtain_call() -> void:
	var credits := curtain_call
	dismiss()
	if credits.is_valid():
		credits.call()

func _return_roof() -> void:
	dismiss()
	get_parent().call_deferred("_replay")

func _quit_or_confirm() -> void:
	if confirming:
		get_tree().paused = false
		get_tree().quit()
	else:
		_layout(true)

func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var pad := event as InputEventJoypadButton
	if event.is_action_pressed("ui_cancel") or (pad and pad.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]):
		_back()
		get_viewport().set_input_as_handled()
	elif pad and pad.button_index == JOY_BUTTON_A:
		var control := get_viewport().gui_get_focus_owner() as Button
		if is_instance_valid(control):
			control.pressed.emit()
		get_viewport().set_input_as_handled()
