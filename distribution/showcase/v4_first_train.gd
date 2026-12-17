extends "v4_first_errand.gd"

func story_scope():
	return ["v4_first_train", "Solo from roof to Overlook and back, first ride skipped, scripted gaze and walking"]

func errand():
	await super()
	if failures: return
	var rail = demo.street_scene.house.exterior.railway
	var s = demo.table.state
	var p = demo.player
	print("PLAZA approach ",rail.to_local(p.global_position)," from ",demo.street_scene.bar.to_local(rail.to_global(Vector3(29,0,-4.2))))
	verify(demo.bill.station_mark == Vector3(26.5,0,15),"route passes shop supports")
	aim(rail,Vector3(26.5,1.6,15.))
	await walk_to(rail,Vector2(26.5,15.))
	verify(demo.bill.station_mark == Vector3(29,0,-4.2),"turn toward entrance")
	verify("Eastern Plaza" in demo.bill.objective(), "actual station sign appears")
	verify(" m" in demo.bill.bearing and not "m left" in demo.bill.bearing, "distance has unit")
	await shot("turn")
	aim(rail, Vector3(29,1.6,-4.2))
	await walk_to(rail,Vector2(29,-4.2))
	print("STAIRS ",rail.to_local(p.global_position))
	aim(rail,Vector3(37,4,-4.2))
	await shot("entry")
	for step in [
		[37.84, -4.2, 3.1],
		[37.84, -5.75, 3.1],
		[30.75, -5.75, 6.2],
		[30.75, 4.775, 6.2],
		[36.96, 4.775, 8.79],
		[36.96, 3.225, 8.79],
		[30.83, 3.225, 11.38],
		[30.83, 6., 11.38],
		[59., 6., 11.38],
		[60.9, 4.775, 11.38],
		[67.25, 4.775, 14.03],
		[67.25, 3.225, 14.03],
		[60.9, 3.225, 16.68],
		[60.9, 5.9, 16.68],
		[74., 5.9, 16.68],
		[79.,5.9,16.68]
	]:
		if failures: return
		var next_mark = demo.bill.station_mark
		verify(next_mark.distance_to(Vector3(79. if step[0]==74. else step[0],step[2],step[1])) < .01, "live directions match next stair landing")
		if failures: return
		aim(rail,next_mark+Vector3.UP*1.35)
		await create_timer(.15).timeout
		verify("Ahead" in demo.bill.bearing,"turn to face the next landing")
		if failures: return
		await walk_to(rail, Vector2(step[0], step[1]))
		var point = rail.to_local(p.global_position)
		print("PLAZA ",step," ",point," ",demo.bill.objective())
		verify(absf(point.y-step[2]) < .28,"stairs height "+str(step))
		verify(demo.bill.station_mark != Vector3.INF and demo.bill.station_mark.y >= step[2]-.1, "guide onward "+str(step))
		if failures or step[0] in [30.75,59.,79.]:
			await shot("stairs"+str(checks.size()))
	if failures: return
	for leg in 2:
		aim(rail.cab,Vector3(0,1.4,0))
		await create_timer(.35).timeout
		await shot("platform"+str(leg))
		Input.action_press("move_forward")
		var aboard = await until(func():return rail.riding,6.)
		Input.action_release("move_forward")
		verify(aboard,"walk aboard "+str(leg))
		if not aboard: return
		await create_timer(9.).timeout
		aim(rail.cab,Vector3(8 if not leg else -8,1.47,-.65))
		await shot("train"+str(leg))
		verify(await until(func():return not rail.riding,50.),"arrive "+str(leg))
		await create_timer(.65).timeout
		await shot("arrival"+str(leg))
		if failures: return
		if leg==0:
			await press(KEY_F7)
			verify(s.chapter==5,"check in")
			await walk_to(rail.deck, Vector2(0,-4))
			await walk_to(rail.deck, Vector2(1.7,-4))
			await walk_to(rail.deck, Vector2(0,-4))
			await press(KEY_F7)
			verify(s.chapter==5 and not demo.found_song,"stray note cannot solve")
			await walk_to(rail.deck, Vector2(9,-4))
			await shot("keys")
			await press(KEY_F7)
			verify(s.chapter==6 and s.purse==5,"save tune and earn a penny")
			await walk_to(rail.deck, Vector2(0,-4))
	verify(not rail.at_far and s.purse==5,"return free")
	if failures: return
	for i in 18:
		var mark = demo.bill.station_mark
		if mark == Vector3.INF: break
		await walk_to(rail, Vector2(mark.x,mark.z))
		print("DOWN ", mark, " ", rail.to_local(p.global_position), " ",demo.bill.objective())
		if failures: break
	verify(rail.to_local(p.global_position).y<.4 and "Harukiya" in demo.bill.objective(),"guide down to street")
	await shot("home")
