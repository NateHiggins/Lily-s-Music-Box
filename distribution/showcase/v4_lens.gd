extends "v4_walk.gd"
## A packaged client, isolated profile, real input, and one live set.
var film


func tap(input):
	input.pressed = true
	Input.parse_input_event(input)
	await process_frame
	input = input.duplicate()
	input.pressed = false
	Input.parse_input_event(input)
	await create_timer(.32).timeout


func frame(label):
	print(
		"CAMERA ",
		label,
		" ",
		film.mode,
		" ",
		film.shot,
		" ",
		film.boom,
		" / ",
		film.distance_limit,
		" gesture ",
		demo.gloves.gesture,
		"  ",
		demo.district(),
		" gaze ",
		demo.player.camera.global_basis.z,
		" ",
		demo.player.global_position
	)
	if label in ["duet", "duet_b", "duet_c", "pair"]:
		var pivot = film.last_pivot
		var centre = (demo.player.global_position + demo.neighbour.global_position) * .5
		verify(
			film.shot == "duet" and film.clear_pair(film.lens.global_position, pivot, centre),
			label + " sight lines clear"
		)
	await shot(label)


func network_duet(bar):
	var host = demo.table
	var p = demo.player
	host.save_path = ""
	verify(host.start(Table.HOST, "", 32424, "127.0.0.1") == OK, "open private pair")
	host.change(6)
	guest.appearance = [4, 4, 3, 2, 3]
	visit("bar", bar.post.entry + Vector3(1.46, 0., 0.))
	aim(bar.room, bar.room.to_local(visitor[1] + Vector3.UP * 1.04))
	verify(
		guest.start(Table.GUEST, "127.0.0.1", 32424, "*", host.invite) == OK,
		"join with scripted partner"
	)
	verify(
		await until(func(): return guest.packet_count > 0 and host.packet_count > 0, 5.),
		"private seats exchange"
	)
	await press(KEY_F7)
	guest.action = true
	verify(
		await until(func(): return guest.state.chapter == 7 and host.state.chapter == 7, 4.),
		"both accept dance"
	)
	await create_timer(3.3).timeout
	await frame("pair")
	verify(
		film.shot == "duet" and demo.neighbour.appearance == guest.appearance,
		"two distinct costumes in live two-shot"
	)
	var map_at = guest.players[0][1]
	var bearing = guest.players[0][2]
	var began = guest.state.time
	await press(KEY_Z)
	verify(
		p.camera.current and not film.body.visible and demo.neighbour.visible,
		"first person keeps partner"
	)
	await press(KEY_Z)
	await press(KEY_Z)
	await create_timer(1.5).timeout
	verify(
		guest.state.time > began + 1. and absf(guest.state.time - host.state.time) < .6,
		"shared dance continues through changes"
	)
	verify(
		(
			guest.players[0][1].distance_to(map_at) < .03
			and absf(angle_difference(guest.players[0][2], bearing)) < .01
		),
		"peer still sees controller pose"
	)
	verify(
		demo.neighbour.global_position.distance_to(visitor[1]) < .035,
		"director leaves remote guest on mark"
	)
	guest.stop()
	host.stop()
	await create_timer(.46).timeout


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 650):
		quit(3)
		return
	film = demo.cinema
	var p = demo.player
	var eye = p.camera
	await create_timer(.5).timeout
	await press(KEY_Z)
	verify(film.mode == 0 and eye.current, "menu owns the input")
	await press(KEY_1)
	var old = eye.global_basis.z
	await press(KEY_Z)
	await frame("follow")
	verify(film.mode == 1 and film.shot == "shoulder" and film.lens.current, "third person on roof")
	verify(not demo.gloves.visible and film.body.visible, "only the actor is on screen")
	verify(
		old.dot(eye.global_basis.z) > .999 and demo.errands.area() == 4,
		"aim and roof interactions preserved"
	)
	var looking = eye.transform
	var bearing = p.global_rotation
	demo._set_scope(true)
	await create_timer(.8).timeout
	await frame("scope")
	verify(
		eye.current and not film.body.visible and demo.gloves.visible and demo._scoping,
		"telescope lens and hands"
	)
	demo._set_scope(false)
	p.global_rotation = bearing
	eye.transform = looking
	await create_timer(.55).timeout
	verify(film.lens.current, "return from telescope")
	await press(KEY_I)
	await frame("bag")
	verify(demo.errands.bag.visible and eye.current and not film.body.visible, "bag takes the view")
	await press(KEY_ESCAPE)
	await create_timer(.5).timeout
	verify(film.lens.current, "shoulder restored after bag")
	await press(KEY_F6)
	await press(KEY_F5)
	verify(demo.atelier.visible and eye.current, "wardrobe cuts to mirror")
	demo.atelier.look = [5, 4, 2, 0, 0]
	demo.atelier.fit()
	await press(KEY_ENTER)
	verify(film.body.appearance == [5, 4, 2, 0, 0], "avatar refitted")
	Input.action_press("move_forward")
	await create_timer(.44).timeout
	await frame("walk")
	Input.action_release("move_forward")
	verify(film.body.global_position.distance_to(p.global_position) < .12, "body at controller")
	film.body.stride = 218.
	await create_timer(.25).timeout
	verify(is_zero_approx(film.body.actor.root.rotation.z), "no walk cycle flips")
	await press(KEY_Z)
	await press(KEY_F4)
	await press(KEY_4)
	await press(KEY_9)
	await press(KEY_1)
	await press(KEY_4)
	await create_timer(2.2).timeout
	await frame("jam")
	verify(
		film.mode == 2 and film.shot == "solo" and film.body.playing,
		"director frames live instrument"
	)
	var angle = film.lens.global_position
	await create_timer(.74).timeout
	verify(angle.distance_to(film.lens.global_position) > .04, "moving musical camera")
	p.global_rotation.y += .22
	await create_timer(.18).timeout
	verify(film.shot == "shoulder", "look breaks away immediately")
	await press(KEY_Z)
	verify(
		film.mode == 0 and eye.current and not film.body.visible and demo.gloves.visible,
		"return to eyes"
	)
	await press(KEY_F4)
	await press(KEY_1)
	var wheel = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_MIDDLE
	await tap(wheel)
	verify(film.mode == 1, "middle mouse cycles")
	var select = InputEventJoypadButton.new()
	select.button_index = JOY_BUTTON_BACK
	await tap(select)
	verify(film.mode == 2, "controller View cycles")
	demo._finish_roof(false)
	await create_timer(6.8).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var road = demo.street_scene
	await frame("street")
	verify(
		film.crosses(Vector3(0, 1., 0), Vector3(0, 1., 3), {"extent": [-1, 1], "width": 1.8}),
		"vehicle near plane test"
	)
	if not film.lens.current:
		await until(func(): return film.lens.current, 3.)
	verify(film.lens.current and film.mode == 2, "follow after landing")
	var slab = StaticBody3D.new()
	var stop = CollisionShape3D.new()
	stop.shape = BoxShape3D.new()
	stop.shape.size = Vector3(4., 4., .22)
	slab.add_child(stop)
	demo.add_child(slab)
	slab.global_transform = Transform3D(p.global_basis, p.to_global(Vector3(0, 1., .84)))
	await create_timer(.32).timeout
	verify(eye.current and not film.body.visible and film.blocked, "wall tucks into first person")
	slab.queue_free()
	await create_timer(.35).timeout
	verify(film.lens.current, "recover after clearing the wall")
	await place(road.bar, road.gateway + Vector3.UP * .08, road.gateway + Vector3(0, 1.4, 5))
	if not demo.bar_scene:
		road._enter()
	await create_timer(1.85).timeout
	await frame("arcade")
	verify(demo.district() == "arcade" and demo.errands.area() == 2, "arcade controls live")
	if demo.district() == "arcade":
		demo.bar_scene.post.encore.leave(true)
		await create_timer(1.35).timeout
	var rail = road.house.exterior.railway
	await place(rail, Vector3(79, 16.8, 5.87), Vector3(79, 18, 9.2))
	Input.action_press("move_forward")
	var boarded = await until(func(): return rail.riding, 9.)
	Input.action_release("move_forward")
	verify(boarded, "board at Eastern Plaza")
	if boarded:
		await create_timer(5.4).timeout
		await frame("train")
		verify(film.shot == "local" and film.lens.current, "train saloon moving shot")
		p.global_rotation.y += .3
		await create_timer(.25).timeout
		verify(eye.current and not film.body.visible, "train free look")
		await create_timer(6.5).timeout
		await frame("curve")
		verify(film.shot == "local", "train bend keeps shot")
		verify(await until(func(): return not rail.riding and rail.at_far, 32.), "Overlook stop")
		await create_timer(.84).timeout
		await frame("overlook")
	await place(road.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		road._enter()
	await create_timer(1.42).timeout
	var bar = demo.bar_scene
	if not bar:
		verify(false, "bar admission")
		_save_checks()
		quit(4)
		return
	await frame("aisle")
	bar.post.pool._open()
	await create_timer(.5).timeout
	await frame("pool")
	verify(
		(
			eye.current
			and demo.gloves.visible
			and not film.body.visible
			and demo.gloves.gesture == "cue"
		),
		"pool cue returns to hands"
	)
	bar.post.pool.put_down()
	await create_timer(.7).timeout
	demo.table.change(7)
	await create_timer(3.4).timeout
	await frame("duet")
	verify(film.shot == "duet" and demo.neighbour.visible, "frame partner on dance floor")
	await create_timer(1.55).timeout
	await frame("duet_b")
	await create_timer(4.48).timeout
	await frame("duet_c")
	await network_duet(bar)
	await press(KEY_F)
	verify(await until(func(): return bar.director.current, 4.), "house owns walk on")
	verify(not film.body.visible, "no duplicate on stage")
	await frame("house")
	await press(KEY_Z)
	verify(film.mode == 0 and bar.director.current, "cycle without stealing a scored shot")
	await press(KEY_Z)
	await press(KEY_Z)
	var floor_shot = await until(func(): return bar.director.walking, 85.)
	verify(floor_shot, "score handed off to guest")
	if floor_shot:
		await create_timer(2.1).timeout
		await frame("stage")
		verify(film.shot == "stage" and film.lens.current, "live score drives audience angle")
		Input.action_press("move_forward")
		await create_timer(.25).timeout
		Input.action_release("move_forward")
		verify(film.shot == "shoulder", "walk takes back control")
		await frame("floor")
		verify(
			await until(func(): return bar.director.current, 26.), "director yields on score cue"
		)
		await create_timer(.42).timeout
		verify(not film.body.visible and not demo.gloves.visible, "authored cut clear")
		await frame("soloist")
		bar._back_to_bar()
		await create_timer(.8).timeout
		verify(
			bar.act == bar.Act.BEFORE_SHOW and not bar.director.current and film.mode == 2,
			"back to bar restores play"
		)
	var saved = ConfigFile.new()
	verify(
		saved.load(film.SETTINGS) == OK and saved.get_value("camera", "view", -1) == 2,
		"director preference saved"
	)
	_save_checks()
	quit(failures)
