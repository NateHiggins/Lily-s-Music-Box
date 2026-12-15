extends SceneTree
const Jam = preload("res://showcase/v4/plaza.gd")
const Express = preload("res://showcase/v4/express.gd")
var band = [Jam.new()]
var checks = []
var failures = 0
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var port = 32421
var home = ["street", Vector3.ZERO, 0., false]
var zones = {}


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	start.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	print("JAM ", label, " ", ok)
	if not ok:
		failures += 1


func pump(frames = 75):
	for frame in frames:
		for i in band.size():
			var p = home.duplicate()
			p[0] = zones.get(i, "street")
			p[1] = Vector3(i, 0, 0)
			band[i].step(.016, p, [i, 4, 2, 0, 0], 235., i == 6)
		OS.delay_msec(3)


func add(code):
	var guest = Jam.new()
	band.append(guest)
	guest.start(false, "127.0.0.1", code, port)
	return guest


func start():
	check(load("res://showcase/v4/world.gd").can_instantiate(), "game scene")
	var host = band[0]
	check(host.start(true, "", "", port, "127.0.0.1") == OK, "local host")
	var bad = add("00000000" if host.code != "00000000" else "11111111")
	pump()
	check(not bad.seat and host.roster.size() == 1, "wrong invitation")
	band.pop_back().stop()
	for n in [8, 16]:
		while band.size() < n:
			var guest = add(host.code)
			guest.dancing = true
			guest.pattern = band.size() - 1
			guest.instrument = (band.size() - 1) % 4
		pump(145)
		check(host.roster.size() == n, "host count " + str(n))
		for i in n:
			var peer = band[i]
			check(
				(
					peer.seat
					and peer.roster == host.roster
					and peer.count == n
					and absf(peer.clock - host.clock) < .2
					and peer.minute == 235.
				),
				"score and wardrobe " + str(n) + " seat " + str(i)
			)
	if failures:
		print(
			"JAM diagnostic ",
			band[6].seat,
			" roster ",
			band[6].roster.size(),
			" count ",
			band[6].count,
			" time ",
			band[6].clock - host.clock
		)
		quit(1)
		return
	check(host.roster[band[7].seat][8] == 3, "host receives guest drum bank")
	var bad_voice = host.here.duplicate()
	bad_voice[8] = 4
	check(not Jam.valid(bad_voice), "no unknown instrument")
	check(Jam.pack_rows(host.roster).size() == 448, "sixteen fit a single datagram")
	var extra = add(host.code)
	pump(95)
	check(
		not extra.seat and host.roster.size() == 16 and band[5].count == 16,
		"seventeenth seat stays closed"
	)
	band.pop_back().stop()
	check(host.nearby(["street", Vector3(75, 0, 0)]).is_empty(), "outside visibility radius")
	var quiet = host.roster[band[6].seat]
	check(quiet[7] and not quiet[6] and quiet[5] == 6, "pause retains pattern")
	zones[1] = "room"
	zones[2] = "arcade"
	pump()
	check(
		band[1].roster.is_empty() and host.roster[band[1].seat][1] == Vector3.ZERO,
		"private interior"
	)
	check(band[2].roster.size() == 1 and band[3].roster.size() == 14, "separate venues")
	var old = host.code
	var gone = band[7].seat
	host.remove(gone)
	pump()
	check(
		not host.roster.has(gone) and not band[7].seat and not band[4].roster.has(gone),
		"dismissal clears seat"
	)
	check(host.code != old, "dismissal rotates invitation")
	band[7].stop()
	band[7].start(false, "127.0.0.1", old, port)
	pump()
	check(not band[7].seat and host.roster.size() == 15, "dismissed code rejected")
	band[7].start(false, "127.0.0.1", host.code, port)
	zones.clear()
	pump(145)
	check(band[7].seat > 16 and band[7].roster.size() == 16, "new membership after rejoin")
	var timetable = Express.new()
	timetable.time = Express.STOP + .2
	check(timetable.prompt().ends_with("72 s"), "missed train means a full round trip")
	timetable.side = 1
	check(timetable.prompt().ends_with("36 s"), "opposite platform gets the next departure")
	timetable.ticket = 1
	timetable.time = 72. + Express.LEG + Express.STOP - 2.7
	check(timetable.prompt().begins_with("Boarding in 3 s"), "countdown on later journeys")
	var positions = []
	for member in band:
		positions.append(Express.spot(member.seat))
	var nearest = INF
	for i in positions.size():
		for j in i:
			nearest = minf(nearest, positions[i].distance_to(positions[j]))
	check(nearest > .8, "sixteen distinct standing places after reconnect")
	zones[0] = "car"
	zones[1] = "car"
	zones[2] = "overlook"
	pump()
	check(
		band[1].roster.size() == 2 and band[1].roster.has(1) and band[2].roster.size() == 1,
		"car separate from station"
	)
	var wrong = quiet.duplicate()
	wrong[5] = 256
	check(not Jam.valid(wrong), "reject corrupt pattern")
	host.stop()
	pump(90)
	check(band[5].roster.is_empty() and not band[5].seat, "host shutdown")
	for member in band:
		member.stop()
	var out = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	out.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_plaza",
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
