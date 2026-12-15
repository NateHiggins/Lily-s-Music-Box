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


func yard_walk(w):
	var y=w.yard
	print("YARD ",y.lines," spans ",y.squares.size()," squares")
	verify(y.lines>=3 and y.squares.size()==8,"lights and chalk")
	for x in [14,6,-2,-10,-18]:
		var hit=w.blocks.ground(Vector3(x,0,-32))
		if not hit:continue
		await place(w,hit.position+Vector3.UP*.11,hit.position+Vector3(-6,1.62,0))
		for j in 86:await process_frame
		await shot("west"+str(x))
		aim(w,hit.position+Vector3(6,1.84,0))
		await create_timer(.41).timeout
		await shot("east"+str(x))
		print("LIGHT ",x," ",w.lamps[0].position)
	await place(w,Vector3(-4,.05,-32),Vector3(1,0,-32))
	await walk_to(w,Vector2(2.26,-32))
	aim(w,Vector3(-.5,0,-32))
	await shot("half")
	verify(y.filled==4,"four steps")
	await walk_to(w,Vector2(2.26,-34))
	verify(y.filled==0,"step off and reset")
	await walk_to(w,Vector2(-4,-34))
	await walk_to(w,Vector2(-4,-32))
	aim(w,Vector3(2,0,-32))
	await walk_to(w,Vector2(9.58,-32))
	aim(w,Vector3(4,2.37,-32))
	await create_timer(.35).timeout
	await shot("prize")
	verify(y.laps==1 and y.prize.visible,"west to east")
	await create_timer(2.4).timeout
	await walk_to(w,Vector2(-3.7,-32))
	verify(y.laps==2 and y.prize.visible,"east to west")
	await create_timer(2.3).timeout
	verify(not y.prize.visible and y.filled==0,"quiet again")


func route(street,w,c):
	await yard_walk(w)
	var wallet=demo.errands.pennies
	var piano=w.galleries.piano
	var run=piano.strips[1]
	var start=run.front()[0].origin
	var end=run.back()[0].origin
	await place(w,start-Vector3.BACK*1.6+Vector3.UP*.12,end)
	for j in 145:await process_frame
	await walk_to(w,Vector2(end.x,end.z+1.1))
	verify(piano.phrase==[12,9,7,2,4],"pavement source")
	var site
	for v in c.sites:
		if v.kind==3:
			site=v
			break
	if not site:
		for v in c.sites:
			if v.venue<0 and v.kind!=10:
				site=v
				break
	verify(site!=null,"trade")
	if not site:return
	var record=c.pressing
	var previous=""
	for visit in 3:
		await place(w,site.base*Vector3(0,.12,1.5),site.base*Vector3(0,1.5,0))
		verify(c.nearby==site,"at "+site.address)
		if c.nearby!=site:return
		await key(KEY_E)
		await create_timer(.6).timeout
		var room=c.room
		verify(room!=null,"in "+site.title)
		if not room:return
		await shot("welcome"+str(visit))
		for goal in room.order+[3]:
			var mark=room.marks[goal]
			var foot=Vector2(signf(mark.x)*1.26,mark.z) if goal!=3 else Vector2(0,-1.45)
			await walk_to(room,foot)
			aim(room,mark)
			await create_timer(.23).timeout
			verify(c.focus==goal,"at "+str(goal))
			if c.focus!=goal:return
			await key(KEY_E)
		verify(demo.errands.pennies==wallet+2,"only first wage")
		if visit==0:
			verify(record.stream==null and not record.worker,"not on first shift")
		else:
			verify(await until(func():return record.worker==null,12),"pressed")
			verify(record.stream!=null and record.label==room.ticket.job[0] and record.label!=previous,"new title")
			if not record.stream:return
			previous=record.label
			print("CUT ",record.label," ",room.order," ",record.stream.get_length()," s")
			verify(record.stream.get_length()>27. and record.stream.get_length()<35.,"16 bars")
			record.stream.save_to_wav(folder+"/cut"+str(visit)+".wav")
		await walk_to(room,Vector2(0,3.1))
		aim(room,Vector3(0,1.4,4.5))
		await create_timer(.43).timeout
		await shot("exit"+str(visit))
		if visit==2:
			await key(KEY_M)
			verify(c.guide.band==c.guide.JUKEBOX,"route to jukebox")
			await create_timer(.28).timeout
		await key(KEY_E)
		await create_timer(.67).timeout
		verify(not c.room,"left trade")
	var p=demo.player
	if c.guide.band!=c.guide.JUKEBOX:return
	for j in 60:await process_frame
	print("KERB ",c.guide.target," ",c.guide.tail," ",c.guide.crossing)
	for grid in [Vector2i(-22,8),Vector2i(-22,10),Vector2i(-22,12),Vector2i(-18,4),Vector2i(26,4),Vector2i(28,4)]:
		var index=(128+grid.y/2)*256+128+grid.x/2
		print("KERB ",grid," ",c.guide.links[index])
	verify(c.guide.remaining<160.,"east return")
	var arrived=await carry(1,c.guide,w,p)
	verify(arrived and c.guide.band<0,"follow notes to stair")
	await shot("stair")
	if not arrived:return
	for mark in [Vector2(5.14,28.08),Vector2(5.14,30.7),Vector2(5.14,33.8)]:
		await walk_to(street.bar,mark)
	verify(street._near_leaf(),"on foot at the red door")
	p.global_rotation.y=street.bar.global_rotation.y+PI*.5
	Input.action_press("move_forward")
	var entered=await until(func():return demo.bar_scene!=null,5.)
	Input.action_release("move_forward")
	verify(entered,"entered bar")
	if not entered:return
	await create_timer(1.4).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post:
		verify(false,"admission")
		return
	var j=bar.post.jukebox
	verify(j.tracks.size()==8 and j.choices.size()==8 and j.guest.visible,"eight house records plus pressing")
	var saved=p.global_transform
	var eye=p.camera.transform
	p.set_physics_process(false)
	var target=j.aim_point()
	p.global_position+=target+j.cabinet.global_basis.z*1.1+Vector3.UP*.38-p.camera.global_position
	p.camera.look_at(target)
	await create_timer(.3).timeout
	await key(KEY_E)
	verify(j.is_open(),"selector")
	if not j.is_open():return
	await key(KEY_9)
	await create_timer(.52).timeout
	await shot("guest")
	verify(j.pickup.playing and j.current==8 and j.pickup.stream==record.stream and j.finger_target()==j.guest,"plays ninth")
	if j.current!=8:return
	await key(KEY_ESCAPE)
	await create_timer(1.1).timeout
	await shot("cabinet")
	verify(j.pickup.playing and j.pickup.get_playback_position()>1.,"continues in room")
	await key(KEY_E)
	verify(j.is_open() and j.guest.has_focus(),"focus on return")
	j.pickup.seek(j.pickup.stream.get_length()-.36)
	await create_timer(.94).timeout
	verify(j.current==0 and j.pickup.playing,"guest ends on one")
	await key(KEY_8)
	await create_timer(.6).timeout
	verify(j.current==7 and j.pickup.playing,"regular eight")
	j.pickup.seek(j.pickup.stream.get_length()-.32)
	await create_timer(.96).timeout
	verify(j.current==0 and j.pickup.playing,"eight still wraps to one")
	await key(KEY_9)
	await key(KEY_ESCAPE)
	p.global_transform=saved
	p.camera.transform=eye
	await key(KEY_F)
	await create_timer(.89).timeout
	verify(not bar.post.before_show and j.current==-1 and not j.pickup.playing,"live show cancels guest")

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
	var listened=false
	for step in 20600:
		var pos=w.to_local(p.global_position)
		distance+=last.distance_to(pos)
		if last.distance_to(pos)>1.:
			verify(false,"continuous walk")
			break
		last=pos
		if not listened and pos.distance_to(Vector3(24,0,-14))<.62:
			listened=true
			Input.action_release("move_forward")
			var window=w.listening
			verify(window.wheel!=null,"listening window on brick")
			if window.wheel:
				aim(w,window.position+Vector3.UP*1.55)
				await create_timer(1.1).timeout
				print("WINDOW ",pos," ",window.card.text," ",window.linger," ",window.player.playing)
				verify(window.player.playing and window.player.stream==w.calls.pressing.stream,"hear latest pressing")
				verify(window.card.text==w.calls.pressing.label.to_upper(),"window title")
				await shot("east78")
				aim(w,Vector3(21,1.55,-7))
				await create_timer(.32).timeout
				await shot("eastShop")
				aim(w,Vector3(24,1.32,-4))
				await create_timer(.26).timeout
				await shot("eastWalk")
		if listened and step%70==0 and pos.z>-10 and pos.z<2:
			await shot("east"+str(step))
		if g.band<0:break
		if not g.ready_path:
			Input.action_release("move_forward")
		else:
			var look=g.ahead
			look.y=pos.y+1.28
			aim(w,look)
			Input.action_press("move_forward")
		if step%45==0 and absf(pos.z-5.)<2. and absf(pos.x-26.)<2.:
			print("CROSS AT ",pos," aiming ",g.ahead)
			await shot("kerb"+str(step))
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
	verify(listened and not w.listening.player.playing,"window falls silent")
	print("DISTANCE ",distance," END ",w.to_local(p.global_position))
	return w.to_local(p.global_position).distance_to(g.destination)<1.45


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_record",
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
	var deadline = Time.get_ticks_msec() + 6000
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
