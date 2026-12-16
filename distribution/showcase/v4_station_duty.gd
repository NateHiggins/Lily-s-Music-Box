extends "v4_walk.gd"
## Real hall doors and work orders. Only the street approaches and the
## clock authorities are staged. The host and visitor exchange live packets.
const HOST_IP = "127.0.0.1"
const PAIR_PORT = 32461
const JAM_PORT = 32462
const HOST_PORT = 32463
const KEEPERS = {
	"conservatory": ["Sprout", "Watering Can", "Moonflower"],
	"luggage": ["Trunk", "Hatbox", "Mailbag"]
}
const WINDOWS = ["06–14", "14–22", "22–06"]
var plaza = preload("res://showcase/v4/plaza.gd").new()
var minute = 0.
var samples = []
var ward
var calls
var halls = {}


func _process(delta):
	if plaza.net:
		plaza.step(delta, ["roof", Vector3.ZERO, 0., false], [4, 4, 3, 2, 3], minute)
	return super(delta)


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 810.), "city ready")
	if not failures:
		await press(KEY_1)
		if demo.get("negative") != null and demo.negative.visible:
			await press(KEY_ESCAPE)
		verify(demo.table.mode == Table.SOLO and not demo.bill.menu, "start solo")
	if not failures:
		demo._finish_roof(false)
		await create_timer(8.).timeout
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		demo.street_scene.house.next_practice = 99999.
		ward = demo.street_scene.house.exterior
		calls = ward.calls
		for site in calls.sites:
			if site.has("hall"):
				halls[site.hall] = site
		verify(halls.has("conservatory") and halls.has("luggage"), "both real doors registered")
	for label in ["conservatory", "luggage"]:
		if failures:
			break
		await roster(label)
		disconnect_clocks()
	Input.action_release("move_forward")
	_save_checks()
	quit(1 if failures else 0)


func disconnect_clocks():
	demo.stand.clear()
	demo.table.stop()
	guest.stop()
	plaza.stop()


func connect_clock(source):
	# In both modes the rendered visitor deliberately has a different
	# local hour. Do not set the visitor's received clock or room state.
	demo.preview_clock.seek(480.)
	minute = 1439.
	if source == "pair":
		guest.save_path = ""
		guest.minute = minute
		visit("roof", Vector3.ZERO)
		verify(guest.start(Table.HOST, "", PAIR_PORT, HOST_IP) == OK, "independent table clock")
		if failures:
			return
		verify(
			demo.table.start(Table.GUEST, HOST_IP, PAIR_PORT, "*", guest.invite) == OK,
			"visitor joins private pair"
		)
		verify(
			await until(func(): return demo.table.packet_count > 0 and guest.packet_count > 0, 8.),
			"private pair exchanging frames"
		)
	else:
		verify(plaza.start(true, "", "", JAM_PORT, HOST_IP) == OK, "independent jam clock")
		if failures:
			return
		verify(
			demo.stand.begin(demo, false, HOST_IP, plaza.code, JAM_PORT) == OK,
			"visitor joins private jam"
		)
		verify(
			await until(func(): return demo.stand.jam.latest >= 0 and demo.stand.jam.seat == 2, 8.),
			"jam visitor receiving civil time"
		)


func enter(site):
	var base = site.base
	await place(ward, base * Vector3(0, .1, 1.55), base * Vector3(0, 1.42, 0))
	verify(await until(func(): return calls.nearby == site, 2.), site.address + " within reach")
	if failures:
		return
	await press(KEY_E)
	verify(
		await until(func(): return calls.room != null and calls.current == site, 3.),
		site.address + " entered on foot"
	)


func exit_hall():
	var r = calls.room
	await walk_to(r, Vector2(0., 3.21))
	aim(r, Vector3(0., 1.64, 4.45))
	verify(await until(func(): return calls.focus == 4 and calls.lock <= 0., 2.), "exit reachable")
	await press(KEY_E)
	verify(await until(func(): return calls.room == null, 2.), "returned to the street")


func workstation(k, operate = true):
	var r = calls.room
	var mark = r.marks[k]
	var spot = Vector2(0., -.91) if k == 3 else Vector2(signf(mark.x) * 1.47, mark.z)
	await walk_to(r, spot)
	aim(r, mark)
	verify(
		await until(func(): return calls.focus == k and calls.lock <= 0., 2.),
		"work counter " + str(k) + " reachable"
	)
	if operate and not failures:
		await press(KEY_E)


func clock_arrived(r, source, target):
	if source == "solo":
		# Indoors the neighbourhood advances half a minute per real second.
		return r.duty_minute >= target and r.duty_minute < target + 6.
	var from_peer = demo.table.state.minute if source == "pair" else demo.stand.jam.minute
	return is_equal_approx(from_peer, minute) and is_equal_approx(r.duty_minute, target)


func turn(source, seed, expected, photo = ""):
	var r = calls.room
	var label = calls.current.hall
	var worker = KEEPERS[label][expected]
	var claim = "%s %s %d %s" % [label, source, int(seed), worker]
	var prior = r.duty
	var old = r.actor
	var order = r.order.duplicate()
	var made = calls.progress
	var ticket = r.ticket
	var wallet = demo.errands.pennies
	var feet = demo.player.global_position
	var fixed = r.find_children("*", "CollisionShape3D", true, false)
	var target = fposmod(float(seed), 1440.)
	minute = float(seed)
	if source in ["solo", "host"]:
		demo.preview_clock.seek(minute)
	elif source == "pair":
		guest.minute = minute
	if prior != expected:
		verify(await until(func(): return r.handover > 0., 4.), claim + " animated relief")
	var arrived = await until(func():
		return clock_arrived(r, source, target) and r.duty == expected and r.handover == 0., 6.)
	verify(arrived, claim + " settled on correct shift")
	if not arrived:
		print("DUTY TIMEOUT ", claim, " room ", r.duty_minute, " sky ", demo.preview_clock.minute_of_day())
		return
	var live = 0
	for rig in r._clerks.values():
		if rig[0].is_visible_in_tree():
			live += 1
	verify(
		live == 1 and r.actor.is_visible_in_tree() and str(r.actor.name) == worker.replace(" ", "")
		and r.moving.get_parent() == r.actor and r.hands.size() == 2
		and r.hands.all(func(hand): return hand.is_visible_in_tree() and hand.get_parent() == r.actor)
		and (r.actor == old) == (prior == expected),
		claim + " exactly one active worker, both hands attached"
	)
	verify(
		r.duty_card.text == worker.to_upper() + "   •   " + WINDOWS[expected]
		and r.duty_card.is_visible_in_tree() and is_equal_approx(r.duty_card.scale.y, 1.),
		claim + " enamel tablet"
	)
	verify(
		calls.room == r and calls.progress == made and r.order == order and r.ticket == ticket
		and demo.errands.pennies == wallet and calls.focus == 3
		and feet.distance_to(demo.player.global_position) < .16
		and fixed == r.find_children("*", "CollisionShape3D", true, false),
		claim + " unchanged work order, pay, footing and solids"
	)
	if ticket:
		verify(
			ticket.count == made and ticket.holes[0].is_visible_in_tree() and not ticket.completed,
			claim + " hole punch retained"
		)
	if label == "luggage":
		for hand in [["HourHand", 720.], ["MinuteHand", 60.]]:
			var pointer = r.get_node_or_null(hand[0])
			var angle = -TAU * r.duty_minute / hand[1]
			verify(
				pointer != null and absf(angle_difference(pointer.rotation.z, angle)) < .001,
				claim + " " + hand[0] + " follows the same clock"
			)
	samples.append({
		"hall": label, "source": source, "seed": seed, "sky": demo.preview_clock.minute_of_day(),
		"station": r.duty_minute, "actor": str(r.actor.name), "badge": r.duty_card.text,
		"progress": calls.progress, "ticket": ticket != null, "pennies": demo.errands.pennies
	})
	if photo != "":
		await shot(label + "_" + photo)


func hosting_clock(label):
	# A host publishes its own civil time and never receives a latest
	# frame. Hold the host just short of 14:00 while the local solo
	# neighbourhood clock crosses that boundary under its own power.
	disconnect_clocks()
	await process_frame
	await process_frame
	verify(
		demo.stand.begin(demo, true, "", "", HOST_PORT, HOST_IP) == OK,
		label + " open local jam as host"
	)
	if failures:
		return
	var jam = demo.stand.jam
	var r = calls.room
	await turn("host", 839.5, 0)
	if failures:
		return
	verify(
		await until(func(): return demo.errands.shifts.elapsed >= 1.8, 5.),
		label + " independent neighbourhood offset crosses 14:00"
	)
	var solo_time = demo.preview_clock.minute_of_day() + demo.errands.shifts.elapsed * .5
	verify(
		jam.hosting and jam.seat == 1 and jam.latest == -1 and jam.peers.is_empty()
		and is_equal_approx(jam.minute, 839.5) and solo_time > 840.
		and is_equal_approx(r.duty_minute, jam.minute) and r.duty == 0 and r.handover == 0.,
		label + " no inbound frames, station stays on host time instead of following solo relief"
	)
	samples.append({
		"hall": label, "source": "host hold", "latest": jam.latest, "host": jam.minute,
		"solo": solo_time, "station": r.duty_minute, "actor": str(r.actor.name)
	})
	await turn("host", 840, 1)
	verify(jam.latest == -1 and r.duty == 1, label + " host clock alone changes shift")


func roster(label):
	var site = halls[label]
	verify(demo.table.start(Table.SOLO) == OK, "personal clock for " + label)
	demo.preview_clock.seek(432.)
	await enter(site)
	if failures:
		return
	var r = calls.room
	verify(r.public_hall and r.duty_card != null and r.duty == 0, label + " morning staff on entry")
	if failures:
		return
	var wage = demo.errands.pennies
	var order = r.order.duplicate()
	var first = r.actor
	await workstation(order[0])
	verify(calls.progress == 1, label + " personal work started")
	await workstation(3, false)
	if failures:
		return
	await turn("solo", 435, 0, "morning")
	await turn("solo", 926, 1, "afternoon")
	await turn("solo", 1378, 2, "night")
	if failures:
		return
	var source = "pair" if label == "conservatory" else "jam"
	await connect_clock(source)
	if failures:
		return
	for edge in [[1439, 2], [1440, 2], [1799, 2], [1800, 0], [2279, 0], [2280, 1],
			[2759, 1], [2760, 2]]:
		await turn(source, edge[0], edge[1])
		if failures:
			return
		if edge[0] == 1800:
			verify(r.actor == first, label + " original clerk returns")
	verify(
		demo.preview_clock.minute_of_day() < 840. and r.duty == 2 and r._clerks.size() == 3,
		label + " shared night overrides local morning, bounded roster"
	)
	for k in order.slice(1):
		await workstation(k)
	verify(calls.progress == order.size(), label + " finish with relief clerk")
	await workstation(3)
	verify(
		calls.paid.has(site.key) and demo.errands.pennies == wage + 2,
		label + " one wage despite repeated changes"
	)
	await exit_hall()
	if failures:
		return
	await enter(site)
	if failures:
		return
	r = calls.room
	verify(r.ticket != null and r.duty == 2, label + " new visit uses current clerk and special order")
	if failures:
		return
	await workstation(r.order[0])
	await workstation(3, false)
	verify(calls.progress == 1 and r.ticket.count == 1, label + " punched special order")
	await turn(source, 3240, 0, "ticket")
	if not failures:
		await hosting_clock(label)
	verify(demo.errands.pennies == wage + 2, label + " no duplicate pay")
	await exit_hall()


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_station_duty",
		"scope": "Two station shifts with solo clock, private pair and private jam on loopback",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "samples": samples, "status": "PASS" if not failures else "FAIL"
	}
	f.store_string(JSON.stringify(report, "  "))
	f.close()
