extends "v4_solo_stories.gd"

func story_scope():
	return ["v4_evening_cases", "Restart with three furnishings, walk to all six phones, close all six calls and finish 4B"]

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func():return demo.ready_for_input,280.):
		quit(3)
		return
	await create_timer(.55).timeout
	await press(KEY_ENTER)
	var s = demo.table.state
	verify(not demo.negative.visible and s.chapter==8 and s.purse==1 and s.stock==3,"restart after three purchases")
	var city=demo.world.adapter.root
	var body=demo.player
	aim(city,Vector3(city.to_local(body.global_position).x,demo.DECK_Y+1.,demo.FRONT_Z))
	Input.action_press("move_forward")
	var fell=await until(func():return not demo.roof_active,9.)
	Input.action_release("move_forward")
	verify(fell and await until(func():return demo.street_scene and demo.street_scene.phase==demo.street_scene.Phase.WALK,38.),"walk off roof")
	if not failures:
		var street=demo.street_scene
		var mark=street.bar.to_local(street.house.gate+Vector3(0,0,1.9))
		await walk_to(street.bar,Vector2(mark.x,mark.z))
		await press(KEY_E)
		await create_timer(.8).timeout
		verify(street.house.active,"lobby on foot")
		if not failures:
			verify(demo.keepsake.car.visible,"restored miniature train")
			await cases()
		if not failures: await finish_flat(street.house)
	_save_checks()
	quit(failures)

func check_reward(h,i):
	var s=demo.table.state
	verify("Carpetbag" in demo.bill.cues.text and "Waking cell" in demo.bill.cues.text,"receipt visible "+str(i))
	verify(s.cases==i+1 and s.purse==1+3*(i+1),"evening award "+str(i))
	verify(h.rings.filter(func(r):return r.visible).size()==i+2,"waking cell rings "+str(i))
	verify(h.call_lights.filter(func(pair):return pair[1].visible and pair[0]!=i+1).is_empty(),"retire previous calls "+str(i))

func finish_flat(h):
	var s=demo.table.state
	await walk_to(h,Vector2(3.,.2))
	await walk_to(h,Vector2(4.13,.28))
	aim(h,Vector3(4.13,5*h.H+1.6,1.8))
	await create_timer(.3).timeout
	verify(h.near_lift and h.stops==3,"4B is last stop")
	await press(KEY_E)
	await create_timer(2.9).timeout
	await walk_to(h,Vector2(3.,.25))
	await walk_to(h,Vector2(3.,-3.15))
	aim(h,h.cell.position)
	await create_timer(.55).timeout
	await shot("waking_cell")
	await walk_to(h,Vector2(1.85,-3.15))
	aim(h,Vector3(.18,11.79,-3.15))
	await create_timer(.4).timeout
	for i in 3: await press(KEY_F7)
	verify(s.stock==6 and s.purse==13,"all six pieces")
	await press(KEY_F7)
	verify(s.stock==6 and s.purse==13,"no seventh charge")
	await shot("finished")
