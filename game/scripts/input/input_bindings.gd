extends RefCounted
## The player's remapped controls (design/INPUT_SYSTEM_2026-11-29.md, section 8).
##
## Saved per user at user://input_bindings.json, beside orison_settings.cfg and
## never in the repository. The file holds only overrides of the defaults in
## input_actions.gd, so a later default reaches every player who never touched
## that action. A file of another schema is refused and left on disk; unknown,
## developer, fixed or unreadable entries are dropped with a warning.

const Actions := preload("res://scripts/input/input_actions.gd")

const SCHEMA := "orison.input-bindings.v1"
const DEFAULT_PATH := "user://input_bindings.json"
const MAX_SLOTS := 2

const PAD_BUTTONS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"back": JOY_BUTTON_BACK, "guide": JOY_BUTTON_GUIDE, "start": JOY_BUTTON_START,
	"left_stick": JOY_BUTTON_LEFT_STICK, "right_stick": JOY_BUTTON_RIGHT_STICK,
	"left_shoulder": JOY_BUTTON_LEFT_SHOULDER, "right_shoulder": JOY_BUTTON_RIGHT_SHOULDER,
	"dpad_up": JOY_BUTTON_DPAD_UP, "dpad_down": JOY_BUTTON_DPAD_DOWN,
	"dpad_left": JOY_BUTTON_DPAD_LEFT, "dpad_right": JOY_BUTTON_DPAD_RIGHT,
	"misc1": JOY_BUTTON_MISC1,
}
const PAD_AXES := {
	"left_x": JOY_AXIS_LEFT_X, "left_y": JOY_AXIS_LEFT_Y,
	"right_x": JOY_AXIS_RIGHT_X, "right_y": JOY_AXIS_RIGHT_Y,
	"trigger_left": JOY_AXIS_TRIGGER_LEFT, "trigger_right": JOY_AXIS_TRIGGER_RIGHT,
}
const MOUSE_BUTTONS := {
	"left": MOUSE_BUTTON_LEFT, "right": MOUSE_BUTTON_RIGHT, "middle": MOUSE_BUTTON_MIDDLE,
	"wheel_up": MOUSE_BUTTON_WHEEL_UP, "wheel_down": MOUSE_BUTTON_WHEEL_DOWN,
	"x1": MOUSE_BUTTON_XBUTTON1, "x2": MOUSE_BUTTON_XBUTTON2,
}
## Words for the controls screen. Generic, so no console maker's glyphs.
const PAD_WORDS := {
	"a": "A", "b": "B", "x": "X", "y": "Y", "back": "BACK", "guide": "GUIDE",
	"start": "START", "left_stick": "L3", "right_stick": "R3",
	"left_shoulder": "LB", "right_shoulder": "RB", "dpad_up": "D-PAD UP",
	"dpad_down": "D-PAD DOWN", "dpad_left": "D-PAD LEFT", "dpad_right": "D-PAD RIGHT",
	"misc1": "SHARE",
}
const AXIS_WORDS := {
	"left_x-": "LEFT STICK LEFT", "left_x+": "LEFT STICK RIGHT",
	"left_y-": "LEFT STICK UP", "left_y+": "LEFT STICK DOWN",
	"right_x-": "RIGHT STICK LEFT", "right_x+": "RIGHT STICK RIGHT",
	"right_y-": "RIGHT STICK UP", "right_y+": "RIGHT STICK DOWN",
	"trigger_left+": "LT", "trigger_right+": "RT",
	"trigger_left-": "LT", "trigger_right-": "RT",
}
const MOUSE_WORDS := {
	"left": "LEFT CLICK", "right": "RIGHT CLICK", "middle": "MIDDLE CLICK",
	"wheel_up": "WHEEL UP", "wheel_down": "WHEEL DOWN", "x1": "MOUSE 4", "x2": "MOUSE 5",
}
## A stick or trigger counts as a press past half travel when captured.
const AXIS_CAPTURE := 0.5

var path := DEFAULT_PATH
## action -> {family: [binding, ...]}; only what differs from the defaults.
var overrides: Dictionary = {}
var warnings: Array[String] = []


func _init(file_path := DEFAULT_PATH) -> void:
	path = file_path


# --- binding strings -------------------------------------------------------

static func family_of(binding: String) -> String:
	if binding.begins_with("key:") or binding.begins_with("mouse:"):
		return Actions.KBM
	if binding.begins_with("pad:") or binding.begins_with("pad_axis:"):
		return Actions.PAD
	return ""


static func binding_to_event(binding: String) -> InputEvent:
	var kind := binding.get_slice(":", 0)
	var tail := binding.substr(kind.length() + 1)
	match kind:
		"key":
			var code := OS.find_keycode_from_string(tail)
			if code == KEY_NONE or tail.is_empty():
				return null
			var key := InputEventKey.new()
			key.physical_keycode = code
			return key
		"mouse":
			if not MOUSE_BUTTONS.has(tail):
				return null
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTONS[tail]
			return button
		"pad":
			if not PAD_BUTTONS.has(tail):
				return null
			var pad := InputEventJoypadButton.new()
			pad.button_index = PAD_BUTTONS[tail]
			return pad
		"pad_axis":
			var polarity := tail.right(1)
			var axis := tail.left(-1)
			if not polarity in ["+", "-"] or not PAD_AXES.has(axis):
				return null
			var motion := InputEventJoypadMotion.new()
			motion.axis = PAD_AXES[axis]
			motion.axis_value = 1.0 if polarity == "+" else -1.0
			return motion
	return null


## The binding a real input event names, or "" when it names none: a release,
## an echo, a stick inside half travel, or motion of the mouse itself.
static func event_to_binding(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return ""
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var text := OS.get_keycode_string(code)
		return "" if text.is_empty() else "key:" + text
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if not mouse.pressed:
			return ""
		var found: Variant = MOUSE_BUTTONS.find_key(mouse.button_index)
		return "" if found == null else "mouse:" + str(found)
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if not button.pressed:
			return ""
		var found: Variant = PAD_BUTTONS.find_key(button.button_index)
		return "" if found == null else "pad:" + str(found)
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) < AXIS_CAPTURE:
			return ""
		var found: Variant = PAD_AXES.find_key(motion.axis)
		if found == null:
			return ""
		return "pad_axis:%s%s" % [found, "+" if motion.axis_value > 0.0 else "-"]
	return ""


static func is_valid_binding(binding: String) -> bool:
	return binding_to_event(binding) != null


static func words(binding: String) -> String:
	var kind := binding.get_slice(":", 0)
	var tail := binding.substr(kind.length() + 1)
	match kind:
		"key":
			return tail.to_upper()
		"mouse":
			return str(MOUSE_WORDS.get(tail, tail.to_upper()))
		"pad":
			return str(PAD_WORDS.get(tail, tail.to_upper()))
		"pad_axis":
			return str(AXIS_WORDS.get(tail, tail.to_upper()))
	return "—"


# --- the store -------------------------------------------------------------

func effective(action: String, family: String) -> Array:
	var mine: Dictionary = overrides.get(action, {})
	if mine.has(family):
		return (mine[family] as Array).duplicate()
	return Actions.defaults(action, family)


## Puts `binding` in one slot ("" clears it). Refuses what the player may not
## change. A binding moved into this slot is not removed from other actions:
## the screen reports the conflict and the player chooses.
func set_slot(action: String, family: String, slot: int, binding: String) -> bool:
	if not Actions.is_remappable(action, family) or slot < 0 or slot >= MAX_SLOTS:
		return false
	if not binding.is_empty() and (family_of(binding) != family or not is_valid_binding(binding)):
		return false
	var list := effective(action, family)
	while list.size() <= slot:
		list.append("")
	list[slot] = binding
	var cleaned: Array = []
	for entry: String in list:
		if not entry.is_empty() and not entry in cleaned:
			cleaned.append(entry)
	_store(action, family, cleaned)
	return true


func reset_action(action: String) -> void:
	overrides.erase(action)


func reset_all() -> void:
	overrides.clear()


func _store(action: String, family: String, list: Array) -> void:
	var mine: Dictionary = overrides.get(action, {})
	if list == Actions.defaults(action, family):
		mine.erase(family)
	else:
		mine[family] = list
	if mine.is_empty():
		overrides.erase(action)
	else:
		overrides[action] = mine


func document() -> Dictionary:
	var bindings := {}
	for action: String in overrides:
		bindings[action] = (overrides[action] as Dictionary).duplicate(true)
	return {"schema": SCHEMA, "registry_revision": Actions.REVISION, "bindings": bindings}


## True when the file was absent or read; false when it was refused (the
## defaults then stand and the file is left untouched).
func load_file() -> bool:
	overrides.clear()
	warnings.clear()
	if not FileAccess.file_exists(path):
		return true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		warnings.append("unreadable controls file; defaults used")
		return false
	if str(parsed.get("schema", "")) != SCHEMA:
		warnings.append("controls file schema %s is not %s; defaults used" % [parsed.get("schema", "?"), SCHEMA])
		return false
	if int(parsed.get("registry_revision", 0)) > Actions.REVISION:
		warnings.append("controls file is from a newer build; reading what this build knows")
	var bindings: Variant = parsed.get("bindings", {})
	if not bindings is Dictionary:
		warnings.append("controls file has no bindings table; defaults used")
		return false
	for action: String in bindings:
		var families: Variant = bindings[action]
		if Actions.row(action).is_empty() or Actions.is_dev(action) or not families is Dictionary:
			warnings.append("dropped unknown or developer action %s" % action)
			continue
		for family: String in families:
			if not Actions.is_remappable(action, family) or not families[family] is Array:
				warnings.append("dropped %s %s: not remappable" % [action, family])
				continue
			var list: Array = []
			for binding: Variant in families[family]:
				var text := str(binding)
				if family_of(text) == family and is_valid_binding(text) and not text in list \
						and list.size() < MAX_SLOTS:
					list.append(text)
				else:
					warnings.append("dropped %s binding %s" % [action, text])
			_store(action, family, list)
	return true


func save_file() -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		warnings.append("could not write %s" % path)
		return false
	file.store_string(JSON.stringify(document(), "\t"))
	file.close()
	return true


## Writes every remappable family into InputMap: the override where there is
## one, the registry default otherwise. Fixed families and developer actions
## are left exactly as GameBoot registered them.
func apply_to_input_map() -> void:
	for entry: Dictionary in Actions.ACTIONS:
		var action: String = entry.id
		for family: String in Actions.FAMILIES:
			if not Actions.is_remappable(action, family):
				continue
			if not InputMap.has_action(action):
				InputMap.add_action(action)
			for event: InputEvent in InputMap.action_get_events(action):
				if _event_family(event) == family:
					InputMap.action_erase_event(action, event)
			for binding: String in effective(action, family):
				var event := binding_to_event(binding)
				if event != null:
					InputMap.action_add_event(action, event)


static func _event_family(event: InputEvent) -> String:
	if event is InputEventKey or event is InputEventMouseButton:
		return Actions.KBM
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return Actions.PAD
	return ""


# --- conflicts -------------------------------------------------------------

## Every pair of actions that share a binding and can be live together, as
## {"key", "binding", "actions": [a, b], "known": bool}. A declared shadow
## (a layer above meaning something else on purpose) is not a conflict.
func conflicts() -> Array[Dictionary]:
	var holders := {}
	for entry: Dictionary in Actions.ACTIONS:
		if bool(entry.get("dev", false)):
			continue
		for family: String in Actions.FAMILIES:
			for binding: String in effective(entry.id, family):
				if not holders.has(binding):
					holders[binding] = []
				holders[binding].append(entry)
	var found: Array[Dictionary] = []
	for binding: String in holders:
		var rows: Array = holders[binding]
		for i in rows.size():
			for j in range(i + 1, rows.size()):
				var a: Dictionary = rows[i]
				var b: Dictionary = rows[j]
				if a.id == b.id or not Actions.layers_co_live(a.layer, b.layer):
					continue
				if b.id in a.get("shadows", []) or a.id in b.get("shadows", []):
					continue
				var pair := [a.id, b.id]
				pair.sort()
				var key := "%s|%s@%s" % [pair[0], pair[1], binding]
				found.append({"key": key, "binding": binding, "actions": pair,
						"known": Actions.KNOWN_DEFAULT_CONFLICTS.has(key)})
	return found


## Conflicts the player made: the ones the screen refuses to save.
func new_conflicts() -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	for conflict: Dictionary in conflicts():
		if not conflict.known:
			made.append(conflict)
	return made
