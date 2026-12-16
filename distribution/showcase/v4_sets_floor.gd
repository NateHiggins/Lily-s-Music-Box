extends SceneTree
## One packed client process, 16 separate local profiles and TCP connections.
## The four bands share a venue directory but receive only their local player poses.
const ROOMS = [0, 1, 3, 4]
const LEAD = [0, 2, 5, 9, 16]
const STAGES = [
	Vector3.ZERO, Vector3(112, 0, 36), Vector3(14, 0, 36), Vector3.ZERO
]
const RECORD = 24
const BOARD = 6 * RECORD
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var guests = []
var spots = []
var divided = false
var voices = [0, 0, 0, 0]
var waiting = true
var advanced_early = false
var last = 0
var deadline = 0


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func check(ok, claim):
	print("SHOWCASE CHECK ", claim, " ", ok)
	checks.append({"passed": bool(ok), "claim": claim})
	if not ok:
		failures += 1


func run():
	var client = load("res://showcase/v4/club.gd")
	for g in ROOMS.size():
		for i in range(LEAD[g], LEAD[g+1]):
			var p = client.new()
			p.open_house = true
			p.key_file = "user://sit_in_%02d.key" % i
			guests.append(p)
			var pos = STAGES[g] + Vector3.RIGHT * (.8 * (i - LEAD[g]))
			spots.append([p.PLACES[ROOMS[g]], pos, 0., false])
			check(p.connect_club("127.0.0.1", "") == OK, "connect client %d" % i)
			await process_frame
	last = Time.get_ticks_msec()
	deadline = last + 52000
	if not failures:
		await rehearse()
	if failures:
		for p in guests:
			print("SETS ", p.seat, " ", p.message, " ", p.sets.data)
	for p in guests:
		if p.net:
			p.stop()
	check(guests.all(func(p): return not p.net and not p.seat and p.sets.data.is_empty()),
		"all sockets and public boards retired")
	save_checks()
	quit(failures)


func until(test, label, timeout):
	var limit = mini(deadline, last + timeout)
	var passed = false
	while last < limit:
		await process_frame
		var now = Time.get_ticks_msec()
		for i in guests.size():
			var p = guests[i]
			if p.net:
				var crowd = ["roof", Vector3(i % 4, 0, i >> 2), 0., false]
				p.step((now - last) * .001, spots[i] if divided else crowd, [1, 1, 1, 1, 1], 0.)
		last = now
		if guests.any(func(p): return p.message != ""):
			break
		if test.call():
			passed = true
			break
	check(passed, label)
	return passed


func admitted():
	var seats = {}
	for p in guests:
		if not p.seat or p.count != 16 or p.roster.size() != 16 or p.sets.data.size() != BOARD:
			return false
		seats[p.seat] = true
	return seats.size() == 16


func separated():
	for g in ROOMS.size():
		for i in range(LEAD[g], LEAD[g+1]):
			var p = guests[i]
			if p.roster.size() != LEAD[g+1] - LEAD[g] or not p.roster.has(p.seat):
				return false
			if p.roster[p.seat][0] != spots[i][0]:
				return false
	return true


func directory(phase, full):
	for p in guests:
		var data = p.sets.data
		if data.size() != BOARD:
			return false
		for g in ROOMS.size():
			var offset = ROOMS[g] * RECORD
			var n = LEAD[g+1] - LEAD[g] if full else 1
			if data[offset] != phase or data[offset + 1] != n:
				return false
			if data.decode_u32(offset + 4) != guests[LEAD[g]].seat:
				return false
	return true


func rehearse():
	if not await until(admitted, "16 distinct seats receiving the full rooftop crowd", 9000):
		return
	divided = true
	if not await until(separated, "four local rosters after moving venues", 2500):
		return
	guests[0].instrument = 2
	guests[0].pattern = 85
	for g in ROOMS.size():
		guests[LEAD[g]].sets.action = 1
	if not await until(func(): return directory(1, false), "all see four invitations", 4000):
		return
	for g in ROOMS.size():
		for i in range(LEAD[g] + 1, LEAD[g+1]):
			guests[i].sets.action = 2
	if not await until(func(): return directory(1, true), "2, 3, 4 and 7 enrolled", 4000):
		return
	await until(perform, "four shared curtains with matching hosts and attendance", 28000)
	check(not waiting and not advanced_early,
		"six in tune waited for the seventh while three other bands reached part two")
	for g in ROOMS.size():
		check(voices[g] == 7, spots[LEAD[g]][0] + " replicated all three grooves to every local roster")
	if failures:
		return
	for i in range(1, guests.size()):
		guests[i].stop()
	guests[0].sets.action = 3
	await until(cleared, "remaining musician sees one visitor and no inherited jams", 4000)
	check(guests[0].instrument == 2 and guests[0].pattern == 85,
		"leaving restores the rooftop host's previous clarinet pattern")


func cleared():
	var p = guests[0]
	return p.count == 1 and p.roster.size() == 1 and p.sets.data.size() == BOARD \
		and p.sets.data.count(0) == BOARD


func perform():
	if guests.any(func(p): return p.sets.data.size() != BOARD):
		return false
	var release = true
	for g in ROOMS.size():
		var offset = ROOMS[g] * RECORD
		var count = LEAD[g+1] - LEAD[g]
		for i in range(LEAD[g], LEAD[g+1]):
			var p = guests[i]
			var d = p.sets.data
			if d[offset] != 2:
				release = false
				continue
			var part = d[offset + 3]
			if waiting and g == 3:
				if part != 1 or d[offset + 23] > 0:
					advanced_early = true
				if d[offset + 22] != count - 1:
					release = false
			elif part < 2:
				release = false
			p.instrument = d[offset + 20]
			p.pattern = 0 if waiting and i == 15 else d[offset + 21]
		var synced = replicated(g, offset, count)
		if synced:
			voices[g] |= 1 << (synced - 1)
	if waiting and release:
		print("SETS held until the other three bands changed grooves")
		waiting = false
	if not directory(3, true):
		return false
	for g in ROOMS.size():
		var offset = ROOMS[g] * RECORD
		for i in range(LEAD[g], LEAD[g+1]):
			var d = guests[i].sets.data
			if d[offset+3] != 3 or d[offset+22] != LEAD[g+1] - LEAD[g] or d[offset+23] != 16:
				return false
	return true


func replicated(g, offset, count):
	# Verify the actual notes on each listener's roster, not just server tallies.
	var part = guests[LEAD[g]].sets.data[offset + 3]
	for i in range(LEAD[g], LEAD[g+1]):
		var listener = guests[i]
		var data = listener.sets.data
		if data[offset] != 2 or data[offset+3] != part or data[offset+22] != count:
			return 0
		if listener.roster.size() != count:
			return 0
		for j in range(LEAD[g], LEAD[g+1]):
			var soloist = guests[j]
			var row = listener.roster.get(soloist.seat, [])
			if row.is_empty() or not row[5] or row[5] != soloist.pattern or row[8] != soloist.instrument:
				return 0
	return part


func save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_sets_floor",
		"scope": "One PC, 16 live TCP client profiles with scripted poses. No audio or rendering.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	file.close()
