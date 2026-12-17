extends "v4_club_memory.gd"
## Walk two Open House clients up to the lift. Use only calls visible on
## the glass. A late spectator sees the same riders but cannot send the car.
const MODE = 5
const CAR = Vector3(15.62, 0., 55.38)
const TITLE = "Run the Car"
var counters = []


func printing():
	stats = {"calls": [], "payouts": [], "travel": [0., 0.], "doors": [false, false, false]}
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(
		await until(func(): return a.lift_enabled and b.lift_enabled, 5.),
		"both players negotiated Run the Car"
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
			await _approach_lift(city)
	if not failures:
		await together("lift-glass")
		await _open_shift()
	if not failures:
		await _join_watcher()
	if not failures:
		await _work_shift()
	if process_frame.is_connected(_poll_watcher):
		process_frame.disconnect(_poll_watcher)
		observer.stop()
	if not failures:
		await _private_shift()
	if failures:
		print("LIFT FAILED ", a.lift.state, " ", b.lift.state, " ", a.message, b.message)
		await together("lift-failed")


func _approach_lift(city):
	var hall = city.parked_bar.post.resident_hall
	var counter = hall.counter
	counters.append(counter)
	locate(city, hall, Vector3(14., .06, 56.46))
	verify(await until(func(): return city.district() == "arcade", 6.), "enter arcade")
	verify(hall.MARKS[MODE].is_equal_approx(CAR), "Run the Car on the east side")
	if failures:
		return
	await reach(city, hall, Vector2(14., CAR.z + (.18 if city == demo else -.18)))
	look_from(city, hall.to_global(CAR + Vector3.UP * 1.31))
	verify(
		await until(func(): return hall.target == MODE and hall._aim() == MODE, 3.),
		"face the real lift"
	)
	if failures:
		return
	if city == demo:
		await shot("lift-aisle")
	await tap(city.get_viewport(), KEY_E)
	verify(
		counter.mode == MODE and counter.controls.visible and city.gloves.gesture == "cabinet",
		"hands at the lift"
	)
	verify(
		counter.club_game(MODE) == city.stand.jam.lift and counter.solo_credit.is_valid(),
		"club table and a separate practice credit"
	)
	counter.tickets_won.connect(func(machine, amount): practice_prizes.append([machine, amount]))


func _open_shift():
	var first = a.lift
	var second = b.lift
	for size in [3, 4, 2]:
		await tap(root, KEY_TAB)
		verify(first.requested == size and second.requested == 2, "Tab picks %d seats" % size)
	for size in [3, 4, 2]:
		await _click(JOY_BUTTON_LEFT_SHOULDER)
		verify(second.requested == size and first.requested == 2, "LB picks %d seats" % size)
	var short_team = FileAccess.file_exists(folder + "/short-team")
	if short_team:
		await tap(root, KEY_TAB)
		await tap(root, KEY_TAB)
		verify(first.requested == 4, "ask for four before the closing bell")
	var advertised = 0x41 if short_team else 0x21
	await tap(root, KEY_F9)
	verify(
		await until(func(): return first.phase == 1 and first.role == 1, 3.),
		"F9 opens a shared shift"
	)
	verify(
		await until(func(): return b.lift_opening == advertised, 3.),
		"Run the Car lists the right number of seats"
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
	await together("lift-lobby")
	verify(second.generation == original and first.phase == 1, "same shift still waiting")
	await _click(JOY_BUTTON_Y)
	var free = func(): return not second.active() and not first.audience and first.phase == 1
	verify(await until(free, 3.), "watcher leaves the invitation open")
	await _click(JOY_BUTTON_X)
	if short_team:
		var together_waiting = func(): return first.filled == 2 and second.filled == 2 and first.phase == 1 and second.phase == 1
		verify(await until(together_waiting, 3.), "two players waiting for four")
		verify(first.lobby().contains("Start in") and second.lobby().contains("Start in"), "both players see the bell time")
		await together("lift-short-team")
	verify(
		await until(func(): return first.phase == 2 and second.phase == 2, 94. if short_team else 3.),
		"both players reach countdown"
	)
	verify(first.team == 2 and second.team == 2, "both clients use two controls")
	verify(
		(
			first.role == 1 and second.role == 2
			and first.generation == original and second.generation == original
		),
		"two drivers get their own controls"
	)
	verify(
		await until(func(): return not a.lift_opening and not b.lift_opening, 2.),
		"full table leaves the Open House board"
	)
	verify(_cash() == wallets, "no charge to join or watch")
	verify(
		await until(func(): return first.phase == 3 and second.phase == 3, 6.),
		"the first riders call the lift"
	)


func _poll_watcher():
	if observer.net:
		observer.lift.at_glass = true
		observer.step(
			demo.get_process_delta_time(), ["arcade", perch, -PI * .5, false], [1, 1, 1, 1, 1], 0.
		)


func _join_watcher():
	observer = Witness.new()
	observer.award_tickets = func(machine, amount): spectator_prizes.append([machine, amount])
	perch = demo.player.global_position + Vector3(-.18, 0., -.18)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	observer.open_house = a.open_house
	verify(observer.connect_club("127.0.0.1", code) == OK, "late watcher connects")
	process_frame.connect(_poll_watcher)
	var third = observer.lift
	verify(
		await until(func(): return observer.lift_enabled and third._can_play, 6.),
		"watcher approaches the same machine"
	)
	if failures:
		return
	third.join(true)
	var watching = func():
		return third.role == 3 and a.lift.audience == 1 and b.lift.audience == 1
	verify(await until(watching, 3.), "late spectator sees the live game")
	verify(
		(
			third.generation == a.lift.generation and observer.coins == 4
			and third.phase == 3 and third.state.riders.size() == 3
		),
		"watcher sees all three riders for free"
	)
	for level in 8:
		verify(not third.can_send(level), "watcher cannot call floor %d" % level)
	for rider in third.state.riders:
		verify(rider.id == 0, "watchers see no dispatch tokens")


func _screens():
	return [a.lift, b.lift, observer.lift]


func _click_floor(who, level):
	var machine = counters[who].machines[1]
	var camera = counters[who].player.camera
	var at = Vector2(82, 96 + 51 * (7 - level))
	var pixel = camera.unproject_position(machine.target_point(at))
	var view = root if who == 0 else panel
	verify(
		view.get_visible_rect().has_point(pixel) and machine.pointer(camera, pixel).distance_to(at) < 2.,
		"mouse hits floor %d on the cabinet" % level
	)
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pixel
		event.pressed = down
		view.push_input(event, true)
		await process_frame


func _inspect_lift():
	var links = _screens()
	for i in links.size():
		var link = links[i]
		if link.phase != 3:
			continue
		if link.state.doors:
			stats.doors[i] = true
		if i == 2:
			continue
		# Both the lift and its counterweight must move on the physical cabinet.
		var machine = counters[i].machines[1]
		if not machine.club_face or not machine.club_face.running() or not machine.game:
			continue
		var car = machine.linkage.Car.front()
		var weight = machine.linkage.Weight.front()
		if not car.is_visible_in_tree() or not weight.is_visible_in_tree():
			continue
		var expected = .051 * (machine.game.at - 1.)
		if absf(car.position.y - expected) < .001 and absf(weight.position.y + expected) < .001:
			stats.travel[i] = maxf(stats.travel[i], absf(expected))


func _ready_group(done, onboard):
	var current = a.lift.state
	for link in _screens():
		var board = link.state
		if link.phase != 3 or board.delivered != done or board.stops or board.riders.size() != 3:
			return false
		for i in 3:
			var rider = board.riders[i]
			if (rider.aboard != onboard or rider.from != current.riders[i].from
					or rider.to != current.riders[i].to):
				return false
	return true


func _test_controls():
	# With three riders and two drivers at least one can move between
	# two lit buttons. Test the wrong driver's click before sending one.
	var seats = [[], []]
	for rider in a.lift.state.riders:
		seats[rider.from % 2].append(rider.from)
		verify(rider.from % 2 != rider.to % 2, "each rider needs both drivers")
	var who = 0 if seats[0].size() > 1 else 1
	var link = _screens()[who]
	var start = link.cursor
	verify(link.can_send(start), "a lit pickup starts selected")
	if failures:
		return
	await _button(who, 2)
	verify(link.cursor != start and link.cursor in seats[who], "up picks another lit floor")
	await _button(who, 3)
	verify(link.cursor == start, "down returns to the first floor")
	await _click_floor(1 - who, start)
	var latest = [a.latest, b.latest]
	var polled = func(): return a.latest >= latest[0] + 2 and b.latest >= latest[1] + 2
	verify(
		await until(polled, 2.) and _ready_group(0, false),
		"clicking the partner's floor does not send the lift"
	)


func _sent(who, level, token):
	# On a nearby stop a player might see the open doors before the
	# next poll. In that case the same rider's old request is gone.
	var board = _screens()[who].state
	if board.is_empty():
		return false
	if level in board.stops:
		return true
	for rider in board.riders:
		if rider.id == token:
			return false
	return true


func _dispatch(level, token, mouse):
	var who = level % 2
	var link = _screens()[who]
	verify(
		link.can_send(level) and not _screens()[1 - who].can_send(level),
		"only driver %d can send the car to %d" % [who + 1, level]
	)
	if failures:
		return
	if mouse:
		await _click_floor(who, level)
	else:
		for step in 3:
			if link.cursor == level:
				break
			await _button(who, 2)
		verify(link.cursor == level, "dial selects %d" % level)
		if failures:
			return
		await _button(who, 4)
	var control = "mouse" if mouse else ("pad" if who else "keyboard")
	stats.calls.append([who + 1, level, control])
	verify(
		await until(func(): return _sent(who, level, token), 2.),
		"%s sends the car to %d" % [control, level]
	)


func _sweep(done, onboard, mouse):
	# Take the nearest end of the bank first and go in order from there.
	# Both players see three pickups, then three calls from inside the car.
	var board = a.lift.state
	var floors = []
	var tokens = {}
	for rider in board.riders:
		var level = rider.to if onboard else rider.from
		floors.append(level)
		tokens[level] = rider.id
	floors.sort()
	if board.at - floors.front() > floors.back() - board.at:
		floors.reverse()
	for level in floors:
		await _dispatch(level, tokens[level], mouse)
		if failures:
			return
	if done == 0:
		await together("lift-drop" if onboard else "lift-pickup")
	var rides = done + (3 if onboard else 0)
	var stopped = func(): return _ready_group(rides, not onboard)
	verify(
		await until(stopped, 14.),
		"three views agree after %s" % ("drop-off" if onboard else "pickup")
	)
	verify(_tickets() == ticket_start, "no tickets before the bell")


func _same_result():
	for link in _screens():
		if (link.phase != 4 or link.state.delivered != 6 or link.state.helped != 3
				or link.state.gave_up != a.lift.state.gave_up or link.audience != 1):
			return false
	return true


func _work_shift():
	verify(_ready_group(0, false), "three views of the same passengers")
	if failures:
		return
	await _test_controls()
	if failures:
		return
	process_frame.connect(_inspect_lift)
	for group in 2:
		for onboard in [false, true]:
			if not failures:
				await _sweep(group * 3, onboard, group == 1 and not onboard)
	process_frame.disconnect(_inspect_lift)
	if failures:
		return
	verify(stats.doors == [true, true, true], "all three see the doors open")
	verify(stats.travel.min() > .05, "both cabinets move the lift and weight in opposite directions")
	verify(
		await until(func(): return a.lift.state.get("gave_up", 0) > 0 or a.lift.phase != 3, 20.),
		"unanswered callers take the stairs or the shift ends"
	)
	if a.lift.phase == 3:
		verify(_tickets() == ticket_start, "unanswered calls cannot cash out a shift")
		await shot("lift-stairs")
	verify(await until(_same_result, 78.), "all three see six rides and two helpers at the bell")
	if failures:
		return
	stats["delivered"] = a.lift.state.delivered
	stats["stairs"] = a.lift.state.gave_up
	var received = [a.latest, b.latest, observer.latest]
	_check_tickets()
	await together("lift-tickets")
	for city in [demo, sun]:
		var receipt = city.midway_prizes.notice
		verify(receipt.visible and "+3 tickets" in receipt.text, "show the three-ticket receipt")
	var repeated = func():
		return (
			a.latest >= received[0] + 2
			and b.latest >= received[1] + 2
			and observer.latest >= received[2] + 2
		)
	verify(
		await until(repeated, 2.) and _same_result(),
		"all three clients received repeat results"
	)
	_check_tickets()
	verify(
		spectator_prizes.is_empty() and practice_prizes.is_empty(),
		"no spectator prize or second local award"
	)
	verify(_cash() == wallets and observer.coins == 4, "no pennies used on a team shift")
	print("LIFT ", stats)


func _check_tickets():
	var saved = []
	for city in [demo, sun]:
		var book = city.midway_prizes.bank.get_script().new()
		book.restore(city.book.file.get_basename() + "_tickets.cfg")
		verify(book.can_save and book.best.get(TITLE, 0) == 3, "saved Run the Car score tier")
		saved.append(book.balance)
	stats.payouts.append({"live": _tickets(), "disk": saved})
	verify(saved == [3, 3] and _tickets() == saved, "each player earns three tickets exactly once")


func _private_shift():
	await tap(root, KEY_F9)
	await _click(JOY_BUTTON_X)
	verify(not a.lift.active() and not b.lift.active(), "F9 and X leave the game")
	await _click(JOY_BUTTON_B)
	verify(counters[1].mode < 0 and _cash() == wallets, "B returns the partner to the aisle")
	await tap(root, KEY_ENTER)
	var local = counters[0].machines[1]
	verify(
		(
			counters[0].lift_solo and not a.lift.active() and not local.club_face
			and local.phase == local.PLAY and local.choice == 3 and local.game.at == 1
		),
		"Enter opens a fresh solo shift"
	)
	var purse = [wallets[0] - 1, wallets[1], wallets[2], wallets[3]]
	verify(_cash() == purse, "one penny for one local practice credit")
	if failures:
		return
	await tap(root, KEY_UP)
	await tap(root, KEY_ENTER)
	verify(local.game.target == 2 and local.dial == 2, "local dial sends the lift to 2")
	await shot("lift-practice")
	await tap(root, KEY_ESCAPE)
	verify(
		counters[0].mode < 0 and local.phase == local.CARD and not a.lift.at_glass,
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
				"suite": "v4_club_lift",
				"scope": "Two rendered cities, staged entry, live calls, one TCP watcher.",
				"source": source,
				"metrics": stats,
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
