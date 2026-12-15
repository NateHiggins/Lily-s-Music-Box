extends SceneTree
const Table = preload("res://showcase/v4/evening.gd")
var a = Table.new()
var b = Table.new()
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var pose = ["street", Vector3.ZERO, 0., false, false, 0]
var other = pose.duplicate()
var port = 32415


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	start.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	print("V4 ", label, " ", ok)
	if not ok:
		failures += 1


func pump(n = 30):
	for i in n:
		a.step(.018, pose)
		b.step(.018, other)
		OS.delay_msec(2)


func tap(player):
	player.action = true
	pump()


func spot(zone):
	pose[0] = zone
	other[0] = zone
	pump()


func chapter(index):
	check(a.state == b.state and a.state.chapter == index, "replicated chapter " + str(index))


func start():
	check(load("res://showcase/v4/world.gd").can_instantiate(), "v4 scene script")
	a.anchors = {"bottle": Vector3.ZERO, "till": Vector3.ONE}
	# Use distinct on-disk homes even though these two sockets share one process.
	b.save_path = "user://sun_evening.cfg"
	var personal = ConfigFile.new()
	personal.set_value("party", "chapter", 4)
	personal.set_value("party", "purse", 3)
	check(personal.save(b.save_path) == OK, "guest household fixture")
	var own_home = FileAccess.get_file_as_bytes(b.save_path)
	check(a.start(Table.HOST, "", port, "127.0.0.1") == OK, "private server")
	var wrong = "99999999" if a.invite != "99999999" else "11111111"
	b.start(Table.GUEST, "127.0.0.1", port, "*", wrong)
	pump(70)
	check(
		not a.connected and not b.connected and a.packet_count == 0 and b.packet_count == 0,
		"no positions before correct invitation"
	)
	b.stop()
	pump(20)
	var original = a.invite
	check(b.start(Table.GUEST, "127.0.0.1", port, "*", a.invite) == OK, "guest")
	pump(70)
	check(
		a.connected and b.connected and a.packet_count > 0 and b.packet_count > 0,
		"two ENet endpoints"
	)
	a.appearance = [7, 2, 3, 0, 0]
	b.appearance = [42, 3, 2, 1, 1]
	pump()
	check(b.partner_look == a.appearance and a.partner_look == b.appearance, "exchange looks")
	check(
		not Table.Closet.valid([9999, 1, 1, 1, 1]) and not Table.Closet.valid([1, -1, 0, 0, 0]),
		"invalid costumes"
	)
	pose[3] = true
	pump()
	check(b.players[0] == pose, "wave and pose")
	tap(b)
	chapter(0)
	spot("shop")
	tap(b)
	chapter(1)
	pose[1] = Vector3(5, 0, 0)
	tap(b)
	chapter(1)
	pose[1] = Vector3.ZERO
	pump()
	tap(b)
	check(a.state.owner == 0, "pass quart to host")
	tap(b)
	chapter(2)
	tap(a)
	chapter(3)
	check(b.state.purse == 5, "nickel paid once")
	b.send_packet(
		[
			Table.VERSION,
			other,
			2 * 16,
			b.frame_id - 4,
			-1,
			"",
			false,
			false,
			[],
			PackedFloat32Array()
		],
		true
	)
	pump()
	check(a.state.purse == 5 and a.state.chapter == 3, "ignore delayed delivery request")
	spot("arcade")
	tap(b)
	check(a.state.beat == 0, "reject wrong turn")
	for i in 6:
		tap(a if i % 2 == 0 else b)
	chapter(4)
	check(b.state.purse == 4, "shared arcade fare")
	b.stop()
	pump(65)
	check(not a.connected, "lost guest")
	check(a.invite != original, "rotate invitation on departure")
	check(
		a.packet_count == 0 and a.last_action[1] < 0. and a.players[1].is_empty(),
		"retire former visitor's traffic and actions"
	)
	var current = a.invite
	b.start(Table.GUEST, "127.0.0.1", port, "*", original)
	pump(70)
	check(
		not a.connected and not b.connected and a.packet_count == 0 and b.packet_count == 0,
		"old invitation cannot recover the table"
	)
	check(
		a.invite == current and a.state.purse == 4 and a.state.chapter == 4,
		"refused reconnect leaves invitation and checkpoint intact"
	)
	b.stop()
	pump(20)
	b.start(Table.GUEST, "127.0.0.1", port, "*", a.invite)
	pump(75)
	check(a.connected and b.connected and a.state == b.state, "guest returns")
	# Two independent walkers arrive at different times. Departing Sun
	# leaves Moon behind, then the local returns empty to pick Moon up.
	a.room = "H84"
	b.room = "N30"
	pose[0] = "room"
	other[0] = "room"
	pump()
	check(
		a.partner_room == "N30" and b.partner_room == "H84", "interiors have independent addresses"
	)
	other[0] = "street"
	other[1] = b.trains.stops[0] * Vector3(.5, 0, -1.97)
	b.trains.ticket = 0
	pump(55)
	check(a.trains.service[2] == 2, "guest can call without host")
	other[1] += Vector3(0, 0, -3)
	pump(30)
	check(a.trains.service[1] < 0., "walking away cancels a call")
	other[1] = b.trains.stops[0] * Vector3(.5, 0, -1.95)
	pump(235)
	check(a.trains.service[3] == 1 and b.trains.service[2] == 2, "independent guest departure")
	b.trains.ticket = -1
	other[0] = "car"
	pose[0] = "street"
	pose[1] = a.trains.stops[0] * Vector3(-.5, 0, -2.)
	a.trains.ticket = 0
	pump(1540)
	other[0] = "overlook"
	other[1] = b.trains.stops[1] * Vector3(4, 0, -4)
	pump(226)
	check(a.trains.service[3] == 2 and b.trains.service[2] == 0, "empty train for stranded host")
	pump(1670)
	check(
		a.trains.service[3] == 3 and b.trains.service[2] == 1, "next local picks up remaining rider"
	)
	a.trains.ticket = -1
	pose[0] = "car"
	pump(1500)
	check(a.trains.service[0] == 1 and b.trains.service[1] < 0., "both see same terminal")
	pose[1] = a.trains.stops[1] * Vector3(-.5, 0, -2.)
	other[1] = b.trains.stops[1] * Vector3(.5, 0, -2.)
	spot("overlook")
	a.trains.ticket = 1
	pump(59)
	b.trains.ticket = 1
	pump(160)
	check(a.trains.service[3] == 4 and b.trains.service[2] == 3, "both on same departure")
	a.resting = true
	var train_clock = a.trains.clock()
	pump(65)
	check(b.away and a.trains.clock() == train_clock, "host pause holds train")
	a.resting = false
	a.trains.ticket = -1
	b.trains.ticket = -1
	pose[1] = Vector3.ZERO
	other[1] = Vector3.ZERO
	spot("overlook")
	tap(b)
	chapter(5)
	tap(a)
	chapter(5)
	other[4] = true
	tap(b)
	chapter(6)
	spot("bar")
	tap(a)
	chapter(6)
	other[1] = Vector3(4, 0, 0)
	pump()
	check(b.state.beat == 0, "walking away declines dance")
	other[1] = Vector3.ZERO
	pump()
	a.action = true
	b.action = true
	pump()
	check(b.state.chapter == 7, "mutual dance invitation")
	other[0] = "performance"
	pump()
	check(a.state.chapter == 6 and b.state.beat == 0, "starting a live set cancels duet")
	spot("bar")
	tap(b)
	tap(a)
	b.resting = true
	pump()
	var held = a.state.time
	pump(565)
	check(a.connected and b.connected and held == a.state.time, "long guest pause keeps cue")
	b.resting = false
	pump(920)
	for id in Table.DREAM:
		tap(a if id == 0 else b)
	chapter(8)
	pose[5] = 6
	other[5] = 2
	pump()
	check(b.state.cases == 2, "both players must resolve cases")
	other[5] = 6
	pump()
	check(a.state.purse == 25 and b.state.cases == 6, "six cases")
	progress_pairs()
	test_lines()
	for i in 6:
		a.trail.sites.append(Vector3(10 + 10 * i, 0, 0))
	other[0] = "street"
	other[1] = a.trail.sites[0]
	pump(140)
	other[1].x += .6
	pump(130)
	check(a.state.visits == 0, "motion interrupts four seconds of quiet")
	pump(120)
	check(a.state.visits == 1 and b.state.visits == 1, "Sun wakes the shared clock")
	other[1] = a.trail.sites[2]
	pump(100)
	check(a.state.visits == 1, "wrong venue cannot trigger radio")
	for i in range(1, 6):
		var scout = pose if i % 2 else other
		scout[0] = Table.Trail.ZONE[i]
		scout[1] = a.trail.sites[i]
		pump(105)
		check(b.state.visits == (1 << (i + 1)) - 1, "shared discovery " + str(i))
	pose[1] = Vector3.ZERO
	other[1] = Vector3.ZERO
	a.anchors.box = Vector3.ZERO
	spot("orison")
	tap(b)
	check(b.state.stock == 0, "guest cannot spend host funds")
	for i in 7:
		tap(a)
	check(a.state.purse == 13 and b.state.stock == 6, "furnishings capped and synchronised")
	b.held = true
	b.trains.ticket = 1
	a.stop()
	pump(530)
	check(
		not b.connected and b.mode == Table.GUEST and b.packet_count == 0 and not b.held,
		"lost host clears controls before leaving via F4"
	)
	check(
		b.state == Table.fresh_state() and b.players[0].is_empty() and b.partner_look.is_empty(),
		"lost host takes their stock, purse, discoveries and pose with them"
	)
	check(
		not b.trains.available and b.trains.ticket == -1 and b.trains.service == [0, -1., 0, 0],
		"no borrowed timetable or ticket after disconnect"
	)
	check(FileAccess.get_file_as_bytes(b.save_path) == own_home, "guest file byte-for-byte intact")
	b.start(Table.SOLO)
	check(
		b.state.chapter == 4 and b.state.purse == 3 and not b.state.stock and not b.state.cases,
		"guest can reopen own earlier checkpoint"
	)
	b.stop()
	a.start(Table.SOLO)
	check(a.state.visits == 63 and a.state.echo[0] < 0., "restore six visits without stale sounds")
	check(
		a.state.chapter == 8 and a.state.purse == 13 and a.state.stock == 6,
		"private profile recovery"
	)
	spot("street")
	tap(a)
	check(a.state.chapter == 8, "ordinary F7 cannot reset a finished tour")
	a.replay = true
	tap(a)
	check(a.state.chapter == 0 and a.state.tour == 1, "intentional replay")
	spot("shop")
	tap(a)
	tap(a)
	check(a.state.chapter == 3, "solo delivery")
	a.stop()
	var out = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	out.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_table",
				"scope": "Local ENet peers, scripted positions",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "FAIL" if failures else "PASS"
			},
			"  "
		)
	)
	out.close()
	quit(failures)


# Returning partners can bring any two chapter counts into an already
# furnished household. Evaluate the cross-product through the same two peers.
func progress_pairs():
	a.room = ""
	b.room = ""
	spot("street")
	var paid = a.state.purse
	for moon in 7:
		for sun in 7:
			pose[5] = moon
			other[5] = sun
			pump(16)
			var first = mini(moon, sun)
			check(
				a.next_call() == first and b.next_call() == first
				and a.joint_call() == -1 and b.joint_call() == -1
				and a.can_replay() == (first == 6) and b.can_replay() == (first == 6)
				and a.state.cases == 6 and b.state.cases == 6
				and a.state.purse == paid and b.state.purse == paid,
				"guide without repayment Moon %d Sun %d" % [moon, sun]
			)


func test_lines():
	spot("orison")
	for i in 6:
		pose[5] = i
		other[5] = i
		a.room = "line" + str(i)
		b.room = "line" + str(i)
		pump()
		tap(a)
		check(a.line.ready == 1 and b.line.ready == 1, "needs both phones " + str(i))
		if i == 0:
			b.room = "line1"
			pump()
			check(a.line.id < 0, "step away cancels call")
			b.room = "line0"
			pump()
			tap(a)
		tap(b)
		pump(60)
		var main = a if i % 2 == 0 else b
		var support = b if main == a else a
		match i:
			0:
				tap(main)
				check(a.line.count == 0, "clock needs second player")
				support.held = true
				pump(10)
				for n in 3:
					tap(main)
					pump(24)
				support.held = false
				pump(9)
				check(a.line.progress > 0., "both released before interrupting delivery")
				for frame in 245:
					a.step(.018, pose)
				check(
					a.waiting_for_update() and not a.line.done, "stale release cannot finish Mina"
				)
				pump(235)
			1:
				for n in 2:
					tap(support)
					tap(main)
			2:
				main.held = true
				pump(68)
				support.held = true
				pump(25)
				main.held = false
				pump(58)
			3:
				for k in 130:
					if a.line.dial > .39 and a.line.dial < .6:
						break
					pump(1)
				tap(main)
				support.held = true
				pump(130)
			4:
				for n in 3:
					for k in 220:
						if a.line.dial > .39 and a.line.dial < .61:
							break
						pump(1)
					support.held = true
					pump(8)
					for k in 130:
						if a.line.progress > .64:
							break
						pump(1)
					tap(main)
					support.held = false
					pump(10)
			5:
				tap(a)
				pump(40)
				check(not a.line.done and a.line.count == 0, "unpaired shutter expires")
				a.action = true
				b.action = true
				pump()
		main.held = false
		support.held = false
		pump(10)
		check(a.line.done and b.line.done and a.line.lead == i % 2, "paired dream " + str(i))
		a.room = "answered"
		pump()
		check(b.line.done, "wait for guest reply handoff " + str(i))
		b.room = "answered"
		pump()
		check(a.line.id == -1 and not b.line.done, "clear after both replies " + str(i))
	pose[5] = 6
	other[5] = 0
	a.room = "line0"
	b.room = ""
	pump()
	tap(a)
	check(a.state.chapter == 8 and a.state.tour == 0, "Moon waits for a newer guest")
	a.replay = true
	tap(a)
	check(a.state.chapter == 8, "no replay over a partner who still needs a call")
	b.room = "line0"
	pump()
	tap(a)
	tap(b)
	check(
		a.line.lead == 1 and a.state.purse == 25,
		"experienced Moon helps Sun without duplicate reward"
	)
	b.resting = true
	pump()
	var before = a.line.packet()
	pump(80)
	check(before == a.line.packet(), "partner pause holds paired dream")
	b.stop()
	pump(70)
	check(a.line.id < 0 and not a.connected, "lost partner releases the line")
	b.start(Table.GUEST, "127.0.0.1", port, "*", a.invite)
	b.room = "line0"
	pump(75)
	check(a.connected and b.line.ready == 0, "reconnect needs fresh consent")
	pose[5] = 1
	other[5] = 6
	a.room = "line1"
	b.room = "line1"
	pump()
	tap(b)
	tap(a)
	check(a.line.id == 1 and b.line.lead == 0, "experienced Sun can help Moon")
	a.room = ""
	b.room = ""
	pose[5] = 6
	other[5] = 6
	pump()
