extends "v4_enamel.gd"
## Local Open House with two rendered games and a third TCP spectator.
## Only a face revealed on all three screens goes in the players' notebook.
const MOTH = Vector3(15.62, 0., 45.34)
const KEYS = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER]
const BUTTONS = [
	JOY_BUTTON_DPAD_LEFT,
	JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_DPAD_UP,
	JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_A
]
var wallets = []
var ticket_start = []
var observer
var perch
var spectator_prizes = []
var practice_prizes = []
var notebook = PackedByteArray()
var stats = {"flips": [], "matched": [], "payouts": []}


class Witness:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://memory_watcher.key"


func sign_in(city):
	if FileAccess.get_file_as_string(folder + "/invite").strip_edges() != "local":
		verify(false, "requires isolated loopback Open House")
		return false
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


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(
		await until(func(): return a.memory_enabled and b.memory_enabled, 4.),
		"both cities negotiated Sand-Glass Memory"
	)
	verify(a.seat != b.seat and a.confirmed_id != b.confirmed_id, "two different club members")
	var moon = demo.midway_prizes.bank
	var guest_bank = sun.midway_prizes.bank
	verify(
		moon.path != guest_bank.path and moon.can_save and guest_bank.can_save,
		"separate writable ticket books"
	)
	wallets = _cash()
	ticket_start = _tickets()
	verify(wallets[0] > 0 and ticket_start == [0, 0], "fresh wallets with a practice penny")
	for city in [demo, sun]:
		if failures:
			return
		await _approach_moth(city)
	if not failures:
		verify(_cash() == wallets, "looking at the glass spends no pennies")
		await together("moth-glass")
		await _lobby()
	if not failures:
		await _watch()
	if not failures:
		await _play()
	if process_frame.is_connected(_observe):
		process_frame.disconnect(_observe)
		observer.stop()
	if not failures:
		await _practice()
	if failures:
		print("MEMORY FAILED ", a.memory.state, " ", b.memory.state, " ", a.message, " ", b.message)
		await together("moth-failed")


func _approach_moth(city):
	var hall = city.parked_bar.post.resident_hall
	var counter = hall.counter
	locate(city, hall, Vector3(14., .06, 46.42))
	verify(await until(func(): return city.district() == "arcade", 6.), "enter arcade")
	verify(counter.MOTH == 4 and hall.MARKS[4].is_equal_approx(MOTH), "Gilded Moth on the east")
	if failures:
		return
	await reach(city, hall, Vector2(14., MOTH.z + (.2 if city == demo else -.2)))
	look_from(city, hall.to_global(MOTH + Vector3.UP * 1.31))
	verify(
		await until(func(): return hall.target == counter.MOTH and hall._aim() == 4, 3.),
		"face the real Gilded Moth"
	)
	if failures:
		return
	if city == demo:
		await shot("moth-aisle")
	await tap(city.get_viewport(), KEY_E)
	verify(
		counter.mode == 4 and counter.controls.visible and city.gloves.gesture == "cabinet",
		"hands at the machine"
	)
	verify(
		counter.club_game(4) == city.stand.jam.memory and counter.solo_credit.is_valid(),
		"live club table with unused practice credit"
	)
	counter.tickets_won.connect(func(machine, amount): practice_prizes.append([machine, amount]))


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


func _lobby():
	await tap(root, KEY_TAB)
	verify(a.memory.requested == 3 and b.memory.requested == 2, "Tab changes only one table size")
	await tap(root, KEY_TAB)
	verify(a.memory.requested == 4, "four seats available")
	await tap(root, KEY_TAB)
	verify(a.memory.requested == 2, "two seats again")
	for size in [3, 4, 2]:
		await _click(JOY_BUTTON_LEFT_SHOULDER)
		verify(b.memory.requested == size, "LB picks %d seats" % size)
	await tap(root, KEY_F9)
	verify(
		await until(func(): return a.memory.phase == 1 and a.memory.role == 1, 3.),
		"F9 opens the table"
	)
	if failures:
		return
	verify(
		await until(func(): return b.memory_opening == 0x21, 3.),
		"unseated player sees one of two places filled in Open House"
	)
	var original = a.memory.generation
	await _click(JOY_BUTTON_Y)
	verify(
		await until(func(): return b.memory.role == 3 and a.memory.audience == 1, 3.),
		"Y watches the game without taking a seat"
	)
	if failures:
		return
	await together("moth-lobby")
	verify(b.memory.generation == original and a.memory.phase == 1, "host is still waiting")
	await _click(JOY_BUTTON_Y)
	var left = func():
		return not b.memory.active() and not a.memory.audience and a.memory.phase == 1
	verify(await until(left, 3.), "watcher leaves the invitation open")
	await _click(JOY_BUTTON_X)
	verify(
		await until(func(): return a.memory.phase == 2 and b.memory.phase == 2, 3.),
		"X joins the countdown"
	)
	verify(
		(
			a.memory.role == 1
			and b.memory.role == 2
			and a.memory.generation == original
			and b.memory.generation == original
		),
		"separate roles on the same deal"
	)
	verify(
		await until(func(): return not a.memory_opening and not b.memory_opening, 2.),
		"full game removed from Open House listings"
	)
	verify(_cash() == wallets, "free team admission")
	verify(
		await until(func(): return a.memory.phase == 3 and b.memory.phase == 3, 6.),
		"two players start"
	)


func _observe():
	if observer.net:
		observer.memory.at_glass = true
		observer.step(
			demo.get_process_delta_time(), ["arcade", perch, -PI * .5, false], [1, 1, 1, 1, 1], 0.
		)


func _watch():
	observer = Witness.new()
	observer.award_tickets = func(machine, amount): spectator_prizes.append([machine, amount])
	perch = demo.player.global_position + Vector3(-.2, 0., -.18)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	observer.open_house = a.open_house
	verify(observer.connect_club("127.0.0.1", code) == OK, "late watcher connects")
	process_frame.connect(_observe)
	verify(
		await until(func(): return observer.memory_enabled and observer.memory._can_play, 6.),
		"watcher approaches from the same aisle"
	)
	if failures:
		return
	observer.memory.join(true)
	verify(
		await until(
			func():
				return (
					observer.memory.role == 3 and a.memory.audience == 1 and b.memory.audience == 1
				),
			3.
		),
		"late watcher takes no player's control"
	)
	verify(
		observer.memory.generation == a.memory.generation and observer.coins == 4,
		"watcher receives the live table for free"
	)
	var token = a.memory.tick
	await _click(JOY_BUTTON_A)
	await create_timer(.36).timeout
	verify(
		(
			a.memory.tick == token
			and a.memory.state.first < 0
			and a.memory.my_turn()
			and not b.memory.my_turn()
			and not observer.memory.my_turn()
		),
		"off-turn A cannot flip a tile"
	)


func _views():
	return [a.memory, b.memory, observer.memory]


func _same_board(phase, first, second):
	for link in _views():
		var state = link.state
		if (
			link.phase != phase
			or link.tick != a.memory.tick
			or state.get("first", -2) != first
			or state.get("second", -2) != second
		):
			return false
	return true


func _shown(exposed):
	var faces = a.memory.state.faces
	if faces.size() != 16:
		return false
	for link in _views():
		if link.state.faces != faces or link.state.print_id != a.memory.state.print_id:
			return false
	for i in 16:
		if exposed & (1 << i):
			if faces[i] < 1 or faces[i] > 8 or (notebook[i] and notebook[i] != faces[i]):
				return false
		elif faces[i] != 0:
			return false
	return true


# The first player takes a known pair when possible. The second looks
# for the mate of the visible tile. Otherwise turn a fresh card over.
func _choose(mask, first):
	var fresh = -1
	for i in 16:
		if mask & (1 << i) or i == first:
			continue
		if notebook[i] == 0:
			if fresh < 0:
				fresh = i
		elif first >= 0:
			if notebook[i] == notebook[first]:
				return i
		else:
			for j in range(i + 1, 16):
				if not (mask & (1 << j)) and notebook[i] == notebook[j]:
					return i
	return fresh


func _button(who, key):
	if who == 0:
		await send_key(root, KEYS[key], true)
		await send_key(root, KEYS[key], false)
	else:
		await _click(BUTTONS[key])


func _pointed(index):
	for link in _views():
		if link.state.get("cursor", -1) != index:
			return false
	return true


func _flip(who, mask, first):
	var index = _choose(mask, first)
	var link = _views()[who]
	verify(
		(
			index >= 0
			and link.my_turn()
			and not _views()[1 - who].my_turn()
			and not observer.memory.my_turn()
		),
		"only player %d can turn a tile" % (who + 1)
	)
	if failures:
		return -1
	var token = link.tick
	var start = link.cursor
	var dx = posmod(index % 4 - start % 4, 4)
	var dy = posmod((index >> 2) - (start >> 2), 4)
	for step in mini(dx, 4 - dx):
		await _button(who, 0 if dx == 3 else 1)
	for step in mini(dy, 4 - dy):
		await _button(who, 2 if dy == 3 else 3)
	verify(
		await until(func(): return _pointed(index), 2.) and link.cursor == index,
		"shared pointer reaches %d before the flip" % index
	)
	if failures:
		return -1
	await _button(who, 4)
	var one = index if first < 0 else first
	var two = -1 if first < 0 else index
	verify(
		await until(func(): return _same_board(3, one, two), 2.),
		"tile %d turned for both players and the watcher" % index
	)
	if failures:
		return -1
	var exposed = mask | (1 << index)
	if first >= 0:
		exposed |= 1 << first
	verify(_shown(exposed), "three views agree and covered faces are secret")
	if failures:
		return -1
	notebook[index] = link.state.faces[index]
	stats.flips.append([who, index, notebook[index], token])
	return index


func _play():
	notebook.resize(16)
	var mask = 0
	var pairs = 0
	var tries = 0
	while pairs < 8 and tries < 16 and not failures:
		verify(await until(func(): return _same_board(3, -1, -1), 3.), "new turn after the peek")
		if failures:
			return
		verify(
			_shown(mask) and _tickets() == ticket_start,
			"only matched cards stay up, no tickets before victory"
		)
		var first = await _flip(0, mask, -1)
		if failures:
			return
		if tries == 0:
			await together("moth-first")
		var second = await _flip(1, mask, first)
		if failures:
			return
		tries += 1
		if notebook[first] == notebook[second]:
			pairs += 1
			mask |= (1 << first) | (1 << second)
		stats.matched.append(pairs)
		for link in _views():
			var state = link.state
			verify(
				state.tries == tries and state.matched == pairs and state.mask == mask,
				"seat %d sees %d pairs in %d tries" % [link.role, pairs, tries]
			)
		if tries == 1:
			await create_timer(.18).timeout
			await shot("moth-peek")
	if failures:
		return
	verify(pairs == 8 and mask == 65535, "all pairs solved from the notebook")
	verify(await until(func(): return _same_board(4, -1, -1), 3.), "three victory boards")
	if failures:
		return
	verify(_shown(mask), "all sixteen tiles still visible at the bell")
	stats["tries"] = tries
	stats["print_id"] = a.memory.state.print_id
	await _win(3 if tries <= 16 else (2 if tries <= 24 else 1))


func _receipt(earned):
	var balances = []
	for city in [demo, sun]:
		var book = city.midway_prizes.bank.get_script().new()
		book.restore(city.book.file.get_basename() + "_tickets.cfg")
		verify(
			book.can_save and book.best.get("Sand-Glass Memory", 0) == earned,
			"ticket book remembers this cabinet's tier"
		)
		balances.append(book.balance)
	stats.payouts.append({"live": _tickets(), "disk": balances})
	verify(
		balances == [earned, earned] and _tickets() == balances,
		"one skill prize per player survives reload"
	)


func _win(earned):
	var received = [a.latest, b.latest, observer.latest]
	_receipt(earned)
	await together("moth-win")
	for city in [demo, sun]:
		var receipt = city.midway_prizes.notice
		verify(receipt.visible and receipt.position.y < 18., "receipt above the game score")
	var repeated = func():
		return (
			a.latest >= received[0] + 2
			and b.latest >= received[1] + 2
			and observer.latest >= received[2] + 2
		)
	verify(
		await until(repeated, 2.) and _same_board(4, -1, -1),
		"all three clients received repeat results"
	)
	_receipt(earned)
	verify(
		spectator_prizes.is_empty() and practice_prizes.is_empty(),
		"no spectator award or extra local award"
	)
	verify(_cash() == wallets and observer.coins == 4, "club game spends no pennies")
	print("MEMORY ", stats)


func _practice():
	await tap(root, KEY_F9)
	await _click(JOY_BUTTON_X)
	verify(not a.memory.active() and not b.memory.active(), "F9 and X leave the finished table")
	await _click(JOY_BUTTON_B)
	verify(
		sun.parked_bar.post.resident_hall.counter.mode < 0 and _cash() == wallets,
		"B returns the guest to the aisle for free"
	)
	var counter = demo.parked_bar.post.resident_hall.counter
	var local = counter.machines[0]
	var balances = _tickets()
	for i in posmod(2 - local.choice, 3):
		await tap(root, KEY_E)
	verify(local.choice == 2 and _cash() == wallets, "choosing local Memory is free")
	if failures:
		return
	await tap(root, KEY_ENTER)
	verify(
		local.phase == local.PLAY and local.choice == 2 and not a.memory.active(),
		"Enter starts private Memory"
	)
	verify(
		_cash() == [wallets[0] - 1, wallets[1], wallets[2], wallets[3]],
		"exactly one practice penny from the right wallet"
	)
	if failures:
		return
	await tap(root, KEY_ENTER)
	verify(local.game.facing.count(true) == 1, "private Memory turns a tile")
	await shot("moth-practice")
	await tap(root, KEY_ESCAPE)
	verify(
		counter.mode < 0 and local.phase == local.CARD and not a.memory.at_glass,
		"Escape restores attract mode"
	)
	verify(practice_prizes.is_empty() and _tickets() == balances, "no prize for leaving early")
	stats["practice"] = _cash()


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for file in ["v4_walk.gd", "v4_city_pair.gd", "v4_second_city.gd", "v4_enamel.gd"]:
		source[file] = FileAccess.get_sha256(folder + "/" + file)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_club_memory",
				"scope":
				"Two rendered cities in one process. Staged approaches and a third TCP spectator.",
				"source": source,
				"metrics": stats,
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
