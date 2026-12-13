extends CanvasLayer
## One modal shared by the show, the street, and the credits.
var title: Label
var resume_button: Button
var roof_button: Button
var quit_button: Button
var curtain_button: Button
var skip_button: Button
var skip_action := Callable()
var curtain_call := Callable()
var curtain_label := "Curtain call"
var previous_focus: Control
var previous_mouse: Input.MouseMode
var confirming := false
var quit_only := false
var veil := ColorRect.new()
const Prefs := preload("res://showcase/preferences.gd")
var settings_button: Button
var controls := VBoxContainer.new()
var volume: HSlider
var sensitivity: HSlider
var from_roof := false
var controls_changed := false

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
	skip_button = _button(stack,"Skip to credits",func():
		var action := skip_action
		dismiss()
		if action.is_valid(): action.call())
	settings_button = _button(stack, "Settings", open_controls.bind(false))
	stack.add_child(controls)
	controls.add_theme_constant_override("separation", 10)
	volume = _slider("Master volume", 0, 100, Prefs.volume)
	sensitivity = _slider("Look speed", 25, 200, Prefs.sensitivity)
	_button(controls, "Restore defaults", _defaults)
	_button(controls, "Back", _back)
	controls.hide()
	roof_button = _button(stack, "Restart on roof", _return_roof)
	roof_button.tooltip_text = "Start a new visit. Current matches and session scores reset."
	quit_button = _button(stack, "Quit showcase", _quit_or_confirm)
	hide()

func _slider(caption: String, low: int, high: int, initial: int) -> HSlider:
	var label := Label.new()
	label.text = "%s    %d%%" % [caption, initial]
	controls.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 5
	slider.value = initial
	slider.custom_minimum_size.y = 30
	controls.add_child(slider)
	slider.value_changed.connect(func(value: float):
		label.text = "%s    %d%%" % [caption, int(value)]
		controls_changed = true
		if slider == volume:
			Prefs.volume = int(value)
			Prefs.apply_volume()
		else:
			Prefs.sensitivity = int(value))
	return slider

func _defaults() -> void:
	volume.value = 100
	sensitivity.value = 100

func open_controls(roof: bool) -> void:
	from_roof = roof
	veil.color = Color("#110e19")
	title.text = "Settings"
	for button in [resume_button, curtain_button, skip_button, settings_button, roof_button, quit_button]:
		button.hide()
	controls.show()
	volume.grab_focus()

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
	skip_action = Callable()
	curtain_call = credits
	curtain_label = credits_label
	previous_focus = get_viewport().gui_get_focus_owner()
	previous_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	quit_only = only_quit
	show()
	_layout(only_quit)

func offer_credits(action: Callable) -> void:
	skip_action = action
	skip_button.show()

func _layout(ask: bool) -> void:
	veil.color = Color("#110e19") if ask else Color("#110e19ed")
	controls.hide()
	settings_button.visible = not ask
	resume_button.show()
	quit_button.show()
	confirming = ask
	title.text = "Leave the Orison?" if ask else "Intermission"
	resume_button.text = "Stay here" if ask else "Resume"
	roof_button.visible = not ask
	skip_button.visible = not ask and skip_action.is_valid()
	curtain_button.visible = not ask and curtain_call.is_valid()
	curtain_button.text = curtain_label
	curtain_button.tooltip_text = "Leave the performance for the credits." if curtain_label == "Skip to credits" else curtain_label
	quit_button.text = "Quit to desktop" if ask else "Quit showcase"
	resume_button.grab_focus()

func _back() -> void:
	if controls.visible:
		if controls_changed:
			Prefs.save()
			controls_changed = false
		if from_roof:
			dismiss()
		else:
			_layout(false)
			settings_button.grab_focus()
	elif confirming and not quit_only:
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
	elif controls.visible and pad and pad.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var slider := get_viewport().gui_get_focus_owner() as HSlider
		if slider:
			slider.value += slider.step * (-1. if pad.button_index == JOY_BUTTON_DPAD_LEFT else 1.)
			get_viewport().set_input_as_handled()
	elif pad and pad.button_index == JOY_BUTTON_A:
		var control := get_viewport().gui_get_focus_owner() as Button
		if is_instance_valid(control):
			control.pressed.emit()
		get_viewport().set_input_as_handled()
