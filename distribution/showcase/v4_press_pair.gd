extends "v4_walk.gd"
## One packaged game, one independent production Evening client on loopback.
## Stage positions and the calendar only. Never set the received clocks,
## partner state, issue inventory, buyer's funds or chapter.
const PORT = 32479
const LOCAL = "127.0.0.1"
const SUNDAY = "1928-12-23"
const SHOW = "pull_up_a_chair"
var host
var news
var extra
var shared
var samples = []


func run() -> void:
	create_timer(1000.).timeout.connect(_expired)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 810.), "playbill")
	if not failures:
		await _connect_table()
	if not failures:
		await _offer()
	if not failures:
		await _purchase()
	if not failures:
		await _reopen()
	Input.action_release("move_back")
	if failures:
		await shot("pair-failed")
	guest.stop()
	_save_checks()
	quit(1 if failures else 0)


func _expired():
	verify(false, "timeout")
	_save_checks()
	quit(3)


func _connect_table():
	await press(KEY_1)
	host = demo.table
	verify(host.mode == Table.SOLO and not demo.bill.menu, "start without a lobby")
	guest.save_path = ""
	verify(host.start(Table.HOST, "", PORT, LOCAL) == OK, "private table on loopback")
	if failures:
		return
	verify(guest.start(Table.GUEST, LOCAL, PORT, "*", host.invite) == OK, "guest dials invitation")
	guest.appearance = [4, 4, 3, 2, 3]
	visit("roof", demo.player.to_global(Vector3(0, 0, -2.)))
	verify(
		await until(func(): return host.packet_count > 2 and guest.packet_count > 2, 8.),
		"both endpoints receiving production snapshots"
	)
	verify(host.connected and guest.connected and not demo.stand.jam.net, "private pair only")
	if failures:
		return
	demo._finish_roof(false)
	verify(
		await until(
			func():
				var road = demo.street_scene
				return road and road.phase == road.Phase.WALK and demo.press != null,
			30.
		),
		"host landed"
	)


func _wire_date(minute):
	return host.connected and guest.connected and absf(guest.state.minute - minute) < .01


func _offer():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	demo.street_scene.house.next_practice = 99999.
	news = demo.press
	# The host's concert camera borrows Monday, without changing the shared Sunday.
	shared = demo.concert_minute(SHOW) - 1440.
	demo.preview_clock.seek(shared)
	demo.concert_sky(SHOW)
	verify(
		await until(func(): return _wire_date(shared), 6.)
		and absf(demo.preview_clock.position_minutes - shared - 1440.) < .01,
		"guest sees Sunday while host borrows Monday's stage sky"
	)
	for site in news.stands.outlets:
		if site.id == "extra":
			extra = site
	verify(extra != null, "Extra kiosk mounted")
	if failures:
		return
	var road = demo.street_scene.bar
	await place(road, road.to_local(extra.feet), road.to_local(extra.speaker))
	visit("street", demo.player.global_position + road.global_basis.x * 1.7)
	verify(
		await until(
			func():
				return (
					news.focus == "speaker" and guest.beside(0, "street")
					and host.beside(1, "street") and not guest.trains.hold
				),
			6.
		),
		"two street poses and live Speaker aim"
	)
	verify(
		demo.errands.pennies == 3 and news.archives.is_empty() and host.state.chapter == 0
		and "23 Dec 1928" in news.hint("speaker"),
		"fresh purse and shared Sunday offer"
	)
	await shot("pair-offer")


func _sunday():
	var reader = news.reader
	return (
		news.active() and reader.paper_id == "speaker" and reader.date == SUNDAY
		and reader.page_index == 0 and "Valves run low" in reader.page_text
		and news.archives == ["speaker:" + SUNDAY] and demo.errands.pennies == 2
		and demo.errands.owned.has(3)
	)


func _purchase():
	await press(KEY_E)
	verify(_sunday(), "E buys the public Sunday issue for one penny")
	if failures:
		return
	await press(KEY_RIGHT)
	verify(news.reader.page_index == 1, "reader turns the page online")
	await shot("pair-reading")
	await _watch("counter", 6.35)
	verify(
		host.state.owner == 1 and guest.state.owner == 1
		and host.state.chapter == 1 and guest.state.chapter == 1,
		"guest lifts the bottle during reading and both endpoints agree"
	)
	await press(KEY_ESCAPE)
	verify(not news.active() and not paused, "fold back into the street")
	await _walk_again()


func _watch(label, duration):
	var first = label == "counter"
	var start = Time.get_ticks_msec()
	var at = demo.player.global_position
	var host_base = host.packet_count
	var guest_base = guest.packet_count
	var clock = guest.state.street
	var drift = 0.
	var longest_gap = 0.
	var live = true
	var lifted = false
	var previous = clock
	var elapsed = 0.
	var zone = "shop" if first else "street"
	var other = demo.street_scene.grocery.to_global(Vector3(.28, .12, -3.75))
	if not first:
		other = at + demo.street_scene.bar.global_basis.x * 1.7
	visit(zone, other)
	waving = first
	Input.action_press("move_back")
	while elapsed < duration or (guest.state.street - clock < duration and elapsed < duration + 2.):
		await process_frame
		elapsed = (Time.get_ticks_msec() - start) / 1000.
		drift = maxf(drift, demo.player.global_position.distance_to(at))
		live = (live and news.active() and guest.connected and host.connected
			and not guest.away and not host.resting and guest.state.street >= previous)
		previous = guest.state.street
		longest_gap = maxf(longest_gap, maxf(host.age - host.last_frame, guest.age - guest.last_frame))
		if first and not lifted and elapsed > .5 and host.can_lift(1) and not guest.trains.hold:
			# Trigger the guest input, not the host's chapter transition.
			guest.action = true
			lifted = true
	Input.action_release("move_back")
	var advance = guest.state.street - clock
	samples.append({
		"reader": label, "elapsed_s": elapsed, "received_street_s": advance,
		"public_minute": guest.state.minute, "max_drift_m": drift, "max_packet_gap_s": longest_gap,
		"host_received": host.packet_count - host_base, "guest_received": guest.packet_count - guest_base,
		"guest_action": lifted, "guest_chapter": guest.state.chapter, "guest_owner": guest.state.owner
	})
	verify(live and drift < .04, label + " buyer stays put and connected throughout")
	verify(
		advance >= duration and host.packet_count - host_base >= duration * 3.
		and guest.packet_count - guest_base >= duration * 3. and longest_gap < 1.,
		label + " continuous two-way traffic and advancing street time on the guest"
	)
	verify(
		host.beside(1, zone) and host.players[1][1].distance_to(other) < .01
		and host.players[1][3] == waving and guest.beside(0, "street")
		and guest.players[0][1].distance_to(at) < .06,
		label + " guest moves and signals while the buyer stays still over the wire"
	)


func _walk_again():
	var at = demo.player.global_position
	Input.action_press("move_back")
	await create_timer(.26).timeout
	Input.action_release("move_back")
	await create_timer(.4).timeout
	verify(
		Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and demo.player.global_position.distance_to(at) > .12
		and await until(func(): return guest.players[0][1].distance_to(at) > .12, 2.),
		"after folding the guest sees the host walk"
	)


func _reopen():
	demo.restore_weather()
	demo.preview_clock.seek(shared + 1440.)
	demo.refresh_weather()
	verify(await until(func(): return _wire_date(shared + 1440.), 5.), "Monday reaches client")
	var bag = demo.errands.bag
	await press(KEY_I)
	verify(await until(func(): return bag.visible and bag.elapsed >= 1.4, 5.), "online carpetbag")
	if failures:
		return
	for i in posmod(3 - bag.focus, 12):
		await press(KEY_RIGHT)
	verify(bag.focus == 3, "evening paper pocket")
	await press(KEY_F)
	verify(_sunday(), "Sunday reopens from Monday's bag without a second sale")
	if failures:
		return
	await shot("pair-reread")
	await _watch("bag", 1.6)
	await press(KEY_ESCAPE)
	verify(not news.active() and bag.visible and bag.focus == 3, "fold to the same pocket")
	await press(KEY_I)
	verify(await until(func(): return not bag.visible and not paused, 5.), "close bag")
	await _walk_again()
	await shot("pair-return")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var sources = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_press_pair",
		"scope": "Packaged host, scripted Evening guest on loopback. Staged poses and days.",
		"source": sources, "samples": samples, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
