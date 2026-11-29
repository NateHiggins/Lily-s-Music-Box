extends RefCounted
## The one list of player actions (design/INPUT_SYSTEM_2026-11-29.md, section 4).
##
## Every row names an InputMap action, the words the controls screen prints
## for it, the context layer that owns it and its default bindings per device
## family ("kbm" keyboard and mouse, "pad" controller), written as binding
## strings (see input_bindings.gd). GameBoot registers these defaults itself
## (migration step M2); InputBindingsTest holds them equal to the bindings the
## game shipped before M2, so moving the table changed nothing a player presses.
##
## `fixed` names the families whose handler still reads a literal key or
## button instead of the action (section 3.4). They are drawn, so the player
## can see them and conflicts with them are found, but they are never written
## to InputMap and cannot be changed until their migration step lands.
## `dev` rows are developer keys: never shown, never saved.

const REVISION := 5

const KBM := "kbm"
const PAD := "pad"
const FAMILIES := [KBM, PAD]

## Layer order is also the order the controls screen prints its groups in.
const LAYERS := ["world", "switch", "reading", "grabbed", "inspecting", "panel", "typing"]
const LAYER_TITLES := {
	"world": "WALKING",
	"switch": "IN THE HAND",
	"reading": "READING THE PAPER",
	"grabbed": "HOLDING A PART",
	"inspecting": "LOOKING CLOSELY",
	"panel": "PANELS",
	"typing": "TYPING",
}

## Which layers can be live at the same moment (section 6). Two actions that
## share a binding conflict when some stack holds both of their layers.
const STACKS := [
	["typing"],
	["panel", "switch"],
	["world", "switch"],
	["reading", "world", "switch"],
	["grabbed", "world", "switch"],
	["grabbed", "reading", "world", "switch"],
	["inspecting", "switch"],
	["grabbed", "inspecting", "switch"],
]

const ACTIONS := [
	# Walking. Dreams and the dream parkour use this layer unchanged.
	{"id": "move_forward", "label": "Walk forward", "layer": "world",
		"kbm": ["key:W"], "pad": ["pad_axis:left_y-"]},
	{"id": "move_back", "label": "Walk back", "layer": "world",
		"kbm": ["key:S"], "pad": ["pad_axis:left_y+"]},
	{"id": "move_left", "label": "Step left", "layer": "world",
		"kbm": ["key:A"], "pad": ["pad_axis:left_x-"]},
	{"id": "move_right", "label": "Step right", "layer": "world",
		"kbm": ["key:D"], "pad": ["pad_axis:left_x+"]},
	{"id": "look_left", "label": "Look left", "layer": "world",
		"kbm": [], "pad": ["pad_axis:right_x-"]},
	{"id": "look_right", "label": "Look right", "layer": "world",
		"kbm": [], "pad": ["pad_axis:right_x+"]},
	{"id": "look_up", "label": "Look up", "layer": "world",
		"kbm": [], "pad": ["pad_axis:right_y-"]},
	{"id": "look_down", "label": "Look down", "layer": "world",
		"kbm": [], "pad": ["pad_axis:right_y+"]},
	{"id": "run", "label": "Run", "layer": "world",
		"kbm": ["key:Shift"], "pad": ["pad_axis:trigger_left+"]},
	{"id": "crouch", "label": "Crouch", "layer": "world",
		"kbm": ["key:C"], "pad": ["pad:left_stick"]},
	{"id": "jump", "label": "Jump / look closely", "layer": "world",
		"kbm": ["key:Space"], "pad": ["pad:y"]},
	{"id": "interact", "label": "Grab, use, let go", "layer": "world",
		"kbm": ["mouse:left"], "pad": ["pad:a"]},
	{"id": "door_key", "label": "Use a key", "layer": "world",
		"kbm": ["key:K"], "pad": ["pad:dpad_up"]},
	{"id": "teletype_read", "label": "Raise the paper", "layer": "world",
		"kbm": ["key:E"], "pad": ["pad:dpad_down"]},
	{"id": "carried_case", "label": "Carried case", "layer": "world",
		"kbm": ["key:Tab"], "pad": []},
	{"id": "inspect_care", "label": "Notebook", "layer": "world",
		"kbm": ["key:I"], "pad": ["pad:right_stick"]},
	{"id": "pocket_ledger", "label": "Pocket ledger", "layer": "world",
		"kbm": ["key:P"], "pad": ["pad:back"]},
	{"id": "street_rock_kick", "label": "Kick a stone", "layer": "world",
		"kbm": ["key:G"], "pad": ["pad:b"]},
	{"id": "music_player", "label": "Record library", "layer": "world",
		"kbm": ["key:M"], "pad": []},
	{"id": "plate_camera", "label": "Raise the camera / take the picture", "layer": "world",
		"kbm": ["key:O"], "pad": []},
	{"id": "plate_camera_lower", "label": "Lower the camera", "layer": "world",
		"kbm": ["key:X"], "pad": []},
	{"id": "release_mouse", "label": "Free the pointer", "layer": "world",
		"kbm": ["key:QuoteLeft"], "pad": []},
	{"id": "pause_services", "label": "Pause", "layer": "world",
		"kbm": ["key:Escape"], "pad": ["pad:start"]},
	# Physical switches in the hand: live in every layer but typing. Awake the
	# carried lamp is always on; its switch answers only in a dream, where the
	# flashlight is the one continuous decision (lamp_always_on_dreams_20261129).
	{"id": "lamp_toggle", "label": "Flashlight (in dreams)", "layer": "switch",
		"kbm": ["key:L"], "pad": ["pad:left_shoulder", "pad:x"]},
	{"id": "radio_toggle", "label": "Carried radio", "layer": "switch",
		"kbm": ["key:R"], "pad": ["pad:right_shoulder"]},
	# The service set or companion teletype raised to read.
	{"id": "teletype_next", "label": "Next page", "layer": "reading",
		"kbm": ["key:BracketRight"], "pad": []},
	{"id": "teletype_previous", "label": "Previous page", "layer": "reading",
		"kbm": ["key:BracketLeft"], "pad": []},
	{"id": "teletype_closer", "label": "Paper closer", "layer": "reading",
		"kbm": ["key:Equal"], "pad": []},
	{"id": "teletype_farther", "label": "Paper farther", "layer": "reading",
		"kbm": ["key:Minus"], "pad": []},
	{"id": "teletype_service", "label": "Service set function", "layer": "reading",
		"kbm": ["key:Y"], "pad": []},
	# A at the console starts typing; the press is the typing layer's, never
	# also the world's (InputContext.fresh, step M2), so it shadows interact.
	{"id": "companion_type", "label": "Type to the companion", "layer": "reading",
		"kbm": ["key:Enter"], "pad": ["pad:a"], "shadows": ["interact"]},
	# Direct manipulation of a latched part (design section 7.1). Named actions
	# since M1; controller defaults since M3. A layer above shadows what the same
	# button means beneath it while a part is held.
	{"id": "grab_depth_in", "label": "Push the part away", "layer": "grabbed",
		"kbm": ["mouse:wheel_up"], "pad": ["pad:dpad_up"],
		"shadows": ["inspect_zoom_in", "door_key"]},
	{"id": "grab_depth_out", "label": "Draw the part near", "layer": "grabbed",
		"kbm": ["mouse:wheel_down"], "pad": ["pad:dpad_down"],
		"shadows": ["inspect_zoom_out", "teletype_read"]},
	{"id": "grab_turn_hold", "label": "Turn the part (hold)", "layer": "grabbed",
		"kbm": ["mouse:right"], "pad": ["pad_axis:trigger_left+"],
		"shadows": ["run", "inspect_zoom_out"]},
	{"id": "grab_axis_x", "label": "Lock to the part's width", "layer": "grabbed",
		"kbm": ["key:X"], "pad": []},
	{"id": "grab_axis_y", "label": "Lock to the part's height", "layer": "grabbed",
		"kbm": ["key:Y"], "pad": []},
	{"id": "grab_axis_z", "label": "Lock to the part's depth", "layer": "grabbed",
		"kbm": ["key:Z"], "pad": []},
	{"id": "grab_axis_next", "label": "Next lock (none, width, height, depth)", "layer": "grabbed",
		"kbm": [], "pad": ["pad:dpad_right"]},
	{"id": "grab_axis_previous", "label": "Previous lock", "layer": "grabbed",
		"kbm": [], "pad": ["pad:dpad_left"]},
	{"id": "grab_release", "label": "Let go of the part", "layer": "grabbed",
		"kbm": [], "pad": ["pad:b"],
		"shadows": ["street_rock_kick", "inspect_leave"]},
	# The free-cursor close look. Named actions since M1; controller since M3.
	# The right stick (the look actions) moves its cursor.
	{"id": "inspect_zoom_in", "label": "Look nearer", "layer": "inspecting",
		"kbm": ["mouse:wheel_up"], "pad": ["pad_axis:trigger_right+"]},
	{"id": "inspect_zoom_out", "label": "Look wider", "layer": "inspecting",
		"kbm": ["mouse:wheel_down"], "pad": ["pad_axis:trigger_left+"]},
	{"id": "inspect_leave", "label": "Stop looking closely", "layer": "inspecting",
		"kbm": [], "pad": ["pad:b"]},
	# Modal panels: activities, the notebook, the case.
	{"id": "activity_adjust_left", "label": "Adjust left", "layer": "panel",
		"kbm": ["key:A", "key:Left"], "pad": ["pad:dpad_left"]},
	{"id": "activity_adjust_right", "label": "Adjust right", "layer": "panel",
		"kbm": ["key:D", "key:Right"], "pad": ["pad:dpad_right"]},
	{"id": "activity_commit", "label": "Set it", "layer": "panel",
		"kbm": ["key:E", "key:Space"], "pad": ["pad:a"]},
	{"id": "case_turn", "label": "Turn the case", "layer": "panel",
		"kbm": ["key:R"], "pad": ["pad:y"], "fixed": ["kbm"]},
	# The companion's editor owns every letter key; only leaving is an action.
	{"id": "companion_cancel", "label": "Stop typing", "layer": "typing",
		"kbm": [], "pad": ["pad:b"], "fixed": ["kbm"]},
	# Developer keys. Gated by launch mode or environment; never in the menu.
	{"id": "debug_panel", "label": "Debug panel", "layer": "dev",
		"kbm": ["key:F1"], "pad": [], "dev": true},
	{"id": "intro", "label": "Intro director", "layer": "dev",
		"kbm": ["key:F2"], "pad": [], "dev": true},
	{"id": "noclip", "label": "Noclip", "layer": "dev",
		"kbm": ["key:V"], "pad": [], "dev": true},
	# Lily, input_capture_keys_20261129: developer tools, hidden from the
	# controls screen, and live only with the developer switch (M2).
	{"id": "shot_capture", "label": "Screenshot", "layer": "dev",
		"kbm": ["key:F"], "pad": [], "dev": true},
	{"id": "capture_device_toggle", "label": "Hide the device", "layer": "dev",
		"kbm": ["key:H"], "pad": [], "dev": true},
]

## Conflicts the defaults already carry (design section 3.1). The screen
## shows them but does not refuse to save over them; each closes with a
## migration step. Keys are sorted action pairs joined by "|" plus the binding.
const KNOWN_DEFAULT_CONFLICTS := {
	"case_turn|radio_toggle@key:R": "C1: the case's literal R also reaches the polled radio (closes with the radio's own interface)",
	"grab_axis_x|plate_camera_lower@key:X": "C3: axis lock X and lowering the camera (M1)",
	"grab_axis_y|teletype_service@key:Y": "C4: axis lock Y and the service set function (M1)",
}


static func row(id: String) -> Dictionary:
	for entry: Dictionary in ACTIONS:
		if entry.id == id:
			return entry
	return {}


static func is_dev(id: String) -> bool:
	return bool(row(id).get("dev", false))


static func is_fixed(id: String, family: String) -> bool:
	return family in row(id).get("fixed", [])


## A family the player may change: a known, non-developer action whose
## handler already reads InputMap for that family.
static func is_remappable(id: String, family: String) -> bool:
	var entry := row(id)
	return not entry.is_empty() and not bool(entry.get("dev", false)) \
			and family in FAMILIES and not family in entry.get("fixed", [])


static func defaults(id: String, family: String) -> Array:
	return (row(id).get(family, []) as Array).duplicate()


static func layers_co_live(a: String, b: String) -> bool:
	for stack: Array in STACKS:
		if a in stack and b in stack:
			return true
	return false
