extends SceneTree
## A live Open House at capacity. The client sends the same stick and
## button calls as each deck. Loading a world is not required for this probe.
const PLACES = [41.685, 30.085, 36.755, 40.425]
var people = []
var tables = [[], [], [], []]
var checks = []
var errors = 0
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var wins = [false, false, false]
var taps = {}
var last = 0
var clock = -1
var reached = 0
var together = 0


func check(ok, claim):
	print("SHOWCASE CHECK ", claim, " ", ok)
	checks.append({"passed": bool(ok), "claim": claim})
	if not ok:
		errors += 1


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func run():
	var client = load("res://showcase/v4/club.gd")
	for n in 16:
		var peer = client.new()
		peer.open_house = true
		peer.key_file = "user://visitor_%02d.key" % n
		people.append(peer)
		var which = n % 4
		var desk = peer.cabinets[which]
		desk.at_glass = true
		tables[which].append(desk)
		check(peer.connect_club("127.0.0.1", "") == OK, "seat %d" % n)
		await process_frame
	last = Time.get_ticks_msec()
	var deadline = last + 38000
	while last < deadline:
		await process_frame
		var now = Time.get_ticks_msec()
		var dt = (now - last) * .001
		last = now
		for n in 16:
			var peer = people[n]
			var spot = Vector3(14., .05, PLACES[n % 4])
			peer.step(dt, ["arcade", spot, 0., false], [1, 1, 1, 1, 1], 0.)
		if people.any(func(p): return p.message != ""):
			break
		if reached < 4:
			ring_in()
		else:
			perform()
			if wins.all(func(won): return won) and together >= 120:
				break
	finale()


func ring_in():
	if not people.all(func(p): return p.seat and p.social.size() and p.social[4] == 16):
		return
	for i in 4:
		var link = tables[i][reached]
		if not link.active() and link._can_play:
			link.requested = 4
			link.join(false)
	for i in 4:
		if tables[i][reached].role != [1, 2, 4, 5][reached]:
			return
	if reached == 0:
		var observer = people[4].social.slice(0, 4)
		if observer.count(65) != 4:
			return
		check(true, "four live openings visible on one board")
	reached += 1


func once(tag, condition):
	if not condition or taps.has(tag):
		return false
	taps[tag] = true
	return true


func perform():
	var wyrms = tables[0]
	var head = wyrms[0]
	if head.phase == 3:
		if once("slam", wyrms[3].phase == 3):
			wyrms[3].act(Vector2i.ZERO, true)
		if once("shift", head.tick >= 4):
			wyrms[2].act(Vector2i.UP, false)
		if once("down", head.tick >= 12):
			head.act(Vector2i.DOWN, false)
		if once("turn", head.tick >= 13):
			wyrms[1].act(Vector2i.LEFT, false)
	var crowd = tables[2]
	if crowd[0].phase == 3:
		var live = crowd[0].state
		for item in live.obstacles:
			if item.hit or item.passed:
				continue
			var actor = crowd[[1, 2, 4, 5].find(item.role)]
			if once("jump%d" % live.cleared, (item.x - 148.) / live.speed < .47):
				actor.jump()
			break
	play_paper()
	for i in 3:
		if tables[i].all(func(game): return game.phase == 4 and game.paid):
			wins[i] = true
	var players = tables[3]
	for player in players:
		player.buttons(18)
	if not together and players.all(func(game): return game.frames.size() >= 120):
		together = 120
		for player in players:
			check(player.frames.slice(0, 120) == players[0].frames.slice(0, 120),
				"identical combat history")
		check(players[0].frames[100] == [18, 18, 18, 18], "four concurrent combos")


func play_paper():
	var players = tables[1]
	if not players.all(func(game): return game.phase == 3):
		return
	if clock < 0:
		clock = last
		players[0].flip(true)
		players[1].flip(true)
		players[2].pull(true)
	if once("serve", last > clock + 850):
		players[2].pull(false)
	if once("release", last > clock + 10850):
		players[0].flip(false)
		players[3].nudge(true)
	if once("return", last > clock + 11280):
		players[0].flip(true)


func finale():
	check(reached == 4, "16 open seats on four machines")
	check(together == 120, "four-way bout")
	for i in 3:
		check(wins[i], ["wyrm", "paper", "midway"][i] + " paid four winners")
	for p in people:
		print("HOUSE ", p.seat, " ", p.coins, " ", p.message)
		p.stop()
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_open_floor",
		"scope": "16 independent club sockets and game clients. Scripted poses on one PC.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "status": "PASS" if not errors else "FAIL"
	}, "  "))
	file.close()
	quit(errors)
