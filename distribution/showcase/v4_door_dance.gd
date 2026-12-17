extends "v4_walk.gd"

func story_scope():
	return ["v4_door_dance", "Restart from the interrupted dance checkpoint. Staged street approach, actual stair walk and bar entrance."]

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo=current_scene
	if not await until(func():return demo.ready_for_input,280.):
		quit(3)
		return
	await create_timer(.55).timeout
	await press(KEY_ENTER)
	var state = demo.table.state
	verify(state.chapter==6 and state.purse==5,"interruption before reward")
	demo._finish_roof(false)
	if not await until(func():return demo.street_scene and demo.street_scene.phase==demo.street_scene.Phase.WALK,36.):
		quit(4)
		return
	await dance()
	_save_checks()
	quit(failures)

func dance():
	var street = demo.street_scene
	var state = demo.table.state
	await place(street.bar,Vector3(5.14,.15,26.),Vector3(5.14,1.5,28.))
	for point in [Vector2(5.14,28.08),Vector2(5.14,30.7),Vector2(5.14,33.8)]:
		aim(street.bar, Vector3(point.x,1.45 if point.y<29. else -1.,point.y))
		await walk_to(street.bar,point)
		print("HARUKIYA ", point, " ",street.bar.to_local(demo.player.global_position))
		if failures:
			await shot("obstruction")
			return
	verify(street._near_leaf(),"red door in reach")
	demo.player.global_rotation.y=street.bar.global_rotation.y+PI*.5
	demo.player.camera.rotation.x=0.
	await shot("red_door")
	Input.action_press("move_forward")
	var entered=await until(func():return demo.bar_scene!=null,6.)
	Input.action_release("move_forward")
	verify(entered,"walk through bar door")
	if not entered:return
	await create_timer(1.5).timeout
	verify(demo.district()=="bar","bar open")
	await shot("bar")
	await press(KEY_F7)
	await create_timer(3.).timeout
	verify(state.chapter==7 and demo.record.playing,"solo dance starts")
	var bar=demo.bar_scene
	var guest=demo.neighbour
	var right=demo.player.global_basis.x
	var offset=right.dot(guest.global_position-demo.player.global_position)
	print("DANCER ",bar.room.to_local(guest.global_position)," ENTRY ",bar.post.threshold," OFFSET ",offset)
	verify(offset>.2 and offset<.6,"dance clears jamb")
	await shot("dance")
	verify(await until(func():return state.time>=16.,27.),"dance to dream")
	await shot("dream")
	for i in 8: await press(KEY_F7)
	verify(state.chapter==8 and state.purse==7,"dance pays two cents")
	await shot("cases")
	var saved = ConfigFile.new()
	verify(saved.load(demo.table.save_path)==OK and saved.get_value("party","chapter",-1)==8 and saved.get_value("party","purse",-1)==7,"disk checkpoint at seven cents")
	verify("7¢" in demo.bill.objective() and "2A" in demo.bill.objective(),"reward and next call")
