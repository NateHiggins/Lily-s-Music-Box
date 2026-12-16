extends "v4_enamel.gd"
## Two rendered cities and a third unrendered Club client against radio_fixture.
## Stage the aisle approaches, then use each viewport's own keyboard or pad.
const PIER = Vector3(15.62, 0., 49.45)
const TARGET = PIER + Vector3.UP * 1.277
const PAD = Vector3(.041, .141, -.004)
var counters = []
var booths = []
var observer
var perch
var wallets = []
var opening_tickets = []
var spectator_prizes = []
var previous_lobby_frame = 0
var practice_prizes = []
var stats = {"throws": [], "pressure": [0., 0., 0., 0.], "worst_pad_mm": 0.}


class Witness:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://orbit_watcher.key"


func sign_in(city):
	if FileAccess.get_file_as_string(folder + "/invite").strip_edges() != "local":
		return await super(city)
	var view = city.get_viewport()
	var bill = city.bill
	await tap(view, KEY_F4)
	await tap(view, KEY_8)
	verify(bill.menu and bill.input_ip and bill.open_form, "F4 then 8 offers Open House")
	if not bill.open_form:
		return false
	# A release may suggest a public host. Empty the field using the normal
	# edit controls. Never confirm an address outside this rehearsal.
	for i in bill.marquee.host.length():
		await send_key(view, KEY_BACKSPACE, true)
		await send_key(view, KEY_BACKSPACE, false)
	if not bill.marquee.host.is_empty():
		verify(false, "local rehearsal address only")
		return false
	var enter = InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	view.push_input(enter, true)
	var band = city.stand
	if not band.dedicated or not band.jam.open_house:
		verify(false, "Enter started Open House")
		return false
	# Both cities share user://. Separate the guest identity synchronously,
	# before the first club poll can generate or load the profile key.
	if city == sun:
		band.jam.key_file = "user://sun_open_house.key"
	await send_key(view, KEY_ENTER, false)
	var live = await until(func(): return bill.marquee.ready(bill), 10.)
	verify(live and band.jam.host_ip == "127.0.0.1" and not bill.menu, "public loopback seat")
	return live


func _cash():
	return [demo.errands.pennies, sun.errands.pennies, a.coins, b.coins]


func _tickets():
	return [demo.midway_prizes.bank.balance, sun.midway_prizes.bank.balance]


func _ticket_receipt(label, earned):
	var live = _tickets()
	var disk = []
	var expected = []
	var cities = [demo, sun]
	for i in 2:
		var city = cities[i]
		var book = city.midway_prizes.bank.get_script().new()
		book.restore(city.book.file.get_basename() + "_tickets.cfg")
		disk.append(book.balance)
		expected.append(opening_tickets[i] + earned[i])
		verify(book.can_save and book.best.get("Brass Orbit", 0) >= 3 - i,
			"%s P%d restored the Orbit prize" % [label, i + 1])
	stats[label] = {"live": live, "disk": disk}
	verify(live == expected and disk == expected, label + " balances match after reload")


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	wallets = _cash()
	stats["before"] = wallets
	opening_tickets = _tickets()
	stats["opening_tickets"] = opening_tickets
	var moon = demo.midway_prizes.bank
	var guest_bank = sun.midway_prizes.bank
	verify(moon != guest_bank and moon.path != guest_bank.path, "independent ticket books")
	for city in [demo, sun]:
		var bank = city.midway_prizes.bank
		verify(bank.can_save and bank.path == city.book.file.get_basename() + "_tickets.cfg",
			"ticket save follows this city's closet")
		verify(city.stand.jam.award_tickets == city.midway_prizes.earn, "club pays this city")
	if failures:
		return
	verify(a.seat != b.seat and a.confirmed_id != b.confirmed_id, "two distinct club members")
	verify(a.coins == 4 and b.coins == 4 and wallets[0] > 0, "fresh club and personal wallets")
	for city in [demo, sun]:
		await _approach_pier(city, .24 if city == demo else -.24)
		if failures:
			return
	verify(booths[0] != booths[1] and counters[0].controls != counters[1].controls,
		"separate physical booths and glove controls")
	verify(_cash() == wallets, "no credit spent at the club glass")
	await together("orbit-glass")
	await _lobby()
	if not failures:
		await _watch()
	if not failures:
		await _play()
	if failures:
		print("ORBIT FAILED ", a.orbit.state, " ", b.orbit.state, " ", a.message, " ", b.message)
		await together("orbit-failed")
	if process_frame.is_connected(_observe):
		process_frame.disconnect(_observe)
		observer.stop()
	if not failures:
		await _practice()
	if not failures:
		await _inspect_honors()


func _approach_pier(city, offset):
	var hall = city.parked_bar.post.resident_hall
	locate(city, hall, Vector3(14., .06, 48.5))
	verify(await until(func(): return city.district() == "arcade", 6.), "enter arcade")
	var c = hall.counter
	var slot = c.ring_mode
	verify(slot >= c.MOTH and slot < hall.MARKS.size()
		and hall.MARKS[slot].is_equal_approx(PIER), "Brass Orbit on the east pier")
	if failures:
		return
	await reach(city, hall, Vector2(14., PIER.z + offset))
	look_from(city, hall.to_global(TARGET))
	verify(await until(func(): return hall.target == slot and hall._aim() == slot, 3.),
		"eyes on the pegboard")
	print("ORBIT ", city.player.global_position, " pier ", hall.to_global(PIER),
		" looking at ", hall.target, " hint ", hall.post.hint.text)
	if failures:
		return
	if city == demo:
		await shot("orbit-aisle")
	await tap(city.get_viewport(), KEY_E)
	verify(c.mode == slot and c.controls.visible and city.gloves.gesture == "cabinet",
		"step to the glass with both player gloves")
	verify(c.club_orbit == city.stand.jam.orbit and not c.orbit_solo and c.solo_credit.is_valid(),
		"correct member link and unused practice credit")
	verify(c.tickets_won.is_connected(city.midway_prizes.earn), "local prize path connected")
	c.tickets_won.connect(func(machine, amount): practice_prizes.append([machine, amount]))
	counters.append(c)
	booths.append(c.machines[slot - c.MOTH])


func _pad(button, down):
	var input = InputEventJoypadButton.new()
	input.device = 5
	input.button_index = button
	input.pressed = down
	panel.push_input(input, true)


func _click(button):
	_pad(button, true)
	await process_frame
	_pad(button, false)
	await process_frame


func _both(phase):
	return a.orbit.phase == phase and b.orbit.phase == phase


func _lobby_gap():
	var current = Time.get_ticks_msec()
	if previous_lobby_frame:
		var delay = current - previous_lobby_frame
		stats["lobby_gap_ms"] = maxi(stats.get("lobby_gap_ms", 0), delay)
		if delay >= 500:
			print("ORBIT lobby gap ", delay, " ms")
	previous_lobby_frame = current


func _lobby():
	process_frame.connect(_lobby_gap)
	await _invite()
	process_frame.disconnect(_lobby_gap)


func _invite():
	await tap(root, KEY_TAB)
	verify(a.orbit.requested == 3 and b.orbit.requested == 2, "Tab adds a third chair locally")
	await tap(root, KEY_TAB)
	verify(a.orbit.requested == 4, "four-seat table offered")
	await tap(root, KEY_TAB)
	verify(a.orbit.requested == 2, "size wraps to two")
	await tap(root, KEY_F9)
	verify(await until(func(): return a.orbit.phase == 1 and a.orbit.role == 1, 3.),
		"F9 opens a two-seat table")
	if failures:
		return
	var original = a.orbit.generation
	if a.open_house:
		verify(await until(func(): return b.orbit_opening == 33, 4.), "fifth machine on the bill")
	await _click(JOY_BUTTON_Y)
	verify(await until(func(): return b.orbit.role == 3 and a.orbit.audience == 1, 3.),
		"Y takes a spectator view without filling the second seat")
	if failures:
		return
	await together("orbit-watching")
	verify(a.orbit.phase == 1 and a.orbit.generation == original and a.orbit.role == 1
		and b.orbit.role == 3 and b.orbit.generation == original, "same host and spectator")
	if failures:
		return
	await _click(JOY_BUTTON_Y)
	verify(await until(func(): return (not b.orbit.active() and not a.orbit.audience
		and a.orbit.phase == 1 and a.orbit.role == 1 and a.orbit.generation == original), 3.),
		"Y gives up the view and keeps the invitation open")
	if failures:
		return
	await _click(JOY_BUTTON_X)
	verify(await until(func(): return _both(2), 3.), "X joins the same countdown")
	verify(a.orbit.role == 1 and b.orbit.role == 2 and a.orbit.generation == b.orbit.generation,
		"distinct seats on a single table")
	verify(await until(func(): return _both(3), 6.), "both playing")
	verify(_cash() == wallets, "admission to the shared match is free")


func _observe():
	if observer.net:
		observer.orbit.at_glass = true
		observer.step(demo.get_process_delta_time(), ["arcade", perch, -PI * .5, false],
			[1, 1, 1, 1, 1], 0.)


func _watch():
	observer = Witness.new()
	observer.award_tickets = func(machine, amount): spectator_prizes.append([machine, amount])
	perch = demo.player.global_position + Vector3(-.2, 0., -.18)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	observer.open_house = a.open_house
	verify(observer.connect_club("127.0.0.1", code) == OK, "late watcher connects")
	process_frame.connect(_observe)
	verify(await until(func(): return observer.seat == 3 and observer.orbit._can_play, 6.),
		"watcher approaches from the same pier")
	if failures:
		return
	observer.orbit.join(true)
	verify(await until(func(): return (observer.orbit.role == 3 and a.orbit.audience == 1
		and b.orbit.audience == 1), 3.), "late watcher takes no player's control")
	verify(observer.orbit.generation == a.orbit.generation and observer.coins == 4,
		"watcher receives the live table for free")
	var token = a.orbit.tick
	await _click(JOY_BUTTON_A)
	await create_timer(.36).timeout
	verify(a.orbit.tick == token and not a.orbit.state.held and not a.orbit.state.airborne
		and a.orbit.my_turn() and not b.orbit.my_turn() and not observer.orbit.my_turn(),
		"off-turn A cannot launch or steal a ring")


func _contact(player, hand):
	var city = demo if player == 0 else sun
	var caps = counters[player].controls
	var arm = city.gloves.arms[hand]
	var rig = arm.skeleton
	# Cabinet pose fits this calibrated index pad in the glove's hand frame.
	var tip = rig.global_transform * rig.get_bone_global_pose(arm._hand) * PAD
	var gap = tip.distance_to(caps.points[hand]) * 1000.
	var k = player * 2 + hand
	stats.pressure[k] = maxf(stats.pressure[k], caps.pressure[hand])
	stats.worst_pad_mm = maxf(stats.worst_pad_mm, gap)
	var point = city.player.camera.unproject_position(caps.points[hand])
	return arm.is_visible_in_tree() and gap < 20. and caps.cap_at(point) == hand


func _in_step(round_id, who, hand):
	for link in [a.orbit, b.orbit, observer.orbit]:
		var s = link.state
		if link.phase != 3 or link.tick != a.orbit.tick or s.seat != who or s.round_no != round_id:
			return false
		if s.toss != hand or s.hand != hand or s.held or s.airborne or s.tie:
			return false
	return true


func _throw(who, down):
	if who == 0:
		await send_key(root, KEY_SPACE, down)
	else:
		_pad(JOY_BUTTON_A, down)
		await process_frame


func _touched(token):
	for link in [a.orbit, b.orbit, observer.orbit]:
		if link.tick != token or not link.state.get("touched", false):
			return false
	return true


func _play():
	for round_id in range(1, 4):
		for who in 2:
			for hand in 2:
				await _ring(round_id, who, hand)
				if failures:
					return
	var finished = await until(func(): return _both(4) and observer.orbit.phase == 4, 4.)
	verify(finished, "twelve throws resolved for both players and watcher")
	if not finished:
		return
	var scores = a.orbit.state.scores
	stats["scores"] = scores
	stats["after"] = _cash()
	for link in [a.orbit, b.orbit, observer.orbit]:
		verify(link.state.scores == scores and link.state.ranks[0] == 0,
			"same scorecard and winner on role %d" % link.role)
	verify(scores[0] > scores[1] and scores[1] > 0, "both score and the first player wins")
	verify(stats.pressure.min() > .25, "both hands drive their own caps on both screens")
	verify(_cash() == wallets and observer.coins == 4, "no club prize or private charge")
	_ticket_receipt("club_tickets", [3, 2])
	var received = [a.latest, b.latest, observer.latest]
	await together("orbit-final")
	var repeated = func():
		return (a.latest >= received[0] + 2 and b.latest >= received[1] + 2
			and observer.latest >= received[2] + 2)
	verify(await until(repeated, 2.) and _both(4) and observer.orbit.phase == 4,
		"all three clients read repeated final scorecards")
	_ticket_receipt("repeat_tickets", [3, 2])
	var earned = PackedByteArray([0, 0, 0, 0, 1])
	verify(a.cards_ready and b.cards_ready and a.card_counts == earned and b.card_counts == earned,
		"one Orbit card per player after repeated end screens")
	verify(observer.cards_ready and observer.card_counts == PackedByteArray([0, 0, 0, 0, 0]),
		"watching the last ring earns no cards")
	stats["cards"] = [Array(a.card_counts), Array(b.card_counts), Array(observer.card_counts)]
	stats["watch_prizes"] = spectator_prizes
	verify(spectator_prizes.is_empty(), "spectator receives no tickets")
	verify(practice_prizes.is_empty(), "club win never fires a local practice prize")


func _ring(round_id, who, hand):
	var turn = func(): return _in_step(round_id, who, hand)
	var ready = await until(turn, 4.)
	verify(ready, "R%d P%d ring %d" % [round_id, who + 1, hand + 1])
	if not ready:
		return
	verify(_tickets() == opening_tickets, "no advance tickets before the last landing")
	var link = a.orbit if who == 0 else b.orbit
	var token = link.tick
	var before = link.state.scores.duplicate()
	var wide = who == 1 and round_id > 1
	verify(link.my_turn(), "control passes to P%d" % [who + 1])
	if wide:
		_pad(JOY_BUTTON_DPAD_RIGHT, true)
		var right = await until(func(): return link.state.get("aim", 0.) > .28, 2.)
		_pad(JOY_BUTTON_DPAD_RIGHT, false)
		verify(right, "pad moves the sight outside the near pins")
		if not right:
			return
	await _throw(who, true)
	var pulling = func(): return link.state.get("held", false) and link.state.charge >= .16
	var pulled = await until(pulling, 2.)
	var fitted = _contact(who, hand)
	await _throw(who, false)
	verify(pulled and fitted, "held lever and fitted finger")
	if not pulled:
		return
	var flight = await until(func(): return booths[0].airborne and booths[1].airborne, 1.)
	verify(flight, "release lifts both physical rings")
	if flight and round_id == 1 and hand == 0:
		await shot("orbit-flight-%d" % [who + 1])
	var landed = await until(func(): return _touched(token), 2.)
	verify(landed, "all seats see the same landing")
	if not landed:
		return
	var s = link.state
	var delta = s.scores[who] - before[who]
	var step = [token, round_id, who, hand, s.result, delta, s.aim, s.charge]
	stats.throws.append(step)
	print("ORBIT THROW ", step)
	var earned = 10 if s.result == 0 else 0
	verify(s.result in [-1, 0] and (not wide or s.result == -1) and delta == earned
		and s.scores[1 - who] == before[1 - who], "only a clean landing scores")
	verify(a.orbit.state.scores == b.orbit.state.scores and observer.orbit.state.scores == s.scores,
		"live score reaches both booths and watcher")
	if earned and round_id == 1 and hand == 0:
		await create_timer(.31).timeout
		for m in booths:
			var collar = m._field[0].position + Vector3.UP * .008
			verify(m._hoop.position.distance_to(collar) < .004, "ring rests on the brass peg")
		await shot("orbit-hit-%d" % [who + 1])


func _practice():
	await tap(root, KEY_F9)
	await _click(JOY_BUTTON_X)
	verify(not a.orbit.active() and not b.orbit.active(), "F9 and X leave the finished match")
	await _click(JOY_BUTTON_B)
	verify(counters[1].mode < 0 and _cash() == wallets, "guest returns to aisle for free")
	var local = booths[0]
	# The centre peg on the nearest row stays put in all three rounds.
	for ring in 6:
		await send_key(root, KEY_SPACE, true)
		var held = await until(func(): return local.charge >= .15 and local.charge <= .25, 3.5)
		await send_key(root, KEY_SPACE, false)
		verify(held and local.airborne, "practice ring %d released over the near row" % (ring + 1))
		if ring == 0:
			verify(counters[0].orbit_solo and local.phase == local.PLAY and local.players == 1,
				"Space starts the original practice game")
		if failures:
			return
		verify(await until(func(): return not local.airborne, 3.), "practice ring settled")
		verify(local.scores[0] == (ring + 1) * 10, "each practice throw hits the centre peg")
		if ring < 5:
			verify(practice_prizes.is_empty(), "no local prize before the last ring")
		if failures:
			return
	verify(local.phase == local.BELL, "practice card completed")
	verify(_cash() == [wallets[0] - 1, wallets[1], wallets[2], wallets[3]],
		"one personal practice penny, both club balances unchanged")
	stats["practice"] = _cash()
	await shot("orbit-practice")
	await create_timer(.4).timeout
	stats["practice_prizes"] = practice_prizes
	verify(practice_prizes == [["Brass Orbit", 2]], "one local signal for a 60-point card")
	_ticket_receipt("practice_tickets", [5, 2])
	await tap(root, KEY_ESCAPE)
	verify(counters[0].mode < 0 and local.phase == local.CARD and not a.orbit.at_glass,
		"Escape retires practice and restores attract mode")


func _inspect_honors():
	# No seeded honors. The two scoring seats should each have earned bit four.
	var cities = [demo, sun]
	var balances = _tickets()
	for city in cities:
		var house = city.street_scene.house
		house.next_practice = 99999.
		verify(city.district() == "arcade", "walk away from the cabinet before going home")
		await enter_flat(city)  # Q to the street, then the ordinary 4B entry.
		if failures:
			return
		locate(city, house, Vector3(4.58, 10.28, -3.60))
		var jam = city.stand.jam
		var shelf = city.midway_prizes.shelf
		var earned = func():
			return (jam.home and not jam.shared and jam.room_pins == 16
				and shelf.is_visible_in_tree() and not shelf.visiting and shelf.honors == 16)
		verify(await until(earned, 6.), "only the earned Orbit pin in this player's 4B")
		if failures:
			return
		var point = shelf.honor_at(4)
		verify(point != Vector3.ZERO, "Orbit pin mounted on the rail")
		look_from(city, point)
		var aiming = func():
			return shelf.pin_focus(city.player) == 4 and "Brass Orbit" in house.shop.hint.text
		verify(await until(aiming, 2.), "Orbit pin under the cursor with a readable hint")
		if failures:
			return
	stats["honors"] = [a.room_pins, b.room_pins]
	for city in cities:
		await tap(city.get_viewport(), KEY_E)
		var notice = city.midway_prizes.notice
		verify(not paused and not city.street_scene.house.reel.visible
			and notice.is_visible_in_tree() and "Brass Orbit" in notice.text
			and "ring" in notice.text.to_lower(), "E explains the pin without starting a call")
		if failures:
			return
	await together("orbit-honor")
	verify(a.card_counts == b.card_counts and b.card_counts == PackedByteArray([0, 0, 0, 0, 1]),
		"local practice and looking at the pin never add a club card")
	verify(_tickets() == balances and _cash() == stats.practice,
		"inspecting the honors spends and awards nothing")


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for file in ["v4_walk.gd", "v4_city_pair.gd", "v4_second_city.gd", "v4_enamel.gd"]:
		source[file] = FileAccess.get_sha256(folder + "/" + file)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_club_orbit",
		"scope": "Two rendered cities in one process. Staged approaches and a third TCP spectator.",
		"source": source, "metrics": stats, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
