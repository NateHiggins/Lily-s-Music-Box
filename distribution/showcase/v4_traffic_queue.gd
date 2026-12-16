extends "v4_shared_day.gd"
## Moon steps into a lane. Sun joins after the scheduled car would be long gone.
## Only stage player approaches and cameras. Observe real network and motor state.
var driver = -1
var crossing = Vector3.ZERO
var direction = Vector3.ZERO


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


func _receiving(link, blocks):
	return link.traffic.size() == 64 and link.traffic[0] == 1 and (
		blocks.timetable and blocks.timetable.authoritative
	)


func _stopped(car):
	return car.car.visible and car.brake and car.signal == "stop" and car.speed < .1


func _diagnose():
	var info = {"driver": driver, "crossing": str(crossing), "direction": str(direction)}
	for city in [demo, sun]:
		var blocks = west if city == demo else east
		var row = {
			"blocks": str(blocks.global_transform),
			"crossing_world": str(blocks.to_global(crossing)),
			"feet_local": str(blocks.to_local(city.player.global_position)),
			"feet_world": str(city.player.global_position),
			"walkers": str(city.neighbourhood_walkers()),
			"shared_seconds": city.neighbourhood_seconds()
		}
		if driver >= 0 and driver < blocks.motors.size():
			var m = blocks.motors[driver]
			row["motor"] = [m.travel, m.speed, m.brake, m.signal, m.queued]
			row["pose"] = str(m.car.global_transform)
			row["bonnet"] = str(m.car.to_global(Vector3(m.spec.extent[1], 0., 0.)))
		info["Moon" if city == demo else "Sun"] = row
	metrics["diagnostics"] = info
	print("TRAFFIC FAILED ", info)


func printing():
	west = demo.street_scene.house.exterior.blocks
	east = sun.street_scene.house.exterior.blocks
	verify(west.motors.size() == 21 and east.motors.size() == 21, "21 drivers on each street")
	for city in [demo, sun]:
		var blocks = west if city == demo else east
		locate(city, blocks, Vector3(-4.2, .11, -184.))
		look_from(city, blocks.to_global(Vector3(0, 1., -178.)))
	if not failures and await sign_in(demo):
		a = demo.stand.jam
		verify(await until(func(): return _receiving(a, west), 12.),
			"Moon receives authoritative street traffic")
		if not failures and await _block_lane(false):
			await _late_guest()
		if not failures:
			await _release()
		if not failures and await _block_lane(true):
			await _departure()
	if failures:
		_diagnose()


func _block_lane(guest):
	var name_tag = "Sun" if guest else "Moon"
	var found = await until(func(): return clear_lane() >= 0, 48.)
	verify(found, name_tag + " sees an approaching driver on the western straight")
	if not found:
		return false
	driver = clear_lane()
	var car = west.motors[driver]
	var other = east.motors[driver]
	var pose = west.road_pose(car.line, car.travel)
	direction = pose.basis.x
	crossing = pose.origin + direction * 11.
	var start_speed = car.speed
	for city in [demo, sun]:
		var blocks = west if city == demo else east
		var walker = (city == sun) == guest
		var curb = Vector3(-4.6, .12, crossing.z + direction.z * 3.)
		locate(city, blocks, crossing + Vector3.UP * .12 if walker else curb)
		look_from(city, blocks.to_global(crossing - direction * 3. + Vector3.UP))
	var halted = await until(func(): return (
		_stopped(car) and (not guest or _stopped(other))
	), 12.)
	metrics[name_tag] = [driver, str(crossing), start_speed, car.speed, car.signal]
	verify(halted and start_speed >= 3., name_tag + " brings a moving car to a full stop")
	return halted


func _late_guest():
	var car = west.motors[driver]
	var start = Time.get_ticks_msec()
	var origin = car.car.position
	var held = true
	while Time.get_ticks_msec() - start < 6400:
		await process_frame
		held = held and _stopped(car) and car.car.position.distance_to(origin) < .2
	metrics["held_ms"] = Time.get_ticks_msec() - start
	verify(held and _receiving(a, west) and sun.neighbourhood_seconds() < 0.,
		"Moon holds the brake continuously for over six seconds before Sun connects")
	if failures or not await sign_in(sun):
		return
	b = sun.stand.jam
	metrics["owner"] = a.seat
	metrics["guest"] = b.seat
	metrics["open_house"] = a.open_house
	verify(a.seat > 0 and b.seat > 0 and a.seat != b.seat and a.open_house == b.open_house
		and a.household_key_path() != b.household_key_path(), "two separate resident identities")
	var synced = await until(func(): return (
		_receiving(a, west) and _receiving(b, east) and demo.neighbourhood_walkers().size() == 1
		and sun.neighbourhood_walkers().size() == 1
	), 15.)
	verify(synced and west.timetable != east.timetable, "two independent live traffic feeds")
	if not synced:
		return
	var other = east.motors[driver]
	metrics["arrival"] = [car.travel, other.travel, car.speed, other.speed]
	verify(await until(func(): return _stopped(car) and _stopped(other), 4.),
		"late guest sees the delayed driver signal and wait")
	await together("traffic-held")
	var clearances = []
	for m in [car, other]:
		var gap = (m.car.transform.affine_inverse() * crossing).x - m.spec.extent[1]
		clearances.append(gap)
		verify(gap > .68 and gap < 2.5, "bonnet clear of Moon on " + (
			"Moon's screen" if clearances.size() == 1 else "Sun's screen"))
	metrics["bonnet_clearances"] = clearances
	verify(_stopped(car) and _stopped(other) and car.car.position.distance_to(origin) < .2
		and other.car.position.distance_to(origin) < .6, "both cars still at original stop")
	await _fleet()


func _fleet():
	var gaps = []
	gaps.resize(21)
	gaps.fill(0.)
	var speed_gap = 0.
	var peak = []
	for frame in 24:
		await process_frame
		for i in 21:
			var m = west.motors[i]
			var n = east.motors[i]
			var length = m.half_road
			var offset = wrapf(m.travel - n.travel, -length, length)
			gaps[i] = maxf(gaps[i], absf(offset))
			if absf(m.speed - n.speed) > speed_gap:
				speed_gap = absf(m.speed - n.speed)
				peak = [i, m.speed, n.speed, m.report_speed, n.report_speed,
					west.timetable.sample_age, east.timetable.sample_age]
	metrics["speed_peak"] = peak
	print("TRAFFIC SPEED ", peak)
	metrics["worst_position_errors_m"] = gaps
	metrics["worst_speed_error_mps"] = speed_gap
	print("TRAFFIC FLEET ", gaps, " speed ", speed_gap)
	verify(gaps.max() < 1. and speed_gap < 1.5, "all 21 journeys agree in position and speed")


func _release():
	var motors = [west.motors[driver], east.motors[driver]]
	var previous = [motors[0].travel, motors[1].travel]
	var original = previous.duplicate()
	var worst = 0.
	var forward = true
	var now = Time.get_ticks_msec()
	var deadline = now + 9000
	locate(demo, west, Vector3(-4.3, .12, crossing.z))
	look_from(demo, west.to_global(crossing + Vector3.UP))
	var moved = false
	while now < deadline and not moved:
		await process_frame
		var stamp = Time.get_ticks_msec()
		var elapsed = float(stamp - now) * .001
		now = stamp
		moved = true
		for i in 2:
			var m = motors[i]
			var step = wrapf(m.travel - previous[i], -m.half_road, m.half_road)
			previous[i] = m.travel
			worst = maxf(worst, step - 7. * elapsed)
			forward = forward and step > -.25
			var dist = wrapf(m.travel - original[i], -m.half_road, m.half_road)
			moved = moved and m.speed > 2. and dist > 2. and not m.brake
	metrics["release"] = [worst, motors[0].speed, motors[1].speed]
	verify(moved and forward and worst < 1., "both drivers pull away without jumping or reversing")
	verify(motors[0].car.position.distance_to(motors[1].car.position) < 1.,
		"both screens agree on the departing car")
	for city in [demo, sun]:
		var blocks = west if city == demo else east
		look_from(city, blocks.to_global(crossing + direction * 4. + Vector3.UP))
	await together("traffic-release")


func _departure():
	var car = west.motors[driver]
	var before = a.coins
	var origin = car.car.position
	await together("traffic-second-stop")
	verify(_stopped(car) and _stopped(east.motors[driver]), "Sun alone holds traffic")
	sun.stand.clear()
	verify(await until(func(): return demo.neighbourhood_walkers().is_empty(), 10.),
		"Moon sees Sun depart")
	verify(await until(func(): return (
		car.speed > 2. and not car.brake and car.car.position.distance_to(origin) > 2.
	), 9.), "departed pedestrian leaves no invisible obstacle")
	verify(sun.neighbourhood_seconds() < 0. and not east.timetable and _receiving(a, west)
		and a.coins == before, "Sun resumes solo traffic and Moon stays online at no cost")
	await shot("traffic-departure")


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for file in ["v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel", "v4_shared_day"]:
		source[file] = FileAccess.get_sha256(folder + "/" + file + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_traffic_queue",
		"scope": "Two rendered street views. Staged foot traffic, live brakes and late admission.",
		"source": source, "metrics": metrics, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
