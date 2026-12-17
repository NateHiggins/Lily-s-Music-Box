extends "v4_ride_guide.gd"

func ride():
	await super()
	var beacon = demo._jump_beacon
	var guide = demo.bill
	verify(beacon.visible and beacon.self_modulate.a > .8, "street arrow after replay")
	await shot("first_turn")
	await create_timer(4.2).timeout
	verify(beacon.self_modulate.a < .05, "street arrow fades")
	await press(KEY_F1)
	verify(beacon.self_modulate.a > .95, "F1 recalls street")
	await press(KEY_F1)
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
		await shot("landing")
