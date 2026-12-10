extends Node
## When and where Vantry offers WYRM-STACK (Lily, vantry_wyrm_stack_20261204:
## "a prologue toy in 4B; Vantry offers it; arrow keys or pad"). The carrier
## asks `on_offer()` only when wyrm_play is pressed while Vantry is held up to
## read; this node never processes at rest. Her rulings (2026-12-04): the
## lines as drafted; the offer prints once, after the prologue's story beats,
## in 4B; afterwards the game stays reachable from Vantry with no new offer;
## the face alone reacts, with no reaction lines.
const OFFERED := "wyrm_stack_offered"
const DATA := "res://data/device/wyrm_stack.json"
const Play := preload("res://scripts/device/wyrm_stack_play.gd")
var enabled := false
var unit := ""
var phases: Array[String] = []
var lines: Dictionary = {}
var play: Node
var _world: Node
var _player: Node
var _carrier: Node
var _taught := false

func bind(world: Node, player: Node, carrier: Node) -> bool:
	set_process(false)
	var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if document is not Dictionary or int(document.get("schema_version", 0)) != 1: return false
	if document.get("phases") is not Array or document.get("lines") is not Dictionary or document.get("rulings") is not Array: return false
	enabled = bool(document.get("offer_enabled", false))
	unit = str(document.get("unit", ""))
	phases.clear()
	for phase: Variant in document.phases: phases.append(str(phase))
	lines = document.lines
	_world = world; _player = player; _carrier = carrier
	return true

## True while the toy can be taken: switched on, the player in the unit, and
## the prologue in one of the listed phases.
func on_offer() -> bool:
	if not enabled or not is_instance_valid(_world) or not is_instance_valid(_player) or is_playing(): return false
	if _world.has_method("unit_at_world") and _world.unit_at_world(_player.global_position) != unit: return false
	var director: Variant = _world.get("prologue_director")
	var phase := str(director.state.get("phase", "")) if is_instance_valid(director) else ""
	return phase in phases

## Vantry was raised to read: print the offer, once in the whole campaign.
func reading_raised() -> void:
	if RealityState.data.get(OFFERED, false) == true or not on_offer() or not lines.has("offer"): return
	if _print(lines.offer): RealityState.data[OFFERED] = true

func is_playing() -> bool:
	return is_instance_valid(play) and play.is_open()

## Takes the offer: a game opens on the face; the how-to slip prints the first time a sitting.
func accept() -> bool:
	if not on_offer(): return false
	var rig: Node = _carrier.get("rig")
	if rig == null: return false
	if is_instance_valid(play): play.queue_free()
	play = Play.new()
	play.name = "WyrmStackPlay"
	add_child(play)
	if not play.open(rig, _player):
		play.queue_free(); play = null
		return false
	play.closed.connect(_closed, CONNECT_ONE_SHOT)
	if not _taught and lines.has("how_to"): _taught = _print(lines.how_to)
	return true

func _closed() -> void:
	if is_instance_valid(play): play.queue_free()
	play = null

func _print(card: Variant) -> bool:
	if card is not Dictionary or _carrier.get("rig") == null: return false
	var pad := GameBoot.input_context != null and GameBoot.input_context.family == "pad"
	var keys := {"accept": InputContext.say(&"wyrm_play"), "pulse": InputContext.say(&"wyrm_pulse"),
		"steer": "D-PAD" if pad else "ARROWS", "leave": InputContext.say(&"ui_cancel")}
	var body := str(card.get("body", ""))
	for key: String in keys: body = body.replace("{%s}" % key, keys[key])
	_carrier.rig.device.print_telegram_card({"title": str(card.get("title", "")), "body": body})
	return true
