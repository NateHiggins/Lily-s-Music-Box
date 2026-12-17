extends "v4_first_errand.gd"

func story_scope():
	return ["v4_evening_home", "Restart on a copy of the real evening save, then walk to 4B and spend"]

func landing_goal():
	return "2A"

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func():return demo.ready_for_input,280.):
		quit(3)
		return
	await create_timer(.55).timeout
	verify(not demo.negative.fresh and demo.negative.print_data.size()==5,"photo restored")
	await press(KEY_ENTER)
	var s = demo.table.state
	verify(not demo.negative.visible and demo.table.mode==1 and not demo.table.net,"solo resume without intro")
	verify(s.chapter==8 and s.purse==7 and s.stock==0 and s.cases==0,"seven cents and first call")
	verify(demo._jump_beacon.self_modulate.a>.8 and "Orison" in demo.bill.objective(),"route on resume")
	await shot("resume")
	if not failures: await descend()
	if not failures: await home()
	_save_checks()
	quit(failures)

func home():
	var street = demo.street_scene
	var h = street.house
	var s = demo.table.state
	var view = demo.player
	var marker = street.bar.to_local(h.gate + Vector3(0,0,1.9))
	print("ENTRY ",marker, " from ",street.bar.to_local(view.global_position))
	aim(street.bar,marker+Vector3.UP*1.6)
	await walk_to(street.bar,Vector2(marker.x,marker.z))
	print("AT ",street.bar.to_local(view.global_position)," ",street.hint.text)
	await shot("door")
	verify(h.door,"at front door")
	if failures:return
	await press(KEY_E)
	await create_timer(.8).timeout
	verify(h.active,"walk into lobby")
	if failures:return
	await walk_to(h,Vector2(4.13,.28))
	aim(h,Vector3(4.13,1.61,1.82))
	await create_timer(.33).timeout
	verify(h.near_lift and h.stops==1,"lift set to first call")
	await press(KEY_RIGHT)
	await press(KEY_RIGHT)
	verify(h.stops==3,"choose fourth floor")
	await press(KEY_E)
	await create_timer(3.).timeout
	verify(absf(h.to_local(view.global_position).y-10.2)<.15,"fourth floor")
	if failures:return
	await walk_to(h,Vector2(3.,.25))
	await walk_to(h,Vector2(3.,-3.15))
	await walk_to(h,Vector2(1.85,-3.15))
	aim(h,Vector3(.18,11.79,-3.15))
	await create_timer(.4).timeout
	verify(h.address==6 and demo.bill.box_near,"at 4B shadow box")
	await shot("empty")
	var cash=demo.errands.pennies
	var hint=street.hint.text
	verify("Practice with Mina" in hint and "No pay" in hint and "wheel" not in hint, "first practice clearly marked")
	await press(KEY_E)
	verify(h.reel.visible and h.reel.practice and h.reel.id == 0, "practice without answering a phone")
	await press(KEY_ESCAPE)
	await create_timer(.3).timeout
	verify(not h.reel.visible and view.is_physics_processing(), "can leave practice")
	verify(h.open_case == 0 and s.cases == 0 and demo.personal == 0, "practice preserves calls")
	verify(demo.errands.pennies == cash and s.purse == 7, "practice preserves both balances")
	if failures: return
	for i in 3:
		verify("Add " in demo.bill.objective(),"available piece "+str(i))
		await press(KEY_F7)
		verify(s.stock==i+1 and s.purse==5-2*i,"paid once "+str(i))
	await create_timer(.4).timeout
	verify("Need 1¢ more" in demo.bill.objective(),"affordability prompt")
	await shot("town")
	await press(KEY_F7)
	verify(s.stock==3 and s.purse==1 and demo.keepsake.car.visible,"train installed and no overdraft")
	verify(cash==demo.errands.pennies,"bag untouched")
	var saved=ConfigFile.new()
	verify(saved.load(demo.table.save_path)==OK and saved.get_value("party","purse",-1)==1 and saved.get_value("party","stock",-1)==3,"4B saved")
