extends "v4_city_pair.gd"
## One invitation from Half Baked to the first tenant. Two full game views
## share a renderer. Approaches are staged, then buttons and movement travel
## through the game. No substituted partner, progress, tickets or clocks.
var cities = []
var views = []
var trains = []
var stages = []
var journeys = []
var drift = 0.
var dance_samples = 0
var worst_clock_error = 0.
var lost_playback = 0


func route_pair():
	cities = [demo, sun]
	views = [root, panel]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for city in cities:
		city._finish_roof(false)
		verify(
			await until(
				func():
					return (
						city.street_scene
						and city.street_scene.phase == city.street_scene.Phase.WALK
					),
				24.
			),
			"street access"
		)
		if failures:
			return
		city.street_scene.house.next_practice = 99999.
		trains.append(city.street_scene.house.exterior.railway)
	await delivery()
	if not failures:
		await relay()
	if not failures:
		await ride(0)
	if not failures:
		await platform()
	if not failures:
		await ride(1)
	if not failures:
		await dance()
	if not failures:
		await home()
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "guest keeps original household")


func act(seat):
	for pressed in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_RIGHT_SHOULDER
		event.pressed = pressed
		event.device = seat
		views[seat].push_input(event, true)
		await process_frame
	await create_timer(.28).timeout


func milestone(index, amount):
	var ok = await until(
		func(): return demo.table.state.chapter == index and sun.table.state.chapter == index, 2.
	)
	verify(ok, "both reached chapter " + str(index))
	verify(
		demo.table.state.purse == amount and sun.table.state.purse == amount,
		"joint purse " + str(amount)
	)
	stages.append([demo.table.state.chapter, sun.table.state.chapter, demo.table.state.purse])


func delivery():
	await milestone(0, 0)
	var a = demo.street_scene.grocery
	var b = sun.street_scene.grocery
	locate(demo, a, Vector3(.28, .12, -3.75))
	locate(sun, b, Vector3(1.68, .12, -5.16))
	await face_each_other()
	verify(demo.district() == "shop" and sun.district() == "shop", "both in Half Baked")
	await act(0)
	await milestone(1, 0)
	verify(a.carried.visible and a.carrying and not b.carrying, "only Moon has the delivery")
	if failures:
		return
	await together("pickup")
	await act(0)
	await milestone(2, 0)
	verify(b.carried.visible and b.carrying and not a.carrying, "one quart changes hands")
	await together("handoff")
	locate(demo, a, Vector3(0., .12, -3.05))
	locate(sun, b, Vector3(-.31, .12, -2.7))
	await create_timer(.6).timeout
	look_from(sun, b.to_global(Vector3(-1.474, 1.769, -2.097)))
	await act(1)
	await milestone(3, 5)
	verify(not a.carrying and not b.carrying, "delivery complete")


func relay():
	for city in cities:
		var hall = city.world.passage_region
		locate(city, hall, Vector3(13.42 if city == demo else 14.58, .07, 38.94))
		look_from(city, hall.to_global(Vector3(14., 1.5, 44.)))
		verify(await until(func(): return city.district() == "arcade", 6.), "arcade threshold")
		if failures:
			return
	await create_timer(.68).timeout
	await act(1)
	verify(
		not demo.table.state.beat and demo.table.state.purse == 5, "Sun cannot start or pay twice"
	)
	for i in 6:
		await act(i % 2)
		if i < 5:
			verify(
				demo.table.state.beat == i + 1 and sun.table.state.beat == i + 1,
				"relay strike " + str(i)
			)
		if i == 2:
			await together("relay")
		if failures:
			print("RELAY ", demo.bill.objective(), " / ", sun.bill.objective())
			return
	await milestone(4, 4)
	for city in cities:
		city.bar_scene.post.encore.leave(true)
	await create_timer(1.).timeout


func ride(side):
	var a = trains[0]
	var b = trains[1]
	for seat in 2:
		var gate = cities[seat].table.trains.stops[side]
		var body = cities[seat].player
		body.global_position = gate * Vector3(-.54 if seat == 0 else .54, .08, -3.97)
		body.velocity = Vector3.ZERO
		body.reset_physics_interpolation()
		look_from(cities[seat], gate * Vector3(0., 1.3, 3.))
	await create_timer(.55).timeout
	Input.action_press("move_forward")
	var asked = await until(func(): return a.link.ticket == side and b.link.ticket == side, 2.7)
	Input.action_release("move_forward")
	verify(asked, "two local boarding requests " + str(side))
	if not asked:
		for train in trains:
			print(
				"GATE ",
				train.link.stops[side].affine_inverse() * train.player.global_position,
				" ",
				train.hint,
				" ",
				train.link.ticket
			)
		return
	verify(await until(func(): return a.riding and b.riding, 6.), "two aboard " + str(side))
	if failures:
		return
	await create_timer(5.5).timeout
	verify(
		a.seat_x < 0 and b.seat_x > 0 and a.link.service[2] == 3 and b.link.service[2] == 3,
		"two distinct seats " + str(side)
	)
	verify(absf(a.elapsed - b.elapsed) < .35, "rail clocks " + str(side))
	await face_each_other()
	await together("outbound" if not side else "return")
	journeys.append([a.link.service[3], a.seat_x, b.seat_x, a.elapsed, b.elapsed])
	verify(
		await until(
			func():
				return (
					not a.riding
					and not b.riding
					and int(a.at_far) == 1 - side
					and int(b.at_far) == 1 - side
				),
			36.
		),
		"both arrive " + str(side)
	)
	await create_timer(.58).timeout


func platform():
	var deck = trains[0].deck
	await act(1)
	await milestone(5, 4)
	if failures:
		return
	await act(1)
	verify(demo.table.state.chapter == 5, "piano cannot be skipped")
	var player = demo.player
	for target in [Vector2(0., -4.), Vector2(9., -4.)]:
		for frame in 380:
			var at = deck.to_local(player.global_position)
			var distance = target - Vector2(at.x, at.z)
			if distance.length() < .11:
				break
			var heading = deck.global_basis * Vector3(distance.x, 0., distance.y).normalized()
			player.global_rotation.y = atan2(-heading.x, -heading.z)
			player.autopilot = heading
			await physics_frame
		player.autopilot = Vector3.ZERO
		await create_timer(.27).timeout
	verify(demo.found_song and not sun.found_song, "only the walker has the phrase")
	look_from(sun, demo.player.global_position + Vector3.UP)
	look_from(demo, sun.player.global_position + Vector3.UP)
	await together("keys")
	await act(0)
	await milestone(6, 5)


func dance():
	for city in cities:
		var street = city.street_scene
		locate(city, street.bar, Vector3(4.875, .11, 27.))
		look_from(city, street.bar.to_global(Vector3(4.875, 1.55, 29.)))
		if not city.bar_scene:
			street._enter()
		verify(await until(func(): return city.district() == "bar", 6.), "Harukiya entry")
		if failures:
			return
	await create_timer(1.).timeout
	sun.player.global_position = demo.player.global_position + Vector3(1.46, 0., 0.)
	sun.player.reset_physics_interpolation()
	await face_each_other()
	await act(1)
	verify(demo.table.state.beat == 2 and not demo.record.playing, "dance waits for consent")
	await act(0)
	await milestone(7, 5)
	if failures:
		return
	await create_timer(4.).timeout
	await together("duet")
	_sample_dance()
	verify(
		demo.record.playing and sun.record.playing and drift < .4,
		"local playheads on the same dance"
	)
	verify(
		await until(_sample_dance, 22.),
		"dream dial opens"
	)
	verify(dance_samples > 1 and lost_playback == 0 and drift < .4 and worst_clock_error < .4, "continuous duet sync")
	await together("dial")
	for seat in Table.DREAM:
		await act(seat)
	await milestone(8, 7)
	verify(
		demo.table.next_call() == 0 and sun.table.next_call() == 0, "shared route sends both to 2A"
	)


func _sample_dance():
	var moon_at = demo.record.get_playback_position()
	var sun_at = sun.record.get_playback_position()
	drift = maxf(drift, absf(moon_at - sun_at))
	for city in cities:
		var error = absf(city.record.get_playback_position() - city.table.state.time)
		worst_clock_error = maxf(worst_clock_error, error)
		if not city.record.playing and not city.record.stream_paused:
			lost_playback += 1
			if lost_playback == 1:
				print("Stopped dance at ", city.table.state.time, " seat ", city.table.seat)
	dance_samples += 1
	return minf(demo.table.state.time, sun.table.state.time) > 16.


func home():
	for city in cities:
		city.return_to_street(true)
		await create_timer(.6).timeout
		var h = city.street_scene.house
		h.enter(true)
		locate(city, h, Vector3(1.85 if city == demo else 2.98, 10.29, -3.15))
		look_from(city, h.to_global(Vector3(.18, 11.79, -3.15)))
	await create_timer(.65).timeout
	await act(1)
	verify(not demo.table.state.stock and demo.table.state.purse == 7, "visitor cannot spend here")
	await act(0)
	verify(
		sun.table.state.stock == 1 and sun.table.state.purse == 5, "first shared furnishing in 4B"
	)
	await together("home")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var data = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_duet_route",
		"scope": "Two cities on one PC. Staged arrivals, live rides and simulated inputs.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"stages": stages,
		"journeys": journeys,
		"dance_delta": drift,
		"dance_samples": dance_samples,
		"worst_clock_error": worst_clock_error,
		"lost_playback": lost_playback,
		"status": "FAIL" if failures else "PASS"
	}
	file.store_string(JSON.stringify(data, "  "))
	file.close()
