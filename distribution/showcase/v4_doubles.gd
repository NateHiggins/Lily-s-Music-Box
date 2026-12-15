extends "v4_walk.gd"

var replica


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await press(KEY_1)
	verify(demo.table.start(Table.HOST, "", 32416, "127.0.0.1") == OK, "host")
	verify(guest.start(Table.GUEST, "127.0.0.1", 32416, "*", demo.table.invite) == OK, "connect")
	visit("roof", demo.player.global_position)
	await create_timer(.8).timeout
	demo._finish_roof(false)
	await create_timer(6.).timeout
	var street = demo.street_scene
	street.house.next_practice = 99999.
	await place(street.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		street._enter()
	await create_timer(1.3).timeout
	verify(demo.district() == "bar", "bar")
	if not failures:
		await rack(demo.bar_scene.post.pool)
	guest.stop()
	_save_checks()
	quit(failures)


func mouse(item, down):
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	if item == replica:
		item.handle_overlay_input(e)
	else:
		Input.parse_input_event(e)
	await create_timer(.18).timeout


func mirror_table(p):
	# Second endpoint uses its own rack and native inputs without a second camera.
	replica = p.get_script().new()
	demo.add_child(replica)
	replica.set_physics_process(false)
	replica.table = p.table
	replica.held = true
	replica.add_child(replica.panel)
	replica.panel.add_child(replica.help)
	replica.panel.hide()
	replica.add_child(replica.clack)
	for i in 5:
		var m = MeshInstance3D.new()
		replica.add_child(m)
		replica.balls.append(m)
		replica.homes.append(p.homes[i])
		replica.starts.append(p.starts[i])
		replica.centres.append(p.starts[i])
		replica.spin.append(Basis.IDENTITY)
		replica.drops.append(0.)
		replica.speeds.append(Vector2.ZERO)
	guest.doubles.bind(replica, 1)
	guest.anchors.pool = p._point(Vector2.ZERO)


func rack(p):
	var centre = p._point(Vector2.ZERO)
	var point = centre + p.table.global_basis.z * 1.18
	point.y = demo.player.global_position.y + .05
	await place(p.table, p.table.to_local(point), p.CENTRE)
	print(
		"POOL ",
		p.starts,
		" gap ",
		demo.player.global_position.distance_to(centre),
		" target ",
		p.aim_target()
	)
	visit("bar", centre + Vector3.RIGHT * 1.5)
	mirror_table(p)
	await create_timer(.5).timeout
	p.interact()
	verify(p.held, "cue from felt")
	if not p.held:
		return
	p.centres[1].x += .06
	var initial = p.centres.duplicate()
	await press(KEY_F9)
	var a = demo.table.doubles
	var b = guest.doubles
	verify(a.invitation and not a.active and b.incoming.size() == 7, "invitation needs consent")
	visit("bar", centre + Vector3.RIGHT * 7.)
	b.toggle()
	await create_timer(.44).timeout
	verify(not a.active and not b.active, "distant rack refused")
	visit("bar", centre + Vector3.RIGHT * 1.5)
	verify(await until(func(): return a.active and b.active, 3.), "two fresh racks")
	if not b.active:
		return
	verify(not Table.Doubles.valid(a.packet(), true), "no ball snapshots from guest")
	var invalid = b.packet()
	invalid[4] = NAN
	verify(not Table.Doubles.valid(invalid, true), "reject invalid power")
	await shot("break")
	await mouse(replica, true)
	verify(not replica.drawing, "other turn rejected")
	await mouse(p, true)
	await create_timer(.26).timeout
	await mouse(p, false)
	verify(a.shots == 1 and b.shots == 1 and p.rolling, "break delivered once")
	verify(
		await until(func(): return b.turn == 1 and not replica.rolling, 6.),
		"guest gets second stroke"
	)
	b.tick(.02)
	verify(p.centres[0].distance_to(replica.centres[0]) < .001, "same resting place")
	replica.bearing = 0.
	await mouse(replica, true)
	replica.power = .48
	await create_timer(.25).timeout
	verify(p.drawing and absf(p.power - .48) < .02, "watch partner draw")
	verify(a.grips.size() == 2 and a.guest_hands.visible, "partner grips both ends")
	await shot("rail")
	var pending = b.packet()
	pending[6] = 1.
	await mouse(replica, false)
	verify(
		await until(func(): return b.shots == 2 and not b.pending, 3.), "guest stroke acknowledged"
	)
	verify(await until(func(): return a.turn == 0 and not p.rolling, 6.), "back to host")
	await create_timer(.35).timeout
	verify(is_instance_valid(a.guest_hands) and not a.guest_hands.visible, "hand back the cue")
	guest.frame_id += 1
	guest.send_packet(
		[Table.VERSION, visitor, -1, guest.frame_id, -1, "", false, false, [], pending], true
	)
	await create_timer(.26).timeout
	verify(a.shots == 2 and b.shots == 2, "no duplicate shot")
	# Known straight pots cover scratches and completion without relying on a lucky break.
	for i in 5:
		p.centres[i] = Vector2(-.52 + .20 * i, -.28)
		p.drops[i] = 0.
		p.balls[i].show()
	p.count = 0
	p.centres[0] = Vector2(0., .36)
	p.bearing = PI * .5
	p.power = .32
	a.strike()
	verify(
		await until(func(): return b.turn == 1 and not replica.rolling, 4.), "scratch hands over"
	)
	verify(p.count == 0 and p.drops[0] == 0 and p.centres[0].y < .35, "white respotted")
	for i in range(1, 5):
		p.centres[0] = Vector2(0., .1)
		p.shot_origin = p.centres[0]
		p.centres[i] = Vector2(0., .31)
		await create_timer(.26).timeout
		var shooter = p if a.turn == 0 else replica
		shooter.bearing = PI * .5
		await mouse(shooter, true)
		shooter.manual_pull = true
		shooter.power = .39
		await mouse(shooter, false)
		verify(
			await until(
				func(): return b.shots == 3 + i and not replica.rolling and replica.count == i, 5.
			),
			"shared pocket " + str(i)
		)
		if failures:
			break
	await shot("score")
	verify(demo.book.owns(42), "Lucky Eight earned")
	verify(p.count == 4 and replica.count == 4, "joint clear")
	await press(KEY_F9)
	verify(not b.active and p.centres == initial and p.count == 0, "practice restored")
	await press(KEY_F9)
	b.toggle()
	verify(await until(func(): return a.active and b.active, 3.), "fresh invitation")
	guest.stop()
	verify(
		await until(func(): return p.pair == null and p.centres == initial, 4.),
		"disconnect restores practice"
	)
	p.put_down()
	verify(demo.player.is_physics_processing(), "movement restored")
	p.play_akane()
	verify(p.versus and p.held and p.pair == null, "Akane independent")
	p.put_down()

	demo.table.start(Table.SOLO)
	demo.book.earned = 1
	p._open()
	p.centres[0] = Vector2(0., .1)
	p.shot_origin = p.centres[0]
	p.centres[4] = Vector2(0., .31)
	for i in range(1, 4):
		p.drops[i] = 1.
		p.balls[i].hide()
	p.count = 3
	p.bearing = PI * .5
	await mouse(p, true)
	p.manual_pull = true
	p.power = .39
	await mouse(p, false)
	verify(
		await until(func(): return p.count == 4 and not p.rolling and demo.book.owns(42), 4.),
		"solo pot unlocks the same souvenir"
	)
	p.put_down()
	await press(KEY_F5)
	if demo.atelier.visible:
		demo.atelier.look = [42, 4, 3, 3, 1]
		demo.atelier.fit()
		await create_timer(.7).timeout
		await shot("eight")
		await press(KEY_ENTER)
	verify(demo.book.outfit == [42, 4, 3, 3, 1], "wear pool souvenir")
