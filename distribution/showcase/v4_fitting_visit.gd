extends "v4_enamel.gd"
## Two private TCP club seats in distinct rendered worlds on one QA process.
## Stage the approaches, then buy, install, invite and drag via viewport input.
const CLOCK = 1
const BIT = 1 << CLOCK
const NEUTRAL = 7
const LOW = 3
const HIGH = 13
var samples = []
var base_height


func printing():
	# Let both deferred street scenes settle before starting a TCP handshake.
	await create_timer(3.).timeout
	for city in [demo, sun]:
		city.street_scene.house.next_practice = 99999.
	if not await sign_in(demo) or not await sign_in(sun):
		for city in [demo, sun]:
			var link = city.stand.jam
			print("FITTING SIGNIN ", city.stand.dedicated, " / ", link.message,
				" / ", link.get("stage"), " / ", link.get("age"))
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(a.seat != b.seat and a.coins == 4 and b.coins == 4, "two fresh club households")
	for city in [demo, sun]:
		await enter_flat(city)
		await purchase(city)
		if failures:
			return
	base_height = height(demo)
	verify(absf(base_height - height(sun)) < .001, "identical clocks on the original hook")
	await position_at_bed(sun)
	await shift_clock(sun, LOW)
	if failures:
		return
	verify(positioned(demo, NEUTRAL), "a private visitor's adjustment stays private")
	await invite_at_gate()
	if not failures:
		await shared_visit()


func shared_visit():
	await enter_flat(sun)
	verify(await until(func(): return positioned(sun, LOW), 5.) and not b.shared,
		"early arrival keeps their own low clock")
	await enter_flat(demo)
	verify(await until(func(): return a.shared and b.shared and positioned(sun, NEUTRAL), 5.),
		"only two residents present can share the host's wall")
	if failures:
		return
	await position_at_bed(demo)
	await position_at_bed(sun)
	await together("before")
	await check_guest()
	if failures:
		return
	await shift_clock(demo, 0, true)
	if failures:
		return
	await shift_clock(demo, HIGH)
	if failures:
		return
	var replicated = await until(func(): return positioned(sun, HIGH) and a.shared and b.shared, 5.)
	verify(replicated and absf(height(demo) - height(sun)) < .002,
		"guest sees the same physical clock rise on release")
	await together("raised")
	await tap(panel, KEY_N)
	verify(await until(func(): return not a.kind and not b.kind and positioned(sun, LOW), 5.),
		"leaving restores the visitor's low clock")
	verify(positioned(demo, HIGH), "the host's clock remains raised")
	await together("apart")
	if not failures:
		await pack_and_rejoin()


func purchase(city):
	var view = city.get_viewport()
	var jam = city.stand.jam
	verify(await until(func(): return jam.home and jam.voices == 4, 5.),
		"private 4B piano channel ready")
	await tap(view, KEY_F8)
	await tap(view, KEY_PERIOD)
	verify(jam.shelf and jam.item == CLOCK, "selected station clock in the collection")
	if failures:
		return
	await tap(view, KEY_ENTER)
	verify(await until(func(): return jam.owned == BIT and jam.coins == 2, 4.),
		"one clock purchased")
	await tap(view, KEY_ENTER)
	verify(await until(func(): return jam.placed == BIT and showing_clock(city), 4.),
		"the installed miniature has a clock on the wall")
	await tap(view, KEY_F8)
	verify(not jam.shelf and stop_of(jam) == NEUTRAL, "collection closed at standard height")


func showing_clock(city):
	return (is_instance_valid(city.keepsake)
		and city.keepsake.modules[CLOCK].is_visible_in_tree()
		and city.keepsake.accents[CLOCK].is_visible_in_tree())


func height(city):
	var wall_clock = city.keepsake.accents[CLOCK]
	return city.street_scene.house.to_local(wall_clock.global_position).y


func stop_of(jam):
	return (jam.furnishings >> (CLOCK * 4)) & 15


func positioned(city, expected):
	if stop_of(city.stand.jam) != expected or not showing_clock(city):
		return false
	var y = base_height + (expected - NEUTRAL) * .05
	return absf(height(city) - y) < .003


func position_at_bed(city):
	var h = city.street_scene.house
	var at = Vector3(2.11, 10.29, -5.28) if city == demo else Vector3(1.21, 10.29, -4.26)
	locate(city, h, at)
	await create_timer(.4).timeout
	await aim_clock(city)


func aim_clock(city):
	var target = city.keepsake.grip_at(CLOCK, stop_of(city.stand.jam))
	look_from(city, target)
	await create_timer(.28).timeout
	var camera = city.player.camera
	print("4B AIM ", city.stand.jam.seat, " at ", camera.global_position,
		" goal ", target, " hover ", city.arranger.hover)
	verify(camera.is_position_in_frustum(target) and camera.global_position.distance_to(target) < 3.5,
		"camera framing and reach")


func invite_at_gate():
	for city in [demo, sun]:
		var h = city.street_scene.house
		h.exit_house()
		var spot = h.gate + Vector3(-.72 if city == demo else .72, .08, 2.14)
		locate(city, h, h.to_local(spot))
	await face_each_other()
	verify(await until(func(): return (demo.stand.nearby.has(b.seat)
		and sun.stand.nearby.has(a.seat)), 5.), "meet on the street")
	await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == b.seat, "select visitor")
	await tap(root, KEY_V)
	verify(await until(func(): return b.kind == b.INVITE and a.kind == a.INVITE, 4.),
		"invitation reaches visitor")
	await tap(panel, KEY_Y)
	verify(await until(func(): return b.kind == b.VISIT and a.kind == a.VISIT, 4.),
		"visitor accepts at the door")


func click_at(city, button = MOUSE_BUTTON_LEFT):
	var view = city.get_viewport()
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.position = view.get_visible_rect().get_center()
		event.button_index = button
		event.pressed = down
		view.push_input(event, true)
		await process_frame
	await create_timer(.15).timeout


func move_hand(city, dy):
	var view = city.get_viewport()
	var event = InputEventMouseMotion.new()
	event.position = view.get_visible_rect().get_center()
	event.relative = Vector2(0, dy)
	event.screen_relative = event.relative
	view.push_input(event, true)
	await process_frame


func check_guest():
	var owner_rev = a.revision
	var visitor_rev = b.revision
	var tick = b.latest
	await click_at(sun)
	verify(sun.arranger.held == -1, "a visitor cannot take the host's clock")
	await move_hand(sun, 72.)
	verify(await until(func(): return b.latest >= tick + 3, 4.), "visitor receives fresh state")
	verify(a.revision == owner_rev and b.revision == visitor_rev
		and positioned(sun, NEUTRAL) and positioned(demo, NEUTRAL),
		"visitor input leaves both layouts unchanged")
	await aim_clock(sun)


func shift_clock(city, destination, cancel = false):
	var jam = city.stand.jam
	var fitting = city.arranger
	var start = stop_of(jam)
	var rev = jam.revision
	await aim_clock(city)
	verify(await until(func(): return fitting.hover == CLOCK, 3.), "clock under cursor")
	if failures:
		return
	await click_at(city)
	verify(fitting.held == CLOCK and jam.revision == rev, "first click takes clock")
	if failures:
		return
	var original = height(city)
	var amount = start - destination
	for step in absi(amount):
		await move_hand(city, signi(amount) * 24.)
	var goal = original - .05 * amount
	var moved = await until(func(): return absf(height(city) - goal) < .003, 2.)
	verify(moved and fitting.held == CLOCK, "physical clock follows mouse to stop %d" % destination)
	samples.append({"start": start, "destination": destination, "before_y": original,
		"held_y": height(city), "cancel": cancel, "shared": jam.shared})
	print("4B DRAG ", samples.back())
	var tick = jam.latest
	verify(await until(func(): return jam.latest >= tick + 3, 4.), "owner receives fresh state")
	verify(stop_of(jam) == start and jam.revision == rev, "preview is uncommitted")
	if jam.shared:
		verify(positioned(sun, start), "guest sees the previous arrangement while held")
		await together("preview_cancel" if cancel else "preview")
	await click_at(city, MOUSE_BUTTON_RIGHT if cancel else MOUSE_BUTTON_LEFT)
	verify(fitting.held < 0, "released the physical grip")
	var expected = start if cancel else destination
	var version = rev if cancel else rev + 1
	var restored = await until(func(): return (positioned(city, expected)
		and jam.revision == version and not jam.processing_order and jam.command.is_empty()), 4.)
	verify(restored, "cancel restores position" if cancel else "second click saves exactly once")
	if not restored:
		print("4B REPLY ", jam.notice, " rev ", jam.revision, " stop ", stop_of(jam))
	verify(jam.coins == 2 and jam.placed == BIT, "moving a clock is free")


func pack_and_rejoin():
	await tap(root, KEY_F8)
	verify(a.item == CLOCK and a.shelf, "station clock still selected")
	await tap(root, KEY_ENTER)
	verify(await until(func(): return not a.placed and not showing_clock(demo), 4.),
		"packing removes both miniature and full clock")
	await tap(root, KEY_ENTER)
	verify(await until(func(): return positioned(demo, HIGH), 4.), "reinstall remembers hook")
	await tap(root, KEY_F8)
	var saved = a.revision
	demo.stand.clear()
	await create_timer(.8).timeout
	if not await sign_in(demo):
		return
	a = demo.stand.jam
	verify(await until(func(): return (a.home and a.revision == saved
		and a.placed == BIT and positioned(demo, HIGH)), 5.), "club reconnect restores high hook")
	verify(positioned(sun, LOW) and a.coins == 2 and b.coins == 2,
		"two independent homes and balances remain")
	await together("rejoin")


func _save_checks():
	var sources = {"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")}
	for helper in ["v4_walk", "v4_city_pair", "v4_enamel", "v4_second_city"]:
		sources[helper] = FileAccess.get_sha256(folder + "/" + helper + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_fitting_visit",
		"scope": "Two rendered cities in one process. Staged positions and synthetic input.",
		"source": sources, "moves": samples, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
