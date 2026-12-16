extends SceneTree
## No staging inside the four full matches. A small deterministic player
## watches the same ring, lanes and health bars, then emits button masks.
const Match = preload("res://showcase/relevo_match.gd")
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var runs = []
var failures = 0


func _initialize():
	if folder.is_empty():
		quit(9)
		return
	run.call_deferred()


func verify(ok, claim):
	if not ok:
		failures += 1
	checks.append({"passed": bool(ok), "claim": claim})
	print("SHOWCASE CHECK ", claim, " ", ok)


func run():
	test_baton()
	test_hits()
	test_score()
	for seats in [1, 2, 3, 4]:
		campaign(seats)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_relevo_rules",
		"scope": "Fixed-step combat replay. No render, network or live controls.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path),
			"rules": FileAccess.get_sha256("res://showcase/relevo_match.gd")},
		"metrics": runs, "checks": checks, "status": "PASS" if not failures else "FAIL"
	}
	receipt.store_string(JSON.stringify(result, "  "))
	receipt.close()
	quit(failures)


func test_baton():
	var game = Match.new()
	game.begin(1)
	var solo = game.s.heroes[0]
	var absent = game.s.heroes[1].duplicate(true)
	for i in 10:
		game.step([2, 2, 2, 2], 1)
	verify(game.s.heroes[1] == absent and solo.x > 200, "inactive controls stay empty")
	game.step([0, 0, 2, 0], 5)
	var relief = game.s.heroes[2]
	verify(game.s.mask == 5 and relief.x > 224, "third chair joins a running solo round")
	relief.hp = 27
	game.step([0, 0, 0, 0], 1)
	var held = relief.duplicate(true)
	for i in 30:
		game.step([0, 0, 32, 0], 1)
	verify(held == relief, "vacant chair cannot act")
	game.step([0, 0, 0, 0], 5)
	verify(relief.hp == 27 and relief.safe > 0, "rejoining keeps wounds and safe arrival")
	# A staged rescue isolates the one-second hold and shared life economy.
	relief.hp = 0
	relief.down = 1
	relief.pose = "down"
	relief.x = solo.x
	relief.y = solo.y
	solo.safe = 60
	for i in 29:
		game.step([16, 0, 0, 0], 5)
	verify(not relief.hp and relief.rescue == 29, "short rescue still in progress")
	game.step([16, 0, 0, 0], 5)
	verify(relief.hp > 0 and game.s.rescues == 1 and game.s.lives == 3,
		"ally revives without spending a tag")
	var backup = Match.new()
	backup.s = bytes_to_var(var_to_bytes(game.s))
	var same = true
	for frame in 380:
		var input = [18, 16, 17, 16]
		var mask = [5, 13, 15, 8, 13][frame / 76]
		game.step(input, mask)
		backup.step(input, mask)
		if game.s != backup.s:
			same = false
			break
	verify(same, "snapshot round trip reproduces every tick through four changes of crew")


func test_hits():
	for id in 4:
		var game = Match.new()
		game.begin(1 << id)
		var h = game.s.heroes[id]
		var rival = game.s.foes[0]
		h.meter = 100
		rival.x = h.x + 88
		rival.y = h.y
		game.step([64, 64, 64, 64], 1 << id)
		verify(h.pose == "special" and not h.meter and "special" in game.s.events,
			h.kind + " spends a full meter")
		for i in 18:
			game.step([0, 0, 0, 0], 1 << id)
		verify(rival.hp < rival.max_hp, h.kind + " signature makes contact")
	var test = Match.new()
	test.begin(1)
	test.step([32, 0, 0, 0], 1)
	for i in 8:
		test.step([16, 0, 0, 0], 1)
	verify(test.s.heroes[0].pose == "dive" and test.s.heroes[0].z > 0,
		"jump then strike starts the diving attack")
	for i in 4800:
		if test.s.phase != "play":
			break
		test.step([0, 0, 0, 0], 1)
	verify(test.s.phase == "lost" and not test.s.lives, "idle player runs out of tags")
	var tick = test.s.tick
	test.step([16, 0, 0, 0], 1)
	verify(test.s.tick == tick, "no extra clock on loss")


func steer(dx, dy):
	var key = 0
	if absi(dx) > 6:
		key |= 2 if dx > 0 else 1
	if absi(dy) > 5:
		key |= 8 if dy > 0 else 4
	return key


func pilot(h, s):
	if not h.hp:
		return 0
	for mate in s.heroes:
		if mate.hp or not (s.mask & (1 << mate.id)):
			continue
		if absi(mate.x - h.x) < 54 and absi(mate.y - h.y) < 29:
			return 16
		return steer(mate.x - h.x, mate.y - h.y)
	if s.go:
		for item in s.drops:
			if item.x > h.x and item.kind == "food" and h.hp < h.max_hp:
				return steer(item.x - h.x + 15, item.y - h.y)
		return steer(240, 410 + h.id * 16 - h.y)
	return fight(h, s)


func fight(h, s):
	var best
	var d = 9999
	for f in s.foes:
		var dist = absi(h.x - f.x) + 2 * absi(h.y - f.y)
		if f.hp and dist < d:
			best = f
			d = dist
	if not best:
		return 0
	var dx = best.x - h.x
	var dy = best.y - h.y
	if h.meter == 100 and absi(dx) < 106 and absi(dy) < 51:
		return 64 | steer(dx, 0)
	if best.pose == "charge" and best.wait <= 6 and h.pose == "idle":
		return 32
	if absi(dx) <= 80 and absi(dy) <= 33:
		return 16
	return steer(dx, dy)


func campaign(seats):
	var game = Match.new()
	var mask = (1 << seats) - 1
	game.begin(mask)
	var s = game.s
	var events = {}
	var stats = {"seats": seats, "waves": [], "peak_bytes": 0}
	var boss = false
	var scroll = 0.
	var monotone = true
	for frame in Match.LIMIT:
		if s.phase != "play":
			break
		if s.wave == stats.waves.size():
			stats.waves.append(s.tick)
		if s.tick % 30 == 0:
			stats.peak_bytes = maxi(stats.peak_bytes, var_to_bytes(s).size())
		for f in s.foes:
			if f.kind == "boss":
				boss = true
		var inputs = [0, 0, 0, 0]
		for i in seats:
			inputs[i] = pilot(s.heroes[i], s)
		game.step(inputs, mask)
		if s.camera < scroll or s.camera - scroll > 10.:
			monotone = false
		scroll = s.camera
		for event in s.events:
			events[event] = events.get(event, 0) + 1
	stats.merge({"ticks": s.tick, "phase": s.phase, "score": s.score,
		"tags": s.lives, "rescues": s.rescues, "events": events})
	runs.append(stats)
	print("RELEVO ", stats)
	var prefix = "%dP " % seats
	verify(monotone and s.camera == 17640., prefix + "continuous scroll across all 15 rings")
	verify(stats.waves.size() == 15 and s.zone == 2 and boss and s.boss_stage == 2,
		prefix + "all three districts and both boss reinforcements")
	verify(s.phase == "won" and s.foes.is_empty() and s.score > 0,
		prefix + "full campaign victory by controls")
	verify("special" in events and "hit" in events and "coin" in events and "ko" in events,
		prefix + "pickups, contacts and signature attacks")


func test_score():
	var sound = preload("res://showcase/relevo_audio.gd").new()
	root.add_child(sound)
	verify(sound._bank.is_empty() and sound._voices.is_empty(), "silent unloaded cabinet")
	var s = {"tick": 0, "phase": "play", "zone": 0, "wave": 0, "go": false,
		"events": ["bell", "jump", "hit", "hurt", "ko", "special", "coin"]}
	sound.play_tick(s)
	var count = sound._voices.size()
	var busy = 0
	for player in sound._voices:
		if player.playing:
			busy += 1
	verify(busy == count and count >= 10, "band and contact voices start together")
	sound.play_tick(s)
	verify(sound._voices.size() == count, "replayed tick does not double sound")
	sound.duck(true)
	sound._process(.3)
	verify(sound._volume < -20., "paused cabinet ducks")
	sound.quiet()
	for p in sound._voices:
		if p.playing:
			verify(false, "voice still playing after exit")
			break
	verify(not sound.is_processing() and sound._tick < 0, "idle cabinet stops")
	# Stop the notes after every attack to test the complete arrangement
	# without queuing a whole concert in this single headless frame.
	s.events.clear()
	for tick in range(0, 16 * 48, 3):
		s.tick = tick
		sound.play_tick(s)
		for voice in sound._voices:
			voice.stop()
	var waveforms = {}
	for key in sound._bank:
		var sample = sound._bank[key]
		var data = sample.data
		var peak = 0
		for i in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		waveforms[key] = [data.size(), peak]
		verify(peak > 1000 and peak < 32767 and data.decode_s16(data.size() - 2) == 0,
			"finite audible sample with clean tail " + key)
	print("RELEVO instruments and contacts ", waveforms)
	verify(sound._bank.size() == 16, "all instruments and seven contacts used")
	sound.quiet()
	sound.free()
