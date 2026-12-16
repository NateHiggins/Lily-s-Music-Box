extends "v4_city_pair.gd"
## Two playable V4 worlds. Operator input is delivered to one viewport at a time.
const Bills = preload("res://showcase/programme.gd")
var observations = []
var local_show = ""


func route_pair():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	verify(
		demo.manager.sky != sun.manager.sky and demo.preview_clock != sun.preview_clock,
		"independent atmosphere materials and calendars"
	)
	for city in [demo, sun]:
		verify(
			(
				city.director._campaign_clock == city.preview_clock
				and city.manager.clock == city.preview_clock
			),
			"native manager and sun follow the local preview clock"
		)
	verify(demo._stops == sun._stops and demo._stops.size() <= 255, "same complete sky catalogue")
	await create_timer(.6).timeout
	local_show = sun.parked_bar.show_id
	if failures or not await on_roof():
		return
	await posters()
	if not failures:
		await jam_visit()
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "original guest household preserved")


func log_view(where):
	var record = {"where": where}
	for side in ["moon", "sun"]:
		var d = demo if side == "moon" else sun
		var state = d.manager.current
		record[side] = {
			"minute": d._published_position,
			"stop": d._sky_index,
			"forced": d.manager.forced_phenomena.keys(),
			"bill": d.booked_show,
			"cloud": state.cloud_total,
			"temperature": state.temperature_c,
			"snow": state.snow_intensity,
			"rain": state.rain_intensity,
			"solar": str(d.manager.sky.get_shader_parameter("sun_direction")),
			"effects": d.manager.active_phenomena.map(func(e): return e.id),
			"storm": state.thunderstorm
		}
	print("SKY PAIR ", record)
	observations.append(record)


func travel(city, index):
	city._roof_menu(true)
	city._view_weather(index)
	var ok = await until(
		func():
			return city._sky_index == index and city._travel_age < 0. and not city._travel_waiting,
		10.
	)
	verify(ok, "Vantry arrives at " + city._stops[index].title)
	return ok


func same_date():
	return absf(sun._published_position - demo._published_position) < .2


func press_sky_pad():
	for down in [true, false]:
		var e = InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_DPAD_UP
		e.pressed = down
		panel.push_input(e, true)
		await process_frame
	await create_timer(.28).timeout


# Check the visual clock between weather publications on both sides of
# the connection, including packets that arrive between rendered frames.
func observe_motion():
	var phases = []
	for i in 25:
		await RenderingServer.frame_post_draw
		phases.append([
			demo.manager.sky.get_shader_parameter("spectacle_time"),
			sun.manager.sky.get_shader_parameter("spectacle_time")
		])
	for side in 2:
		var moving = 0
		var total = 0.
		var largest = 0.
		for i in range(1, phases.size()):
			var step = wrapf(phases[i][side] - phases[i - 1][side], -500., 500.)
			if step > .00001:
				moving += 1
			total += step
			largest = maxf(largest, absf(step))
		print("SKY MOTION ", side, " advances ", moving, "/24 seconds ", total, " peak ", largest)
		verify(moving >= 22 and total > 0. and largest < total * .4, "smooth sky " + str(side))


func on_roof():
	var watch = sun.skywatch
	var aurora = sun._stops.find(watch.shows[0])
	var snow = sun._stops.find(watch.shows[1])
	var halo = sun._stops.find(watch.shows[2])
	var eye = sun.player.camera.global_transform
	var feet = sun.player.global_position
	if not await travel(demo, aurora):
		return false
	verify(
		(
			await until(same_date, 3.)
			and sun._sky_index == -1
			and not watch.following
			and sun.manager.forced_phenomena.is_empty()
		),
		"plain calendar by default"
	)
	verify("Follow host" in watch.hint(sun), "guide offers the tour")
	await press_sky_pad()
	var seen = await until(
		func():
			return (
				watch.following
				and sun._sky_index == aurora
				and sun.manager.forced_phenomena.has("aurora")
			),
		4.
	)
	verify(seen, "guest opts in with D-pad Up while the host is holding aurora")
	if not seen:
		return false
	verify(
		(
			sun.player.global_position.distance_to(feet) < .08
			and sun.player.camera.global_basis.z.dot(eye.basis.z) > .999
			and panel.get_camera_3d() == sun.player.camera
		),
		"host trip leaves guest position and camera alone"
	)
	for city in [demo, sun]:
		var slot = city._stops[aurora].slot
		var shader = city.manager.sky
		verify(
			(
				shader.get_shader_parameter("spectacle")[slot] > .99
				and (
					absf(
						(
							shader.get_shader_parameter("spectacle_bearing")[slot]
							- city._stops[aurora].bearing
						)
					)
					< .001
				)
			),
			"aurora reaches the sky shader at the local bearing"
		)
	# Aim the second view only after proving the camera was left alone.
	sun.player.global_rotation.y = -sun._stops[aurora].bearing
	sun.player.camera.rotation.x = .43
	await together("aurora")
	await observe_motion()
	log_view("aurora")
	verify("D-pad Up   Leave" in watch.hint(sun), "controller caption follows input")
	await press_sky_pad()
	verify(
		(
			not watch.following
			and sun._sky_index < 0
			and sun.manager.forced_phenomena.is_empty()
			and demo.manager.forced_phenomena.has("aurora")
		),
		"leaving clears only Sun's hold"
	)
	await tap(panel, KEY_L)
	var looking = sun.player.camera.global_basis
	if not await travel(demo, halo):
		return false
	verify(
		await until(func(): return sun._sky_index == halo and same_date(), 3.),
		"following across a second Vantry trip"
	)
	verify(
		(
			sun.manager.forced_phenomena.has("halo_22")
			and not sun.manager.forced_phenomena.has("aurora")
		),
		"halo replaces aurora"
	)
	verify(
		watch.sightline(sun).is_equal_approx(sun.manager.sky.get_shader_parameter("sun_direction")),
		"halo is on the solar side"
	)
	verify(
		sun.player.camera.global_basis.z.dot(looking.z) > .999, "no forced look on a second trip"
	)
	sun.player.global_basis = demo.player.global_basis
	sun.player.camera.rotation = demo.player.camera.rotation
	await together("halo")
	log_view("halo")
	if not await travel(sun, snow):
		return false
	verify(
		(
			watch.personal
			and not watch.following
			and sun.manager.forced_phenomena.is_empty()
			and not same_date()
		),
		"guest choosing snow leaves host tour"
	)
	var saved = sun._published_position
	await together("snow")
	log_view("snow")
	verify(
		sun.manager.current.snow_intensity > 0., "independent snow reaches the weather presentation"
	)
	await tap(panel, KEY_L)
	verify(
		not watch.personal and not watch.following and await until(same_date, 3.),
		"first L returns to calendar"
	)
	await tap(panel, KEY_L)
	verify(
		sun._sky_index == halo and sun.manager.forced_phenomena.has("halo_22"),
		"second L rejoins host"
	)
	demo.table.stop()
	verify(
		await until(func(): return not sun.table.connected and not watch.session, 14.),
		"guest leaves closed session"
	)
	verify(
		(
			absf(sun._published_position - saved) < .65
			and sun._sky_index == snow
			and not sun.manager.forced_phenomena
			and sun._sky_picker.get_selected_items()[0] == snow
		),
		"Sun's own snow and selected stop restored on disconnect"
	)
	log_view("disconnect")
	if failures or not await connect_pair(32472):
		return false
	await create_timer(.4).timeout
	verify(watch.personal and sun._sky_index == snow, "reconnection preserves private detour")
	await tap(panel, KEY_L)
	await tap(panel, KEY_L)
	verify(
		watch.following and await until(func(): return sun._sky_index == halo and same_date(), 3.),
		"rejoin a trip already in progress"
	)
	return failures == 0


func matching(d, show):
	var paper = d.street_scene.poster
	var wall = paper.get_parent()
	var venue = d.parked_bar
	return (
		paper.get_meta("performance") == show
		and paper.texture == wall.prints[show]
		and venue.show_id == show
		and venue.trim.month == Bills.ORDER.find(show)
		and venue.selection().to_upper() == wall.get_node("Tonight").text
		and wall.sheets[2].get_meta("performance") == show
		and wall.sheets[1].get_meta("performance") == Bills.ORDER[(Bills.ORDER.find(show) + 1) % 12]
	)


func ready_bill(show):
	return (
		demo.bill_elapsed < 0.
		and sun.booked_show == show
		and demo.booked_show == show
		and demo.concert_minute(show) == sun._published_position
		and same_date()
	)


func calendar_matches(manager, expected):
	# A concert can have a second, timed effect over the printed weather.
	# Check both the base observation and the resulting street conditions.
	for key in ["rain_intensity", "snow_intensity", "cloud_total", "temperature_c"]:
		if manager.target[key] != expected[key]:
			return false
		var value = expected[key]
		for effect in manager.active_phenomena:
			if effect.weather.has(key):
				value = lerpf(value, effect.weather[key], clampf(effect.level, 0., 1.))
		if manager.current[key] != value:
			return false
	return true


func posters():
	demo._finish_roof(false)
	sun._finish_roof(false)
	await create_timer(7.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for d in [demo, sun]:
		locate(d, d.street_scene.bar, Vector3(1.32, .06, 25.55))
	await create_timer(.4).timeout
	for d in [demo, sun]:
		look_from(d, d.street_scene.poster.global_position)
	await create_timer(.45).timeout
	verify(
		sun.street_scene._reading_bill() and demo.street_scene._reading_bill(),
		"both can inspect the real street bill"
	)
	var before = sun.player.camera.global_basis
	var start = Bills.ORDER.find(demo.parked_bar.show_id)
	for i in 12:
		var month = (start + i + 1) % 12
		var show = Bills.ORDER[month]
		await tap(root, KEY_RIGHT)
		var ok = await until(func(): return ready_bill(show), 5.)
		log_view(show)
		var m = demo.manager.current
		var s = sun.manager.current
		verify(
			(
				m.rain_intensity == s.rain_intensity
				and m.snow_intensity == s.snow_intensity
				and m.cloud_total == s.cloud_total
				and m.temperature_c == s.temperature_c
			),
			show + " • cloud, rain, snow and temperature agree"
		)
		var expected = demo.manager.Service.presentation(
			demo.manager.Calendar.snapshot(demo.preview_clock.local_datetime())
		)
		verify(
			(
				not expected.is_empty()
				and calendar_matches(demo.manager, expected)
				and calendar_matches(sun.manager, expected)
			),
			show + " • exact calendar reading at arrival"
		)
		if show == "a_threat_in_the_blue":
			for side in [observations.back().moon, observations.back().sun]:
				verify(
					(
						side.storm and "elves" in side.effects
						and side.cloud == .35 and side.rain == 0. and expected.rain_intensity > 0.
					),
					"July electrical storm opens the sky for the red ring"
				)
		if show == "waiting_for_the_cloudburst":
			verify(s.rain_intensity > .01, "spring rain present")
		if show == "glass_orchard":
			verify(s.snow_intensity > .01, "winter snow present")
		verify(ok, show + " • both calendars arrive on the concert date")
		verify(
			matching(sun, show) and matching(demo, show),
			show + " • venue trim, wall and stair posters agree"
		)
		verify(
			(
				sun.parked_bar.act == sun.parked_bar.Act.BEFORE_SHOW
				and not sun.skywatch.personal
				and sun.skywatch.following
				and before.z.dot(sun.player.camera.global_basis.z) > .999
			),
			show + " • keeps guest camera and curtain"
		)
		await together("month_%02d" % (month + 1))
		if not ok:
			return
		if month == 3:
			verify(
				await until(
					func():
						return "Cycle" in sun.bill.cues.text and "Leave tour" in sun.bill.cues.text,
					2.
				),
				"poster and guest tour controls share the caption"
			)
	var guide = sun.street_scene.house.exterior.calls.guide
	var band_before = guide.band
	verify(sun.skywatch.pad_available(sun), "controller owns Up at the poster")
	await press_sky_pad()
	verify(guide.band == band_before, "leaving the poster tour keeps the street guide quiet")
	verify(
		(
			not sun.skywatch.following
			and sun.booked_show.is_empty()
			and matching(sun, local_show)
			and sun.skywatch.borrowed_bill.is_empty()
		),
		"D-pad Up at the poster restores original paper and first Visit action"
	)
	await tap(panel, KEY_L)
	verify(
		await until(func(): return ready_bill(demo.booked_show), 3.), "rejoin at the last poster"
	)
	var saved = demo.booked_show
	await tap(panel, KEY_LEFT)
	var private_id = Bills.ORDER[posmod(Bills.ORDER.find(saved) - 1, 12)]
	verify(
		await until(func(): return sun.bill_elapsed < 0. and sun.booked_show == private_id, 4.),
		"guest independently books another night"
	)
	verify(
		(
			sun.skywatch.personal
			and not sun.skywatch.following
			and demo.booked_show == saved
			and matching(sun, private_id)
			and matching(demo, saved)
			and not same_date()
		),
		"private booking wins on the guest's side only"
	)
	await together("private")
	await tap(panel, KEY_L)
	await tap(panel, KEY_L)
	verify(
		await until(func(): return ready_bill(saved), 4.),
		"guest can follow again after local choice"
	)
	var at = demo._published_position
	demo.concert_sky(private_id)
	await create_timer(.7).timeout
	verify(
		absf(at - sun._published_position) < .1 and not same_date(),
		"host performance cutaway does not take the guest outdoors with it"
	)
	demo.restore_weather()
	sun.concert_sky(Bills.ORDER[(start + 2) % 12])
	await create_timer(.5).timeout
	var loan = sun._published_position
	demo.table.stop()
	verify(
		await until(func(): return not sun.table.connected and not sun.skywatch.session, 14.),
		"session closes during borrowed weather"
	)
	verify(
		absf(loan - sun._published_position) < .1 and sun.booked_show == private_id,
		"disconnect leaves current local cut intact"
	)
	sun.restore_weather()
	verify(
		(
			absf(sun._published_position - sun.concert_minute(private_id)) < .1
			and matching(sun, private_id)
		),
		"private date and poster restored after cut"
	)
	sun.table.stop()


func jam_visit():
	const PORT = 32473
	var host = demo.stand
	var guest = sun.stand
	var original = sun.booked_show
	var night = Bills.ORDER[(Bills.ORDER.find(original) + 4) % 12]
	verify(host.begin(demo, true, "", "", PORT, "127.0.0.1") == OK, "host starts a private jam")
	demo.select_performance(night)
	await create_timer(2.).timeout
	verify(
		guest.begin(sun, false, "127.0.0.1", host.jam.code, PORT) == OK,
		"guest joins already running jam"
	)
	verify(
		await until(
			func(): return guest.jam.latest >= 0 and sun.skywatch.session and sun.skywatch.personal,
			6.
		),
		"late guest arrives with their own performance"
	)
	verify(matching(sun, original), "invitation alone does not replace a personal poster")
	await tap(panel, KEY_L)
	await tap(panel, KEY_L)
	verify(
		await until(func(): return ready_bill(night) and matching(sun, night), 4.),
		"jam host bill reaches late client after opting in"
	)
	await together("jam")
	log_view("jam")
	guest.clear()
	await create_timer(.4).timeout
	verify(
		(
			sun.booked_show == original
			and matching(sun, original)
			and not sun.skywatch.session
			and absf(sun._published_position - sun.concert_minute(original)) < .1
		),
		"leaving jam restores earlier personal bill and date"
	)
	host.clear()


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var proof = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_shared_sky",
		"scope":
		"Separate worlds, inputs and ENet sockets on one Godot process, shared input device and GPU",
		"source":
		{
			"probe": FileAccess.get_sha256(get_script().resource_path),
			"second": FileAccess.get_sha256(folder + "/v4_second_city.gd"),
			"pair": FileAccess.get_sha256(folder + "/v4_city_pair.gd")
		},
		"checks": checks,
		"samples": observations,
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(proof, "  "))
	file.close()
