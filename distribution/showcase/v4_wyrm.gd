extends "v4_enamel.gd"
## Reuse the two separate rendered city boots, viewports and profile isolation.
## Join from the street and play via cabinet inputs, never by setting a score.
var pilot
var engineer
var observer
var moon_counter
var sun_counter
var first_cash
var second_cash
var guest_at
var photos = {}
var last_frame = 0
var max_gap = 0
var last_stage = []


class Third:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://glass_guest.key"


# The camera still records the actual frame at each cue. Save to disk after
# play so a slow report drive cannot halt the three sockets on this thread.
func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	print("PROFILE ", label, " fps ", Engine.get_frames_per_second(), " draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	photos[label] = root.get_texture().get_image()


func together(label):
	await create_timer(.9).timeout
	await shot(label)
	photos[label + "_guest"] = panel.get_texture().get_image()


func printing():
	await play_cabinets()
	for label in photos:
		var image: Image = photos[label]
		if image.get_width() > 1920:
			image.resize(1920, roundi(1920.0 * image.get_height() / image.get_width()))
		verify(image.save_jpg(folder + "/" + label + ".jpg", .93) == OK, "save view " + label)
	photos.clear()


func play_cabinets():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	pilot = a.wyrm
	engineer = b.wyrm
	first_cash = demo.errands.pennies
	second_cash = sun.errands.pennies
	verify(a.seat != b.seat and a.coins == 4 and b.coins == 4, "separate fresh wallets")
	moon_counter = await enter_glass(demo, .32)
	if failures:
		return
	sun_counter = await enter_glass(sun, -.32)
	if failures:
		return
	verify(
		demo.errands.pennies == first_cash and sun.errands.pennies == second_cash,
		"approaching either cabinet costs nothing"
	)
	verify(
		moon_counter != sun_counter and moon_counter.controls != sun_counter.controls,
		"independent controls and cabinets"
	)
	await together("ready")
	await tap(root, KEY_F10)
	verify(not pilot.active() and not a.playback and not a.offer, "empty cabinet cannot be watched")
	await tap(root, KEY_F9)
	verify(
		await until(func(): return pilot.phase == 1 and pilot.role == 1, 2.),
		"Moon waiting at steering control"
	)
	verify(not engineer.active(), "standing at the same glass does not enrol Sun")
	await shot("wait")
	await aisle()
	if failures:
		return
	observer = Third.new()
	guest_at = demo.player.global_position + Vector3(.18, 0, -.23)
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	verify(observer.connect_club("127.0.0.1", code) == OK, "third spectator connection")
	process_frame.connect(pump)
	verify(await until(func(): return observer.seat == 3 and observer.wyrm._can_play, 6.),
		"third client joins beside the cabinet")
	observer.wyrm.join(true)
	verify(await until(func(): return observer.wyrm.role == 3 and pilot.audience == 1, 2.),
		"observer watches with neither control")
	if not failures:
		await win()
	if not failures:
		await rematch()
	process_frame.disconnect(pump)
	observer.stop()
	if not failures:
		await solo()


func aisle():
	await tap(panel, KEY_ESCAPE)
	var hall = sun_counter.get_parent()
	look_from(sun, hall.to_global(hall.MARKS[0] + Vector3.UP * 1.31))
	verify(
		await until(
			func(): return engineer.window == pilot.cells and sun_counter._showing_round, 2.
		),
		"passerby sees live tiles from the aisle"
	)
	verify(
		sun_counter.mode == -1 and not engineer.active() and not pilot.audience,
		"looking grants no role and takes no place"
	)
	verify("Partner wanted" in hall.post.hint.text, "invitation at the cabinet")
	await together("window")
	verify(same_tiles(sun_counter, pilot.cells), "aisle paints the pilot’s actual 384 cells")
	var display = sun_counter.controls.works.dots
	var white = display.get_instance_color(pilot.cells.find(5))
	verify(white.r > .95 and white.g > .95 and white.b > .95, "physical head tile lit")
	look_from(sun, hall.to_global(Vector3(14., 1.5, 55.)))
	verify(
		await until(func(): return not engineer.window and not sun_counter._showing_round, 1.),
		"looking away restores attract mode"
	)
	look_from(sun, hall.to_global(hall.MARKS[0] + Vector3.UP * 1.31))
	await create_timer(.28).timeout
	await tap(panel, KEY_E)
	verify(sun_counter.mode == 0 and not engineer.active(), "return to the machine still optional")


func pump():
	var now = Time.get_ticks_msec()
	var gap = now - last_frame if last_frame else 0
	max_gap = maxi(gap, max_gap)
	last_frame = now
	var stage = [pilot.phase, engineer.phase, observer.wyrm.phase]
	if gap > 300 or stage != last_stage:
		print("WYRM seats ", now, " frame gap ", gap, " ", stage,
			" ", [pilot.note, engineer.note, observer.wyrm.note])
		last_stage = stage
	if observer.net:
		observer.wyrm.at_glass = true
		observer.step(
			demo.get_process_delta_time(), ["arcade", guest_at, PI * .5, false],
			[1, 1, 1, 1, 1], 0.
		)


func enter_glass(city, offset):
	var hall = city.parked_bar.post.resident_hall
	locate(city, hall, Vector3(14., .06, 49.8))
	await create_timer(.5).timeout
	verify(await until(func(): return city.district() == "arcade", 5.), "enter arcade from street")
	if failures:
		return null
	await reach(city, hall, Vector2(14., 51.48 + offset))
	look_from(city, hall.to_global(hall.MARKS[0] + Vector3.UP * 1.31))
	await create_timer(.37).timeout
	print("WYRM approach ", city.player.global_position, " glass ", hall.to_global(hall.MARKS[0]),
		" aimed ", hall._aim(), " hint ", hall.post.hint.text)
	verify(hall._aim() == 0 and hall.target == 0, "aimed at real cabinet")
	verify("free" in hall.post.hint.text, "both prices at approach")
	if city == demo:
		await shot("approach")
	await tap(city.get_viewport(), KEY_E)
	verify(hall.counter.mode == 0 and hall.counter.controls.visible, "real use key raises gloves")
	verify(hall.counter.club_wyrm == city.stand.jam.wyrm, "independent club link mounted")
	verify(hall.counter.solo_credit.is_valid(), "solo credit awaits deliberate solo press")
	return hall.counter


func pad_event(view, k, down):
	var e = InputEventJoypadButton.new()
	e.device = 5
	e.button_index = k
	e.pressed = down
	view.push_input(e, true)


func quick(view, k):
	await send_key(view, k, true)
	await send_key(view, k, false)


func see_phase(stage):
	return pilot.phase == stage and engineer.phase == stage and observer.wyrm.phase == stage


func in_sync():
	return pilot.cells == engineer.cells and pilot.cells == observer.wyrm.cells


func same_tiles(counter, face):
	if face.size() != 384:
		return false
	for i in 384:
		var ink = 6 if face[i] == 0 and i % 32 <= 10 else face[i]
		var pixel = counter.dots.get_pixel(i % 32, i >> 5)
		if pixel.to_html(false) != counter.WYRM_INKS[ink].to_html(false):
			return false
	return true


func win():
	pad_event(panel, JOY_BUTTON_X, true)
	await process_frame
	pad_event(panel, JOY_BUTTON_X, false)
	verify(await until(func(): return see_phase(2), 2.), "controller accepts second control")
	if failures:
		print("SECOND ", [pilot.phase, engineer.phase, observer.wyrm.phase, engineer.note])
		return
	verify(engineer.role == 2 and "You stack" in sun_counter.detail.text, "operator assigned")
	verify("You steer" in moon_counter.detail.text, "pilot assigned")
	verify(
		pilot.generation == engineer.generation and pilot.generation == observer.wyrm.generation,
		"three independent sockets agree on one round"
	)
	verify(in_sync(), "all players see the same pink opening piece")
	await together("start")
	verify(
		"F9" in moon_counter.guide.text and "X" in sun_counter.guide.text,
		"keyboard and pad prompts belong to separate seats"
	)
	verify(
		same_tiles(moon_counter, pilot.cells) and same_tiles(sun_counter, pilot.cells),
		"both physical plates match all 384 authoritative cells"
	)
	verify(await until(func(): return see_phase(3), 4.), "shared countdown on host clock")
	if failures:
		return
	await quick(root, KEY_SPACE)
	verify(moon_counter.controls.pulse.y == 0. and not pilot.slams, "pilot cannot slam")
	pad_event(panel, JOY_BUTTON_A, true)
	await process_frame
	pad_event(panel, JOY_BUTTON_A, false)
	verify(await until(func(): return sun_counter.controls.pressure.y > .16, .27),
		"operator glove presses right key")
	verify(await until(func(): return pilot.slams == 1, .65), "remote slam received")
	verify(await until(func(): return engineer.tick >= 4, 1.4), "gold brings a fresh piece")
	await quick(panel, KEY_UP)
	verify(sun_counter.controls.left == Vector2.UP, "stacker leans the left lever")
	verify(
		await until(func(): return pilot.cells.slice(6 * 32, 7 * 32).has(2), .8),
		"shift reached the shared tray"
	)
	verify(pilot.score == 1 and pilot.cells.count(2) == 4, "piece shifted before carving")
	await shot("carve")
	await until(func(): return pilot.tick >= 12, 2.4)
	print("TURN down ", pilot.tick, " score ", pilot.score)
	await quick(root, KEY_DOWN)
	await until(func(): return pilot.tick >= 13, .55)
	print("TURN left ", pilot.tick, " score ", pilot.score)
	await quick(root, KEY_LEFT)
	verify(await until(func(): return see_phase(4), 2.), "crew beats the house")
	print("FINISH ", [pilot.phase, engineer.phase, observer.wyrm.phase, pilot.tick,
		pilot.score, pilot.slams, a.coins, b.coins, observer.coins])
	await together("result")
	if failures:
		return
	verify(in_sync() and pilot.score >= 5 and pilot.slams == 1, "same winning plate for all")
	verify(
		pilot.paid == 1 and engineer.paid == 1 and not observer.wyrm.paid
		and a.coins == 5 and b.coins == 5 and observer.coins == 4,
		"only the two players get one club penny each"
	)
	verify(not moon_counter.running and not sun_counter.running, "solo simulations remain asleep")
	verify(
		demo.errands.pennies == first_cash and sun.errands.pennies == second_cash,
		"winning leaves both local purses untouched"
	)


func rematch():
	await quick(root, KEY_F9)
	await quick(panel, KEY_F9)
	observer.wyrm.leave()
	await create_timer(.45).timeout
	verify(not pilot.active() and not engineer.active(), "players leave the result independently")
	await tap(panel, KEY_F9)
	await tap(root, KEY_F10)
	verify(pilot.role == 3 and engineer.role == 1 and pilot.audience == 1, "watch on Moon screen")
	observer.wyrm.join(false)
	verify(await until(func(): return see_phase(2), 2.), "new pair with former watcher")
	await together("audience")
	verify("Watching" in moon_counter.detail.text, "spectator sees a watching guide")
	await until(func(): return see_phase(3), 4.)
	await quick(root, KEY_SPACE)
	await quick(root, KEY_DOWN)
	verify(not pilot.slams and not moon_counter.controls.pulse.length(), "no spectator controls")
	await tap(root, KEY_F10)
	verify(not pilot.active() and engineer.phase == 3, "watcher can leave a running round")
	await tap(panel, KEY_ESCAPE)
	verify(sun_counter.mode == -1 and not engineer.active(), "escape releases the operator")
	verify(await until(func(): return observer.wyrm.phase == 7, 2.), "partner sees departure")
	verify(a.coins == 5 and b.coins == 5, "abandoned game never pays")


func solo():
	var cash = demo.errands.pennies
	await create_timer(6.2).timeout
	demo.errands.pennies = 0
	await tap(root, KEY_SPACE)
	verify(
		not moon_counter.running and moon_counter.solo_credit.is_valid() and a.coins == 5,
		"empty carpetbag cannot start solo or debit a club wallet"
	)
	await tap(root, KEY_F9)
	verify(
		await until(func(): return pilot.phase == 1, 8.),
		"empty carpetbag can still join the club cabinet"
	)
	await tap(root, KEY_F9)
	demo.errands.pennies = cash
	await tap(root, KEY_SPACE)
	verify(moon_counter.running and not pilot.active(), "local WYRM still playable")
	verify(demo.errands.pennies == cash - 1 and a.coins == 5, "one local solo credit only")
	await shot("solo")
	verify(await until(func(): return not moon_counter.running, 6.), "solo crash")
	await tap(root, KEY_SPACE)
	verify(moon_counter.running and demo.errands.pennies == cash - 1, "retry keeps same credit")
	await tap(root, KEY_ESCAPE)
	verify(moon_counter.mode == -1 and not pilot.at_glass, "leave back to arcade")
	demo.stand.clear()
	await create_timer(.35).timeout
	verify(moon_counter.club_wyrm == null, "solo hall drops old link")
	look_from(demo, moon_counter.get_parent().to_global(Vector3(12.38,1.31,51.48)))
	await tap(root, KEY_E)
	verify(moon_counter.mode == 0 and demo.errands.pennies == cash - 2, "original local admission")
	verify(not moon_counter.solo_credit.is_valid(), "no double charge outside club")
	await tap(root, KEY_ESCAPE)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_wyrm",
		"metrics": {"max_gap_ms": max_gap},
		"scope": "Two rendered worlds and a third TCP seat sharing one process. Staged approach.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
