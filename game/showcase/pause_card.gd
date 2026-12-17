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
const RemapPanel := preload("res://scripts/ui/controls_remap_panel.gd")
var display_button: Button
var settings_button: Button
var controls := VBoxContainer.new()
var volume: HSlider
var sensitivity: HSlider
var shade: HSlider
var from_roof := false
var controls_changed := false
var stack: VBoxContainer
var controls_button: Button
## The campaign's remap screen, cut to what the showcase reads (FR-04).
var remap: RemapPanel
## Where the remap is kept: the store's own user://input_bindings.json, which
## GameBoot reads at boot. The showcase build has its own user folder.
var bindings_path: String = preload("res://scripts/input/input_bindings.gd").DEFAULT_PATH
## The InputMap actions the showcase's own scripts and its PlayerController
## read while walking. Everything else in the campaign registry is inert here.
const SHOWCASE_ACTIONS := ["move_forward", "move_back", "move_left", "move_right",
	"look_left", "look_right", "look_up", "look_down", "run", "crouch", "jump", "interact"]
## The carried service set's switches stay live in the showcase (its
## PlayerController polls them), though the screen does not list them.
const ALSO_LIVE := ["lamp_toggle", "radio_toggle"]
## Keys and buttons the showcase reads literally while walking. A rebound
## action may not take one over; "allow" names the action that shares its meaning.
const RESERVED := [
	{"binding": "key:I", "label": "Carpetbag", "allow": []},
	{"binding": "key:Tab", "label": "Carpetbag", "allow": []},
	{"binding": "key:G", "label": "Errands and purchases", "allow": []},
	{"binding": "pad:right_stick", "label": "Carpetbag", "allow": []},
	{"binding": "pad:dpad_down", "label": "Errands and purchases", "allow": []},
	{"binding": "key:Q", "label": "Arcade door", "allow": []},
	{"binding": "key:T", "label": "Next performance", "allow": []},
	{"binding": "key:P", "label": "Pause", "allow": []},
	{"binding": "key:F11", "label": "Fullscreen", "allow": []},
	{"binding": "key:E", "label": "Use", "allow": ["interact"]},
	{"binding": "mouse:left", "label": "Use", "allow": ["interact"]},
	{"binding": "pad:a", "label": "Use", "allow": ["interact"]},
	{"binding": "pad:x", "label": "Use", "allow": ["interact"]},
	{"binding": "key:Escape", "label": "Menu", "allow": []},
	{"binding": "pad:start", "label": "Menu", "allow": []},
	{"binding": "pad:b", "label": "Back", "allow": []},
	{"binding": "key:F", "label": "Cue the band", "allow": []},
	{"binding": "pad:y", "label": "Cue the band", "allow": ["jump"]},
	{"binding": "key:R", "label": "Back to Harukiya", "allow": []},
	{"binding": "mouse:right", "label": "Look closer", "allow": []},
	{"binding": "pad_axis:trigger_right+", "label": "Look closer", "allow": []},
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 210
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack = VBoxContainer.new()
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
	shade = _slider("Subtitle shade", 0, 100, Prefs.caption_shade())
	display_button = _button(controls, "", _toggle_display)
	_display_label()
	controls_button = _button(controls, "Controls", open_remap)
	controls_button.tooltip_text = "Change the keys and buttons."
	_button(controls, "Restore defaults", _defaults)
	_button(controls, "Back", _back)
	controls.hide()
	roof_button = _button(stack, "Restart on roof", _return_roof)
	roof_button.tooltip_text = "Start a new visit. Current matches and session scores reset."
	quit_button = _button(stack, "Quit game", _quit_or_confirm)
	if get_parent().has_method("add_park_book"):
		get_parent().call("add_park_book", self)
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
		elif slider == shade:
			Prefs.set_caption_shade(int(value))
		else:
			Prefs.sensitivity = int(value))
	return slider

func _display_label() -> void:
	display_button.text = "Switch to windowed   ·   F11" if Prefs.fullscreen else "Switch to fullscreen   ·   F11"

func _toggle_display() -> void:
	Prefs.apply_display(not Prefs.fullscreen)
	_display_label()
	Prefs.save()

func _defaults() -> void:
	volume.value = 100
	sensitivity.value = 100
	shade.value = Prefs.CAPTION_DEFAULT
	if not Prefs.fullscreen: _toggle_display()

func open_controls(roof: bool) -> void:
	from_roof = roof
	veil.color = Color("#110e19")
	title.text = "Settings"
	for button in [resume_button, curtain_button, skip_button, settings_button, roof_button, quit_button]:
		button.hide()
	controls.show()
	volume.grab_focus()

func _button(parent: Control, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	parent.add_child(button)
	return button

## Opens the remap screen over the settings; BACK or SAVE returns here.
func open_remap() -> void:
	if not is_instance_valid(remap):
		remap = RemapPanel.new(bindings_path)
		remap.name = "ShowcaseControls"
		remap.scope = SHOWCASE_ACTIONS
		remap.reserved = RESERVED
		remap.also_live = ALSO_LIVE
		# Twelve rows fit the height; widen so every column and note shows.
		remap.sheet_width = 1240.0
		add_child(remap)
		remap.layer = layer + 1
		_house_style(remap)
		remap.add_footer_button("QUIT", _quit_from_remap).name = "QuitFromControls"
		remap.closed.connect(_remap_closed)
	stack.hide()
	remap.open()

func remap_open() -> bool:
	return is_instance_valid(remap) and remap.is_open

func _remap_closed(_saved: bool) -> void:
	stack.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if controls.visible:
		controls_button.grab_focus()

func _quit_from_remap() -> void:
	remap.close(false)
	_layout(true)

## The intermission's own dress: its night veil, the Limelight heading and
## its pink, so the sheet reads as part of this card.
func _house_style(panel: RemapPanel) -> void:
	var heading := panel.title_label
	heading.text = "Controls"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", preload("res://assets/fonts/limelight/Limelight-Regular.ttf"))
	heading.add_theme_font_size_override("font_size", 38)
	heading.remove_from_group("text_scaled")
	heading.add_theme_color_override("font_color", Color("#ffced2"))
	var sheet := panel.find_child("ControlsSheet", true, false) as PanelContainer
	var style := (sheet.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.bg_color = Color("#110e19")
	style.border_color = Color("#ffced2", .35)
	sheet.add_theme_stylebox_override("panel", style)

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
	title.text = "Quit the game?" if ask else "Take a break"
	resume_button.text = "Stay here" if ask else "Resume"
	roof_button.visible = not ask
	skip_button.visible = not ask and skip_action.is_valid()
	curtain_button.visible = not ask and curtain_call.is_valid()
	curtain_button.text = curtain_label
	curtain_button.tooltip_text = "Leave the performance for the credits." if curtain_label == "Skip to credits" else curtain_label
	quit_button.text = "Quit now" if ask else "Quit game"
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
	if event is InputEventKey and event.pressed and not event.echo and not remap_open() and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		_toggle_display()
		get_viewport().set_input_as_handled()
		return
	# The remap screen answers for itself: Esc or B there is its BACK.
	if not visible or remap_open() or not event.is_pressed() or event.is_echo():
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
