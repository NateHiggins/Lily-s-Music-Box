extends "v4_club.gd"
## A rendered walk with a separately connected peer on each transport.
const Plaza = preload("res://showcase/v4/plaza.gd")


class Visitor:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://courtyard.key"


var second = Visitor.new()
var player_two = Plaza.new()
var spot = ["street", Vector3(112., 0., 36.), 0., false]
var listening = []
var stamps = []
var quiet = false


func _process(delta):
	if second.net:
		second.step(delta, spot, [4, 4, 3, 2, 3], 0., quiet)
		for id in second.footfalls:
			listening.append(second.footfalls[id])
	if player_two.net:
		player_two.step(delta, spot, [4, 4, 3, 2, 3], 0., quiet)
	if guest.net:
		guest.step(delta, spot + [false, 0])
	return false


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_bower",
				"scope": "One packaged city. Second client over local TCP, jam and campaign ENet.",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"heard": listening,
				"played": stamps,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	file.close()


func detour(w):
	var g = w.calls.guide
	g.begin(Vector3(114, -.02, 38))
	var edge = func(x, z): return g.links[(128 + (z >> 1)) * 256 + 128 + (x >> 1)]
	verify(
		(edge.call(114, 36) & 2) == 0 and (edge.call(114, 38) & 8) == 0,
		"both directions avoid garden receiver"
	)
	verify(
		(edge.call(118, 46) & 2) == 0 and (edge.call(118, 48) & 8) == 0,
		"both directions avoid east bench"
	)
	verify(
		(edge.call(36, 44) & 1) == 0 and (edge.call(38, 44) & 4) == 0,
		"both directions avoid exchange clock"
	)
	verify(
		(edge.call(112, 36) & 2) != 0 and (edge.call(112, 38) & 8) != 0,
		"pavilion crossing stays open"
	)
	g.expand()
	verify(g.distance[(128 + 17) * 256 + 128 + 57] == 4, "four clear steps around the telephone")
	await place(w, Vector3(114, .11, 34), Vector3(114, 1., 37))
	for pos in [Vector2(116, 34), Vector2(116, 38), Vector2(114, 38)]:
		await walk_to(w, pos)
		var here = w.to_local(demo.player.global_position)
		verify(Vector2(here.x, here.z).distance_to(pos) < .4, "walk the detour to " + str(pos))


func duet():
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var w = demo.street_scene.house.exterior
	var b = w.service.commons
	demo.street_scene.house.next_practice = 99999.
	await place(w, Vector3(95, .12, 41), Vector3(86, 1.61, 41))
	await create_timer(1.5).timeout
	await shot("orchestrion")
	verify(b.installed and b.organ.installed, "both instruments fitted")
	verify(
		w.global_transform.is_equal_approx(Transform3D.IDENTITY),
		"server and city share street coordinates"
	)
	if failures:
		return
	verify(
		b.keys.size() == 5 and b.organ.reeds.size() == 5 and b.organ.keys.size() == 5,
		"ten playing surfaces"
	)
	for i in 5:
		verify(
			b.key_at(b.keys[i][0].origin) == i and b.key_at(b.organ.keys[i][0].origin) == i,
			"corresponding key " + str(i)
		)
	verify(
		b.key_at(Vector3(88.4, 1, 41)) < 0 and b.key_at(Vector3(112, 0, 41)) < 0,
		"no airborne or gap hits"
	)
	await detour(w)
	await place(w, Vector3(90.06, .07, 41), Vector3(86, 1.53, 41))
	var host = demo.stand.jam
	var piano = w.galleries.piano
	verify(
		second.connect_club("127.0.0.1", FileAccess.get_file_as_string(folder + "/invite")) == OK,
		"club guest connects"
	)
	verify(
		await until(
			func(): return second.seat == 2 and demo.stand.actors.has(2) and second.roster.has(1),
			6.
		),
		"separate sockets and appearances"
	)
	if failures:
		second.stop()
		return
	var pending = piano.pending.duplicate()
	for i in 5:
		spot[1] = Vector3(112, 0, 38 + i * 2)
		verify(
			await until(
				func():
					return (
						b.organ.stops[i].visible
						and b.organ.reeds[i].playing
						and b.flashes[i].visible
						and b.bells[i].playing
					),
				1.
			),
			"club guest plays both ranks " + str(i)
		)
		if i == 2:
			await shot("conductor")
			verify(
				b.organ.mouth.scale.y > .14 and b.organ.hands[1].position.y > .13,
				"conductor sings and raises baton"
			)
		await create_timer(.238).timeout
	verify(
		piano.pending == pending and piano.phrase.is_empty() and listening.is_empty(),
		"no self echo or visitor phrase theft"
	)
	await create_timer(.84).timeout
	verify(b.pulses.max() == 0., "standing still does not repeat")
	demo.stand.selected = 2
	demo.stand.toggle_mute()
	spot[1] = Vector3(112, 0, 44)
	await create_timer(.42).timeout
	verify(
		b.pulses.max() == 0. and not demo.stand.actors.has(2), "local hide also silences the organ"
	)
	demo.stand.toggle_mute()
	await create_timer(.28).timeout
	verify(b.pulses.max() == 0. and demo.stand.actors.has(2), "revealing a held note is silent")
	quiet = true
	spot[1] = Vector3(112, 0, 40)
	await create_timer(.32).timeout
	quiet = false
	await create_timer(.31).timeout
	verify(b.pulses.max() == 0., "no deferred strike after pause")
	await place(w, Vector3(88.4, .1, 32.8), Vector3(88.4, .55, 47.))
	await shot("pedals")
	listening.clear()
	Input.action_press("move_forward")
	var deadline = Time.get_ticks_msec() + 8400
	while Time.get_ticks_msec() < deadline:
		await physics_frame
		if b.playing >= 0 and b.playing not in stamps and b.organ.lights[b.playing].visible:
			stamps.append(b.playing)
		if w.to_local(demo.player.global_position).z > 49.:
			break
	Input.action_release("move_forward")
	await create_timer(.47).timeout
	print(
		"CROSS COURT ",
		stamps,
		" heard ",
		listening,
		" phrase ",
		piano.phrase,
		" feet ",
		demo.player.global_position
	)
	verify(stamps == [0, 1, 2, 3, 4], "walk all five organ pedals in one pass")
	verify(piano.phrase == b.NOTES, "personal bass phrase carries to the music rooms")
	verify(
		listening == stamps and listening.size() == 5, "guest hears all five returning notes once"
	)
	await place(w, Vector3(112, .1, 42), Vector3(86., 1.73, 41.))
	await create_timer(.34).timeout
	await shot("across")
	spot[1] = Vector3(112, 0, 43)
	await create_timer(.26).timeout
	await place(w, Vector3(107.8, .1, 39), Vector3(112, 1.36, 42))
	spot[1] = Vector3(112, 0, 42)
	verify(await until(func(): return b.flashes[2].visible, 1.), "guest rings in the pavilion")
	await shot("answer")
	second.stop()
	verify(
		await until(func(): return not demo.stand.actors.has(2), 5.), "disconnect clears the actor"
	)
	demo.stand.clear()
	await place(w, Vector3(106.2, .12, 42), Vector3(86, 1.35, 41))
	await shot("staff")
	await walk_to(w, Vector2(90.25, 42))
	verify(
		w.to_local(demo.player.global_position).distance_to(Vector3(90.25, 0, 42)) < .46,
		"walk the brass staff to the organ"
	)
	await place(w, Vector3(107.8, .12, 39), Vector3(112, 1.22, 42))
	await peer_modes(w, b)


func peer_modes(w, b):
	var band = demo.stand
	spot[1] = Vector3(88.4, 0, 41)
	verify(
		(
			band.begin(demo, true, "", "", 32465, "127.0.0.1") == OK
			and player_two.start(false, "127.0.0.1", band.jam.code, 32465) == OK
		),
		"street jam starts"
	)
	verify(await until(func(): return band.actors.has(2), 5.), "street jam guest arrives")
	await create_timer(.82).timeout
	verify(b.pulses.max() == 0., "jam arrival on a pedal is silent")
	spot[1] = Vector3(88.4, 0, 44)
	verify(
		await until(func(): return b.flashes[3].visible and b.bells[3].playing, 1.),
		"jam plays the courtyard without a club server"
	)
	player_two.stop()
	band.clear()
	await create_timer(.8).timeout
	verify(
		(
			demo.table.start(Table.HOST, "", 32466, "127.0.0.1") == OK
			and guest.start(Table.GUEST, "127.0.0.1", 32466, "*", demo.table.invite) == OK
		),
		"campaign pair connects"
	)
	verify(
		await until(func(): return guest.connected and demo.table.newest >= 0, 5.),
		"pair poses arrived"
	)
	await create_timer(.32).timeout
	verify(b.pulses.max() == 0., "campaign guest arrival stays quiet")
	spot[1] = Vector3(88.4, 0, 35)
	verify(
		await until(func(): return b.flashes[0].visible and b.bells[0].playing, 1.),
		"campaign partner plays the first bell"
	)
	# Issue a single downbeat. place() waits for camera settling, which
	# would put the guest almost half a second behind the first strike.
	await create_timer(.74).timeout
	var start = Time.get_ticks_msec()
	stage(w, Vector3(112, .1, 40), Vector3(112, 1., 44))
	spot[1] = Vector3(88.4, 0, 47)
	var local = -1
	var remote = -1
	while Time.get_ticks_msec() - start < 1000:
		await process_frame
		var t = Time.get_ticks_msec() - start
		if local < 0 and b.flashes[1].visible:
			local = t
		if remote < 0 and b.flashes[4].visible:
			remote = t
		if local >= 0 and remote >= 0:
			break
	print("CHORD ms ", local, " / ", remote, " sustain ", b.pulses)
	verify(
		(
			local >= 0
			and remote >= 0
			and b.bells[1].playing
			and b.bells[4].playing
			and b.flashes[1].visible
			and b.flashes[4].visible
		),
		"two footfalls sustain a chord"
	)
	verify(
		b.organ.runners[2].visible and b.organ.runners[9].visible,
		"both notes shown on the brass staff"
	)
	await shot("chord")
	verify(
		demo.table.state.chapter == 0 and not demo.table.action,
		"playing outside leaves the story alone"
	)
	guest.stop()
	demo.table.stop()
