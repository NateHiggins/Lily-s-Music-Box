extends SceneTree
## Controlled replies check paid seats and floor handoffs separately from
## the two-city test that drives the installed mechanical cabinet.
const Lift = preload("res://showcase/v4/lift_link.gd")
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


func _frame(role, phase, team = 4):
	var d = PackedByteArray()
	d.resize(38)
	d.encode_u32(0, 975)
	d[4] = phase
	d[5] = role
	d[7] = team
	d[8] = [0, 7, 12][team - 2] << 4
	d[9] = 32
	for i in 3:
		var p = 19 + i * 6
		d[p] = i * 2
		d[p + 1] = i * 2 + 1
		d[p + 3] = 18
		if phase == 3 and role in Lift.SEATS:
			d.encode_u16(p + 4, 401 + i)
	return d


func _link(role):
	var link = Lift.new()
	link._can_play = true
	link.join(role == 3)
	return link


func _prizes():
	for role in [1, 2, 3, 4, 5]:
		for count in [0, 1, 2, 3, 5, 6, 12]:
			for mask in [0, 3, 12, 15]:
				var link = _link(role)
				var d = _frame(role, 4 if count else 5)
				d[14] = count
				d[16] = mask
				receipts.clear()
				var valid = true
				for repeat in 2:
					_wire(link)
					valid = link.receive(d.duplicate()) and valid
					link.claim_tickets(_pay)
				var n = int(count >= 1) + int(count >= 3) + int(count >= 6)
				var earned = role != 3 and bool(mask & (1 << Lift.SEATS.find(role)))
				var expected = [["Run the Car", n]] if earned and n else []
				check(valid and receipts == expected, "seat %d, rides %d, helpers %d" % [
					role, count, mask])
		var ended = _link(role)
		var closed = _frame(role, 7)
		closed[14] = 9
		closed[16] = 15
		_wire(ended)
		receipts.clear()
		check(ended.receive(closed), "close early on disconnect")
		ended.claim_tickets(_pay)
		check(receipts.is_empty(), "no payout for a broken shift")


func _buttons():
	for n in [2, 3, 4]:
		for role in Lift.SEATS.slice(0, n) + [3]:
			var link = _link(role)
			var d = _frame(role, 3, n)
			_wire(link)
			check(link.receive(d.duplicate()), "start shift for %d" % n)
			for i in 8:
				var mine = i % n == Lift.SEATS.find(role)
				check(link.mine(i) == mine and link.can_send(i) == (mine and i in [0, 2, 4]),
					"control of floor %d, role %d of %d" % [i, role, n])
			check(not link.send_floor(8) and not link.send_floor(-1), "outside shaft")
			link.leave()
			check(not link.state and not link.can_send(0), "clear pending calls")
	var player = _link(1)
	var frame = _frame(1, 3, 2)
	_wire(player)
	check(player.receive(frame.duplicate()), "open two-player shift")
	check(player.send_floor(4) and not player.send_floor(4), "one press per rider")
	check(player.send_floor(2), "queue another passenger")
	var cmd = _wire(player)
	check(cmd[0] == 69 and cmd[1] == 4 and cmd.decode_u32(6) == (1 << 19 | 403 << 3 | 4),
		"seat one requests floor four")
	frame[11] = 5
	frame[34] = 0
	frame.encode_u16(29, 404)
	check(player.receive(frame.duplicate()) and not player.send_floor(4), "skip a booked stop")
	check(_wire(player)[1] == player.POLL, "discard a late request after the rider changes")
	frame[11] = 0
	frame[33] = 1
	frame.encode_u16(35, 405)
	check(player.receive(frame) and not player.can_send(5), "another operator sends the drop")
	for bad in [[7, 3], [9, 225], [10, 2], [11, 6], [12, 1], [16, 16], [18, 1],
			[19, 8], [20, 4], [21, 2], [22, 19], [25, 0], [35, 145], [37, 1]]:
		var link = _link(1)
		_wire(link)
		var data = _frame(1, 3)
		data[bad[0]] = bad[1]
		check(not link.receive(data), "bad field %d" % bad[0])


func run():
	_prizes()
	_buttons()
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"suite": "v4_lift_rules", "production_runtime": false,
		"scope": "Packaged lift reader, controlled calls, seat ownership, handoffs and tickets.",
		"source": {
			"probe": FileAccess.get_sha256(get_script().resource_path),
			"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
		},
		"checks": checks, "status": "FAIL" if failed else "PASS"
	}, "  "))
	receipt.close()
	quit(int(failed))
