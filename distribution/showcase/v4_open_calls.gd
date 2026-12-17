extends "v4_club_dreams.gd"
## Run all six cases in Open House, including a public help request from 2A.


func sign_in(city):
	var band = city.stand
	verify(band.begin(city, false, "127.0.0.1", "", 29442, "*", true, {}, true) == OK,
		"join Open House")
	if city == sun:
		band.jam.key_file = "user://sun_open_call.key"
	var ready = await until(func(): return band.jam.seat > 0 and band.jam.call_board, 8.)
	verify(ready, "public bill supports calls")
	return ready


func _meet(i):
	if i == 0:
		var guide = demo.bill.marquee
		var helper = apartments[0]
		helper.exit_house()
		locate(demo, helper, helper.to_local(helper.gate + Vector3(0., .12, 5.)))
		look_from(demo, helper.gate + Vector3.UP * 1.38)
		var h = apartments[1]
		var spot = Vector3(h.FLATS[0][1], h.H + .09, -3.37)
		locate(sun, h, spot)
		verify(await until(func(): return links[1].room == 0, 5.), "new player at Mina’s phone")
		if failures:
			return
		await _strike(1)
		verify(await until(func(): return links[1].line.ready == 1, 4.), "RB waits privately")
		await create_timer(.5).timeout
		verify(not links[0].openings and not links[1].listed, "no listing on first press")
		await _strike(1)
		verify(await until(func(): return links[0].openings == 1, 4.), "RB lists just 2A")
		verify(links[1].openings == 0 and not links[0].active(), "no self-ad or auto join")
		if failures:
			return
		await tap(root, KEY_HOME)
		verify(demo.bill.marquee.showing and "2A" in demo.bill.marquee.calls(demo),
			"eligible helper sees 2A on the bill")
		await _capture("board")
		verify(not demo.bill.cues.visible and demo.bill.cues.text.is_empty(), "board hides other room prompts")
		verify(not sun.bill.cues.visible and sun.bill.cues.text.is_empty(), "no solo prompt while asking for help")
		await tap(root, KEY_HOME)
		await tap(root, KEY_HOME)
		await tap(root, KEY_DOWN)
		verify(guide.phone == 0 and guide.route(demo) == 0, "pick the 2A listing")
		await tap(root, KEY_ESCAPE)
		verify(guide.route(demo) == -1 and helper.partner_case == -1, "clear call guide")
		await click_pad(0, JOY_BUTTON_LEFT_STICK)
		await click_pad(0, JOY_BUTTON_DPAD_DOWN)
		await click_pad(0, JOY_BUTTON_LEFT_STICK)
		verify(guide.route(demo) == 0 and not links[0].active(), "directions are not consent")
		await _capture("to_orison")
		var door = helper.to_local(helper.gate + Vector3(0., 0., 1.94))
		await reach(demo, helper, Vector2(door.x, door.z))
		verify(helper.door and not helper.active, "walk up to the Orison")
		if failures:
			return
		await tap(root, KEY_E)
		verify(await until(func(): return helper.active and helper.partner_case == 0 and helper.stops == 1, 4.), "lift picks 2A instead of personal 5B")
		if failures:
			return
		await reach(demo, helper, Vector2(4.16, .55))
		look_from(demo, helper.to_global(Vector3(4.16, 1.45, 3.)))
		verify(await until(func(): return helper.near_lift, 2.), "walk to lift")
		await create_timer(.36).timeout
		verify(demo.bill.cues.visible and demo.bill.cues.modulate.a > .95 and "Ride" in demo.bill.cues.text, "lift controls readable")
		await _capture("lift_to_call")
		# A request can be withdrawn even after someone has crossed town.
		await click_pad(1, JOY_BUTTON_Y)
		verify(await until(func(): return quiet() and not links[0].openings and guide.phone == -1 and helper.partner_case == -1, 5.), "caller withdraws while helper is at lift")
		verify(helper.stops == helper.FLATS[3][0] and helper.travel < 0., "lift restores own case without travelling")
		verify("Call closed" in guide.flash and "2A" in guide.flash, "closed call identifies the old door")
		await _capture("withdrawn")
		if failures:
			return
		await _strike(1)
		verify(await until(func(): return links[1].line.ready == 1, 4.), "caller waits again")
		await _strike(1)
		verify(await until(func(): return links[0].openings == 1, 4.), "caller lists again")
		verify(guide.route(demo) == -1 and helper.partner_case == -1, "new listing needs a fresh choice")
		await tap(root, KEY_HOME)
		await tap(root, KEY_DOWN)
		await tap(root, KEY_HOME)
		verify(await until(func(): return helper.partner_case == 0 and helper.stops == 1, 3.), "choose new call from lift")
		if failures:
			return
		await tap(root, KEY_E)
		verify(await until(func(): return helper.travel < 0. and absf(helper.to_local(demo.player.global_position).y - helper.H) < .25, 5.), "ride to second floor")
		if failures:
			return
		await reach(demo, helper, Vector2(-3., .45))
		look_from(demo, helper.to_global(spot + Vector3.UP * 1.4))
		await reach(demo, helper, Vector2(-3., -3.37))
		verify(demo.personal == 3 and not links[0].active(), "walk leaves answers private")
		verify(await until(func(): return links[0].room == 0 and links[0].helper, 4.), "helper reaches 2A")
		await _capture("join_here")
		verify(not demo.bill.marquee.showing and "Daily duet" not in demo.bill.cues.text, "no daily prompt over phone")
		await _strike(0)
		verify(await until(func(): return live(0) and not links[0].openings, 6.),
			"keyboard joins and listing vanishes")
		await click_pad(1, JOY_BUTTON_Y)
		verify(await until(quiet, 4.), "both can resume after a hang-up")
		verify(guide.phone == -1 and helper.partner_case == -1 and helper.route_case() == 3, "personal destination restored")
		await process_frame
		verify(await until(func(): return (sun.bill.cues.visible
			and "Mina" in sun.bill.cues.text and "Answer" in sun.bill.cues.text), 3.), "room prompts restored")
		await create_timer(.5).timeout
	if not failures:
		await super(i)
