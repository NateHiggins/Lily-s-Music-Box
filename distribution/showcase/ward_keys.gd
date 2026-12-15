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
	var piano=w.galleries.piano
	# The elevated platform has its own walk test in ward_el. Only the
	# ten street passages are shared with pedestrian routes.
	verify(piano.RUNS.size()==10 and piano.strips.size()==11,"ten passages and the overlook")
	if piano.strips.size()!=11:return
	var deck=piano.strips.back()
	verify(deck.size()==5 and deck.front()[0].origin.y>16.,"five elevated keys")
	var nearest=INF
	for at in w.galleries.supports:
		for path in w.blocks.routes:
			var v=Vector2(path[0].x,path[0].z)
			var d=Vector2(path[1].x,path[1].z)*9.44
			var pt=Vector2(at.x,at.z)
			nearest=minf(nearest,pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,v-d,v+d)))
	print("CLEARANCE ",nearest)
	verify(nearest>=.699,"walkers clear posts")
	var bystanders=0
	var bus=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus,"TestKeys")
	AudioServer.set_bus_send(bus,piano.voices[0].sound.bus)
	for v in piano.voices:
		v.sound.bus="TestKeys"
	var recorder=AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus,recorder)
	for i in piano.RUNS.size():
		var run=piano.strips[i]
		verify(run.size()==5,"five keys "+str(i))
		if run.size()!=5:continue
		var start=run.front()[0].origin
		var end=run.back()[0].origin
		var axis=piano.RUNS[i][2]
		var aligned=false
		for path in w.blocks.routes:
			if path[1]!=axis:continue
			var mid=path[0]
			var left=mid-axis*9.44
			var right=mid+axis*9.44
			var a=Vector3(start.x,0,start.z)
			var b=Vector3(end.x,0,end.z)
			if a.distance_to(Geometry3D.get_closest_point_to_segment(a,left,right))<.1 and b.distance_to(Geometry3D.get_closest_point_to_segment(b,left,right))<.1:
				aligned=true
		verify(aligned,"resident plays full phrase "+str(i))
		var from=start-axis*1.35
		var to=end+axis*1.35
		await place(w,from+Vector3.UP*.08,start+axis*2.)
		for j in 80:await process_frame
		await shot("start"+str(i))
		recorder.set_recording_active(true)
		var before=piano.note_count[0]
		var other=piano.note_count[1]
		await walk_to(w,Vector2(to.x,to.z))
		print("MUSIC ",i," forward ",piano.note_count[0]-before," last ",piano.last_pitch," end ",demo.player.global_position)
		verify(piano.note_count[0]-before==5 and piano.last_pitch[0]==run.back()[1],"ascending path "+str(i))
		before=piano.note_count[0]
		aim(w,end-axis*1.5)
		await walk_to(w,Vector2(from.x,from.z))
		verify(piano.note_count[0]-before==5 and piano.last_pitch[0]==run.front()[1],"reverse path "+str(i))
		print("MUSIC ",i," reverse ",piano.note_count[0]-before," neighbours ",piano.note_count[1]-other)
		if piano.note_count[1]>other:bystanders+=1
		recorder.set_recording_active(false)
		var take=recorder.get_recording()
		verify(take and take.data.size()>48000,"recorded "+str(i))
		if take:take.save_to_wav(folder+"/pass"+str(i)+".wav")
		if i in [0,5,9]:
			aim(w,start+axis*1.8)
			await walk_to(w,Vector2(start.x,start.z))
			verify(piano.voices.slice(0,3).any(func(v):return v.note.visible and v.note.get_child_count()>0),"ink rises "+str(i))
			await shot("lit"+str(i))
			var key_count=piano.note_count[0]

			await create_timer(1.3).timeout
			verify(key_count==piano.note_count[0],"held note silent "+str(i))
		if i in [4,5]:
			# The first surveyed frontage in a grid gets the trade. A different
			# approach can put 52ES in the next bay along the same street.
			var address="230WS" if i==4 else "52ES"
			var found=c.sites.filter(func(site):return site.address==address)
			verify(found.size()==1,"one storefront "+address)
			if found.is_empty():continue
			var site=found.front()
			var door=site.base.origin
			print("DOOR ",address," ",door," ",site.title)
			var approach=site.base*Vector3(0,0,1.5)
			await walk_to(w,Vector2(approach.x,approach.z))
			aim(w,door+Vector3.UP*1.45)
			await create_timer(.48).timeout
			await shot("entry"+str(i))
			verify(c.nearby==site,"workroom approach "+str(i))
			if c.nearby:
				await key(KEY_E)
				await create_timer(.63).timeout
				verify(c.room!=null,"inside "+str(i))
				if c.room:
					await walk_to(c.room,Vector2(0,1.2))
					await walk_to(c.room,Vector2(0,3.1))
					aim(c.room,Vector3(0,1.4,4.5))
					await create_timer(.28).timeout
					await key(KEY_E)
					await create_timer(.65).timeout
					verify(not c.room,"exit "+str(i))
					await shot("door"+str(i))
	verify(bystanders>0,"neighbours play")
	var b=w.blocks
	var route_id=117
	var path=b.routes[route_id]
	var start_at=b.ground(path[0]-path[1]*3.)
	await place(w,start_at.position+Vector3.UP*.1,start_at.position+path[1]*4.+Vector3.UP*1.24)
	for j in 110:await process_frame
	verify(b.walkers.has(route_id),"passing neighbour on east pavement")
	if not b.walkers.has(route_id):return
	var walker=b.walkers[route_id]
	# Stage an oncoming pedestrian at lane centre, then use actual inputs.
	walker.time=27.
	walker.speed=0.
	walker.reply=0.
	walker.node.position=b.ground(path[0]).position
	aim(w,walker.node.position+Vector3.UP*1.09)
	await create_timer(.42).timeout
	var closest=INF
	var sidestep=0.
	var vanished=false
	var goal=path[0]+path[1]*3.
	var end_at=Time.get_ticks_msec()+6500
	Input.action_press("move_forward")
	while Time.get_ticks_msec()<end_at:
		await physics_frame
		var here=w.to_local(demo.player.global_position)
		var gap=here.distance_to(walker.node.position)
		closest=minf(closest,gap)
		sidestep=maxf(sidestep,absf(walker.slide))
		vanished=vanished or not walker.node.visible
		if (goal-here).dot(path[1])<.12:break
	Input.action_release("move_forward")
	print("PASS ",closest," slide ",sidestep," hidden ",vanished," end ",demo.player.global_position)
	verify(closest>.58 and closest<1.15 and sidestep>.7 and not vanished,"pass without clipping")
	await create_timer(.66).timeout
	verify(absf(walker.slide)<.01,"returns to path")
	aim(w,walker.node.position+Vector3.UP*.88)
	await shot("return")
	print("TOTAL ",piano.note_count," duet sites ",bystanders)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_keys",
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
