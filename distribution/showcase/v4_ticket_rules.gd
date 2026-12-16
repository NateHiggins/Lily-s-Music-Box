extends SceneTree
## A small packaged check, separate from real input and network rehearsals.
const Memory = preload("res://showcase/v4/memory_link.gd")
const Beats = preload("res://showcase/v4/record_beats.gd")
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failed = false
var paid = []


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	if not ok:
		print("FAILED ", label)
		failed = true


func _shelf():
	var rack = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/record_shelf.json"))
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://data/music_catalog.json"))
	check(rack.size() == 36 and rack.size() == Beats.MARKS.size(), "whole record shelf")
	check(Beats.notes("missing-side").is_empty(), "uncharted record has no challenge")
	for track in rack:
		var notes = Beats.notes(track)
		var track_path = rows.tracks[track].path
		var sound = load(track_path)
		var spaced = notes.size() == 8 and notes[0] >= 1.5
		for n in range(1, notes.size()):
			spaced = spaced and notes[n] - notes[n - 1] > .5
		check(spaced and sound is AudioStream and sound.get_length() > notes[-1] + .5,
			"eight playable cues before the end of " + track)


func _award(name, count):
	paid.append([name, count])


func _round(role, tries, amount):
	var link = Memory.new()
	link._can_play = true
	link.join(role == 3)
	var data = PackedByteArray()
	data.resize(Memory.BYTES)
	data.encode_u32(0, 7)
	data[4] = 4
	data[5] = role
	data[7] = 4
	data[8] = 12 << 4
	data[10] = tries
	data[11] = 8
	data.encode_u16(18, 65535)
	for i in 16:
		data[20 + i] = 1 + i % 8
	paid.clear()
	for i in 2:
		link.request(PackedByteArray([0, 0, 0, 0]), PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
		check(link.receive(data.duplicate()), "valid quartet receipt")
		link.claim_tickets(_award)
	var expected = [["Sand-Glass Memory", amount]] if amount else []
	check(paid == expected, "role %d in %d tries gets %d once" % [role, tries, amount])
	data[20] = 9
	check(not link.receive(data.duplicate()), "unknown symbol rejected")
	data[20] = 0
	check(not link.receive(data.duplicate()), "missing member of a match rejected")


func run():
	_shelf()
	for value in [8, 16, 17, 24, 25, 40]:
		for role in [1, 2, 3, 4, 5]:
			var tier = 3 if value <= 16 else (2 if value <= 24 else 1)
			_round(role, value, 0 if role == 3 else tier)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"suite": "v4_ticket_rules", "production_runtime": false,
		"scope": "All packaged recordings. Simulated win packets for role and tier boundaries.",
		"source": {
			"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
		},
		"checks": checks, "status": "FAIL" if failed else "PASS"
	}, "  "))
	receipt.close()
	quit(int(failed))
