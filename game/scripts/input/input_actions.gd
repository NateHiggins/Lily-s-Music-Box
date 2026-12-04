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
##
## `panels` names the panels a "panel" row belongs to (step M4). Only one
## modal panel is open at a time, so two panel rows conflict only when they
## share a panel, or when either names none (a verb every panel hears).
## Closing a panel is the engine's `ui_cancel` (Escape, controller B) and
## moving in a panel's list is `ui_up/down/left/right`; neither is a row.

const REVISION := 10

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
	{"id": "vantry_density", "label": "Vantry: raise / lower echo sounder", "layer": "world",
		"kbm": ["key:U"], "pad": ["pad:misc1"]},
	{"id": "vantry_plate_mode", "label": "Vantry: next fitted plate", "layer": "world",
		"kbm": ["key:J"], "pad": []},
	{"id": "vantry_section_near", "label": "Vantry: nearer section", "layer": "world",
		"kbm": ["key:Comma"], "pad": []},
	{"id": "vantry_section_far", "label": "Vantry: farther section", "layer": "world",
		"kbm": ["key:Period"], "pad": []},
	{"id": "teletype_read", "label": "Raise the paper", "layer": "world",
		"kbm": ["key:E"], "pad": ["pad:dpad_down"]},
	{"id": "carried_case", "label": "Carried case", "layer": "world",
		"kbm": ["key:Tab"], "pad": ["pad:dpad_left"]},
	{"id": "inspect_care", "label": "Notebook", "layer": "world",
		"kbm": ["key:I"], "pad": ["pad:right_stick"]},
	{"id": "pocket_ledger", "label": "Pocket ledger", "layer": "world",
		"kbm": ["key:P"], "pad": ["pad:back"]},
	{"id": "street_rock_kick", "label": "Kick a stone", "layer": "world",
		"kbm": ["key:G"], "pad": ["pad:b"]},
	{"id": "music_player", "label": "Record library", "layer": "world",
		"kbm": ["key:M"], "pad": ["pad:dpad_right"]},
	{"id": "plate_camera", "label": "Raise the camera / take the picture", "layer": "world",
		"kbm": ["key:O"], "pad": ["pad_axis:trigger_right+"]},
	# B lowers a raised camera; a stone cannot be kicked while it is up (M4b).
	{"id": "plate_camera_lower", "label": "Lower the camera", "layer": "world",
		"kbm": ["key:X"], "pad": ["pad:b"], "shadows": ["street_rock_kick"]},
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
	# Controller defaults since M4b (section 5): with the paper raised the D-pad
	# turns its pages, the right stick's up and down bring it near and far, and
	# X works the service set. Each shadows what the button does beneath.
	{"id": "teletype_next", "label": "Next page", "layer": "reading",
		"kbm": ["key:BracketRight"], "pad": ["pad:dpad_right"], "shadows": ["music_player"]},
	{"id": "teletype_previous", "label": "Previous page", "layer": "reading",
		"kbm": ["key:BracketLeft"], "pad": ["pad:dpad_left"], "shadows": ["carried_case"]},
	{"id": "teletype_closer", "label": "Paper closer", "layer": "reading",
		"kbm": ["key:Equal"], "pad": ["pad_axis:right_y-"], "shadows": ["look_up"]},
	{"id": "teletype_farther", "label": "Paper farther", "layer": "reading",
		"kbm": ["key:Minus"], "pad": ["pad_axis:right_y+"], "shadows": ["look_down"]},
	{"id": "teletype_service", "label": "Service set function", "layer": "reading",
		"kbm": ["key:Y"], "pad": ["pad:x"], "shadows": ["lamp_toggle"]},
	# A at the console starts typing; the press is the typing layer's, never
	# also the world's (InputContext.fresh, step M2), so it shadows interact.
	{"id": "companion_type", "label": "Type to the companion", "layer": "reading",
		"kbm": ["key:Enter"], "pad": ["pad:a"], "shadows": ["interact"]},
	# Taking Vantry's offer of WYRM-STACK while it is held up to read.
	{"id": "wyrm_play", "label": "Play Vantry's game", "layer": "reading",
		"kbm": ["key:N"], "pad": ["pad:dpad_up"], "shadows": ["door_key"]},
	# Direct manipulation of a latched part (design section 7.1). Named actions
	# since M1; controller defaults since M3. A layer above shadows what the same
	# button means beneath it while a part is held.
	{"id": "grab_depth_in", "label": "Push the part away", "layer": "grabbed",
		"kbm": ["mouse:wheel_up"], "pad": ["pad:dpad_up"],
		"shadows": ["inspect_zoom_in", "door_key", "wyrm_play"]},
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
		"kbm": [], "pad": ["pad:dpad_right"], "shadows": ["music_player", "teletype_next", "radio_select_next"]},
	{"id": "grab_axis_previous", "label": "Previous lock", "layer": "grabbed",
		"kbm": [], "pad": ["pad:dpad_left"], "shadows": ["carried_case", "teletype_previous", "radio_select_previous"]},
	{"id": "grab_release", "label": "Let go of the part", "layer": "grabbed",
		"kbm": [], "pad": ["pad:b"],
		"shadows": ["street_rock_kick", "inspect_leave", "plate_camera_lower"]},
	# The free-cursor close look. Named actions since M1; controller since M3.
	# The right stick (the look actions) moves its cursor.
	{"id": "inspect_zoom_in", "label": "Look nearer", "layer": "inspecting",
		"kbm": ["mouse:wheel_up"], "pad": ["pad_axis:trigger_right+"]},
	{"id": "inspect_zoom_out", "label": "Look wider", "layer": "inspecting",
		"kbm": ["mouse:wheel_down"], "pad": ["pad_axis:trigger_left+"]},
	{"id": "inspect_leave", "label": "Stop looking closely", "layer": "inspecting",
		"kbm": [], "pad": ["pad:b"]},
	# The service set's wireless in its close look (radio_player_form_20261129).
	# The mouse turns its knobs by hand; a controller's D-pad steps the record
	# selector and A plays or stops when the cursor rests on no part.
	{"id": "radio_select_next", "label": "Wireless: next record", "layer": "inspecting",
		"kbm": [], "pad": ["pad:dpad_right"]},
	{"id": "radio_select_previous", "label": "Wireless: previous record", "layer": "inspecting",
		"kbm": [], "pad": ["pad:dpad_left"]},
	{"id": "radio_play", "label": "Wireless: play or stop", "layer": "inspecting",
		"kbm": [], "pad": ["pad:a"]},
	# Modal panels: activities, the notebook, the case.
	{"id": "activity_adjust_left", "label": "Adjust left", "layer": "panel",
		"kbm": ["key:A", "key:Left"], "pad": ["pad:dpad_left"], "panels": ["activity", "notebook"]},
	{"id": "activity_adjust_right", "label": "Adjust right", "layer": "panel",
		"kbm": ["key:D", "key:Right"], "pad": ["pad:dpad_right"], "panels": ["activity", "notebook"]},
	{"id": "activity_commit", "label": "Set it", "layer": "panel",
		"kbm": ["key:E", "key:Space"], "pad": ["pad:a"], "panels": ["activity", "notebook"]},
	{"id": "case_turn", "label": "Turn the case", "layer": "panel",
		"kbm": ["key:R", "mouse:right"], "pad": ["pad:y"], "panels": ["case"]},
	# Panel keys named in step M4. Defaults are the keys each panel read
	# literally before; the controller column is new.
	{"id": "panel_confirm", "label": "Confirm", "layer": "panel",
		"kbm": ["key:Enter", "key:Kp Enter"], "pad": ["pad:a"], "panels": ["songbook", "darts", "phone", "dialogue"]},
	{"id": "choice_1", "label": "Answer 1", "layer": "panel",
		"kbm": ["key:1"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_2", "label": "Answer 2", "layer": "panel",
		"kbm": ["key:2"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_3", "label": "Answer 3", "layer": "panel",
		"kbm": ["key:3"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_4", "label": "Answer 4", "layer": "panel",
		"kbm": ["key:4"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_5", "label": "Answer 5", "layer": "panel",
		"kbm": ["key:5"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_6", "label": "Answer 6", "layer": "panel",
		"kbm": ["key:6"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_7", "label": "Answer 7", "layer": "panel",
		"kbm": ["key:7"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_8", "label": "Answer 8", "layer": "panel",
		"kbm": ["key:8"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_9", "label": "Answer 9", "layer": "panel",
		"kbm": ["key:9"], "pad": [], "panels": ["dialogue", "songbook"]},
	{"id": "choice_silence", "label": "Say nothing", "layer": "panel",
		"kbm": ["key:0"], "pad": [], "panels": ["dialogue"]},
	{"id": "songbook_recover", "label": "Songbook: recover old takes", "layer": "panel",
		"kbm": ["key:R"], "pad": ["pad:y"], "panels": ["songbook"]},
	{"id": "bookshelf_order", "label": "Bookshelf: what order is this?", "layer": "panel",
		"kbm": ["key:Tab"], "pad": ["pad:y"], "panels": ["bookshelf"]},
	{"id": "phone_erase", "label": "Phone: erase", "layer": "panel",
		"kbm": ["key:Backspace"], "pad": ["pad:y"], "panels": ["phone"]},
	# WYRM-STACK on Vantry's face steers with the engine ui_* arrows and D-pad.
	{"id": "wyrm_pulse", "label": "Wyrm-stack: pulse", "layer": "panel",
		"kbm": ["key:Space"], "pad": ["pad:a"], "panels": ["wyrm_stack"]},
	# The arcade cabinet has its own controls: the player standing at it keeps
	# Orison's walking bindings, and the cabinet does not inherit them.
	{"id": "arcade_forward", "label": "Arcade: forward", "layer": "panel",
		"kbm": ["key:W"], "pad": ["pad_axis:left_y-"], "panels": ["arcade"]},
	{"id": "arcade_back", "label": "Arcade: back", "layer": "panel",
		"kbm": ["key:S"], "pad": ["pad_axis:left_y+"], "panels": ["arcade"]},
	{"id": "arcade_left", "label": "Arcade: left", "layer": "panel",
		"kbm": ["key:A"], "pad": ["pad_axis:left_x-"], "panels": ["arcade"]},
	{"id": "arcade_right", "label": "Arcade: right", "layer": "panel",
		"kbm": ["key:D"], "pad": ["pad_axis:left_x+"], "panels": ["arcade"]},
	{"id": "arcade_fire", "label": "Arcade: fire", "layer": "panel",
		"kbm": ["mouse:left"], "pad": ["pad_axis:trigger_right+"], "panels": ["arcade"]},
	{"id": "arcade_jump", "label": "Arcade: jump", "layer": "panel",
		"kbm": ["key:Space"], "pad": ["pad:a"], "panels": ["arcade"]},
	{"id": "arcade_run", "label": "Arcade: run", "layer": "panel",
		"kbm": ["key:Shift"], "pad": ["pad_axis:trigger_left+"], "panels": ["arcade"]},
	{"id": "arcade_use", "label": "Arcade: use", "layer": "panel",
		"kbm": ["key:E"], "pad": ["pad:y"], "panels": ["arcade"]},
	# The companion's editor owns every letter key; only leaving is an action.
	{"id": "companion_cancel", "label": "Stop typing", "layer": "typing",
		"kbm": ["key:Escape"], "pad": ["pad:b"]},
	# A controller types on the teletype's own keys (ruling input_pad_typing_20261129,
	# step M5): the D-pad or left stick moves along them, A strikes the one marked,
	# X erases, Y spaces and RT sends. The keyboard types its letters directly.
	{"id": "type_pick_left", "label": "Typing: key to the left", "layer": "typing",
		"kbm": [], "pad": ["pad:dpad_left", "pad_axis:left_x-"]},
	{"id": "type_pick_right", "label": "Typing: key to the right", "layer": "typing",
		"kbm": [], "pad": ["pad:dpad_right", "pad_axis:left_x+"]},
	{"id": "type_pick_up", "label": "Typing: key above", "layer": "typing",
		"kbm": [], "pad": ["pad:dpad_up", "pad_axis:left_y-"]},
	{"id": "type_pick_down", "label": "Typing: key below", "layer": "typing",
		"kbm": [], "pad": ["pad:dpad_down", "pad_axis:left_y+"]},
	{"id": "type_strike", "label": "Typing: strike the marked key", "layer": "typing",
		"kbm": [], "pad": ["pad:a"]},
	{"id": "type_erase", "label": "Typing: erase", "layer": "typing",
		"kbm": [], "pad": ["pad:x"]},
	{"id": "type_space", "label": "Typing: space", "layer": "typing",
		"kbm": [], "pad": ["pad:y"]},
	{"id": "type_send", "label": "Typing: send", "layer": "typing",
		"kbm": [], "pad": ["pad_axis:trigger_right+"]},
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
	"case_turn|radio_toggle@key:R": "C1: the case's R also reaches the polled radio (closes with the radio's own interface)",
	"radio_toggle|songbook_recover@key:R": "C2: the songbook's R also reaches the polled radio (closes with the radio's own interface)",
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


## The answer an event picks, 0 for choice_1 to 8 for choice_9, or -1.
static func choice(event: InputEvent) -> int:
	for index in 9:
		if event.is_action_pressed(StringName("choice_%d" % (index + 1))):
			return index
	return -1


## Two rows can be live at the same moment: their layers share a stack and,
## for two panel rows, they share a panel or one names none (step M4).
static func rows_co_live(a: Dictionary, b: Dictionary) -> bool:
	if not layers_co_live(a.layer, b.layer):
		return false
	if a.layer != "panel" or b.layer != "panel":
		return true
	var a_panels: Array = a.get("panels", [])
	var b_panels: Array = b.get("panels", [])
	if a_panels.is_empty() or b_panels.is_empty():
		return true
	for panel: String in a_panels:
		if panel in b_panels:
			return true
	return false


static func layers_co_live(a: String, b: String) -> bool:
	for stack: Array in STACKS:
		if a in stack and b in stack:
			return true
	return false
