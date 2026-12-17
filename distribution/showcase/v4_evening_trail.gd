extends "v4_walk.gd"

func story_scope():
	return ["v4_evening_trail","Reload the completed solo story. Staged approaches to each site with normal player interactions."]

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo=current_scene
	if not await until(func():return demo.ready_for_input,280.):
		quit(3)
		return
	await create_timer(.5).timeout
	if OS.get_environment("ORISON_RECOVER_EVENING") == "1":
		verify(demo.table.has_method("preview_home"), "updated reader loaded")
		verify(demo.book.earned & (1 << 7) != 0, "furnishing unlocked before solo starts")
		verify(not FileAccess.get_file_as_string(demo.table.save_path).contains("stock="), "preview leaves broken file intact")
	await press(KEY_ENTER)
	var s=demo.table.state
	verify(demo.personal==6 and demo.pending_reply==-1 and s.cases==6,"six answers restored")
	verify(s.stock==6 and s.purse==13,"six miniatures restored")
	verify(demo.negative.print_data.size()==5 and not demo.negative.visible,"portrait retained")
	demo._finish_roof(false)
	if not await until(func():return demo.street_scene and demo.street_scene.phase==demo.street_scene.Phase.WALK,36.):
		quit(4)
		return
	await create_timer(.7).timeout
	var street=demo.street_scene
	var h=street.house
	var m=demo.memorial
	verify(h.open_case==6 and m.roots.size()==6,"six sites installed")
	if not failures:
		await press(KEY_F8)
		verify(m.touring,"F8 starts tour")
		for i in [0,1,3,4,5,2]:
			if i==5:
				await place(street.bar,street.gateway+Vector3(0,.1,-3),street.gateway+Vector3(0,1.4,5))
				Input.action_press("move_forward")
				var inside=await until(func():return demo.district()=="arcade",6.)
				Input.action_release("move_forward")
				verify(inside,"arcade entrance")
				await create_timer(.8).timeout
				if not inside: break
			await inspect_site(m,i)
	verify(s.visits==63 and s.purse==13,"all discoveries without replaying payment")
	var saved=ConfigFile.new()
	verify(saved.load(demo.table.save_path)==OK and saved.get_value("party","visits",0)==63,"all visits saved")
	_save_checks()
	quit(failures)

func inspect_site(m,i):
	var site=m.roots[i]
	var at=Vector3(0,.1,[2.3,1.6,1.54,1.39,1.23,1.53][i])
	var goal=Vector3(0,[1.85,1.53,1.38,.84,.71,1.4][i],0)
	await place(site,at,goal)
	verify(site.is_visible_in_tree() and m.nearest==i,"visible stop "+str(i))
	verify(await until(func():return bool(demo.table.state.visits & (1<<i)),7.),"discovery "+str(i))
	await create_timer(.32).timeout
	await shot("site"+str(i))
	verify(demo.book.owns(36+i),"earned form "+str(i))
	if i==0: verify(m.ran,"clock running")
	if i in [2,3]: verify(m.songs[i].playing,"audio "+str(i))
	if i in [3,4]:
		await press(KEY_F8)
		verify(m.seated==i,"sit "+str(i))
		await press(KEY_F8)
		verify(m.seated==-1,"stand "+str(i))
