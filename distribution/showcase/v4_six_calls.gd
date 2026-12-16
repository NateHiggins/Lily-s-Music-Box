extends "v4_city_pair.gd"
## Two interactive cities. Moon has solved three calls, Sun has solved none.
## Use real input on each viewport. Only the approach to each flat is staged.
var apartments = []
var screens = []
var chapter_log = []
var host
var join


func route_pair():
	host = demo.table
	join = sun.table
	host.stop()
	join.stop()
	for city in [demo, sun]:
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
			"street ready"
		)
		if failures:
			return
		var home = city.street_scene.house
		home.next_practice = 99999.
		home.enter(true)
		apartments.append(home)
	screens = [root, panel]
	host.save_path = host_file
	if not await connect_pair(32430):
		return
	verify(
		await until(func(): return join.state.chapter == 8 and join.next_call() == 0, 4.),
		"earliest phone despite unequal history"
	)
	verify(host.state.stock == 2 and join.state.purse == 7, "borrow host household for calls")
	for i in 6:
		if failures:
			return
		await meet(i)
		if failures:
			return
		await perform(i)
		if failures:
			return
		await answers(i)
	if failures:
		return
	verify(host.state.purse == 16 and join.state.purse == 16, "only three newly paid calls")
	verify(host.next_call() == 6 and join.next_call() == 6, "no outstanding calls")
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "visiting household unchanged")
	await together("six")
	for city in [demo, sun]:
		var file = ConfigFile.new()
		verify(
			(
				file.load(city.calls_path) == OK
				and file.get_value("calls", "completed", 0) == 6
				and not file.has_section_key("calls", "pending")
			),
			"six personal answers on disk"
		)
		verify(city.street_scene.house.rings[6].visible, "final waking cell")
	var saved = ConfigFile.new()
	verify(
		(
			saved.load(host_file) == OK
			and saved.get_value("party", "cases", 0) == 6
			and saved.get_value("party", "purse", 0) == 16
		),
		"joint progress on disk"
	)
	host.stop()
	join.stop()
	if await connect_pair(32431):
		verify(
			await until(func(): return join.next_call() == 6 and join.state.purse == 16, 4.),
			"reconnect without another reward"
		)
		verify(host.state.stock == 2 and join.state.stock == 2, "reconnect keeps furnishings")


func button(seat, down, code = JOY_BUTTON_RIGHT_SHOULDER):
	var event = InputEventJoypadButton.new()
	event.button_index = code
	event.device = seat
	event.pressed = down
	screens[seat].push_input(event, true)
	await process_frame


func click_pad(seat, code = JOY_BUTTON_RIGHT_SHOULDER):
	await button(seat, true, code)
	await button(seat, false, code)
	await create_timer(.22).timeout


func pair_shot(label):
	await RenderingServer.frame_post_draw
	await shot(label)
	var photo = panel.get_texture().get_image()
	verify(photo.save_jpg(folder + "/" + label + "_guest.jpg", .94) == OK, "second view " + label)


func meet(i):
	for seat in 2:
		var h = apartments[seat]
		var city = demo if seat == 0 else sun
		var loc = h.FLATS[i]
		var point = Vector3(loc[1], loc[0] * h.H + .09, -2.96)
		locate(city, h, point + Vector3(.75 if seat == 0 else -.47, 0., -.26))
		await process_frame
		look_from(city, h.to_global(point + Vector3(0., 1.27, -2.)))
	verify(
		await until(
			func(): return host.joint_call() == i and join.joint_call() == i and host.line.id == -1,
			5.
		),
		"meet at phone " + str(i)
	)
	if failures:
		return
	await click_pad(1)
	verify(
		await until(func(): return host.line.ready == 2 and join.line.ready == 2, 2.),
		"Sun offers with RB " + str(i)
	)
	verify(
		"RB" in demo.bill.objective() and "Waiting" in sun.bill.objective(),
		"role prompts " + str(i)
	)
	if i == 0:
		await pair_shot("invite")
	await click_pad(0)
	var started = await until(func(): return join.line.ready == 3 and join.line.age > 0., 5.)
	verify(
		started and host.line.lead == join.line.lead and host.line.lead == (1 if i < 3 else i % 2),
		"both roles active " + str(i)
	)
	if failures:
		return
	for city in [demo, sun]:
		verify(
			city.bill.shared_card() and city.street_scene.hint.self_modulate.a == 0.,
			"one overlay " + str(i)
		)
	verify(not host.held and not join.held, "no lingering pad press " + str(i))


func interruption():
	await send_key(root, KEY_F7, true)
	await create_timer(.28).timeout
	verify(host.held and join.line.holds[0], "keyboard hold mirrored")
	demo.pause_card.present()
	await create_timer(.25).timeout
	await send_key(root, KEY_F7, false)
	verify(
		paused and not host.held and not join.held and not host.line.holds[0],
		"paused keyboard release"
	)
	demo.pause_card.dismiss()
	await create_timer(.35).timeout
	verify(not host.held and not join.line.holds[0], "resume needs fresh press")
	await click_pad(1)
	verify(host.line.count == 0, "unsupported erasure rejected")
	await button(0, true)
	await tap(root, KEY_F4)
	verify(
		demo.bill.menu and not host.held and join.away, "menu releases hold and suspends partner"
	)
	await button(0, false)
	await tap(root, KEY_F4)
	verify(
		not demo.bill.menu and not host.held and not join.away, "close menu without phantom press"
	)


func perform(i):
	var d = host.line
	var lead = d.lead
	var mate = 1 - lead
	match i:
		0:
			await interruption()
			await button(mate, true)
			await create_timer(.26).timeout
			await pair_shot("clock")
			for mark in 3:
				await click_pad(lead)
				await create_timer(.45).timeout
			await button(mate, false)
			verify(await until(func(): return d.progress > .29, 2.6), "quiet clock")
			await pair_shot("quiet")
		1:
			await click_pad(lead)
			verify(d.count == 0, "no crossing unfolded page")
			for j in 2:
				await click_pad(mate)
				if j == 0:
					await pair_shot("fold")
				await click_pad(lead)
		2:
			await button(lead, true)
			await until(func(): return d.dial > .40, 3.)
			await button(mate, true)
			await pair_shot("signal")
			await until(func(): return d.dial > .61, 2.)
			await button(lead, false)
			await until(func(): return d.done, 2.)
			await button(mate, false)
		3:
			verify(demo.sunday.playing and sun.sunday.playing, "both hear the record")
			await until(func(): return d.dial > .39 and d.dial < .54, 4.)
			await click_pad(lead)
			verify(d.count == 1, "needle stopped")
			await button(mate, true)
			await until(func(): return d.progress > .68, 2.5)
			await pair_shot("groove")
			for city in [demo, sun]:
				verify(
					city.rain.playing and city.rain.volume_db > city.sunday.volume_db,
					"street louder than disc"
				)
			await until(func(): return d.done, 2.)
			await button(mate, false)
		4:
			for shard in 3:
				await until(func(): return absf(d.dial - .5) < .055, 3.)
				await button(mate, true)
				await create_timer(.23).timeout
				verify(d.gold() and d.holds[mate], "steady saucer " + str(shard))
				await until(func(): return d.progress > .63 and d.progress < .79, 3.)
				if shard == 1:
					await pair_shot("saucer")
				await click_pad(lead)
				await button(mate, false)
				await create_timer(.23).timeout
		5:
			await click_pad(lead)
			verify(
				await until(func(): return d.count == 0, 1.5) and not d.done,
				"single exposure expires"
			)
			await click_pad(mate)
			await pair_shot("prints")
			await click_pad(lead)
	var reel = apartments[1].reel
	verify(
		await until(
			func(): return reel.visible and reel.stage == "reply" and sun.pending_reply == i, 6.
		),
		"Sun private question " + str(i)
	)
	if i < 3:
		verify(
			not apartments[0].reel.visible and demo.pending_reply < 0,
			"veteran has no repeated question " + str(i)
		)
	else:
		verify(
			apartments[0].reel.visible and demo.pending_reply == i,
			"Moon private question " + str(i)
		)
	verify(
		(
			not demo.sunday.playing
			and not sun.sunday.playing
			and not demo.rain.playing
			and not sun.rain.playing
		),
		"sound settled " + str(i)
	)


func reply(seat):
	var reel = apartments[seat].reel
	if reel.choice != reel.YES[reel.id]:
		await click_pad(seat, JOY_BUTTON_DPAD_RIGHT)
	await click_pad(seat, JOY_BUTTON_A)


func answers(i):
	await create_timer(.47).timeout
	await pair_shot("reply" + str(i))
	if i == 3:
		await click_pad(1, JOY_BUTTON_B)
		verify(
			not apartments[1].reel.visible and sun.pending_reply == i, "private question set aside"
		)
		var saved = ConfigFile.new()
		verify(
			(
				saved.load(sun.calls_path) == OK
				and saved.get_value("calls", "pending", -1) == i
				and not saved.has_section_key("calls", "choice")
			),
			"bookmark contains no response"
		)
		await click_pad(1, JOY_BUTTON_A)
		verify(
			await until(
				func(): return apartments[1].reel.visible and apartments[1].reel.stage == "reply",
				3.
			),
			"resume on phone without replay"
		)
	if i >= 3:
		await reply(0)
		verify(
			await until(func(): return apartments[0].open_case == i + 1, 5.),
			"Moon answered " + str(i)
		)
		verify(
			host.state.cases == i and join.state.cases == i and apartments[1].reel.stage == "reply",
			"Sun can take time " + str(i)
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
			await pair_shot("reconsider")
	await reply(1)
	var credit = maxi(3, i + 1)
	verify(
		await until(
			func():
				return (
					join.next_call() == i + 1
					and host.next_call() == i + 1
					and join.state.cases == credit
				),
			6.
		),
		"agree next case " + str(i)
	)
	verify(demo.personal == credit and sun.personal == i + 1, "separate histories " + str(i))
	verify(
		host.state.purse == 7 + 3 * (credit - 3) and join.state.purse == host.state.purse,
		"purse " + str(i)
	)
	verify(
		apartments[1].rings[i + 1].visible and apartments[0].rings[credit].visible,
		"matching waking cells " + str(i)
	)
	chapter_log.append([i, demo.personal, sun.personal, host.state.cases, host.state.purse])


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var data = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_six_calls",
		"scope":
		"One PC, two cities. Staged arrivals and histories. Simulated controllers on loopback.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"chapters": chapter_log,
		"status": "FAIL" if failures else "PASS"
	}
	file.store_string(JSON.stringify(data, "  "))
	file.close()
