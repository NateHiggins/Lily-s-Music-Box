extends "v4_enamel.gd"
## Use a fresh radio_fixture. Two rendered members and a late third Club
## client. Stage today's approach only. All ticket actions use viewport keys.
const KEYS = [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]
const PLACES = ["roof", "street", "shop", "arcade", "bar", "overlook"]
const Dates = preload("res://showcase/v4/daybook.gd")
const Calendar = preload("res://showcase/programme.gd")
var observer
var metrics = {"notes": [], "turns": []}
var purse
var wrong = false
var outing


class Newcomer:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://daily_third.key"


# The standard two-city fixture always drops both players from the roof.
# Wait for the venue's date before doing that, since some outings stay there.
func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await boot(demo, "Moon"):
		finish()
		return
	await press(KEY_1)
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	panel.handle_input_locally = true
	root.add_child(panel)
	var second = load(folder + "/v4_second_city.gd")
	if not second or not second.can_instantiate():
		verify(false, "guest script")
		finish()
		return
	sun = second.new()
	sun.host_city = demo
	sun.book.file = "user://sun_closet.cfg"
	sun.table.save_path = guest_file
	sun.calls_path = "user://sun_calls.cfg"
	sun.neighbourhood_path = "user://sun_neighbourhood.json"
	sun.enamel_path = "user://sun_enamel.cfg"
	panel.add_child(sun)
	if not await boot(sun, "Sun"):
		finish()
		return
	await process_frame
	sun.bill.menu = false
	verify(demo.world.get_world_3d() != sun.world.get_world_3d(), "separate physics worlds")
	verify(root.get_camera_3d() == demo.player.camera and panel.get_camera_3d() == sun.player.camera,
		"two player cameras")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _run_day()
	if failures and a and b:
		print("DAILY fail ", a.outing, " / ", b.outing, " ", a.where, " ", b.where)
		await together("daily-failure")
	if process_frame.is_connected(_witness):
		process_frame.disconnect(_witness)
	if observer:
		observer.stop()
	demo.stand.clear()
	sun.stand.clear()
	panel.queue_free()
	await process_frame
	await process_frame
	finish()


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


func _wallets():
	return [demo.errands.pennies, sun.errands.pennies, a.coins, b.coins]


func _live(jam):
	return jam.net and jam.orbit_enabled and jam.seat and jam.outing.size() == 12


func _phase(stage):
	return _live(a) and _live(b) and a.outing[4] == stage and b.outing[4] == stage


func _ticket(city, showing):
	if city.bill.daily.showing != showing:
		await tap(city.get_viewport(), KEY_END)
	verify(city.bill.daily.showing == showing and not paused, "unpaused daily card " + str(showing))


func _run_day():
	var clock = demo.daybook
	var local = Time.get_datetime_dict_from_system()
	var today = Dates.index_for(local.month, local.day)
	verify(today == clock.day(demo) and Dates.index_for(11, 10) == 0
		and Dates.index_for(11, 9) == 364 and Dates.index_for(2, 29) == Dates.index_for(2, 28),
		"civil date, annual seam and leap-day fallback")
	verify(absf(demo.preview_clock.position_minutes - clock.local_minute()) < .08,
		"solo sky opens on local time")
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(await until(func(): return _live(a) and _live(b), 7.), "both receive live almanacs")
	if failures:
		return
	verify(a.confirmed_id != b.confirmed_id and a.seat != b.seat, "independent club identities")
	purse = _wallets()
	metrics["before"] = purse
	outing = demo.bill.daily
	await _clock(today, local.month)
	await _ticket(demo, true)
	await _ticket(sun, true)
	if failures:
		return
	var page = outing.page
	var other = sun.bill.daily
	metrics["day"] = outing.day
	metrics["destination"] = [page.place, str(page.target), page.radius]
	verify(outing.day == today and other.day == today and page.place == other.page.place
		and page.target == other.page.target and page.radius == other.page.radius,
		"same day and geographic stop from both tickets")
	verify(outing.notes.size() == 8 and outing.notes == other.notes, "same eight-note phrase")
	if failures:
		return
	await together("daily-ticket")
	await tap(root, KEY_J)
	verify(await until(func(): return a.outing[4] == 1 and b.outing[4] == 0, 3.),
		"first J only queues one person")
	verify(await until(func(): return sun.bill.daily._queue_count == 1, 3.),
		"an unpaired visitor sees a waiting neighbour")
	await tap(panel, KEY_J)
	verify(await until(func(): return _phase(2), 7.), "matched after both opt in")
	if failures:
		return
	verify(a.outing.decode_u32(0) == b.seat and b.outing.decode_u32(0) == a.seat,
		"each ticket addresses the other member")
	for city in [demo, sun]:
		await _ticket(city, false)
	await _arrive(page)
	if failures:
		return
	process_frame.connect(_witness)
	await _duet()
	if not failures:
		await _next()
	metrics["after"] = _wallets()
	verify(_wallets() == purse, "outings leave personal and club wallets untouched")


func _clock(today, month):
	var start = a.minute
	var t = Time.get_ticks_msec()
	await create_timer(1.6).timeout
	var elapsed = (Time.get_ticks_msec() - t) * .001
	var civil = wrapf(a.minute - start, -262800., 262800.) * 60.
	metrics["clock_seconds"] = [elapsed, civil]
	verify(civil > 0. and absf(civil - elapsed) < .65, "one civil second per second")
	for city in [demo, sun]:
		var jam = city.stand.jam
		var at = floori(jam.minute / 1440.)
		verify(at == today and city.daybook.day(city) == at, "server date governs the outing")
		verify(city.parked_bar.show_id == Calendar.ORDER[month - 1], "seasonal default headliner")
		verify(absf(city.preview_clock.position_minutes - jam.minute) < .05,
			"roof follows server sky")
	demo.skywatch.take_back(demo)
	demo.preview_clock.seek(a.minute + 1440.)
	demo.refresh_weather()
	await create_timer(.42).timeout
	verify(demo.daybook.day(demo) == today and absf(demo.preview_clock.position_minutes
		- a.minute) > 1400., "personal preview cannot move the club date")
	await tap(root, KEY_L)
	verify(await until(func(): return (not demo.skywatch.personal
		and absf(demo.preview_clock.position_minutes - a.minute) < .05), 4.), "L restores live sky")


func _arrive(page):
	if page.place:
		for city in [demo, sun]:
			city._finish_roof(false)
		for city in [demo, sun]:
			var walk = func(): return (city.street_scene
				and city.street_scene.phase == city.street_scene.Phase.WALK)
			verify(await until(walk, 22.), "land in the street")
			if failures:
				return
			city.street_scene.house.next_practice = 99999.
			if page.place in [3, 4]:
				city.street_scene._enter(false, page.place == 3)
	await create_timer(.52).timeout
	for city in [demo, sun]:
		var anchor = city.world.bar_region
		var offset = Vector3.RIGHT * minf(.62, page.radius * .39)
		var feet = page.target + (offset if city == demo else -offset) + Vector3.UP * .06
		locate(city, anchor, anchor.to_local(feet))
	await face_each_other()
	var here = func(): return _phase(2) and a.outing[10] == 2 and b.outing[10] == 2
	verify(await until(here, 7.), "both within the live target radius and in wave range")
	verify(a.where == PLACES[page.place] and b.where == a.where, "both in today's venue")
	if failures:
		return
	await together("daily-rendezvous")
	for city in [demo, sun]:
		await _ticket(city, true)


func _witness():
	# Wrong-note feedback lasts one server reply, often shorter than a tap.
	for member in [a, b]:
		if _live(member) and member.outing[11] == 1:
			wrong = true
	if observer and observer.net:
		observer.step(demo.get_process_delta_time(), [a.where, demo.player.global_position
			+ Vector3(0., 0., .8), 0., false], [1, 1, 1, 1, 1], 0.)


func _step(n):
	if not _phase(3) or a.outing[8] != n or b.outing[8] != n:
		return false
	var mine = (a.seat < b.seat) == (n % 2 == 0)
	return n == 8 or (a.outing[9] == (1 if mine else 2) and b.outing[9] == (2 if mine else 1))


func _duet():
	await tap(root, KEY_ENTER)
	var first = func(): return _phase(2) and a.outing[5] & 1 and b.outing[5] & 2
	verify(await until(first, 3.), "one wave cannot start the tune")
	await tap(panel, KEY_ENTER)
	verify(await until(func(): return _step(0), 4.), "two waves reveal a shared first beat")
	if failures:
		return
	var lead = root if a.outing[9] == 1 else panel
	await tap(lead, KEYS[(outing.notes[0] + 1) % 4])
	verify(await until(func(): return wrong, 2.) and _step(0), "wrong key lets same member retry")
	if failures:
		return
	for n in 8:
		var view = root if a.outing[9] == 1 else panel
		var note = outing.notes[n]
		metrics.notes.append(note)
		metrics.turns.append("Moon" if view == root else "Sun")
		await tap(view, KEYS[note])
		verify(await until(func(): return _step(n + 1), 3.), "shared note %d" % [n + 1])
		if failures:
			return
		if n == 3:
			await together("daily-midway")
	await tap(root, KEY_ENTER)
	var stamped = func(): return _phase(3) and a.outing[5] & 4 and not (b.outing[5] & 4)
	verify(await until(stamped, 3.), "first stamp belongs to its owner")
	await tap(panel, KEY_ENTER)
	verify(await until(func(): return _phase(4), 4.), "second stamp completes both tickets")
	if failures:
		return
	verify((a.outing[5] & 12) == 12 and (b.outing[5] & 12) == 12, "two acknowledged stamps")
	verify(_wallets() == purse, "no cost or reward for playing together")
	await together("daily-final")
	await tap(root, KEY_TAB)
	verify(outing.reverse and not sun.bill.daily.reverse and not demo.errands.bag.visible,
		"Across Town opens locally without opening carpetbag")
	await together("daily-agenda")
	await tap(root, KEY_TAB)
	verify(not outing.reverse and _phase(4), "return to the same pair")


func _next():
	observer = Newcomer.new()
	var invite = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	observer.open_house = a.open_house
	verify(observer.connect_club("127.0.0.1", invite) == OK, "third local member calls")
	verify(await until(func(): return _live(observer), 7.), "third member has live calendar")
	if failures:
		return
	observer.daily_key = 1
	verify(await until(func(): return observer.outing[4] == 1, 3.), "third member opts in")
	if failures:
		return
	await tap(root, KEY_N)
	var fresh = func(): return (_live(a) and _live(b) and _live(observer) and a.outing[4] == 2
		and a.outing.decode_u32(0) == observer.seat and observer.outing.decode_u32(0) == a.seat
		and b.outing[4] == 5)
	verify(await until(fresh, 8.), "N pairs the first member with a different volunteer")
	if failures:
		return
	verify(a.outing[8] == 0 and observer.outing[8] == 0 and b.outing[5] & 4,
		"new pair starts fresh and the former partner retains the stamp")
	verify(observer.coins == 4, "joining never charges a new member")
	await together("daily-next")
	await tap(root, KEY_J)
	verify(await until(func(): return _phase(5) and observer.outing[4] == 0, 4.),
		"J releases both sides and both original stamps remain")
	for city in [demo, sun]:
		await _ticket(city, false)
		verify(not city.bill.menu and not city.errands.bag.visible
			and city.player.is_physics_processing(), "daily card yields to gameplay")
	await tap(root, KEY_F6)
	verify(demo.bill.signal_time > 0. and sun.bill.signal_time <= 0.,
		"normal wave works only in the active view after folding")
	await together("daily-resume")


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
		"production_runtime": false, "suite": "v4_daily",
		"scope": "Today's staged outing. Two rendered cities in one process and a third TCP member.",
		"source": source, "metrics": metrics, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
