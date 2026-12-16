extends "v4_walk.gd"
## A fresh packaged solo profile. Enter through the aisle. Use real cabinet
## controls, shortened clocks and staged end positions, never issue tickets
## from the probe. Hushbreakers uses its mounted pack, staged scoring hits
## and a timeout through its own referee. Shared games and spending are
## separate suites. Visiting games use the two Last Tram cards in a
## temporary test mount, leaving this month's installed machines alone.

var hall
var counter
var bank
var payouts = []
var earned = 0
var claimed = 0


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 810.), "city ready")
	if not failures:
		await press(KEY_1)
		demo._finish_roof(false)
		await create_timer(8.).timeout
		demo.street_scene.house.next_practice = 99999.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		demo.errands.pennies = 12
		hall = demo.parked_bar.post.resident_hall
		counter = hall.counter
		bank = demo.midway_prizes.bank
		counter.tickets_won.connect(_record)
		verify(demo.table.mode == Table.SOLO and not bank.balance, "fresh solo book")
	for test in [_post, _lift, _pairs, _stack, _pinball, _runner, _finale, _organ, _visitors]:
		if failures:
			break
		await test.call()
	if not failures:
		verify(claimed == 15 and earned == 38 and _unchanged(), "15 awards, 38 tickets")
	if not failures:
		_receipt_limits()
	_finish()


func _record(machine, amount):
	payouts.append([machine, amount])


func _enter(slot):
	verify(slot >= 0 and slot < hall.MARKS.size(), "installed slot %d" % slot)
	if failures:
		return false
	var mark = hall.MARKS[slot]
	await place(hall, Vector3(14., .06, mark.z), mark + Vector3.UP * 1.31)
	verify(await until(func(): return hall.target == slot and hall._aim() == slot, 4.),
		"face " + hall.TITLES[slot])
	if failures:
		return false
	await press(KEY_E)
	verify(counter.mode == slot and _unchanged(), "no tickets for entry")
	return not failures


func _leave():
	await press(KEY_ESCAPE)
	verify(counter.mode < 0 and _unchanged(), "exit pays nothing")


func _unchanged():
	return payouts.size() == claimed and bank.balance == earned


func _key(code, down = true):
	var e = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	counter.handle(e)


func _tap(code):
	_key(code)
	_key(code, false)


func _win(machine, amount):
	earned += amount
	claimed += 1
	await process_frame
	await process_frame
	verify(_unchanged() and payouts.back() == [machine, amount], machine + " single award")
	verify(bank.best.get(machine, 0) >= amount, machine + " saved in the ticket book")
	verify(("%d ticket" % amount) in counter.guide.text, machine + " visible at the glass")
	print("TICKET ", payouts, " balance ", bank.balance, " guide ", counter.guide.text)
	for i in 4:
		counter._refresh()
	await process_frame
	verify(_unchanged(), machine + " result can redraw")


func _file_tray(m):
	for i in m.game.tray.size():
		var target = m.bins.find(m.game.current().answer)
		for step in posmod(target - m.dial, m.bins.size()):
			_tap(KEY_RIGHT)
		_tap(KEY_ENTER)
	verify(m.phase == m.BELL and m.game.filed == 8, "all eight letters filed correctly")


# Keep the 38-ticket playthrough intact. Use separate disposable books for
# the last available ticket, a full book and a book that cannot be written.
func _receipt_limits():
	var kiosk = demo.midway_prizes
	var capped = bank.get_script().new()
	capped.restore(folder + "/ticket_limit.cfg")
	capped.balance = capped.LIMIT - 1
	kiosk.bank = capped
	counter.open(counter.MOTH + 2)
	var m = counter.machines[2]
	for i in 3:
		if i == 2:
			kiosk.bank = bank.get_script().new()  # can_save defaults to false
		_tap(KEY_ENTER)
		_file_tray(m)
		counter._refresh()
		if i == 0:
			var saved = bank.get_script().new()
			saved.restore(capped.path)
			verify(saved.balance == capped.LIMIT and m.earned_tickets == 1
				and "You won 1 ticket" in counter.guide.text
				and "+1 ticket" in kiosk.notice.text, "partial award agrees on disk and glass")
		else:
			var message = "Ticket book full" if i == 1 else "Could not save tickets"
			verify(m.earned_tickets == 0 and "You won" not in counter.guide.text
				and message in kiosk.notice.text, message + " shows no receipt")
	counter.close()
	kiosk.bank = bank
	verify(bank.balance == earned, "limit checks leave personal book alone")


func _post():
	if not await _enter(counter.MOTH + 2):
		return
	var m = counter.machines[2]
	_tap(KEY_ENTER)
	_file_tray(m)
	await _win(m.TITLES[4], 3)
	await shot("ticket-post")
	paused = true
	await process_frame
	paused = false
	await process_frame
	verify(_unchanged(), "pause and resume cannot reprint tickets")
	_tap(KEY_TAB)
	_tap(KEY_ENTER)
	_file_tray(m)
	verify(m.hotseat.passing() and _unchanged(), "two hands share one award")
	_tap(KEY_ENTER)
	m.left = .001
	m._process(.02)
	verify(m.hotseat.complete(), "idle second hand closes the cup")
	await _win(m.TITLES[4], 3)
	await shot("ticket-cup")
	for i in 2:
		_tap(KEY_ENTER)
		m.left = .001
		m._process(.02)
	verify(m.hotseat.complete() and _unchanged(), "idle rematch has no old score")
	await _leave()


func _lift():
	if not await _enter(counter.MOTH + 1):
		return
	var m = counter.machines[1]
	_tap(KEY_ENTER)
	m.game.delivered = 3
	m.left = .001
	m._process(.02)
	await _win(m.TITLES[3], 2)
	_tap(KEY_ENTER)
	m.game.delivered = 6
	verify(m.phase == m.PLAY, "abandon a scoring run before the bell")
	await _leave()


func _pairs():
	if not await _enter(counter.MOTH):
		return
	var m = counter.machines[0]
	await _tilt_games(m)
	if failures:
		return
	for i in posmod(2 - m.choice, 3):
		_tap(KEY_E)
	_tap(KEY_ENTER)
	verify(m.choice == 2 and m.phase == m.PLAY, "matching cards selected")
	if failures:
		return
	for face in 8:
		for i in m.game.deck.size():
			if m.game.deck[i] != face:
				continue
			for move in posmod(i - m.game.cursor, 16):
				_tap(KEY_RIGHT)
			_tap(KEY_ENTER)
	m._process(.02)
	verify(m.game.matched == 8 and m.game.moves == 8, "perfect matching game")
	await _win(m.TITLES[2], 3)
	await _leave()


func _tilt_games(m):
	# The last roll of a slow maze run, then a fast print. The real
	# collision and magnet checks still have to end each round.
	for i in posmod(-m.choice, 3):
		_tap(KEY_E)
	_tap(KEY_ENTER)
	var maze = m.game
	verify(m.choice == 0 and m.phase == m.PLAY, "maze open")
	if failures:
		return
	var exit = maze._cell_centre(maze.exit_c, maze.exit_r)
	maze.ball.x = exit.x - .25
	maze.ball.y = exit.y
	m.left = 45.
	_tap(KEY_RIGHT)
	m._process(.02)
	verify(m.phase == m.BELL and maze.state == maze.State.WON, "ball in the goal")
	await _win(m.TITLES[0], 2)
	_tap(KEY_E)
	_tap(KEY_ENTER)
	verify(m.choice == 1 and m.phase == m.PLAY, "print open")
	if failures:
		return
	var prints = []
	m.print_solved.connect(func(id): prints.append(id), CONNECT_ONE_SHOT)
	for piece in m.game.shards:
		piece.off = Vector2(.25, 0.)
	_tap(KEY_LEFT)
	m._process(.02)
	verify(m.phase == m.BELL and m.game.locked_count() == 12, "twelve pieces snapped in")
	verify(prints == [m.last_print], "solved print still reaches the gallery")
	await _win(m.TITLES[1], 3)
	await shot("ticket-print")


func _stack():
	if not await _enter(counter.WYRM):
		return
	# Same two pellets but only the second player actually steers.
	for steer in [false, true]:
		_tap(KEY_SPACE)
		if steer:
			_tap(KEY_UP)
		var board = counter.board
		var direction = Vector2i.UP if steer else Vector2i.RIGHT
		for i in 2:
			board.pellet = board.wyrm[0] + direction
			counter._process(counter.Timing.STEP)
		board.piece.clear()
		board.pellet = Vector2i(-1, -1)
		for step in 32:
			if counter.running:
				counter._process(counter.Timing.STEP)
		verify(not counter.running and counter.score == 2, "two pellets and a crash")
		if not steer:
			verify(_unchanged(), "straight idle drift pays nothing")
	await _win("Wyrm Stack", 1)
	await _leave()


func _pinball():
	if not await _enter(counter.paper_slot()):
		return
	var m = counter.machines[counter.mode - counter.MOTH]
	for flip in [false, true]:
		_tap(KEY_SPACE)
		m.waiting = false
		m.balls = 1
		m.points = 1100
		if flip:
			m.ball = m.HINGES[0].lerp(m._tip(0), .7) + Vector2.UP * 12.
			m.speed = Vector2.DOWN * 150.
			_key(KEY_LEFT)
			m._step()
			_key(KEY_LEFT, false)
			verify(m.speed.y < 0., "moving flipper sends the ball up")
		m.ball = Vector2(330, 535)
		m._step()
		verify(m.phase == m.BELL, "last ball drains")
		if not flip:
			verify(_unchanged(), "passive points do not pay")
	await _win("Paper Jam", 2)
	await shot("ticket-pinball")
	await _leave()


func _runner():
	if not await _enter(counter.midway_slot()):
		return
	var m = counter.machines[counter.mode - counter.MOTH]
	_tap(KEY_SPACE)
	m.track.cleared = 6
	m.track.tickets = 1
	m.track.obstacles[0].x = m.Track.RUNNER
	m._process(.05)
	verify(m.phase == m.BELL, "last drum ends a six-jump run")
	await _win("Lily’s Midway", 2)
	# A club miss costs a try, never a ticket. Exercise the real board and guide.
	var link = load("res://showcase/v4/midway_link.gd").new()
	link._can_play = true
	link.join(false)
	link.phase = 5
	link.role = 1
	m.notice = link.deck._cue(m, {"phase": 5})
	verify("Out of tries" in link.deck.guide(link, false) and m.notice == "OUT OF TRIES",
		"relay loss names tries in guide and banner")
	var labelled = false
	for part in m.box.get_children():
		if part.has_method("_relay_rail"):
			part._relay_rail(m.track)
			labelled = "TRIES  0" in part.pieces.score.text
	verify(labelled and _unchanged(), "relay rail shows remaining tries separately from tickets")
	await _leave()


func _finale():
	if not await _enter(counter.relevo_mode):
		return
	var m = counter.machines[counter.mode - counter.MOTH]
	_tap(KEY_ENTER)
	verify(m.phase == m.PLAY, "started local Relevo")
	if failures:
		return
	# Last enemy has fallen. The production match clears the final wave.
	var state = m.bout.s
	state.wave = m.bout.CARD.size() - 1
	state.zone = 2
	state.foes.clear()
	state.pending = ""
	m._tick([0, 0, 0, 0], 1)
	verify(m.phase == m.BELL and state.phase == "won", "final wave victory")
	await _win("¡Relevo!", 5)
	await _leave()


func _organ():
	if not await _enter(counter.HUSH):
		return
	var shell = counter.hush.shell
	verify(is_instance_valid(shell), "Hushbreakers pack mounted")
	if failures:
		return
	if shell.state == "notice":
		await press(KEY_ENTER)
	verify(shell.state == "title" and _unchanged(), "warning and title do not pay")
	var last_host = 0
	for hits in [0, 1, 3, 6]:
		if failures:
			return
		await press(KEY_ENTER)
		verify(await until(func(): return shell.state == "playing", 5.), "start or replay")
		if failures:
			return
		# Play again keeps the game scene but replaces the simulation host.
		var game = shell.game
		var host_id = game.host.get_instance_id()
		verify(host_id != last_host and _unchanged(), "new match and no entry award")
		last_host = host_id
		var sim = game.host.driver.simulation
		var me = game.player_seat.body_id
		verify(game.invader >= 0 and not game.bots.is_empty(), "game has a target and bot")
		if failures:
			return
		# Staged contacts exercise the native strike counter. A bot scores
		# even in our idle round. Only the player's body may earn tickets.
		var target = sim._bodies[game.invader]
		sim._hurt(target, 1, Vector2i.RIGHT, game.bots[0].body_id, true)
		for i in hits:
			sim._hurt(target, 1, Vector2i.RIGHT, me, true)
		verify(sim._bodies[me].true_strikes == hits and _unchanged(), "no early payment")
		sim.tick = sim.session.last_tick()
		sim._judge_end()
		verify(await until(func(): return shell.state == "ended" and shell._choice_live(), 12.),
			"pack shows final result and unlocks Play again")
		if failures:
			return
		var row = game.host.snapshot().bodies[me]
		verify(row.true_strikes == hits, "ended snapshot reports %d player hits" % hits)
		if hits == 0:
			verify(_unchanged() and not "ticket" in counter.guide.text, "bot hit pays nothing")
		else:
			await _win("Hushbreakers", {1: 1, 3: 2, 6: 3}[hits])
	if not failures:
		await _revisit_organ(shell)


func _revisit_organ(shell):
	await shot("ticket-hush")
	await press(KEY_E)
	verify(counter.mode < 0 and _unchanged(), "step away from the organ")
	if not await _enter(counter.HUSH):
		return
	verify(shell.state == "ended" and _unchanged(), "revisiting a result cannot pay again")
	await press(KEY_E)
	verify(counter.mode < 0 and _unchanged(), "leave the same settled match")


func _visitors():
	# From distribution/showcase/last_tram.json. Exercise both real visitor
	# rules and the normal counter connection while this bill is off rotation.
	var cards = [
		{"id": "last_light", "title": "Last Light", "game": "windows", "bay": "east",
			"rounds": [32, 1025, 10272, 18465, 4950]},
		{"id": "last_tram", "title": "Last Tram", "game": "tram", "bay": "west",
			"rounds": [3, 7, 4, 9, 6, 2]}
	]
	var original = counter.machines[0]
	for card in cards:
		var glass = MeshInstance3D.new()
		original.box.add_child(glass)
		var m = load("res://showcase/guest_cabinet.gd").new()
		m.install(counter, glass, card)
		counter.machines[0] = m
		counter.open(counter.MOTH)
		_tap(KEY_ENTER)
		for goal in card.rounds:
			if m.track:
				# Advance the actual indicator to the correct stop.
				m._process((goal - 1.) / (2.4 + m.stage * .28))
				_tap(KEY_ENTER)
			else:
				_switches(m, goal)
			if m.stage < card.rounds.size():
				verify(m.phase == m.PLAY and _unchanged(), card.title + " still playing")
		verify(m.phase == m.BELL and m.stage == card.rounds.size(), card.title + " cleared")
		verify(m.moves == (6 if m.track else 17), card.title + " perfect moves")
		await _win(card.title, 3)
		counter.close()
		counter.machines[0] = original
		m.queue_free()
		glass.queue_free()
		verify(_unchanged() and counter.mode < 0, card.title + " closed")
		if failures:
			return


func _switches(m, switches):
	# Each bit in the original card is a switch to press exactly once.
	for cell in 16:
		if not (switches & (1 << cell)):
			continue
		for i in posmod(cell % 4 - m.dial % 4, 4):
			_tap(KEY_RIGHT)
		for i in posmod(cell / 4 - m.dial / 4, 4):
			_tap(KEY_DOWN)
		_tap(KEY_ENTER)


func _finish():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_ticket_games",
		"scope": "Solo, cup and visitor fixtures. Staged endings, clocks and hits. Real wallet.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	receipt.store_string(JSON.stringify(report, "  "))
	receipt.close()
	quit(failures)
