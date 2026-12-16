extends SceneTree
## Test the released mail reader with controlled packets. Actual deliveries
## and payments are exercised separately in v4_club_post.
const Mail = preload("res://showcase/v4/post_link.gd")
const Glass = preload("res://showcase/v4/post_glass.gd")
var checks = []
var receipts = []
var failed = false
var folder = OS.get_environment("ORISON_SHOWCASE_QA")


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func check(valid, label):
	checks.append({"passed": valid, "claim": label})
	if not valid:
		print("FAILED ", label)
		failed = true


func _pay(title, amount):
	receipts.append([title, amount])


func _wire(link):
	var command = PackedByteArray()
	command.resize(10)
	link.request(PackedByteArray([0, 0, 0, 0]), command)
	return command


func _frame(role, phase):
	var d = PackedByteArray()
	d.resize(21)
	d.encode_u32(0, 975)
	d[4] = phase
	d[5] = role
	d[7] = 4
	d[8] = 12 << 4
	return d


func _link(role):
	var link = Mail.new()
	link._can_play = true
	link.join(role == 3)
	return link


func _prizes():
	for role in [1, 2, 3, 4, 5]:
		for right in 9:
			var link = _link(role)
			var d = _frame(role, 4 if right >= 4 else 5)
			d[9] = 3
			d[10] = 8
			d[11] = right
			receipts.clear()
			var valid = true
			for repeat in 2:
				_wire(link)
				valid = link.receive(d.duplicate()) and valid
				link.claim_tickets(_pay)
			var count = 0 if role == 3 else int(right >= 4) + int(right >= 6) + int(right == 8)
			var expected = [["The Postmaster’s Trial", count]] if count else []
			check(valid and receipts == expected, "role %d, %d right pays %d once" % [
				role, right, count])
			d[10] = 7
			check(not link.receive(d), "no final receipt for a partial tray")


func _hints():
	var data = _frame(1, 3)
	data[12] = 23
	data[16] = 1
	for role in [1, 2, 3, 4, 5]:
		var link = _link(role)
		var copy = data.duplicate()
		copy[5] = role
		_wire(link)
		check(link.receive(copy), "player or watcher sees the same envelope")
		link.point(24)
		check(link.send_letter() == (role == 1), "only P1 stamps the first letter")
		var cmd = _wire(link)
		var action = 5 if role == 1 else (3 if role == 3 else 4)
		var word = 0 if role == 3 else (1 << 16) | (1 << 5) | 24
		check(cmd[0] == 68 and cmd[1] == action and cmd.decode_u32(6) == word,
			"letter, serial and DEAD box on the wire")
		copy = data.duplicate()
		copy[5] = role
		copy[10] = 1
		copy[14] = 25
		copy[15] = 2
		copy[20] = 25
		check(link.receive(copy) and not link.can_point() and not link.send_letter(),
			"stamp holds the result without queuing input")
		link.leave()
		check(not link.state and not link.cursor and not link.tick, "leaving clears the tray")
	for field in [[9, 4], [10, 9], [11, 1], [12, 0], [12, 24], [13, 25], [14, 3],
			[15, 2], [16, 2], [17, 1], [18, 26]]:
		var link = _link(1)
		_wire(link)
		var wrong = data.duplicate()
		wrong[field[0]] = field[1]
		check(not link.receive(wrong), "reject corrupted field %d" % field[0])


func run():
	var deck = JSON.parse_string(FileAccess.get_file_as_string("res://data/dead_letters.json"))
	check(deck.letters.size() == Mail.LETTERS, "solo and team deck size")
	var bins = deck.boxes.map(func(box): return box.unit)
	bins.append("dead")
	check(bins.size() == Mail.BOXES, "twenty-four doors and DEAD")
	for i in bins.size():
		var target = Vector2(88 + 136 * (i % 5), 192 + 54 * floori(i / 5.))
		check(Glass.cell(target) == i, "click on the brass slot for %s" % bins[i])
	for row in deck.letters:
		check(row.answer in bins and not str(row.to).is_empty(), "address " + str(row.to))
	_prizes()
	_hints()
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"suite": "v4_post_rules", "production_runtime": false,
		"scope": "Packaged deck, 25 box targets, controlled club replies and ticket callbacks.",
		"source": {
			"probe": FileAccess.get_sha256(get_script().resource_path),
			"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
		},
		"checks": checks, "status": "FAIL" if failed else "PASS"
	}, "  "))
	receipt.close()
	quit(int(failed))
