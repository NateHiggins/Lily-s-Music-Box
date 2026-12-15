extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Source QA via the Godot lane with fresh APPDATA and ORISON_SHOWCASE_QA.
## Stage each approach, then walk in, play and walk out with normal inputs.
func _initialize() -> void:
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(folder.trim_suffix("/")+"/"):
		quit(9)
		return
	ProjectSettings.load_resource_pack(folder+"/media.zip")
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	checks.append({"claim": label, "passed": ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok:
		failures += 1


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	print(
		"PROFILE ",
		label,
		" fps ",
		Engine.get_frames_per_second(),
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame


func run() -> void:
	create_timer(2200.).timeout.connect(
		func():
			verify(false, "timeout")
			_save_checks()
			quit(3)
	)
	if not current_scene:
		change_scene_to_file("res://showcase/main.tscn")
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
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var road = demo.street_scene
	var p = demo.player
	var h = road.house
	var w = h.exterior
	var c = w.calls
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	h.next_practice = 99999.
	await route(road,w,c)
	_save_checks()
	quit(failures)


func route(street,w,c):
	var b=w.blocks
	var car=b.motors[7]
	var clock=demo.preview_clock
	var day=floor(clock.position_minutes/1440.)*1440.
	for minute in [750,1370]:
		clock.seek(day+minute)
		demo.refresh_weather()
		await place(w,Vector3(-4,.12,-161),Vector3(-1.25,1.18,-170))
		car.travel=-183.-car.line[1]
		await create_timer(2.4).timeout
		print("TRAFFIC CLOCK ",clock.local_datetime()," / ",car.traffic._now," at ",car.car.position," power ",car.beam.light_energy)
		verify(absf(car.traffic._now.minute_of_day-clock.minute_of_day())<2.,"vehicle clock "+str(minute))
		verify(car.beam.visible==(minute>1200),"headlight "+str(minute))
		verify(car.traffic._now.year==clock.local_datetime().year and car.traffic._now.day=="thu","weekday")
		await shot("clock"+str(minute))
	for j in 100:await process_frame
	for mark in [Vector2(-4,-168),Vector2(-4,-176),Vector2(-4,-184),Vector2(-4,-192),Vector2(-6,-196),Vector2(-6,-199.25),Vector2(-5.09,-199.25),Vector2(-5.09,-203),Vector2(-5.09,-211),Vector2(-5.09,-216)]:
		await walk_to(w,mark)
		var pos=w.to_local(demo.player.global_position)
		print("POS ",pos)
		aim(w,Vector3(-2,1.5,mark.y-8))
		await create_timer(.25).timeout
		await shot("walk"+str(int(-mark.y)))
		if absf(pos.z-mark.y)>.8:break
	var wallet=demo.errands.pennies
	var phone
	var post
	for group in b.castings.boxes.values():
		for box in group:
			if absf(box.at.x)<9. and absf(box.at.z+160.)<2.:
				print("BOX ",box.at," ",box.music)
				if box.music:phone=box
				else:post=box
	verify(phone!=null and post!=null,"service pair")
	if not phone or not post:return
	var band=await ask(w,c,phone,"phone")
	if not band:return
	verify(band.venue>=0,"music offer")
	if not await visit(w,c,band,1):return
	await middle(w,c)
	await go_out(c)
	verify(c.roost.sessions.has(band.key),"playing outside")
	var listen_site=await ask(w,c,phone,"live")
	verify(listen_site==band,"call back to live room")
	await create_timer(2.25).timeout
	verify(b.castings.line==phone and b.castings.strikes>0,"instrument relay")
	await key(KEY_M)
	await create_timer(.36).timeout
	verify(not b.castings.line and c.guide.band<0,"hang up")
	var job=await ask(w,c,post,"post")
	if not job:return
	verify(job.venue<0,"trade offer")
	if not await visit(w,c,job,2):return
	var room=c.room
	for goal in room.order+[3]:
		var mark=room.marks[goal]
		var foot=Vector2(signf(mark.x)*1.26,mark.z) if goal!=3 else Vector2(0,-1.45)
		await walk_to(room,foot)
		aim(room,mark)
		await create_timer(.23).timeout
		verify(c.focus==goal,"at "+str(goal))
		if c.focus!=goal:return
		await key(KEY_E)
	await go_out(c)
	verify(c.outbox.has(job.key) and demo.errands.pennies==wallet+2,"letter held")
	var pending=await ask(w,c,post,"letter")
	verify(pending==job and not c.letter_to and c.outbox.has(job.key),"points to sender")
	if not pending:return
	if not await visit(w,c,job,3):return
	await walk_to(c.room,Vector2(0,-1.45))
	aim(c.room,c.room.marks[3])
	await create_timer(.36).timeout
	await key(KEY_E)
	verify(c.letter_from==job and c.letter_to!=null and demo.errands.pennies==wallet+2,"collected at counter")
	await go_out(c)
	verify(not b.castings.line and not b.listing and c.letter_from==job,"post preserved")

	var dest=c.letter_to
	if not dest or not await visit(w,c,dest,4):return
	await walk_to(c.room,Vector2(0,-1.45))
	aim(c.room,c.room.marks[3])
	await create_timer(.39).timeout
	await key(KEY_E)
	await create_timer(.8).timeout
	verify(not c.letter_to and demo.errands.pennies==wallet+3,"delivered once")
	await walk_to(c.room,Vector2(0,3.1))
	aim(c.room,Vector3(0,1.4,4.5))
	await create_timer(.39).timeout
	await shot("invite")
	verify(c.focus==4 and c.can_follow_reply(),"musical invitation")
	if not c.can_follow_reply():return
	await key(KEY_M)
	await create_timer(.49).timeout
	verify(c.guide.band==c.guide.COMPANY and c.guide.playhouse==c.reply_room,"reply accepted")
	await key(KEY_E)
	await create_timer(.75).timeout
	var site=c.reply_room
	if not await visit(w,c,site,5):return
	await walk_to(c.room,Vector2(.3,-.35))
	aim(c.room,c.room.DESK)
	await create_timer(.4).timeout
	await shot("singer")
	verify(c.focus==5,"envelope")
	if c.focus!=5:return
	var before=w.galleries.piano.phrase.duplicate()
	await key(KEY_E)
	await create_timer(1.1).timeout
	verify(site.has("tune") and site.tune==site.reply.notes and site.voices&2,"reply playing")
	verify(before==w.galleries.piano.phrase and demo.errands.pennies==wallet+3,"pocket unchanged")
	await shot("sing")
	await go_out(c)
	verify(c.roost.sessions.has(site.key),"reply over door")
	await shot("bird")


func ask(w,c,box,label):
	var b=w.blocks
	var x=1.77 if box.music else -1.77
	var at=box.at+Vector3(x,0,.6)
	at.y=.37
	await place(w,at,box.at)
	await create_timer(.32).timeout
	var flags=b.castings.flags
	var words={"phone":"MUSIC","live":"LIVE","post":"WORK","letter":"POST"}
	verify(flags.has(box.music) and flags[box.music].node.visible and flags[box.music].words[0].text==words[label],"flag "+label)
	await shot(label)
	verify(b.listing==box and b.tip_ready(),"read "+label)
	if b.listing!=box:return null
	print("BOX TIP ",b.tip_text(c))
	var site=b.suggestion
	await key(KEY_E)
	await create_timer(.31).timeout
	verify(c.guide.band==c.guide.COMPANY and c.guide.playhouse==site,"guide "+label)
	return site


func visit(w,c,site,n):
	if not await carry(n,c.guide,w,demo.player):
		verify(false,"route "+site.address)
		return false
	aim(w,site.base*Vector3(0,1.42,0))
	await create_timer(.33).timeout
	await shot("enter"+str(n))
	verify(c.nearby==site,"door "+site.address)
	if c.nearby!=site:return false
	await key(KEY_E)
	await create_timer(.71).timeout
	verify(c.room!=null and c.current==site,"entered "+site.title)
	return c.room!=null

func middle(w,c):
	var room=c.room
	await walk_to(room,Vector2(0,-1.46))
	aim(room,room.MARKS[1]+Vector3.UP*.4)
	await create_timer(.4).timeout
	verify(c.focus==1,"middle instrument")
	await shot("offer"+str(c.current.address)+"_"+str(c.current.voices))
	await key(KEY_E)
	await create_timer(.37).timeout


func carry(n,g,w,p):
	for j in 70:await process_frame
	verify(g.ready_path and g.visible,"live route")
	verify(g.markers.size()==6 and g.markers[0].get_child_count()>0,"visible glyph mesh")
	print("GUIDE ",g.cursor," start ",g.destination," ",g.remaining," at ",w.to_local(p.global_position))
	var original=w.to_local(p.global_position)
	var checkpoint=original
	var stalls=0
	var distance=0.
	var last=original
	for step in 20600:
		var pos=w.to_local(p.global_position)
		distance+=last.distance_to(pos)
		if last.distance_to(pos)>1.:
			verify(false,"continuous walk")
			break
		last=pos
		if pos.distance_to(g.destination)<.66:break
		if not g.ready_path:
			Input.action_release("move_forward")
		else:
			var look=g.ahead
			look.y=pos.y+1.28
			aim(w,look)
			Input.action_press("move_forward")
		if step%150==0:
			print("FOOT ",step," ",pos," next ",g.ahead," goal ",g.destination," left ",g.remaining," path ",g.route)
			if step%600==0:await shot("path"+str(n)+"_"+str(step))
			stalls=stalls+1 if pos.distance_to(checkpoint)<.65 else 0
			checkpoint=pos
			if stalls>1:
				await shot("blocked")
				break
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	print("DISTANCE ",distance," END ",w.to_local(p.global_position))
	return w.to_local(p.global_position).distance_to(g.destination)<1.18


func go_out(c):
	await walk_to(c.room,Vector2(0,3.1))
	aim(c.room,Vector3(0,1.4,4.5))
	await create_timer(.28).timeout
	await key(KEY_E)
	await create_timer(.65).timeout
	verify(not c.room,"street again")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_exchange",
				"scope": "Isolated V3 source player",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()


func place(shop, at, target):
	stage(shop, at, target)
	await create_timer(.25).timeout
	aim(shop, target)
	await create_timer(.21).timeout


func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())


func stage(parent, at, target):
	demo.player.global_position = parent.to_global(at)
	demo.player.velocity = Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent, target)


func aim(parent, target):
	var body = demo.player
	var dir = parent.to_global(target) - body.camera.global_position
	body.global_rotation.y = atan2(-dir.x, -dir.z)
	body.camera.rotation = Vector3(atan2(dir.y, Vector2(dir.x, dir.z).length()), 0, 0)


func walk_to(h, mark):
	var deadline = Time.get_ticks_msec() + 12500
	var p = demo.player
	while Time.get_ticks_msec() < deadline:
		var at = h.to_local(p.global_position)
		var diff = mark - Vector2(at.x, at.z)
		if diff.length() < .17:
			break
		p.global_rotation.y = atan2(-diff.x, -diff.y)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var pos = h.to_local(p.global_position)
	verify(mark.distance_to(Vector2(pos.x, pos.z)) < .5, "walked to " + str(mark))
