extends "v4_city_pair.gd"
## Two rendered cities, completed calls and staged approaches.
## Inject F8 for Moon and RB for Sun. Discoveries
## come only from the normal host simulation and live poses on loopback.
const STOPS = ["clock", "letter", "radio", "sunday", "cup", "portraits"]
const HEIGHTS = [2.07, 1.66, 1.57, .84, .69, 1.64]
const DISTANCES = [2.22, 1.68, 1.52, 1.31, 1.24, 1.51]
var found = 0
var logbook = []


func route_pair():
	var host = demo.table
	var peer = sun.table
	host.stop()
	peer.stop()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for city in [demo, sun]:
		city.personal = 6
		city.save_calls()
		city._finish_roof(false)
		var landed = await until(
			func():
				return city.street_scene and city.street_scene.phase == city.street_scene.Phase.WALK,
			24.
		)
		verify(landed, "street landing")
		if not landed:
			return
		city.street_scene.house.next_practice = 99999.
	household(host_file, 8, 17, 6, 4)
	host.save_path = host_file
	if not await connect_pair(32430):
		return
	verify(
		await until(
			func():
				return (
					host.next_call() == 6
					and peer.next_call() == 6
					and demo.memorial.roots.size() == 6
					and sun.memorial.roots.size() == 6
				),
			4.
		),
		"six resolved calls and both sets of physical landmarks"
	)
	if failures:
		return
	verify(host.state.visits == 0 and peer.state.visits == 0, "no visits staged")
	for i in 6:
		verify(
			host.trail.sites[i].distance_to(peer.trail.sites[i]) < .01,
			"matching anchor " + STOPS[i]
		)
	await sun_shoulder()
	verify(sun.memorial.touring and not demo.memorial.touring, "RB enables only Sun's directions")
	await tap(root, KEY_F8)
	verify(demo.memorial.touring and sun.memorial.touring, "both guides enabled")
	for i in [0, 1, 3, 4, 5, 2]:
		if i == 5:
			await enter_arcade()
		if failures:
			return
		await discover(i, i in [0, 3, 5])
	if not failures:
		await depart_and_restore()


func sun_shoulder():
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_RIGHT_SHOULDER
		event.device = 2
		event.pressed = down
		panel.push_input(event, true)
		await process_frame
	await create_timer(.31).timeout
	verify(
		"RB" in sun.bill.objective() and "F8" not in sun.bill.objective(),
		"Sun walk hint follows the controller"
	)


func enter_arcade():
	for city in [demo, sun]:
		var hall = city.world.passage_region
		var x = 13.56 if city == demo else 14.44
		locate(city, hall, Vector3(x, .07, 38.94))
		look_from(city, hall.to_global(Vector3(15., 1.55, 44.)))
		verify(await until(func(): return city.district() == "arcade", 6.), "arcade entry")
	await create_timer(.4).timeout


func aim_site(city, i):
	var site = city.memorial.roots[i]
	look_from(city, site.to_global(Vector3(0., HEIGHTS[i], .08)))


func position_at(city, i, active):
	var site = city.memorial.roots[i]
	var z = DISTANCES[i] if active else Table.Trail.RANGE[i] + .89
	var x = (-.43 if city == demo else .43) * (1. if active else 1.87)
	locate(city, site, Vector3(x, .085, z))
	aim_site(city, i)


func interrupt_clock():
	var host = demo.table
	verify(await until(func(): return host.state.echo[0] > 1.1, 3.), "first quiet interval")
	await tap(panel, KEY_F6)
	verify(
		await until(func(): return host.players[1][3] and host.state.echo[0] < 0., 1.),
		"Sun waving resets the host clock"
	)
	verify(not demo.memorial.ran and not sun.memorial.ran, "both clocks still at 2:15")
	verify(await until(func(): return host.state.echo[0] > 2.95, 6.), "new quiet interval")
	verify(not host.state.visits and not sun.table.state.visits, "no credit from interrupted quiet")


func discover(i, sun_first):
	var label = STOPS[i]
	var first = sun if sun_first else demo
	var other = demo if sun_first else sun
	verify(
		not first.book.owns(36 + i) and not other.book.owns(36 + i), "both forms locked " + label
	)
	position_at(other, i, false)
	position_at(first, i, true)
	await create_timer(.47).timeout
	aim_site(first, i)
	aim_site(other, i)
	print(
		"TRAIL ",
		label,
		" lead Sun ",
		sun_first,
		" near ",
		first.memorial.nearest,
		" observer ",
		other.memorial.nearest,
		" pos ",
		first.player.global_position,
		" / ",
		other.player.global_position
	)
	verify(first.memorial.nearest == i and other.memorial.nearest != i, "one finder " + label)
	if i == 0:
		await interrupt_clock()
	found |= 1 << i
	var shared = await until(
		func():
			return (
				first.table.state.visits == found
				and other.table.state.visits == found
				and first.book.owns(36 + i)
			),
		5.
	)
	verify(shared, "shared discovery " + label)
	verify(not other.book.owns(36 + i), "companion still needs to visit " + label)
	if not shared:
		return
	var proof = {
		"place": label,
		"finder": "Sun" if sun_first else "Moon",
		"visits": found,
		"host_seconds": demo.table.state.echo[i],
		"guest_seconds": sun.table.state.echo[i]
	}
	logbook.append(proof)
	position_at(other, i, true)
	verify(
		await until(func(): return other.memorial.nearest == i and other.book.owns(36 + i), 3.),
		"personal visit awards other form " + label
	)
	await create_timer(.3).timeout
	for city in [demo, sun]:
		aim_site(city, i)
		var m = city.memorial
		var key = ("Moon " if city == demo else "Sun ") + label
		verify(m.roots[i].is_visible_in_tree() and m.nearest == i, "in reach " + key)
		verify(present(city), "companion visible " + key)
		match i:
			0:
				verify(m.ran and city.table.state.echo[0] >= 4., "quiet clock restarted " + key)
			1:
				verify(m.bird.position.z > .32, "letter takes flight " + key)
			2, 3:
				verify(m.songs[i].playing, "in-world audio " + key)
			4:
				var at = m.steam[0].position
				await create_timer(.16).timeout
				verify(at.distance_to(m.steam[0].position) > .002, "rising steam " + key)
			5:
				verify(
					(
						absf(m.portraits[0].rotation.z + .06) < .002
						and absf(m.portraits[1].rotation.z - .06) < .002
					),
					"paired photographs " + key
				)
	await together(label)
	for city in [demo, sun]:
		verify(
			city.bill.reading() and city.bill.consult >= .5, "walking directions visible " + label
		)
	if i in [3, 4]:
		await sit_together(i)


func sit_together(i):
	var previous = [demo.player.camera.v_offset, sun.player.camera.v_offset]
	var poses = [demo.player.global_position, sun.player.global_position]
	var nameplate = STOPS[i]
	await tap(root, KEY_F8)
	verify(
		demo.memorial.seated == i and sun.memorial.seated < 0, "Moon takes one seat " + nameplate
	)
	await sun_shoulder()
	var key = "rest" + str(i)
	verify(
		await until(
			func(): return demo.table.partner_room == key and sun.table.partner_room == key, 2.
		),
		"both see the other seated " + nameplate
	)
	verify(
		demo.player.global_position.distance_to(sun.player.global_position) > .76,
		"separate seat positions " + nameplate
	)
	for city in [demo, sun]:
		var seat = city.table.seat
		var other = sun if city == demo else demo
		verify(
			city.memorial.seated == i and city.player.camera.v_offset < previous[seat],
			"lowered viewpoint for seat %d " % seat + nameplate
		)
		look_from(city, other.player.global_position + Vector3.UP * 1.27)
	await together(nameplate + "_seated")
	for city in [demo, sun]:
		var body = city.neighbour
		var seat_yaw = city.memorial.roots[i].global_rotation.y
		verify(
			absf(angle_difference(body.global_rotation.y, seat_yaw)) < .035,
			"seated hips stay on bench " + nameplate
		)
		verify(absf(body.actor.head.rotation.y) > .38, "face turns toward companion " + nameplate)
	await sun_shoulder()
	verify(
		sun.memorial.seated < 0 and demo.memorial.seated == i, "Sun stands by RB alone " + nameplate
	)
	await tap(root, KEY_F8)
	for city in [demo, sun]:
		var seat = city.table.seat
		verify(
			(
				is_equal_approx(city.player.camera.v_offset, previous[seat])
				and city.player.global_position.distance_to(poses[seat]) < .6
			),
			"restored seat %d " % seat + nameplate
		)


func depart_and_restore():
	var host = demo.table
	var peer = sun.table
	for city in [demo, sun]:
		verify(city.memorial.count == 6 and "6 / 6" in city.bill.objective(), "guide complete")
	verify(
		FileAccess.get_sha256(guest_file) == guest_digest, "shared walk leaves Sun's save untouched"
	)
	await tap(panel, KEY_F4)
	await tap(panel, KEY_1)
	verify(await until(func(): return not host.connected, 13.), "Sun leaves the table")
	verify(not demo.memorial.songs[2].playing and not sun.memorial.songs[2].playing, "radio stops")
	verify(
		peer.mode == Table.SOLO and peer.state.visits == 0 and peer.state.purse == 3,
		"Sun returns to a separate household"
	)
	await tap(root, KEY_F4)
	await tap(root, KEY_1)
	verify(
		await until(func(): return host.mode == Table.SOLO and demo.memorial.count == 6, 4.),
		"Moon reopens the six discoveries"
	)
	verify(
		host.state.visits == 63 and host.state.purse == 17 and host.state.stock == 4,
		"saved visit bits, pennies and furnishings"
	)
	verify(FileAccess.get_sha256(guest_file) == guest_digest, "Sun's profile unchanged on reload")
	for city in [demo, sun]:
		var wardrobe = city.book.get_script().new()
		wardrobe.file = city.book.file
		wardrobe.load_profile()
		verify(((wardrobe.earned >> 14) & 63) == 63, "six personal forms persisted")
	verify(
		demo.memorial.songs[2].playing and not sun.memorial.songs[2].playing,
		"revisited radio belongs to Moon's household"
	)
	await together("reopened")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_pair_trail",
		"scope":
		"Two worlds on loopback in one process. Staged completed calls and site approaches.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"discoveries": logbook,
		"checks": checks,
		"status": "PASS" if not failures and logbook.size() == 6 else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
