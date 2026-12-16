extends "v4_enamel.gd"
## Two rendered cities, private histories, one dedicated club on loopback.
## The arrival at each flat is staged. Only ordinary input drives the line and replies.
var apartments = []
var links = []
var screens = []
var photos = {}
var chapters = []
var max_gap = 0
var last_at = 0
var previous_states = []


func run():
	# v4_walk._initialize refuses any unisolated profile before reaching here.
	if FileAccess.file_exists("user://v4_calls.cfg") or FileAccess.file_exists(guest_file):
		verify(false, "fresh isolated club profiles")
		finish()
		return
	var history = ConfigFile.new()
	history.set_value("calls", "completed", 3)
	verify(history.save("user://v4_calls.cfg") == OK, "Moon has already answered three")
	household(guest_file, 4, 3, 0, 0)
	guest_digest = FileAccess.get_sha256(guest_file)
	await super()


func printing():
	await _route_phones()
	# Avoid disk stalls on the game thread during the timed actions.
	for label in photos:
		var image: Image = photos[label]
		if image.get_width() > 1920:
			image.resize(1920, roundi(1920.0 * image.get_height() / image.get_width()))
		verify(image.save_jpg(folder + "/" + label + ".jpg", .94) == OK, "save " + label)
	photos.clear()


func _capture(label):
	await RenderingServer.frame_post_draw
	print(
		"PROFILE ",
		label,
		" fps ",
		Engine.get_frames_per_second(),
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	if links[0].line.ready == 3 and links[1].line.ready == 3:
		for city in [demo, sun]:
			var captions = city.bill.cues
			verify(
				city.bill.shared_card() and not captions.visible and captions.text == "",
				"no walking subtitle over " + label
			)
		verify(
			demo.bill.pair_text("F7") == "F7" and sun.bill.pair_text("F7") == "RB",
			"keys shown per player at " + label
		)
	photos[label] = root.get_texture().get_image()
	photos[label + "_guest"] = panel.get_texture().get_image()


func _trace_calls():
	var now = Time.get_ticks_msec()
	var gap = now - last_at if last_at else 0
	last_at = now
	max_gap = maxi(max_gap, gap)
	var states = []
	for link in links:
		var line = link.line
		states.append(
			[line.id, line.ready, line.serial, link.role, line.count, line.done, link.paused]
		)
	if states != previous_states or gap > 300:
		print("DREAMS ", now, " gap ", gap, " ", states)
		previous_states = states


func _route_phones():
	verify(demo.personal == 3 and sun.personal == 0, "unequal histories before club sign-in")
	if failures or not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	links = [a.dreams, b.dreams]
	screens = [root, panel]
	verify(not demo.table.mode and not sun.table.mode, "private table is off")
	verify(a.seat != b.seat and a.coins == 4 and b.coins == 4, "two club households")
	var bag = [demo.errands.pennies, sun.errands.pennies]
	for city in [demo, sun]:
		var h = city.street_scene.house
		h.enter(true)
		apartments.append(h)
	await create_timer(.65).timeout
	process_frame.connect(_trace_calls)
	for i in 6:
		if not failures:
			await _meet(i)
		if not failures:
			await perform(i)
		if not failures:
			await answers(i)
	process_frame.disconnect(_trace_calls)
	if failures:
		return
	verify(a.coins == 22 and b.coins == 22, "six club rewards including helper turns")
	verify(
		demo.errands.pennies == bag[0] + 9 and sun.errands.pennies == bag[1] + 18,
		"only new personal answers earn carpetbag pennies"
	)
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "guest private table unchanged")
	for city in [demo, sun]:
		var file = ConfigFile.new()
		verify(
			(
				file.load(city.calls_path) == OK
				and file.get_value("calls", "completed", 0) == 6
				and not file.has_section_key("calls", "pending")
				and not file.has_section_key("calls", "choice")
			),
			"six answers on disk without private response text"
		)
		var h = city.street_scene.house
		verify(h.rings[6].visible, "sixth Waking Cell transformation")
		await reach(city, h, Vector2(h.FLATS[5][1], -1.21))
		verify(h.address == -1, "walk out of the final apartment")
	verify(quiet() and a.net and b.net, "both players still in club after hanging up")
	await _capture("hall")
	await _walk_home()


func _walk_home():
	# Keep the real answers, purses and connections from the six calls.
	# Stage the doorway and walk the final metres to Peter's green post.
	for city in [demo, sun]:
		city.street_scene.house.exit_house()
	verify(
		await until(
			func():
				return (
					demo.memorial.roots.size() == 6 and sun.memorial.roots.size() == 6
					and a.walk.state.cases == 6 and b.walk.state.cases == 6
					and a.where == "street" and b.where == "street"
				),
			5.
		),
		"last answer opens the full walk on both live connections"
	)
	if failures:
		return
	verify(not a.walk.state.visits and not b.walk.state.visits, "no automatic stamps for answers")
	for city in [demo, sun]:
		var post = city.memorial.roots[1]
		locate(city, post, Vector3(-.52 if city == demo else .52, .085, 3.54))
		look_from(city, post.to_global(Vector3(0., 1.52, 0.)))
	await create_timer(.48).timeout
	await reach(demo, demo.memorial.roots[1], Vector2(-.48, 1.68))
	verify(
		await until(func(): return a.walk.state.visits == 2 and b.walk.state.visits == 2, 5.),
		"the same club witnesses Peter’s letter"
	)
	verify(demo.book.owns(37) and not sun.book.owns(37), "only Moon has reached the letter")
	await reach(sun, sun.memorial.roots[1], Vector2(.48, 1.68))
	verify(await until(func(): return sun.book.owns(37), 3.), "Sun walks in for Letter pigeon")
	verify(
		a == demo.stand.jam and b == sun.stand.jam and a.net and b.net
		and a.coins == 22 and b.coins == 22 and not demo.bill.menu and not sun.bill.menu,
		"walk after calls keeps both connections, rewards and control"
	)
	for city in [demo, sun]:
		look_from(city, city.memorial.roots[1].to_global(Vector3(0., 1.55, .08)))
	await _capture("postscript")


func quiet():
	return not links[0].active() and not links[1].active()


func button(seat, down, code = JOY_BUTTON_RIGHT_SHOULDER):
	var event = InputEventJoypadButton.new()
	event.device = seat
	event.button_index = code
	event.pressed = down
	screens[seat].push_input(event, true)
	await process_frame


func click_pad(seat, code):
	await button(seat, true, code)
	await button(seat, false, code)
	await create_timer(.30).timeout


func _hold(seat, down):
	if seat == 0:
		await send_key(root, KEY_F7, down)
	else:
		await button(1, down)


func _strike(seat):
	await _hold(seat, true)
	await _hold(seat, false)
	await create_timer(.16).timeout


func live(i):
	for link in links:
		if link.line.id != i or link.line.ready != 3 or link.paused or link.line.age < 0.:
			return false
	return true


func _meet(i):
	for seat in 2:
		var h = apartments[seat]
		var city = demo if seat == 0 else sun
		var loc = h.FLATS[i]
		var point = Vector3(loc[1], loc[0] * h.H + .09, -3.37)
		locate(city, h, point + Vector3(.54 if seat == 0 else -.47, 0., 0.))
		await process_frame
		look_from(city, h.to_global(point + Vector3(0., 1.25, -2.5)))
	verify(
		await until(
			func(): return apartments[0].address == i and apartments[1].address == i and quiet(), 4.
		),
		"both at phone " + str(i)
	)
	if failures:
		return
	await create_timer(.36).timeout
	if i == 0:
		await _strike(0)
		verify(await until(func(): return links[0].line.ready == 1, 4.), "offer by F7")
		verify(not links[1].active(), "nearby player is never enrolled automatically")
		await _capture("offer")
		await tap(root, KEY_N)
		verify(await until(quiet, 3.) and a.coins == 4 and b.coins == 4, "cancel for free")
		await create_timer(.35).timeout
		await _strike(1)
		verify(await until(func(): return links[1].line.ready == 1, 3.), "offer by RB")
		await click_pad(1, JOY_BUTTON_Y)
		verify(await until(quiet, 3.) and b.coins == 4, "controller cancels for free")
		await create_timer(.35).timeout
	if failures:
		return
	await _strike(0)
	verify(await until(func(): return links[0].line.ready == 1, 4.), "waiting " + str(i))
	if failures:
		return
	await _strike(1)
	verify(await until(func(): return live(i), 8.), "RB joins, countdown ends " + str(i))
	if failures:
		return
	var expected = 1 if i < 3 else i % 2
	verify(
		(
			links[0].role == 0
			and links[1].role == 1
			and links[0].line.serial == links[1].line.serial
			and links[0].line.lead == expected
			and links[1].line.lead == expected
		),
		"common line with correct roles " + str(i)
	)
	verify(a.roster.is_empty() and b.roster.is_empty(), "no room poses " + str(i))
	for city in [demo, sun]:
		verify(city.street_scene.hint.self_modulate.a == 0., "one phone overlay " + str(i))


func _interruption():
	await _hold(0, true)
	verify(await until(func(): return links[1].line.holds[0], 2.), "keyboard hold mirrored")
	demo.pause_card.present()
	await _hold(0, false)
	verify(
		await until(func(): return paused and links[0].paused and links[1].paused, 3.),
		"pause reaches the dedicated line"
	)
	await create_timer(.26).timeout
	var frozen = links[0].line.age
	await create_timer(.4).timeout
	verify(absf(links[0].line.age - frozen) < .02, "clock frozen on pause")
	demo.pause_card.dismiss()
	verify(await until(func(): return live(0), 3.), "line resumes")
	verify(not links[0].line.holds[0] and not links[1].line.holds[0], "resume clears hold")
	await _strike(1)
	verify(links[0].line.count == 0, "cannot erase without help")


func _clock_game(d, lead, mate):
	await _interruption()
	if failures:
		return
	await _hold(mate, true)
	verify(await until(func(): return links[lead].line.holds[mate], 2.), "clock held")
	await _capture("clock")
	for mark in 3:
		await until(func(): return d.age >= mark * .84, 2.)
		await _strike(lead)
		verify(await until(func(): return d.count == mark + 1, 1.), "erasure " + str(mark))
	await _hold(mate, false)
	verify(await until(func(): return d.progress > .29, 2.6), "quiet clock")
	await _capture("quiet")


func _paper_game(d, lead, mate):
	await _strike(lead)
	verify(d.count == 0, "no crossing an unfolded page")
	for j in 2:
		await _strike(mate)
		verify(
			await until(func(): return d.progress > .4 and d.progress < .82, 1.), "fold " + str(j)
		)
		if j == 0:
			await _capture("fold")
		await _strike(lead)
		if j == 0:
			verify(await until(func(): return d.count == 1, 1.), "first crossing")


func _tuning(d, lead, mate):
	await _hold(lead, true)
	verify(await until(func(): return d.dial > .39, 3.), "find station")
	await _hold(mate, true)
	verify(await until(func(): return d.progress > .10, 1.), "listener opens channel")
	await _capture("signal")
	# Follow the meter until the private question replaces it.
	var up = true
	var deadline = Time.get_ticks_msec() + 4500
	while links[0].active() and Time.get_ticks_msec() < deadline:
		if up and d.dial >= .57:
			up = false
			await _hold(lead, false)
		elif not up and d.dial <= .43:
			up = true
			await _hold(lead, true)
		else:
			await process_frame
	await _hold(lead, false)
	await _hold(mate, false)


func _record_game(d, lead, mate):
	verify(demo.sunday.playing and sun.sunday.playing, "both hear the record")
	await until(func(): return d.dial > .38 and d.dial < .53, 4.)
	await _strike(lead)
	verify(await until(func(): return d.count == 1, 1.), "needle stopped")
	await _hold(mate, true)
	verify(await until(func(): return d.progress > .67, 3.), "let the street in")
	await _capture("groove")
	for city in [demo, sun]:
		verify(
			city.rain.playing and city.rain.volume_db > city.sunday.volume_db,
			"street louder than disc"
		)
	await until(quiet, 3.)
	await _hold(mate, false)


func _cup_game(d, lead, mate):
	for shard in 3:
		await until(func(): return absf(d.dial - .5) < .065, 3.)
		await _hold(mate, true)
		await create_timer(.23).timeout
		verify(d.gold() and d.holds[mate], "steady saucer " + str(shard))
		if failures:
			await _hold(mate, false)
			return
		await until(func(): return d.progress > .62 and d.progress < .77, 3.)
		if shard == 1:
			await _capture("saucer")
		await _strike(lead)
		if shard < 2:
			verify(await until(func(): return d.count == shard + 1, 1.), "shard " + str(shard))
		await _hold(mate, false)
		await create_timer(.23).timeout


func _prints_game(d, lead, mate):
	await _strike(lead)
	verify(d.count == 1 << lead, "first shutter fired")
	verify(
		await until(func(): return d.count == 0, 1.5) and links[0].active(),
		"single exposure expires"
	)
	await _strike(mate)
	await _capture("prints")
	await _strike(lead)


func perform(i):
	var d = links[0].line
	var lead = d.lead
	var mate = 1 - lead
	match i:
		0:
			await _clock_game(d, lead, mate)
		1:
			await _paper_game(d, lead, mate)
		2:
			await _tuning(d, lead, mate)
		3:
			await _record_game(d, lead, mate)
		4:
			await _cup_game(d, lead, mate)
		5:
			await _prints_game(d, lead, mate)
	if failures:
		return
	var reel = apartments[1].reel
	verify(
		await until(
			func():
				return reel.visible and reel.stage == "reply" and sun.pending_reply == i and quiet(),
			7.
		),
		"Sun receives personal question " + str(i)
	)
	if failures:
		return
	if i < 3:
		verify(
			not apartments[0].reel.visible and demo.pending_reply < 0,
			"veteran skips completed question " + str(i)
		)
	else:
		verify(
			await until(func(): return apartments[0].reel.visible and demo.pending_reply == i, 2.),
			"Moon receives personal question " + str(i)
		)
	var earned = 4 + 3 * (i + 1)
	verify(
		await until(func(): return a.coins == earned and b.coins == earned, 2.),
		"equal club payment before private answers " + str(i)
	)
	verify(
		(
			not demo.sunday.playing
			and not sun.sunday.playing
			and not demo.rain.playing
			and not sun.rain.playing
		),
		"sound settles after " + str(i)
	)


func answer(seat):
	var reel = apartments[seat].reel
	if reel.choice != reel.YES[reel.id]:
		await click_pad(seat, JOY_BUTTON_DPAD_RIGHT)
	await click_pad(seat, JOY_BUTTON_A)


func _defer_answer(i):
	await click_pad(1, JOY_BUTTON_B)
	var reel = apartments[1].reel
	verify(not reel.visible and sun.pending_reply == i, "set question aside")
	var saved = ConfigFile.new()
	verify(
		(
			saved.load(sun.calls_path) == OK
			and saved.get_value("calls", "pending", -1) == i
			and not saved.has_section_key("calls", "choice")
		),
		"bookmark contains no choice"
	)
	await click_pad(1, JOY_BUTTON_A)
	verify(
		await until(func(): return reel.visible and reel.stage == "reply", 3.),
		"resume directly at private question"
	)
	verify(quiet() and b.coins == 16, "no repeat club reward when resuming")


func answers(i):
	await create_timer(.45).timeout
	await _capture("reply" + str(i))
	if i == 3:
		await _defer_answer(i)
	if i >= 3:
		await answer(0)
		verify(
			await until(func(): return apartments[0].open_case == i + 1, 5.),
			"Moon answers " + str(i)
		)
		verify(
			sun.personal == i and apartments[1].reel.stage == "reply",
			"Sun still has time " + str(i)
		)
		if i == 4:
			var reel = apartments[1].reel
			if reel.choice == reel.YES[i]:
				await click_pad(1, JOY_BUTTON_DPAD_RIGHT)
			await click_pad(1, JOY_BUTTON_A)
			verify(
				reel.reconsider and demo.personal == 5 and sun.personal == 4,
				"reconsideration stays private"
			)
			await _capture("reconsider")
	await answer(1)
	var completed = maxi(3, i + 1)
	verify(
		await until(
			func():
				return (
					demo.personal == completed
					and sun.personal == i + 1
					and apartments[1].open_case == i + 1
					and not apartments[1].reel.visible
				),
			6.
		),
		"separate histories " + str(i)
	)
	verify(
		apartments[1].rings[i + 1].visible and apartments[0].rings[completed].visible,
		"local Waking Cells " + str(i)
	)
	verify(a.coins == 7 + 3 * i and a.coins == b.coins, "answer leaves club balance " + str(i))
	chapters.append([i, demo.personal, sun.personal, a.coins, b.coins])


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var data = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_club_dreams",
		"scope":
		"Two rendered cities on one PC. Staged histories and approaches, simulated input, TCP.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"metrics": {"chapters": chapters, "max_gap_ms": max_gap},
		"status": "FAIL" if failures else "PASS"
	}
	file.store_string(JSON.stringify(data, "  "))
	file.close()
