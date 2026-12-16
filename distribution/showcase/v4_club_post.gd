extends "v4_club_memory.gd"
## Reuse the two-city Open House login and keyboard, gamepad and spectator
## helpers. Only the test reads the answers ahead of time to plan its moves.
const SORTER = 6
const POSTMAN = Vector3(12.38, 0., 41.12)
const TITLE = "The Postmaster’s Trial"
var letters
var units = []
var counters = []


func printing():
	stats = {"tray": [], "payouts": []}
	# The standalone probe compiles before the campaign autoload exists.
	# Use the production class once both game scenes are running.
	letters = load("res://scripts/minigames/dead_letters.gd").new()
	verify(letters.load_deck(), "load the real resident directory")
	units = letters.units()
	units.append(letters.DEAD)
	verify(units.size() == 25 and letters.letters.size() >= 8, "twenty-five boxes and a full tray")
	if failures or not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(
		await until(func(): return a.post_enabled and b.post_enabled, 5.),
		"both players negotiated Postmaster"
	)
	verify(a.seat != b.seat and a.confirmed_id != b.confirmed_id, "two club accounts")
	var first = demo.midway_prizes.bank
	var second = sun.midway_prizes.bank
	verify(
		first.path != second.path and first.can_save and second.can_save,
		"ticket books are separate and writable"
	)
	wallets = _cash()
	ticket_start = _tickets()
	verify(wallets[0] > 0 and ticket_start == [0, 0], "practice penny and empty ticket books")
	for city in [demo, sun]:
		if not failures:
			await _approach_post(city)
	if not failures:
		await together("post-glass")
		await _open_tray()
	if not failures:
		await _join_watcher()
	if not failures:
		await _sort_mail()
	if process_frame.is_connected(_poll_watcher):
		process_frame.disconnect(_poll_watcher)
		observer.stop()
	if not failures:
		await _private_tray()
	if failures:
		print("POST FAILED ", a.post_sort.state, " ", b.post_sort.state, " ", a.message, b.message)
		await together("post-failed")


func _approach_post(city):
	var hall = city.parked_bar.post.resident_hall
	var counter = hall.counter
	counters.append(counter)
	locate(city, hall, Vector3(14., .06, 42.24))
	verify(await until(func(): return city.district() == "arcade", 6.), "enter arcade")
	verify(hall.MARKS[SORTER].is_equal_approx(POSTMAN), "Postmaster on the west side")
	if failures:
		return
	await reach(city, hall, Vector2(13.85, POSTMAN.z + (.18 if city == demo else -.18)))
	look_from(city, hall.to_global(POSTMAN + Vector3.UP * 1.31))
	verify(
		await until(func(): return hall.target == SORTER and hall._aim() == SORTER, 3.),
		"face the real Postmaster"
	)
	if failures:
		return
	if city == demo:
		await shot("post-aisle")
	await tap(city.get_viewport(), KEY_E)
	verify(
		counter.mode == SORTER and counter.controls.visible and city.gloves.gesture == "cabinet",
		"hands at the Postmaster"
	)
	verify(
		counter.club_game(SORTER) == city.stand.jam.post_sort and counter.solo_credit.is_valid(),
		"club table and a separate practice credit"
	)
	counter.tickets_won.connect(func(machine, amount): practice_prizes.append([machine, amount]))


func _open_tray():
	var first = a.post_sort
	var second = b.post_sort
	for size in [3, 4, 2]:
		await tap(root, KEY_TAB)
		verify(first.requested == size and second.requested == 2, "Tab picks %d seats" % size)
	for size in [3, 4, 2]:
		await _click(JOY_BUTTON_LEFT_SHOULDER)
		verify(second.requested == size and first.requested == 2, "LB picks %d seats" % size)
	await tap(root, KEY_F9)
	verify(
		await until(func(): return first.phase == 1 and first.role == 1, 3.),
		"F9 opens a shared tray"
	)
	verify(
		await until(func(): return b.post_opening == 0x21, 3.),
		"one free Postmaster seat on the Open House board"
	)
	if failures:
		return
	var original = first.generation
	await _click(JOY_BUTTON_Y)
	verify(
		await until(func(): return second.role == 3 and first.audience == 1, 3.),
		"Y watches instead of filling a seat"
	)
	if failures:
		return
	await together("post-lobby")
	verify(second.generation == original and first.phase == 1, "same tray still waiting")
	await _click(JOY_BUTTON_Y)
	var free = func(): return not second.active() and not first.audience and first.phase == 1
	verify(await until(free, 3.), "watcher leaves the invitation open")
	await _click(JOY_BUTTON_X)
	verify(
		await until(func(): return first.phase == 2 and second.phase == 2, 3.),
		"X accepts the invitation"
	)
	verify(
		(
			first.role == 1 and second.role == 2
			and first.generation == original and second.generation == original
		),
		"both sorters have their own seat"
	)
	verify(
		await until(func(): return not a.post_opening and not b.post_opening, 2.),
		"full table leaves the Open House board"
	)
	verify(_cash() == wallets, "no charge to join or watch")
	verify(
		await until(func(): return first.phase == 3 and second.phase == 3, 6.),
		"the first letter arrives"
	)


func _poll_watcher():
	if observer.net:
		observer.post_sort.at_glass = true
		observer.step(
			demo.get_process_delta_time(), ["arcade", perch, PI * .5, false], [1, 1, 1, 1, 1], 0.
		)


func _join_watcher():
	observer = Witness.new()
	observer.award_tickets = func(machine, amount): spectator_prizes.append([machine, amount])
	perch = demo.player.global_position + Vector3(.14, 0., -.18)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	observer.open_house = a.open_house
	verify(observer.connect_club("127.0.0.1", code) == OK, "late watcher connects")
	process_frame.connect(_poll_watcher)
	var third = observer.post_sort
	verify(
		await until(func(): return observer.post_enabled and third._can_play, 6.),
		"watcher approaches the same machine"
	)
	if failures:
		return
	third.join(true)
	var watching = func():
		return third.role == 3 and a.post_sort.audience == 1 and b.post_sort.audience == 1
	verify(await until(watching, 3.), "late spectator sees the live game")
	verify(
		(
			third.generation == a.post_sort.generation and observer.coins == 4
			and not third.can_point() and not third.my_turn()
		),
		"watchers cannot stamp or hint"
	)


func _screens():
	return [a.post_sort, b.post_sort, observer.post_sort]


func _equal_mail(phase, sent, right, mark):
	var current = a.post_sort.state
	if current.is_empty():
		return false
	for link in _screens():
		var board = link.state
		if (
			link.phase != phase or board.is_empty() or board.sent != sent
			or board.right != right or board.mark != mark
		):
			return false
		for key in ["letter", "answer", "seat", "token", "cursor", "hints"]:
			if board[key] != current[key]:
				return false
	return true


func _choose_box(who, index):
	var link = _screens()[who]
	var dx = index % 5 - link.cursor % 5
	var dy = floori(index / 5.) - floori(link.cursor / 5.)
	for step in absi(dx):
		await _button(who, 0 if dx < 0 else 1)
	for step in absi(dy):
		await _button(who, 2 if dy < 0 else 3)
	verify(link.cursor == index, "player %d points at box %s" % [who + 1, units[index]])


func _click_box(who, index):
	var machine = counters[who].machines[2]
	var camera = counters[who].player.camera
	var at = Vector2(88 + 136 * (index % 5), 192 + 54 * floori(index / 5.))
	var pixel = camera.unproject_position(machine.target_point(at))
	var view = root if who == 0 else panel
	verify(
		view.get_visible_rect().has_point(pixel) and machine.pointer(camera, pixel).distance_to(at) < 2.,
		"mouse hits physical box %s" % units[index]
	)
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pixel
		event.pressed = down
		view.push_input(event, true)
		await process_frame


func _hint(who, answer, sent, right):
	var helper = 1 - who
	var link = _screens()[helper]
	var start = a.post_sort.state.cursor
	if answer == link.cursor:
		await _button(helper, 0 if answer % 5 else 1)
	if sent in [0, 3]:
		await _click_box(helper, answer)
	else:
		await _choose_box(helper, answer)
	var seen = func():
		return (
			_equal_mail(3, sent, right, 0)
			and a.post_sort.state.hints[helper] == answer and a.post_sort.state.cursor == start
		)
	verify(await until(seen, 2.), "helper marks the box without moving the sorting hand")
	if sent == 0 and not failures:
		await _button(helper, 4)
		await together("post-help")
		verify(seen.call(), "helper A cannot send a letter")


func _sort_letter(sent, right):
	var who = sent % 2
	var board = a.post_sort.state
	var letter = board.letter
	verify(
		(
			board.token == sent + 1 and board.seat == who and board.answer == -1
			and letter in range(letters.letters.size()) and letter not in stats.tray
			and board.hints.max() == -1 and _tickets() == ticket_start
		),
		"fresh letter %d with no hints, answer or payment" % (sent + 1)
	)
	verify(
		(
			_screens()[who].my_turn() and not _screens()[1 - who].my_turn()
			and _screens()[1 - who].can_point() and not observer.post_sort.can_point()
		),
		"seat %d sorts and the partner helps" % (who + 1)
	)
	if failures:
		return right
	stats.tray.append(letter)
	var answer = units.find(letters.letters[letter].answer)
	verify(answer >= 0, "the envelope belongs to a real box")
	if failures:
		return right
	await _hint(who, answer, sent, right)
	if failures:
		return right
	# Make each player miss once. Eight deliveries and six right should pay two.
	var correct = sent not in [1, 6]
	var pick = answer if correct else (answer + 1) % 25
	if sent == 2:
		await _click_box(who, pick)
	else:
		await _choose_box(who, pick)
		var pointed = func():
			return _equal_mail(3, sent, right, 0) and a.post_sort.state.cursor == pick
		verify(await until(pointed, 2.), "the sorter's pointer is shared before delivery")
		if failures:
			return right
		await _button(who, 4)
	var score = right + int(correct)
	var marked = func():
		return (
			_equal_mail(3, sent + 1, score, 1 if correct else 2)
			and a.post_sort.state.answer == answer and a.post_sort.state.cursor == pick
			and a.post_sort.state.letter == letter
		)
	verify(await until(marked, 1.5), "all three see box %s and %d right" % [units[answer], score])
	if failures:
		return score
	verify(
		await until(func(): return _stamping(correct), .65),
		"both clerks tip their heads and press the stamp"
	)
	if sent in [0, 1]:
		await shot("post-right" if correct else "post-correction")
		await _button(who, 4)
		await _button(1 - who, 4)
		verify(marked.call(), "extra taps during the stamp do not file another letter")
	return score


func _stamping(correct):
	for counter in counters:
		var stamp = counter.machines[2]
		if stamp.club_face != counter._post_deck or stamp.correct != correct or stamp.stroke <= 0.:
			return false
		# Read the mesh transforms, not just the animation timer. The clerk
		# tips one way for a hit and the other way for a miss.
		var head = stamp.linkage.Head.front()
		var press = stamp.linkage.Stamp.front()
		if not head.is_visible_in_tree() or not press.is_visible_in_tree():
			return false
		if press.transform.basis.x.y <= .02:
			return false
		if head.transform.basis.x.y * (1. if correct else -1.) <= .005:
			return false
	return true


func _sort_mail():
	var right = 0
	for sent in 8:
		var ready = func(): return _equal_mail(3, sent, right, 0)
		verify(await until(ready, 4.), "both players and the watcher see the next letter")
		if failures:
			return
		right = await _sort_letter(sent, right)
		if failures:
			return
	verify(
		await until(func(): return _equal_mail(4, 8, 6, 0), 4.),
		"six correct deliveries and two corrections"
	)
	if failures:
		return
	var received = [a.latest, b.latest, observer.latest]
	_check_tickets()
	await together("post-tickets")
	for city in [demo, sun]:
		var receipt = city.midway_prizes.notice
		verify(receipt.visible and "+2 tickets" in receipt.text, "show the two-ticket receipt")
	var repeated = func():
		return (
			a.latest >= received[0] + 2
			and b.latest >= received[1] + 2
			and observer.latest >= received[2] + 2
		)
	verify(
		await until(repeated, 2.) and _equal_mail(4, 8, 6, 0),
		"all three clients received repeat results"
	)
	_check_tickets()
	verify(
		spectator_prizes.is_empty() and practice_prizes.is_empty(),
		"no spectator prize or second local award"
	)
	verify(_cash() == wallets and observer.coins == 4, "no pennies used on a team tray")
	print("POST ", stats)


func _check_tickets():
	var saved = []
	for city in [demo, sun]:
		var book = city.midway_prizes.bank.get_script().new()
		book.restore(city.book.file.get_basename() + "_tickets.cfg")
		verify(book.can_save and book.best.get(TITLE, 0) == 2, "saved Postmaster score tier")
		saved.append(book.balance)
	stats.payouts.append({"live": _tickets(), "disk": saved})
	verify(saved == [2, 2] and _tickets() == saved, "each player earns two tickets exactly once")


func _private_tray():
	await tap(root, KEY_F9)
	await _click(JOY_BUTTON_X)
	verify(not a.post_sort.active() and not b.post_sort.active(), "F9 and X leave the game")
	await _click(JOY_BUTTON_B)
	verify(counters[1].mode < 0 and _cash() == wallets, "B returns the partner to the aisle")
	await tap(root, KEY_ENTER)
	var local = counters[0].machines[2]
	verify(
		(
			counters[0].post_solo and not a.post_sort.active() and not local.club_face
			and local.phase == local.PLAY and local.choice == 4 and local.game.at == 0
		),
		"Enter opens a fresh private tray"
	)
	var purse = [wallets[0] - 1, wallets[1], wallets[2], wallets[3]]
	verify(_cash() == purse, "one penny for one local practice credit")
	if failures:
		return
	await tap(root, KEY_RIGHT)
	await tap(root, KEY_ENTER)
	verify(local.game.at == 1 and local.dial == 1, "local arrow keys and stamp still work")
	await shot("post-practice")
	await tap(root, KEY_ESCAPE)
	verify(
		counters[0].mode < 0 and local.phase == local.CARD and not a.post_sort.at_glass,
		"Escape restores attract mode"
	)
	verify(_cash() == purse and practice_prizes.is_empty(), "early exit earns nothing extra")
	_check_tickets()
	stats["practice"] = _cash()


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for helper in ["v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel", "v4_club_memory"]:
		source[helper] = FileAccess.get_sha256(folder + "/" + helper + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_club_post",
				"scope": "Two rendered cities, staged entry, known answers, one TCP watcher.",
				"source": source,
				"metrics": stats,
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
