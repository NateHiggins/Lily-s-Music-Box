extends "v4_enamel.gd"
## Two separate worlds and one late spectator. Loopback TCP, club clock and
## game controls only. Stage the approaches, then walk through the arcade.
const BAY = Vector3(15.62, 0., 46.55)
const SIGHT = BAY + Vector3.UP * 1.31
var counters = []
var machines = []
var dolls = []
var bags
var book_before
var observer
var guest_at
var metrics = {"strikes": [], "rise": [0., 0.], "pressure": [0., 0.], "turns": [],
	"other_hand": [0., 0.], "caps": [0, 0]}


class Third:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://midway_spectator.key"


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	bags = cash()
	verify(a.seat != b.seat and a.coins == 4 and b.coins == 4, "two fresh club wallets")
	for city in [demo, sun]:
		await approach_stage(city, .31 if city == demo else -.31)
		if failures:
			return
	verify(dolls[0] != dolls[1] and counters[0].controls != counters[1].controls,
		"two theatres and separate hand controls")
	book_before = records()
	verify(cash() == bags, "free approach to both machines")
	await together("ready")
	await invitation()
	if failures:
		return
	observer = Third.new()
	guest_at = demo.player.global_position + Vector3(-.14, 0., -.18)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	verify(observer.connect_club("127.0.0.1", code) == OK, "third seat dials in")
	process_frame.connect(pump)
	verify(await until(func(): return observer.seat == 3 and observer.midway._can_play, 6.),
		"third seat reaches east bay")
	if not failures:
		await relay()
	if not failures:
		await rematch()
	process_frame.disconnect(pump)
	observer.stop()
	if not failures:
		await solo()


func cash():
	return [demo.errands.pennies, sun.errands.pennies]


func records():
	var path = machines[0].record_path
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"


func pump():
	if observer.net:
		observer.midway.at_glass = true
		observer.step(
			demo.get_process_delta_time(), ["arcade", guest_at, -PI * .5, false],
			[1, 1, 1, 1, 1], 0.
		)


func pad(button):
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.device = 5
		event.button_index = button
		event.pressed = down
		panel.push_input(event, true)
		await process_frame


func approach_stage(city, offset):
	var hall = city.parked_bar.post.resident_hall
	locate(city, hall, Vector3(14., .06, 48.6))
	await create_timer(.5).timeout
	verify(await until(func(): return city.district() == "arcade", 5.), "entered arcade")
	var counter = hall.counter
	var slot = counter.midway_slot()
	verify(slot >= counter.MOTH and slot < hall.MARKS.size(), "Midway on the visiting bill")
	if failures:
		return
	verify(hall.MARKS[slot].is_equal_approx(BAY), "east bay")
	await reach(city, hall, Vector2(14., BAY.z + offset))
	look_from(city, hall.to_global(SIGHT))
	verify(await until(func(): return hall.target == slot and hall._aim() == slot, 2.),
		"eyes on the theatre")
	print("MIDWAY approach ", city.player.global_position, " at ", hall.to_global(BAY),
		" target ", hall.target, " hint ", hall.post.hint.text)
	if city == demo:
		await shot("approach")
	await tap(city.get_viewport(), KEY_E)
	verify(counter.mode == slot and counter.controls.visible, "E raises the gloves")
	verify(counter.club_midway == city.stand.jam.midway and counter.solo_credit.is_valid(),
		"own club connection and unused local credit")
	counters.append(counter)
	var m = counter.machines[slot - counter.MOTH]
	machines.append(m)
	var doll = m.box.find_child("doll", true, false)
	verify(doll != null and doll.is_visible_in_tree(), "the runner is mounted on the chain")
	dolls.append(doll)


func invitation():
	await tap(root, KEY_F10)
	verify(not a.midway.active() and not a.playback, "no phantom game or record on watch")
	await tap(root, KEY_F9)
	verify(await until(func(): return a.midway.phase == 1 and a.midway.role == 1, 2.),
		"Moon takes gold")
	await tap(panel, KEY_ESCAPE)
	print("MIDWAY aisle after Escape ", [counters[1].mode, b.midway.active(),
		b.midway.facing, b.midway.at_glass, sun.bill.menu, a.midway.audience])
	var hall = counters[1].get_parent()
	look_from(sun, hall.to_global(SIGHT))
	verify(await until(func(): return b.midway.display != "" and machines[1].club_role == 0, 2.),
		"street-side view of the waiting relay")
	verify(counters[1].mode < 0 and not b.midway.active() and not a.midway.audience,
		"passing the glass does not sign up a spectator")
	verify(await until(func(): return b.midway.display in hall.post.hint.text, 1.),
		"visible invitation in the arcade")
	await together("window")
	look_from(sun, hall.to_global(Vector3(14., 1.5, 55.)))
	verify(await until(func(): return b.midway.display == "" and machines[1].club_role < 0, 2.),
		"looking away releases the aisle view")
	look_from(sun, hall.to_global(SIGHT))
	await create_timer(.35).timeout
	await tap(panel, KEY_E)
	verify(counters[1].mode == counters[1].midway_slot() and not b.midway.active(),
		"at the glass without a role")


func phase_is(stage):
	return a.midway.phase == stage and b.midway.phase == stage and observer.midway.phase == stage


func relay():
	await pad(JOY_BUTTON_X)
	verify(await until(func(): return a.midway.phase == 2 and b.midway.phase == 2, 2.),
		"controller X starts the countdown")
	verify(a.midway.role == 1 and b.midway.role == 2, "Gold and Jade controls")
	if failures:
		return
	await together("start")
	verify(await until(func(): return a.midway.phase == 3 and b.midway.phase == 3, 4.),
		"start together")
	observer.midway.join(true)
	verify(await until(func(): return observer.midway.role == 3 and a.midway.audience == 1, 2.),
		"late watcher sees the opening run")
	verify(phase_is(3) and a.midway.generation == b.midway.generation
		and a.midway.generation == observer.midway.generation, "one relay on three sockets")
	if failures:
		return
	await run_belt()
	if not failures:
		await result()


func live_pair(label):
	# No setup delay during a jump. The belt keeps running on the club clock.
	await shot(label)
	var image = panel.get_texture().get_image()
	verify(image.save_jpg(folder + "/" + label + "_guest.jpg", .93) == OK, "Sun view " + label)


func lead(m):
	for item in m.track.obstacles:
		if not item.hit and not item.passed:
			return (item.x - m.Track.RUNNER) / m.track.speed
	return INF


func press_cap(i, key):
	var view = root if i == 0 else panel
	var hand = counters[i].controls
	var camera = counters[i].player.camera
	var pointer = camera.unproject_position(hand.points[key])
	verify(hand.cap_at(pointer) == key, "fingertip picks physical button " + str(key + 1))
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pointer
		event.pressed = down
		view.push_input(event, true)
		await process_frame


func strike(i):
	if i == 0:
		await send_key(root, KEY_SPACE, true)
		await send_key(root, KEY_SPACE, false)
	else:
		await pad(JOY_BUTTON_A)


func run_belt():
	var floor_y = [dolls[0].position.y, dolls[1].position.y]
	var previous = -1
	var limit = Time.get_ticks_msec() + 37000
	var opportunity = false
	var airborne = false
	# Intentionally miss the first drum by pressing only the wrong control.
	# From then on follow the physical signs and the approaching obstacle.
	while phase_is(3) and Time.get_ticks_msec() < limit:
		await process_frame
		for i in 2:
			var rise = dolls[i].position.y - floor_y[i]
			metrics.rise[i] = maxf(metrics.rise[i], rise)
			var fingers = counters[i].controls.pressure
			metrics.pressure[i] = maxf(metrics.pressure[i], fingers[i])
			metrics.other_hand[i] = maxf(metrics.other_hand[i], fingers[1 - i])
		if not phase_is(3):
			break
		var t = machines[0].track
		var index = t.cleared + 3 - t.tickets
		if not opportunity and index == 0 and machines[0].club_go:
			opportunity = true
			await live_pair("cue")
		if not airborne and index > 0 and metrics.rise.min() > .115:
			airborne = true
			await live_pair("jump")
		if index <= previous:
			continue
		var player = index % 2
		var m = machines[player]
		if m.track.cleared + 3 - m.track.tickets != index:
			continue
		var remaining = lead(m)
		if not m.club_go or remaining > .51:
			continue
		previous = index
		var who = 1 if index == 0 else player
		var sample = [index, who + 1, m.club_turn, remaining, t.cleared, t.tickets]
		metrics.strikes.append(sample)
		metrics.turns.append(m.club_turn)
		print("MIDWAY press ", sample)
		if index == 0:
			await press_cap(0, 1)
			await strike(who)
		elif index in [2, 3]:
			await press_cap(who, who)
			metrics.caps[who] += 1
			await live_pair("gold" if who == 0 else "jade")
		else:
			await strike(who)
	print("MIDWAY finish ", [a.midway.phase, b.midway.phase, observer.midway.phase, metrics])
	verify(await until(func(): return phase_is(4), 2.), "twelve clears on all three sockets")
	verify(opportunity and airborne, "captured both the live cue and the jump")
	verify(metrics.rise.min() > .125, "both articulated runners rise at least 125 mm")
	verify(metrics.pressure.min() > .25, "Gold moves the left glove, Jade moves the right")
	verify(metrics.other_hand.max() < .01, "neighbour's control stays still on both screens")
	verify(metrics.caps == [1, 1], "both physical buttons used to jump")
	var alternating = metrics.turns.size() >= 13
	for i in metrics.turns.size():
		alternating = alternating and metrics.turns[i] == 1 + i % 2
	verify(alternating, "both colours take turns across the missed jump and twelve clears")


func result():
	await together("result")
	var finish_tick = a.midway.tick
	var s = a.midway.state
	metrics.finish = [finish_tick, s.cleared, s.tickets, s.notes]
	verify(s.cleared == 12 and s.tickets == 2 and s.notes > 0,
		"wrong control costs a ticket, then twelve clean jumps with notes")
	for link in [b.midway, observer.midway]:
		verify(link.tick == finish_tick and link.state.cleared == s.cleared
			and link.state.notes == s.notes and link.state.tickets == s.tickets,
			"same finishing tick, notes, tickets and clears on seat %d" % link.role)
	verify(a.midway.paid and b.midway.paid and not observer.midway.paid
		and a.coins == 5 and b.coins == 5 and observer.coins == 4, "one penny per player only")
	verify(cash() == bags and not counters[0].midway_solo and not counters[1].midway_solo,
		"neither local purse spent or credited")
	verify(records() == book_before, "relay leaves local records alone")


func rematch():
	await tap(root, KEY_F9)
	await tap(panel, KEY_F9)
	observer.midway.leave()
	await create_timer(.4).timeout
	verify(not a.midway.active() and not b.midway.active(), "withdraw independently")
	await tap(panel, KEY_F9)
	await tap(root, KEY_F10)
	verify(a.midway.role == 3 and b.midway.role == 1 and b.midway.audience == 1,
		"Moon watches while Sun starts the next relay")
	observer.midway.join(false)
	verify(await until(func(): return phase_is(2), 2.), "former watcher takes Jade")
	if failures:
		return
	await together("audience")
	verify(await until(func(): return phase_is(3), 4.), "rematch reaches play")
	await tap(root, KEY_SPACE)
	verify(machines[0].club_role == 3 and not a.midway.state.height
		and not b.midway.state.height and counters[0].controls.pressure.length() < .01,
		"watcher has no control of either theatre")
	await tap(root, KEY_F10)
	verify(not a.midway.active() and b.midway.phase == 3, "watcher leaves without a forfeit")
	await tap(panel, KEY_ESCAPE)
	verify(counters[1].mode == -1 and not b.midway.active(), "Escape releases the player")
	verify(await until(func(): return observer.midway.phase == 6, 2.), "other player sees departure")
	verify(cash() == bags and a.coins == 5 and b.coins == 5 and observer.coins == 4,
		"abandoning a relay never pays")
	verify(records() == book_before, "no solo record on leaving a relay")


func solo():
	var counter = counters[0]
	var m = machines[0]
	demo.errands.pennies = 0
	await tap(root, KEY_SPACE)
	verify(not counter.midway_solo and a.coins == 5 and demo.errands.pennies == 0,
		"no credit or club charge with empty carpetbag")
	await tap(root, KEY_F9)
	verify(await until(func(): return a.midway.phase == 1, 3.), "empty purse can pair")
	await tap(root, KEY_F9)
	demo.errands.pennies = bags[0]
	await tap(root, KEY_SPACE)
	verify(counter.midway_solo and not a.midway.active() and m.phase == m.PLAY,
		"local credit starts the original run")
	await tap(root, KEY_SPACE)
	verify(m.track.height > 70. and m.club_role == -1, "solo space bar lifts the runner")
	await shot("solo")
	verify(demo.errands.pennies == bags[0] - 1 and a.coins == 5, "one carpetbag penny only")
	await tap(root, KEY_ESCAPE)
	verify(counter.mode < 0 and not a.midway.at_glass, "step away to the arcade")
	verify(records() != book_before and m.best > 0, "solo score written on exit")
	demo.stand.clear()
	await create_timer(.38).timeout
	verify(counter.club_midway == null, "no stale Midway link after leaving the club")
	look_from(demo, counter.get_parent().to_global(SIGHT))
	await tap(root, KEY_E)
	verify(counter.mode == counter.midway_slot() and demo.errands.pennies == bags[0] - 2,
		"ordinary admission still costs a local penny")
	await tap(root, KEY_SPACE)
	verify(m.phase == m.PLAY and demo.errands.pennies == bags[0] - 2,
		"no further charge to run outside the club")
	await tap(root, KEY_ESCAPE)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_midway",
		"scope": "Two rendered cities and a third TCP seat on one PC. Staged approaches.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"metrics": metrics, "checks": checks, "status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
