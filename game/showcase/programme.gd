extends RefCounted
## One immutable bill per visit to the world. Only approved local games and
## residents can be selected. No script, pack, path or URL comes from a bill.
const BASE := "res://showcase/programme.json"
const FILE := "Vantry.json"
const BAYS := {"east":Vector3(16.74,0,48.18),"west":Vector3(11.26,0,42.65)}
const REGULARS := ["juno_kells","lena_ortiz","evelyn_marsh","cam_ortiz","peter_wren"]
const SHELF := "res://showcase/record_shelf.json"
const MONTHS := ["January","February","March","April","May","June","July","August","September","October","November","December"]
const ORDER := ["glass_orchard","stripes_of_velvet","bloom_in_the_quiet","waiting_for_the_cloudburst","under_the_canopy","golden_hour_blinds","a_threat_in_the_blue","amber_rivers","the_third_thread","the_discipline_of_shadows","kindness_for_the_unseen","pull_up_a_chair"]
static var shows: Dictionary = {}

static func arrangement(id: String) -> Dictionary:
	if shows.is_empty():
		shows = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/season.json"))
	return shows[id]

static func calendar(base: Dictionary, date: Dictionary) -> Dictionary:
	var bill := base.duplicate(true)
	var slot := int(date.month)-1
	bill.month = "%04d-%02d" % [int(date.year),slot+1]
	bill.edition = MONTHS[slot] + " at the Orison"
	bill.performance = ORDER[slot]
	# Eight records rotate with the month. Keep the live headliner off the turntable.
	var shelf: Array = JSON.parse_string(FileAccess.get_file_as_string(SHELF))
	shelf.erase(bill.performance)
	bill.records = []
	for i in 8: bill.records.append(shelf[(slot*3+i)%shelf.size()])
	return bill

const MAX_BYTES := 16384

static func _text(value: Variant, limit: int) -> bool:
	if not value is String or value.length()>limit or value.strip_edges().is_empty(): return false
	for i in value.length():
		if value.unicode_at(i)<32: return false
	return true

static func _rounds(game: String, rounds: Variant) -> bool:
	# JSON.parse_string returns floats, while Array.has compares Variant types.
	if game in ["lily","pinball"]:
		if not rounds is Array or rounds.size()!=1: return false
		if not (rounds[0] is int or rounds[0] is float): return false
		return rounds[0]==3 or rounds[0]==(1 if game=="lily" else 5)
	if not rounds is Array or rounds.is_empty() or rounds.size()>12: return false
	for value in rounds:
		if not (value is int or value is float): return false
		if not is_finite(value) or value < 1 or value > 65535 or int(value)!=value: return false
		if game=="windows" and lights(int(value))==0: return false
		if game=="tram" and value>9: return false
	return true

# Each bit is a switch to press. Applying the same switches twice cancels,
# which makes every non-empty starting position solvable by construction.
static func lights(presses: int) -> int:
	var grid := 0
	for cell in 16:
		if not (presses & (1<<cell)): continue
		var bit := 1<<cell
		grid ^= bit ^ (bit<<4) ^ (bit>>4)
		if cell%4>0: grid ^= bit>>1
		if cell%4<3: grid ^= bit<<1
	return grid & 65535

static func valid(bill: Variant) -> bool:
	if not bill is Dictionary or bill.size()!=8: return false
	if not (bill.get("schema") is int or bill.get("schema") is float) or bill.schema!=1: return false
	if not bill.get("performance") is String or bill.performance not in ORDER: return false
	if not _text(bill.get("edition"),28) or not _text(bill.get("month"),7): return false
	var date: String = bill.month
	if date.length()!=7 or date[4]!="-": return false
	for i in [0,1,2,3,5,6]:
		if date[i] not in "0123456789": return false
	if not date.left(4).is_valid_int() or int(date.left(4))<2026 or not date.right(2).is_valid_int() or int(date.right(2)) not in range(1,13): return false
	if not bill.get("records") is Array or bill.records.size()!=8: return false
	var shelf: Array = JSON.parse_string(FileAccess.get_file_as_string(SHELF))
	for track in bill.records:
		if not track is String or track not in shelf or bill.records.count(track)!=1: return false
	if not bill.get("challenge") in ["pool","darts"]: return false
	if not bill.get("patrons") is Array or bill.patrons.size()<3 or bill.patrons.size()>5: return false
	for guest in bill.patrons:
		if guest not in REGULARS or bill.patrons.count(guest)!=1: return false
	if not bill.get("machines") is Array or bill.machines.size()>BAYS.size(): return false
	var ids := []
	var slots := []
	for entry in bill.machines:
		if not entry is Dictionary or entry.size()!=5: return false
		if not _text(entry.get("id"),24) or not entry.id.is_valid_ascii_identifier(): return false
		if not _text(entry.get("title"),16) or not entry.get("game") in ["windows","tram","pinball","lily"]: return false
		if not entry.get("bay") is String or not BAYS.has(entry.bay): return false
		if ids.has(entry.id) or slots.has(entry.bay) or not _rounds(entry.game,entry.get("rounds")): return false
		ids.append(entry.id)
		slots.append(entry.bay)
	return true

static func current() -> Dictionary:
	var today := Time.get_date_dict_from_system()
	var path := OS.get_executable_path().get_base_dir().path_join(FILE)
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path,FileAccess.READ)
		if file and file.get_length()<=MAX_BYTES:
			var candidate: Variant = JSON.parse_string(file.get_as_text())
			if valid(candidate): return calendar(candidate,today)
		push_warning("Vantry programme rejected. Using the house bill.")
	return calendar(JSON.parse_string(FileAccess.get_file_as_string(BASE)),today)
