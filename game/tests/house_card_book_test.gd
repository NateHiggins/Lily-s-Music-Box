extends Node
## The 4B house cards added to the researched book (slice F3 of the 4B prologue work, order w900c267cb96c; wording
## approved by Lily's ruling p4b_card_wording_f3_20261204). Each card loads, cites ledger ids from R058 on, keeps the
## house register, and fills completely from owner values; a missing value prints no card. The two cards the ruling
## dropped are absent. Headless; no world.

const NEW_CARDS := ["aspirin_tin", "bath_shelf", "soap_dish", "hand_towel", "paper_holder", "vent_register",
	"ceiling_dome", "pendant", "window_treatment", "cafe_curtain", "alarm_clock", "bedding", "boots", "runner",
	"kitchen_sink", "counter", "wall_cupboard", "prep_cabinet", "work_table", "larder", "stove_kettle", "tin",
	"refuse_pail", "drip_tray", "bare_window", "threshold", "hallstand", "sofa", "news_stack", "projector_stand",
	"wireless_table", "meal_table", "day_book", "dater", "boot_tray", "capsule_tin", "bulb_box", "cap",
	"closet_rail", "plaster_wall", "plank_floor", "plaster_ceiling", "millwork", "tile_wainscot", "hex_tile_floor",
	"window_sill", "wear"]
const DROPPED := ["picture_rail", "low_table"]

var failures: Array[String] = []
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)


func _ready() -> void:
	check(PropServiceWire.load_error().is_empty(), "the researched book loads (%s)" % PropServiceWire.load_error())
	var bad_register: Array[String] = []
	var bad_sources: Array[String] = []
	var unfilled: Array[String] = []
	var leaked: Array[String] = []
	var token := RegEx.create_from_string("\\{([a-z_]+)\\}")
	for key: String in NEW_CARDS:
		var record := PropServiceWire.card_record(key)
		if record.is_empty():
			bad_register.append(key + " (absent)")
			continue
		var body := str(record.get("body", ""))
		var title := str(record.get("title", ""))
		if not body.ends_with(" STOP") or body != body.to_upper() or title != title.to_upper() or body.contains("{"):
			bad_register.append(key)
		var ids: Array = record.get("source_ids", [])
		if ids.is_empty() or ids.any(func(id: Variant) -> bool: return int(str(id).substr(1)) < 58 and not str(id) in ["R007", "R033"]):
			bad_sources.append(key)
		var condition := str((record.get("conditions", {}) as Dictionary).get("default", ""))
		var values := {}
		for found: RegExMatch in token.search_all(condition):
			values[found.get_string(1)] = "SAMPLE"
		var card := PropServiceWire.card(key, values)
		if card.is_empty() or str(card.get("condition", "")).contains("{") or str(card.get("card_id", "")) != key:
			unfilled.append(key)
		if not values.is_empty():
			var partial := values.duplicate()
			partial.erase(partial.keys()[0])
			if not PropServiceWire.card(key, partial).is_empty():
				leaked.append(key)
	check(bad_register.is_empty(), "all %d new cards are present in the house register: capitals, ending STOP %s" % [NEW_CARDS.size(), str(bad_register)])
	check(bad_sources.is_empty(), "each cites its new ledger rows R058 on (or the existing R007/R033 it leans on) %s" % str(bad_sources))
	check(unfilled.is_empty(), "each fills completely from owner values %s" % str(unfilled))
	check(leaked.is_empty(), "a card missing one owner value prints nothing %s" % str(leaked))
	var present := DROPPED.filter(func(key: String) -> bool: return not PropServiceWire.card_record(key).is_empty())
	check(present.is_empty(), "the cards the ruling dropped are absent %s" % str(present))
	print("[HOUSE CARDS] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)
