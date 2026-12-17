extends "v4_walk.gd"

func story_scope():
	return ["v4_first_errand", "Solo on foot, first ride skipped, scripted gaze and movement"]

func run():
	create_timer(2200.).timeout.connect(
		func():
			verify(false, "timeout")
			_save_checks()
			quit(3)
	)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if demo.get_script() == null:
		quit(3)
		return
	if not await until(func() -> bool: return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	print("PLAYBILL READY ms ", Time.get_ticks_msec())
	await create_timer(.65).timeout
	verify(demo.player.flashlight.visible and demo.player.flashlight.light_energy > .1, "roof beam")
	await shot("menu")
	await press(KEY_1)
	verify(demo.bill.daily.hint(demo.bill) == "", "first errand clear of daily invite")
	verify(
		demo.table.mode == 1 and demo.table.net == null and not demo.bill.menu,
		"solo without a socket"
	)
	await descend()
	if not failures:
		await errand()
	_save_checks()
	quit(failures)

func landing_goal():
	return "Half Baked"

func descend():
	var beacon = demo._jump_beacon
	var guide = demo.bill
	var body = demo.player
	var city = demo.world.adapter.root
	var pos = city.to_local(body.global_position)
	aim(city, Vector3(pos.x, demo.DECK_Y + 1., demo.FRONT_Z))
	Input.action_press("move_forward")
	var reached = await until(func(): return not demo.roof_active or city.to_local(body.global_position).z < demo.FRONT_JUMP_ZONE_Z, 4.)
	Input.action_release("move_forward")
	verify(reached and demo.roof_active, "approach without falling")
	if not reached or not demo.roof_active:
		return
	await create_timer(.45).timeout
	await shot("edge")
	verify(not beacon.visible and "Walk off" in guide.objective(), "walk off replaces direction")
	Input.action_press("move_forward")
	var left = await until(func(): return not demo.roof_active, 4.)
	Input.action_release("move_forward")
	verify(left, "walk off the front edge")
	if not left:
		return
	var ready = await until(func(): return demo.street_scene and demo.street_scene.phase == demo.street_scene.Phase.WALK, 36.)
	verify(ready and not root.disable_3d, "street ready after fall")
	if ready:
		await create_timer(.55).timeout
		verify(demo.bill.reading() and landing_goal() in guide.objective(), "landing directions")
		await shot("landing")



func errand():
	await milk_route()


func milk_route():
	var street = demo.street_scene
	var shop = street.grocery
	var state = demo.table.state
	var body = demo.player
	print("ROUTE ", street.bar.to_local(body.global_position), " shop ", shop.front, " arcade ", street.gateway)
	aim(shop,Vector3(0,1.8,0))
	await walk_to(shop,Vector2(0,2))
	await shot("door")
	await walk_to(shop,Vector2(.28,-3.75))
	aim(shop,Vector3(1.6,1.35,-4.796))
	await create_timer(.45).timeout
	print("MILK ",shop.to_local(body.global_position)," ",demo.district())
	await shot("milk")
	await press(KEY_F7)
	verify(state.chapter == 2, "solo picks up milk")
	if failures: return
	await walk_to(shop,Vector2(0,-3.05))
	aim(shop,Vector3(-1.474,1.769,-2.097))
	await create_timer(.45).timeout
	await shot("till")
	await press(KEY_F7)
	verify("5¢" in demo.bill.objective(), "payout visible")
	await shot("paid")
	verify(state.chapter == 3 and state.purse == 5, "delivery pays 5 cents")
	if failures: return
	aim(shop,Vector3(0,1.6,3))
	await walk_to(shop,Vector2(0,2))
	var gate = street.gateway
	aim(street.bar,gate+Vector3.UP*2.)
	await walk_to(street.bar,Vector2(gate.x,gate.z-3.))
	await shot("gate")
	aim(street.bar,gate+Vector3.UP*1.6)
	Input.action_press("move_forward")
	var inside = await until(func():return demo.district()=="arcade",8.)
	Input.action_release("move_forward")
	await create_timer(.6).timeout
	verify(inside, "walk into arcade")
	await shot("arcade")
	if not inside: return
	for i in 6:
		await press(KEY_F7)
		if i==0:
			verify(state.purse==4,"relay charges one penny")
			await shot("relay")
	verify(state.chapter==4 and state.purse==4,"relay complete")
	verify("4¢" in demo.bill.objective(),"balance visible")
	await shot("next")
	aim(street.bar,gate+Vector3(0,1.6,-6.))
	Input.action_press("move_forward")
	var outside = await until(func():return demo.district()=="street",8.)
	Input.action_release("move_forward")
	await create_timer(.6).timeout
	print("RETURN ",street.bar.to_local(body.global_position)," ",demo.bill.objective())
	verify(outside and demo.bill.reading() and demo.bill.bearing != "" and "Overlook" in demo.bill.objective(),"station directions on street")
	await shot("station_route")
