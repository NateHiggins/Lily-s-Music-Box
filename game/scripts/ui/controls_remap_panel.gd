extends CanvasLayer
## The controls screen (design/INPUT_SYSTEM_2026-11-29.md, section 9).
##
## Two columns, keyboard and mouse and controller, rows grouped by context.
## Choosing a slot waits for the next key, mouse button, pad button or
## stick push of that family; Escape or five seconds gives up. A conflict
## the player makes is named on its row at once and SAVE refuses it. BACK
## leaves InputMap and the file exactly as they were. Everything is
## reachable by focus, so a controller alone can remap the controller.

signal closed(saved: bool)

const Actions := preload("res://scripts/input/input_actions.gd")
const Bindings := preload("res://scripts/input/input_bindings.gd")
const CAPTURE_SECONDS := 5.0
const INK := Color(0.78, 0.75, 0.67)
const QUIET := Color(0.50, 0.49, 0.45)
const WARN := Color(0.95, 0.62, 0.38)
const HEAD := Color(0.61, 0.60, 0.55)

var store: Bindings
var is_open := false
## {action, family, slot, button, armed_after, deadline} while waiting.
var capture: Dictionary = {}
var status_label: Label
var save_button: Button
var reset_all_button: Button
var back_button: Button
## action -> {"slots": {family: [Button, Button]}, "note": Label, "reset": Button}
var rows: Dictionary = {}
var _root: Control
var _list: VBoxContainer
var _mouse_before := Input.MOUSE_MODE_VISIBLE
var _footer: HBoxContainer
## The heading, so a host can set it in its own house style.
var title_label: Label
## A host that runs only some of the game (the showcase) names the actions it
## reads; set before the panel enters the tree. Empty lists every player
## action, as the campaign does. Conflicts then count only between listed
## actions, and RESET ALL resets only them.
var scope: Array = []
## Bindings the host reads literally, beside InputMap, as
## {"binding", "label", "allow": [action ids that may share it]}. A listed
## action on one of them is a conflict the screen names and SAVE refuses.
var reserved: Array = []
## Unlisted actions that are still live under a scope (the showcase's carried
## lamp and radio switches): their conflicts with listed actions count.
var also_live: Array = []
## The sheet's width at text size 100%; a host with few rows may widen it so
## the DEFAULT column and conflict notes need no sideways scroll.
var sheet_width := 860.0


func _init(file_path := Bindings.DEFAULT_PATH) -> void:
	store = Bindings.new(file_path)


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()


func open() -> void:
	store.load_file()
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	is_open = true
	# A refusal from an earlier visit is not news on this one.
	status_label.text = ""
	_fit()
	_root.show()
	refresh()
	var first := _first_slot()
	if first:
		first.grab_focus()


func close(saved := false) -> void:
	if not is_open:
		return
	capture = {}
	is_open = false
	_root.hide()
	Input.mouse_mode = _mouse_before
	closed.emit(saved)


func save() -> bool:
	var made: Array[Dictionary] = []
	for conflict: Dictionary in live_conflicts():
		if not conflict.known:
			made.append(conflict)
	if not made.is_empty():
		status_label.text = "NOT SAVED: %s." % _conflict_words(made[0])
		status_label.add_theme_color_override("font_color", WARN)
		return false
	if not store.save_file():
		status_label.text = "NOT SAVED: the controls file could not be written."
		return false
	store.apply_to_input_map()
	close(true)
	return true


## Begins waiting for one binding in one slot. Public so a test can press the
## same button a player presses.
func begin_capture(action: String, family: String, slot: int) -> void:
	if not Actions.is_remappable(action, family):
		return
	var button: Button = rows[action].slots[family][slot]
	capture = {"action": action, "family": family, "slot": slot, "button": button,
			"armed_after": Engine.get_process_frames(),
			"deadline": Time.get_ticks_msec() + int(CAPTURE_SECONDS * 1000.0)}
	button.text = "PRESS A KEY…" if family == Actions.KBM else "PRESS A BUTTON…"
	status_label.text = "Escape gives up."
	status_label.add_theme_color_override("font_color", QUIET)


func capturing() -> bool:
	return not capture.is_empty()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if capturing():
		# The press that chose the slot belongs to that frame; only a new one counts.
		if Engine.get_process_frames() <= int(capture.armed_after):
			return
		if event is InputEventKey and (event as InputEventKey).pressed \
				and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_end_capture()
			get_viewport().set_input_as_handled()
			return
		var binding := Bindings.event_to_binding(event)
		if binding.is_empty() or Bindings.family_of(binding) != capture.family:
			if not event is InputEventMouseMotion:
				get_viewport().set_input_as_handled()
			return
		store.set_slot(capture.action, capture.family, capture.slot, binding)
		var focus: Button = capture.button
		_end_capture()
		focus.grab_focus()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		close(false)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if capturing() and Time.get_ticks_msec() > int(capture.deadline):
		_end_capture()


func _end_capture() -> void:
	capture = {}
	status_label.text = ""
	refresh()


## The conflicts this screen judges: every one in the campaign; with a scope,
## those between listed actions and those on a host's reserved bindings.
func live_conflicts() -> Array[Dictionary]:
	if scope.is_empty() and reserved.is_empty():
		return store.conflicts()
	var found: Array[Dictionary] = []
	var live := scope + also_live
	for conflict: Dictionary in store.conflicts():
		if scope.is_empty() or (conflict.actions[0] in live and conflict.actions[1] in live
				and (conflict.actions[0] in scope or conflict.actions[1] in scope)):
			found.append(conflict)
	for hold: Dictionary in reserved:
		var binding := str(hold.binding)
		for action: String in rows:
			if action in hold.get("allow", []):
				continue
			for family: String in Actions.FAMILIES:
				if binding in store.effective(action, family):
					found.append({"key": "%s|reserved@%s" % [action, binding], "binding": binding,
							"actions": [action, ""], "label": str(hold.label), "known": false})
	return found


func _in_scope(action: String) -> bool:
	return scope.is_empty() or action in scope


func reset_all() -> void:
	if scope.is_empty():
		store.reset_all()
	else:
		for action: String in scope:
			store.reset_action(action)
	refresh()


## A further footer button for a host (the showcase's QUIT).
func add_footer_button(copy: String, callback: Callable) -> Button:
	var button := _button(_footer, copy, callback)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _other_words(conflict: Dictionary, action: String) -> String:
	if conflict.has("label"):
		return str(conflict.label).to_upper()
	var other: String = conflict.actions[1] if conflict.actions[0] == action else conflict.actions[0]
	return str(Actions.row(other).label).to_upper()


func refresh() -> void:
	var notes := {}
	for conflict: Dictionary in live_conflicts():
		for action: String in conflict.actions:
			if not notes.has(action):
				notes[action] = conflict
	for action: String in rows:
		var row: Dictionary = rows[action]
		for family: String in Actions.FAMILIES:
			var list := store.effective(action, family)
			var fixed := not Actions.is_remappable(action, family)
			for slot in Bindings.MAX_SLOTS:
				var button: Button = row.slots[family][slot]
				var binding: String = list[slot] if slot < list.size() else ""
				button.text = Bindings.words(binding) if not binding.is_empty() else "—"
				button.disabled = fixed
				button.focus_mode = Control.FOCUS_NONE if fixed else Control.FOCUS_ALL
				button.tooltip_text = "Fixed for now" if fixed else ""
				button.add_theme_color_override("font_color", QUIET if fixed else INK)
		var note: Label = row.note
		if notes.has(action):
			var conflict: Dictionary = notes[action]
			note.text = "ALSO %s (%s)%s" % [_other_words(conflict, action),
					Bindings.words(conflict.binding), "" if not conflict.known else ", AS SHIPPED"]
			note.add_theme_color_override("font_color", QUIET if conflict.known else WARN)
		elif _fully_fixed(action):
			note.text = "FIXED FOR NOW"
			note.add_theme_color_override("font_color", QUIET)
		else:
			note.text = ""
		row.reset.disabled = not store.overrides.has(action)
	save_button.disabled = false


func _fully_fixed(action: String) -> bool:
	for family: String in Actions.FAMILIES:
		if Actions.is_remappable(action, family):
			return false
	return true


func _conflict_words(conflict: Dictionary) -> String:
	return "%s and %s both use %s" % [str(Actions.row(conflict.actions[0]).label).to_upper(),
			_other_words(conflict, conflict.actions[0]), Bindings.words(conflict.binding)]


func _first_slot() -> Button:
	for action: String in rows:
		for family: String in Actions.FAMILIES:
			for button: Button in rows[action].slots[family]:
				if button.focus_mode != Control.FOCUS_NONE:
					return button
	return null


func _fit() -> void:
	var available := get_viewport().get_visible_rect().size - Vector2(32, 32)
	var panel := _root.get_child(0) as Control
	# Wider with TEXT SIZE, up to the canvas, so the second controller slot
	# is on the sheet at large sizes rather than only behind a sideways scroll.
	panel.custom_minimum_size = Vector2(minf(sheet_width * TextScale.factor(), available.x),
			minf(680.0, available.y))


# --- building ---------------------------------------------------------------

func _build() -> void:
	_root = CenterContainer.new()
	_root.name = "ControlsRemap"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var panel := PanelContainer.new()
	panel.name = "ControlsSheet"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.029, 0.034, 0.98)
	style.set_border_width_all(1)
	style.border_color = Color(0.50, 0.38, 0.22, 0.72)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 10)
	panel.add_child(sheet)
	title_label = _label("CONTROLS", 20, INK)
	title_label.name = "ControlsTitle"
	sheet.add_child(title_label)
	var scroll := ScrollContainer.new()
	scroll.name = "ControlsScroll"
	# At large text sizes a row is wider than the sheet: it scrolls sideways
	# rather than pushing the sheet off the canvas.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	# The column headings scroll with the rows they head, spaced as a row is,
	# and wrap inside their column rather than running into the next one at
	# large text sizes (Codex's review of the 200% captures).
	var heads := HBoxContainer.new()
	heads.name = "ControlsHeadings"
	heads.add_theme_constant_override("separation", 6)
	_list.add_child(heads)
	heads.add_child(_cell(_label("", 14, HEAD), 250))
	for copy: String in ["KEYBOARD & MOUSE", "CONTROLLER"]:
		var head := _label(copy, 14, HEAD)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heads.add_child(_cell(head, 258))
	for layer_id: String in Actions.LAYERS:
		var entries: Array[Dictionary] = []
		for entry: Dictionary in Actions.ACTIONS:
			if entry.layer == layer_id and not bool(entry.get("dev", false)) and _in_scope(entry.id):
				entries.append(entry)
		if entries.is_empty():
			continue
		_list.add_child(_label(str(Actions.LAYER_TITLES[layer_id]), 12, HEAD))
		for entry: Dictionary in entries:
			_add_row(entry)
	status_label = _label("", 14, QUIET)
	status_label.name = "ControlsStatus"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet.add_child(status_label)
	var footer := HBoxContainer.new()
	footer.name = "ControlsFooter"
	footer.add_theme_constant_override("separation", 8)
	sheet.add_child(footer)
	_footer = footer
	reset_all_button = _button(footer, "RESET ALL", reset_all)
	reset_all_button.name = "ResetAllControls"
	save_button = _button(footer, "SAVE", func(): save())
	save_button.name = "SaveControls"
	back_button = _button(footer, "BACK", func(): close(false))
	back_button.name = "BackFromControls"
	for button: Button in [reset_all_button, save_button, back_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _add_row(entry: Dictionary) -> void:
	var action: String = entry.id
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_list.add_child(line)
	var words := _label(str(entry.label).to_upper(), 13, INK)
	words.clip_text = true
	line.add_child(_cell(words, 250))
	var slots := {}
	for family: String in Actions.FAMILIES:
		slots[family] = []
		for slot in Bindings.MAX_SLOTS:
			var button := _button(line, "—", begin_capture.bind(action, family, slot))
			button.custom_minimum_size = Vector2(126, 30)
			slots[family].append(button)
	var reset_one := _button(line, "DEFAULT", func():
		store.reset_action(action)
		refresh())
	reset_one.custom_minimum_size = Vector2(80, 30)
	var note := _label("", 13, QUIET)
	note.custom_minimum_size.x = 220
	note.clip_text = true
	line.add_child(note)
	rows[action] = {"slots": slots, "note": note, "reset": reset_one}


func _cell(control: Control, width: float) -> Control:
	control.custom_minimum_size.x = width
	return control


func _label(copy: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	TextScale.size(label, size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(parent: Control, copy: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = copy
	TextScale.size(button, 14)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", Color(0.95, 0.78, 0.43))
	button.pressed.connect(callback)
	# The controller's A presses the focused button through ui_accept, which
	# GameBoot gives a pad event; a shortcut on top would press it twice.
	parent.add_child(button)
	return button
