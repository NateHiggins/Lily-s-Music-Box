extends Node
## The loading veil's field slip (demo_loading_state_20261201, loading_slip_lines_20261201):
## her fifteen lines load verbatim, each is keyed to a milestone the runtime really
## records, and the slip prints them in build order, the latest at the bottom.

const Slip := preload("res://scripts/ui/loading_slip.gd")
const RUNTIME := "res://scripts/building/orison_v2_runtime_root.gd"
const ACCEPTED: Array[String] = ["pacing out the halls", "hanging the doors", "sweeping the front steps",
	"unlocking the arcade and the bar", "lighting the street", "winding the service set",
	"setting out the flats", "checking the fuses and the hoses", "letting the tenants in",
	"posting the house rules", "starting the lift", "polishing the brass", "listening to the pipes",
	"warming the boiler", "drawing the curtains"]

var failures: Array[String] = []


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", label])


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var source := FileAccess.get_file_as_string(RUNTIME)
	var recorded: Array[String] = ["start"]
	var pattern := RegEx.new()
	pattern.compile('_record_startup_milestone\\("([a-z_]+)"\\)')
	for hit: RegExMatch in pattern.search_all(source):
		recorded.append(hit.get_string(1))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(Slip.LINES_PATH))
	var rows: Array = parsed.get("lines", []) if parsed is Dictionary else []
	var texts: Array[String] = []
	var keys: Array[String] = []
	for row: Dictionary in rows:
		texts.append(str(row.text))
		keys.append(str(row.after))
	check(texts == ACCEPTED, "her fifteen accepted lines, verbatim and in order")
	check(keys.all(func(key: String) -> bool: return key in recorded), "every line is keyed to a milestone the runtime records (%s)" % str(keys.filter(func(key: String) -> bool: return key not in recorded)))
	check(keys.find("waking_organism_ready") == texts.find("warming the boiler"), "\"warming the boiler\" prints before the first full draw")
	check(texts.all(func(text: String) -> bool: return text == text.to_lower() and not text.ends_with(".")), "lower-case, no full stops")
	check(Slip.load_lines().size() == 15, "the slip reads all fifteen")
	var layer := CanvasLayer.new()
	add_child(layer)
	var slip: Node = Slip.new()
	layer.add_child(slip)
	await get_tree().process_frame
	check(not slip.call("reached", "not_a_stage") and (slip.printed as Array).is_empty(), "a stage with no line prints nothing")
	for key: String in keys:
		slip.call("reached", key)
	await get_tree().process_frame
	var shown: Array[String] = slip.call("shown_lines")
	check((slip.printed as Array) == ACCEPTED, "the slip prints every line in build order")
	check(shown == ACCEPTED.slice(ACCEPTED.size() - 4), "the latest four lines show, the newest at the bottom (%s)" % str(shown))
	# The printer works while the build runs: a new line types out, and a slip
	# told to hold still shows it whole with the carriage at rest.
	var typing: Node = Slip.new()
	layer.add_child(typing)
	typing.call("reached", keys[0])
	var fresh: Vector2i = typing.call("_state")
	check(fresh.x >= 1 and fresh.x < ACCEPTED[0].length(), "a new line types out from its first letter (%d of %d)" % [fresh.x, ACCEPTED[0].length()])
	# The build's draws see the printer move only if the slip records its new state.
	var recorded: Vector2i = typing.get("_drawn_state")
	typing.set("_typed_at_usec", Time.get_ticks_usec() - 400000)
	typing.call("refresh")
	check((typing.get("_drawn_state") as Vector2i).x > recorded.x, "refresh records the letters typed since (%s, then %s)" % [recorded, typing.get("_drawn_state")])
	typing.call("hold_still")
	typing.call("refresh")
	check(typing.call("_state") == Vector2i(ACCEPTED[0].length(), 0), "held still, the newest line reads whole and the carriage rests")
	check((typing.printed as Array) == [ACCEPTED[0]], "typing changes nothing printed")
	print("LOADING SLIP TEST %s (%d failures)" % ["PASS" if failures.is_empty() else "FAIL", failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)
