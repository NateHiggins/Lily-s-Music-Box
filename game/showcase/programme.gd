extends RefCounted
## One immutable bill per visit to the world. Only approved local games and
## residents can be selected. No script, pack, path or URL comes from a bill.
const BASE := "res://showcase/programme.json"
const FILE := "Vantry.json"
const BAYS := {"east":Vector3(15.62,0,46.55),"west":Vector3(12.38,0,39.88)}
const REGULARS := ["juno_kells","lena_ortiz","evelyn_marsh","cam_ortiz","peter_wren"]
const SHELF := "res://showcase/record_shelf.json"
const MONTHS := ["January","February","March","April","May","June","July","August","September","October","November","December"]
const ORDER := ["glass_orchard","stripes_of_velvet","bloom_in_the_quiet","waiting_for_the_cloudburst","under_the_canopy","golden_hour_blinds","a_threat_in_the_blue","amber_rivers","the_third_thread","the_discipline_of_shadows","kindness_for_the_unseen","pull_up_a_chair"]
# Showcase dates on the authored November 1928 – November 1929 weather reel.
# Cut numbers refer to existing musical phrase starts. Preserve every floor handoff.
# Each frame gives subject, opening and closing vertical lens, travel, horizon lift.
const NIGHTS := {
	"glass_orchard": ["1929-01-18", "07:12", "Snow at first light",
		{0:["Clock",46,36,-1,0], 7:["river",48,34,1,19]}],
	"stripes_of_velvet": ["1929-02-14", "17:32", "Rose twilight",
		{1:["iron",52,44,-1,0], 6:["Chorus",41,34,1,0]}],
	"bloom_in_the_quiet": ["1929-03-21", "06:08", "Spring dawn",
		{1:["Tank",49,54,1,0], 7:["river",29,50,-1,26]}],
	"waiting_for_the_cloudburst": ["1929-04-16", "17:42", "Driving spring rain",
		{0:["river",53,41,1,22], 3:["iron",52,43,1,1]}],
	"under_the_canopy": ["1929-05-20", "11:24", "Rain under the awning",
		{0:["Chorus",33,44,-1,0], 8:["truss",54,44,1,1]}],
	"golden_hour_blinds": ["1929-06-21", "19:03", "Low summer sun",
		{0:["skyline",45,29,1,0], 8:["iron",43,54,-1,0]}],
	"a_threat_in_the_blue": ["1929-07-11", "21:52", "Electrical storm",
		{0:["river",62,43,1,27], 8:["truss",44,60,-1,1]}],
	"amber_rivers": ["1929-08-15", "18:44", "Copper sunset",
		{1:["river",52,32,-1,-9], 3:["Tug",54,45,1,0]}],
	"the_third_thread": ["1929-09-22", "05:36", "Indigo before sunrise",
		{1:["truss",43,52,1,0], 5:["Chorus",45,30,-1,0]}],
	"the_discipline_of_shadows": ["1929-10-29", "19:16", "Rain after dark",
		{0:["marquee",44,30,1,0], 7:["Insomniac",44,31,-1,0]}],
	"kindness_for_the_unseen": ["1928-11-13", "18:08", "Rainy Tuesday",
		{5:["Playbill",36,47,1,0], 6:["marquee",30,42,-1,0]}],
	"pull_up_a_chair": ["1928-12-24", "20:15", "Christmas Eve snow",
		{9:["iron",56,44,1,0], 10:["river",41,56,1,27], 23:["marquee",48,34,1,0],
		24:["truss",45,54,-1,1], 31:["carillon",50,44,1,0]}]
}

static func billing(id: String) -> String:
	var night: Array = NIGHTS[id]
	var day := str(night[0]).split("-")
	var clock := str(night[1]).split(":")
	var hour := int(clock[0])
	var when := "%s %d, %s   ·   %d:%s %s" % [MONTHS[int(day[1])-1],int(day[2]),day[0],(hour+11)%12+1,clock[1],"pm" if hour>=12 else "am"]
	return "%s   ·   %s   ·   %s" % [arrangement(id).title, when, night[2]]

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
