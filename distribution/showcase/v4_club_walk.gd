extends "v4_enamel.gd"
## Two complete cities in separate viewports on one PC. Completed personal
## histories and approaches are staged. The club alone drives all discoveries,
## shared performances and bench allocations on this walk.
const STOPS = ["clock", "letter", "radio", "sunday", "cup", "portraits"]
const HEIGHTS = [2.07, 1.66, 1.57, .84, .69, 1.64]
const DISTANCES = [2.22, 1.68, 1.52, 1.31, 1.24, 1.51]
const SITES = [
	Vector3(-12., .004, 45.88),
	Vector3(.83, -.012, 44.14),
	Vector3(17.59, 0., 41.035),
	Vector3(-12., .004, 38.63),
	Vector3(-12., .004, 49.37),
	Vector3(17.59, 0., 30.505)
]
var found = 0
var discoveries = []
var records = {}
var benches = []
var restored = false


func run():
	for path in ["user://v4_calls.cfg", "user://sun_calls.cfg", guest_file]:
		if FileAccess.file_exists(path):
			verify(false, "fresh walk profile")
			finish()
			return
	household(guest_file, 4, 3, 0, 0)
	for path in ["user://v4_calls.cfg", "user://sun_calls.cfg"]:
		var history = ConfigFile.new()
		history.set_value("calls", "completed", 6)
		verify(history.save(path) == OK, "six resolved calls " + path)
	if failures:
		finish()
		return
	await super()


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(a.seat != b.seat and a.coins == 4 and b.coins == 4, "distinct new households")
	for city in [demo, sun]:
		var m = city.memorial
		var walk = city.stand.jam.walk
		verify(
			await until(func(): return m.roots.size() == 6 and walk.state.cases == 6, 5.),
			"club landmarks reflect personal calls"
		)
		verify(not city.table.mode and not walk.state.visits, "empty club walk, private table off")
		verify(city.personal == 6 and not city.bill.menu, "no menu or replay required")
		if failures:
			return
		for path in [city.calls_path, city.table.save_path]:
			records[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
		for i in 6:
			verify(
				m.roots[i].global_position.distance_to(SITES[i]) < .035,
				"server anchor matches " + STOPS[i]
			)
			verify(not city.book.owns(36 + i), "form starts locked " + STOPS[i])
	if failures:
		return
	await _shoulder()
	verify(sun.memorial.touring and not demo.memorial.touring, "Sun starts only their own guide")
	await tap(root, KEY_O)
	verify(demo.memorial.touring and sun.memorial.touring, "independent walk guides")
	verify(not a.shelf and not b.shelf, "walk key leaves collection closed")
	for i in [0, 1, 3, 4, 5, 2]:
		if failures:
			return
		if i == 5:
			await _arcade()
		if not failures:
			await _discover(i, i in [0, 3, 5])
	if not failures:
		await _return_to_club()


func _shoulder():
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_RIGHT_SHOULDER
		event.device = 2
		event.pressed = down
		panel.push_input(event, true)
		await process_frame
	await create_timer(.31).timeout


func _arcade():
	for city in [demo, sun]:
		var hall = city.world.passage_region
		var x = 13.56 if city == demo else 14.44
		locate(city, hall, Vector3(x, .07, 38.94))
		look_from(city, hall.to_global(Vector3(15., 1.55, 44.)))
		verify(await until(func(): return city.district() == "arcade", 7.), "enter the arcade")
	await create_timer(.4).timeout
	verify(a.walk.state.visits == found and b.walk.state.visits == found, "street stamps retained")


func _aim(city, i):
	var site = city.memorial.roots[i]
	look_from(city, site.to_global(Vector3(0., HEIGHTS[i], .08)))


func _position(city, i, active):
	var site = city.memorial.roots[i]
	var z = DISTANCES[i] if active else Table.Trail.RANGE[i] + .89
	var x = (-.43 if city == demo else .43) * (1. if active else 1.87)
	locate(city, site, Vector3(x, .085, z))
	_aim(city, i)


func _approach(city, i):
	var site = city.memorial.roots[i]
	var end = Vector2(-.43 if city == demo else .43, DISTANCES[i])
	if i in [2, 5]:
		# The photo booth and record machine stand in front of these windows.
		# Walk through the break in the row and turn behind the machine.
		await reach(city, site, Vector2(1.24, 2.89))
		await reach(city, site, Vector2(1.24, 1.12))
		end.y = 1.12
	await reach(city, site, end)
	_aim(city, i)


func _interrupt_clock():
	verify(await until(func(): return a.walk.state.echo[0] > 1., 4.), "first quiet interval")
	await tap(panel, KEY_F6)
	verify(
		await until(
			func():
				return (
					sun.bill.signal_time > 0.
					and a.walk.state.echo[0] < 0. and b.walk.state.echo[0] < 0.
				),
			1.
		),
		"finder wave interrupts quiet on both clients"
	)
	verify(not demo.memorial.ran and not sun.memorial.ran, "both clocks still at 2.15")
	verify(await until(func(): return b.walk.state.echo[0] > 2.9, 7.), "new quiet interval")
	verify(not a.walk.state.visits and not b.walk.state.visits, "no early credit")


func _shared(i):
	var left = a.walk.state
	var right = b.walk.state
	return (
		left.visits == found and right.visits == found
		and minf(left.echo[i], right.echo[i]) >= Table.Trail.WAIT[i] - .01
		and absf(left.echo[i] - right.echo[i]) < .35
	)


func _discover(i, sun_first):
	var label = STOPS[i]
	var first = sun if sun_first else demo
	var other = demo if sun_first else sun
	_position(other, i, false)
	_position(first, i, i not in [2, 5])
	if i in [2, 5]:
		await _approach(first, i)
	await create_timer(.48).timeout
	_aim(first, i)
	_aim(other, i)
	var anchor = first.memorial.roots[i].global_position
	var distance = other.player.global_position.distance_to(anchor)
	print("WALK ", label, " finder ", first.player.global_position, " watcher ", distance)
	verify(first.memorial.nearest == i and other.memorial.nearest != i, "one finder " + label)
	verify(distance > Table.Trail.RANGE[i] and distance < 6., "witness in sight " + label)
	if i == 0:
		await _interrupt_clock()
	found |= 1 << i
	verify(
		await until(func(): return _shared(i) and first.book.owns(36 + i), 6.),
		"both see the same timed discovery " + label
	)
	verify(not other.book.owns(36 + i), "watching alone leaves the form locked " + label)
	if failures:
		print("WALK states ", a.walk.state, " / ", b.walk.state)
		return
	discoveries.append({
		"place": label,
		"finder": "Sun" if sun_first else "Moon",
		"anchor": [anchor.x, anchor.y, anchor.z],
		"witness_distance": distance,
		"visits": found,
		"moon_seconds": a.walk.state.echo[i],
		"sun_seconds": b.walk.state.echo[i]
	})
	# The witness has to cover the final distance with ordinary movement.
	await _approach(other, i)
	verify(
		await until(func(): return other.memorial.nearest == i and other.book.owns(36 + i), 3.),
		"personal visit awards second form " + label
	)
	if failures:
		return
	for city in [demo, sun]:
		_aim(city, i)
		await _inspect(city, i)
	await together(label)
	if i in [3, 4] and not failures:
		await _sit_together(i)


func _inspect(city, i):
	var m = city.memorial
	var key = ("Moon " if city == demo else "Sun ") + STOPS[i]
	var peer = b.seat if city == demo else a.seat
	var body = city.stand.actors.get(peer)
	verify(m.roots[i].is_visible_in_tree() and m.nearest == i, "in reach " + key)
	verify(is_instance_valid(body) and body.is_visible_in_tree(), "companion visible " + key)
	verify(not city.bill.menu and not city.stand.jam.shelf, "uninterrupted walk " + key)
	match i:
		0:
			verify(m.ran and city.stand.jam.walk.state.echo[0] >= 4., "clock running " + key)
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
				absf(m.portraits[0].rotation.z + .06) < .002
				and absf(m.portraits[1].rotation.z - .06) < .002,
				"paired photographs " + key
			)


func _occupied(i, left, right):
	var offset = (i - 3) * 2
	for link in [a.walk, b.walk]:
		if link.slots[offset] != left or link.slots[offset + 1] != right:
			return false
	return true


func _sit_together(i):
	var label = STOPS[i]
	var previous = [demo.player.camera.v_offset, sun.player.camera.v_offset]
	var poses = [demo.player.global_position, sun.player.global_position]
	verify("O" in demo.memorial.hint and "RB" in sun.memorial.hint, "local sit keys " + label)
	await tap(root, KEY_O)
	verify(
		await until(
			func():
				return (
					demo.memorial.seated == i and sun.memorial.seated < 0
					and _occupied(i, a.seat, 0)
				),
			3.
		),
		"Moon sits while Sun stands " + label
	)
	await _shoulder()
	verify(
		await until(
			func():
				return (
					demo.memorial.seated == i and sun.memorial.seated == i
					and _occupied(i, a.seat, b.seat)
				),
			3.
		),
		"both players see both seats assigned " + label
	)
	if failures:
		print("WALK seat ", label, " ", a.walk.slots, " / ", b.walk.slots)
		return
	var span = demo.player.global_position.distance_to(sun.player.global_position)
	verify(span > .76 and span < .95, "distinct positions across bench " + label)
	benches.append({"place": label, "slots": Array(a.walk.slots), "span": span})
	for city in [demo, sun]:
		var seat = 0 if city == demo else 1
		var other = sun if city == demo else demo
		verify(city.player.camera.v_offset < previous[seat] - .25, "seated camera " + label)
		look_from(city, other.player.global_position + Vector3.UP * 1.27)
	await together(label + "_seated")
	for city in [demo, sun]:
		var other = sun if city == demo else demo
		var body = city.stand.actors.get(other.stand.jam.seat)
		var link = city.stand.jam
		var cue = city.bill.cues
		var button = "O " if city == demo else "RB "
		verify(link.walk.guiding(city, link), "music controls clear of seated face " + label)
		verify(
			cue.visible and button in cue.text and "Stand" in cue.text and cue.text.count("F5") <= 1,
			"single stand caption " + label
		)
		var yaw = city.memorial.roots[i].global_rotation.y
		verify(
			is_instance_valid(body) and body.is_visible_in_tree(),
			"seated partner visible " + label
		)
		if not is_instance_valid(body):
			return
		verify(
			body.global_position.distance_to(other.player.global_position) < .15
			and absf(angle_difference(body.global_rotation.y, yaw)) < .035,
			"partner stays aligned with bench " + label
		)
		verify(absf(body.actor.head.rotation.y) > .38, "partner glances back " + label)
	await _shoulder()
	verify(
		await until(
			func():
				return (
					sun.memorial.seated < 0 and demo.memorial.seated == i
					and _occupied(i, a.seat, 0)
				),
			3.
		),
		"Sun stands and frees only the second place " + label
	)
	await tap(root, KEY_O)
	verify(
		await until(func(): return demo.memorial.seated < 0 and _occupied(i, 0, 0), 3.),
		"Moon stands and releases the bench " + label
	)
	for city in [demo, sun]:
		var seat = 0 if city == demo else 1
		verify(
			is_equal_approx(city.player.camera.v_offset, previous[seat])
			and city.player.global_position.distance_to(poses[seat]) < .6,
			"walking camera and feet restored " + label
		)


func _return_to_club():
	for city in [demo, sun]:
		verify(city.memorial.count == 6, "all six marked on local guide")
		var book = city.book.get_script().new()
		book.file = city.book.file
		book.load_profile()
		verify(((book.earned >> 14) & 63) == 63, "all six wardrobe stamps on disk")
		verify(not city.bill.menu, "playbill stayed closed")
	if failures:
		return
	var original = b.confirmed_id.duplicate()
	var departed = b.seat
	b.net.disconnect_from_host()
	verify(
		await until(
			func():
				return (
					sun.stand.can_redial() and not sun.memorial.songs[2].playing
					and not demo.stand.actors.has(departed)
				),
			6.
		),
		"line drop silences Sun and retires the visitor"
	)
	verify(a.walk.state.visits == 63 and demo.memorial.songs[2].playing, "Moon keeps the station")
	if failures:
		return
	# Resume from outside the activation radius. The service must send the
	# original stamps before Sun steps back to the dial.
	_position(sun, 2, false)
	await tap(panel, KEY_F4)
	verify(sun.bill.menu and sun.stand.can_redial(), "return action on arcade playbill")
	await tap(panel, KEY_R)
	verify(sun.district() == "arcade", "rejoin key does not leave arcade")
	verify(
		await until(
			func():
				var band = sun.stand
				return (
					band.dedicated and band.jam.seat and not sun.bill.menu
					and band.jam.walk.state.visits == 63
				),
			10.
		),
		"Sun rejoins with all six discoveries"
	)
	if failures:
		return
	b = sun.stand.jam
	verify(b.confirmed_id == original, "same returning household")
	verify(a.coins == 4 and b.coins == 4, "no club coins charged or paid")
	verify(await until(func(): return _shared(2), 4.), "rejoin picks up the live radio clock")
	for city in [demo, sun]:
		verify(not city.table.mode and not city.table.state.visits, "private walk stays separate")
		var m = city.memorial
		verify(m.roots.size() == 6 and m.count == 6, "one copy of each landmark on return")
		_aim(city, 2)
	for path in records:
		var digest = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
		verify(records[path] == digest, "unchanged history " + path)
	await together("reopened")
	restored = not failures


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_club_walk",
		"scope":
		"Two cities in one process on loopback. Staged personal histories and site approaches.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"metrics": {"discoveries": discoveries, "benches": benches, "restored": restored},
		"checks": checks,
		"status": "PASS" if not failures and discoveries.size() == 6 and restored else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
