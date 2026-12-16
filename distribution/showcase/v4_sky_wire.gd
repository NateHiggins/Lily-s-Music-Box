extends SceneTree
## Exercise the two live host transports on loopback, including invalid cues.
## These are scripted ENet peers, not independently rendered game processes.
const Table = preload("res://showcase/v4/evening.gd")
const Jam = preload("res://showcase/v4/plaza.gd")
const PAIR_PORT = 32468
const JAM_PORT = 32469
const INVALID = [-1, 256, 6656, 3.0]
const LOOK = [7, 4, 2, 0, 0]
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var sizes = {}
var moon = Table.new()
var sun = Table.new()
var host = Jam.new()
var band = [host]
var pose = ["street", Vector3.ZERO, 0., false, false, 0]


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	start.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	print("SKY WIRE ", label, " ", ok)
	if not ok:
		failures += 1
	return ok


func start():
	pair()
	moon.stop()
	sun.stop()
	jam()
	for member in band:
		member.stop()
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_sky_wire",
				"scope": "Local ENet sockets, scripted private pair and sixteen-seat hosted jam",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"payload_bytes": sizes,
				"checks": checks,
				"status": "FAIL" if failures else "PASS"
			},
			"  "
		)
	)
	file.close()
	quit(1 if failures else 0)


func pair_steps(frames = 35):
	for frame in frames:
		moon.step(.018, pose)
		sun.step(.018, pose)
		OS.delay_msec(2)


func pair():
	moon.save_path = ""
	sun.save_path = ""
	if not check(moon.start(Table.HOST, "", PAIR_PORT, "127.0.0.1") == OK, "Moon opens"):
		return
	moon.appearance = LOOK
	moon.minute = 1200.
	moon.sky_cue = 257
	if not check(
		sun.start(Table.GUEST, "127.0.0.1", PAIR_PORT, "*", moon.invite) == OK, "Sun joins"
	):
		return
	sun.minute = 888.
	sun.sky_cue = 3
	pair_steps(90)
	if not check(moon.connected and sun.packet_count > 0, "pair exchanged snapshots"):
		return
	check(
		sun.state.minute == 1200. and sun.state.sky_cue == 257 and moon.state == sun.state,
		"Sun follows Moon's held phenomenon instead of sending a local cue"
	)
	check(moon.street_age > 0. and absf(sun.street_age - moon.street_age) < .1,
		"street time agrees after a staggered start")
	sun.resting = true
	pair_steps()
	var frozen = moon.street_age
	var received = sun.packet_count
	moon.minute = 34245.
	moon.sky_cue = 6144
	pair_steps()
	check(
		(
			moon.trains.hold
			and sun.packet_count > received
			and moon.state == sun.state
			and sun.state.minute == 1200.
			and sun.state.sky_cue == 257
		),
		"guest pause holds date and cue together while packets continue"
	)
	check(moon.street_age == frozen and absf(sun.street_age - frozen) < .01,
		"guest pause holds live traffic and shift changes")
	sun.resting = false
	pair_steps()
	check(moon.street_age > frozen and absf(moon.street_age - sun.street_age) < .1,
		"guest resume keeps the route across a poster change")
	check(
		sun.state.minute == 34245. and sun.state.sky_cue == 6144,
		"resuming publishes the new poster and date"
	)
	moon.resting = true
	moon.minute = 245.
	moon.sky_cue = 3
	pair_steps()
	check(
		sun.away and sun.state.minute == 34245. and sun.state.sky_cue == 6144,
		"host pause holds the same poster and date"
	)
	check(absf(sun.street_age - moon.street_age) < .01, "host pause holds both street clocks")
	moon.resting = false
	pair_steps()
	check(sun.state.minute == 245. and sun.state.sky_cue == 3, "unforced stop after resume")
	moon.sky_cue = 0
	pair_steps()
	check(sun.state.sky_cue == 0 and sun.state.minute == 245., "same-minute release")
	var previous = moon.street_age
	sun.stop()
	pair_steps(80)
	if not check(not moon.connected, "host sees Sun leave"):
		return
	moon.minute = 443000.
	moon.sky_cue = 6144
	sun.start(Table.GUEST, "127.0.0.1", PAIR_PORT, "*", moon.invite)
	pair_steps(90)
	if not check(
		sun.connected and sun.state.sky_cue == 6144 and sun.state.minute == moon.minute,
		"new invitation supplies the current show without a new selection"
	):
		return
	check(sun.street_age > previous and absf(moon.street_age - sun.street_age) < .1,
		"rejoining picks up the host street without restarting the day")
	test_pair_envelope()
	moon.stop()
	pair_steps(540)
	check(not sun.connected and sun.state == Table.fresh_state(), "disconnect clears borrowed sky")
	sun.start(Table.SOLO)
	check(sun.state.sky_cue == 0, "no borrowed cue in a new solo household")
	check(sun.street_age == 0. and sun.state.street == 0. and not "street" in Table.HOME_KEYS,
		"street age is transient and leaves no guest household state")


# Deliver an invalid newer packet and a valid older one in order on the same
# reliable channel. The valid one can only land if the first left the sequence
# counter untouched. Stop normal ticks so a routine update cannot mask a fault.
func test_pair_envelope():
	var balls = PackedFloat32Array()
	balls.resize(23)
	balls.fill(0.)
	balls[0] = 1.
	var room = "a".repeat(32)
	var malformed = INVALID + [NAN, INF, -1., 315576001., 1, moon.state.street - .5]
	for index in malformed.size():
		var bad = malformed[index]
		var timing = index >= INVALID.size()
		var frame = moon.frame_id + 1
		moon.frame_id += 2
		var state = moon.state.duplicate(true)
		if timing:
			state.street = bad
		else:
			state.sky_cue = bad
		state.minute = 606.
		var data = [
			Table.VERSION,
			pose,
			state,
			frame + 1,
			moon.trains.service,
			room,
			false,
			moon.line.packet(),
			LOOK,
			balls
		]
		moon.send_packet(data, true)
		state.street = moon.state.street
		state.sky_cue = 257
		state.minute = 700. + frame
		data[3] = frame
		moon.send_packet(data, true)
		sizes.pair = var_to_bytes(data).size()
		for i in 70:
			moon.net.poll()
			sun.receive()
			if sun.newest == frame:
				break
			OS.delay_msec(2)
		check(
			(
				sun.newest == frame
				and sun.state.minute == state.minute
				and sun.state.sky_cue == 257
				and sun.partner_room == room
				and sun.doubles.incoming == balls
			),
			("reject invalid street age " if timing else "private pair rejects invalid host cue ")
			+ str(bad)
		)
	check(sizes.pair <= 1600, "full pool packet and room within the pair byte limit")


func jam_steps(frames = 125):
	for frame in frames:
		for i in band.size():
			var here = ["roof", Vector3(i, 0, 0), 0., false]
			band[i].step(.016, here, [i, 4, 2, 0, 0], 1900. if i == 0 else 45., i == 6)
		OS.delay_msec(3)


func jam():
	if not check(host.start(true, "", "", JAM_PORT, "127.0.0.1") == OK, "street jam opens"):
		return
	host.sky_cue = 257
	for target in [2, 16]:
		while band.size() < target:
			var visitor = Jam.new()
			if not check(
				visitor.start(false, "127.0.0.1", host.code, JAM_PORT) == OK,
				"jam connection " + str(band.size())
			):
				return
			band.append(visitor)
		jam_steps()
		if not check(host.roster.size() == target, "jam count " + str(target)):
			return
		for i in range(1, target):
			var peer = band[i]
			check(
				(
					peer.seat
					and peer.count == target
					and peer.roster == host.roster
					and peer.sky_cue == 257
					and peer.minute == 1900.
				),
				"jam sky at size %d visitor %d" % [target, i]
			)
	host.sky_cue = 6144
	jam_steps(50)
	for i in range(1, band.size()):
		check(
			band[i].sky_cue == 6144 and band[i].minute == 1900.,
			"same-minute poster at visitor " + str(i)
		)
	check(host.roster[band[6].seat][7], "paused visitor stays on jam clock")
	test_jam_envelope()
	host.stop()
	jam_steps(100)
	check(not band[1].seat and not band[1].sky_cue, "host closure clears guest cue")
	band[6].stop()
	check(not band[6].sky_cue, "stopping the jam clears borrowed weather")


func test_jam_envelope():
	var peer = band[1]
	var id = 0
	for candidate in host.peers:
		if host.peers[candidate].seat == peer.seat:
			id = candidate
			break
	if not check(id > 0, "first visitor has a host socket"):
		return
	var rows = Jam.pack_rows(host.roster)
	for bad in INVALID:
		var frame = host.seq + 1
		host.seq += 2
		var data = [frame + 1, rows, peer.seat, host.clock, 606., host.count, bad]
		host.send(id, var_to_bytes(data), true)
		data[0] = frame
		data[4] = 700. + frame
		data[6] = 3
		var payload = var_to_bytes(data)
		sizes.jam = payload.size()
		host.send(id, payload, true)
		for i in 70:
			host.net.poll()
			peer.receive()
			if peer.latest == frame:
				break
			OS.delay_msec(2)
		check(
			(
				peer.latest == frame
				and peer.minute == data[4]
				and peer.sky_cue == 3
				and peer.roster == host.roster
			),
			"jam rejects invalid host cue " + str(bad)
		)
	check(rows.size() == 448 and sizes.jam <= 768, "sixteen seats and cue within jam byte limit")
