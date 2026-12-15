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
	var wallet=demo.errands.pennies
	var b=w.blocks
	var run=piano.strips[1]
	var start=run.front()[0].origin
	var end=run.back()[0].origin
	await place(w,start-Vector3.BACK*1.6+Vector3.UP*.12,end)
	for j in 180:await process_frame
	var phrase=[12,9,7,2,4]
	await walk_to(w,Vector2(end.x,end.z+1.15))
	await shot("take")
	verify(piano.phrase==phrase and piano.seeking,"five notes in walking order")
	var actor=b.walkers[2].node
	for j in 120:
		aim(w,actor.position+Vector3.UP*actor.scale.y*.97)
		if b.tip_ready():break
		if actor.position.distance_to(w.to_local(demo.player.global_position))>1.8:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.28).timeout
	if not b.tip_ready():
		print("STAGE alternate approach")
		await greet(w,b)
	await shot("ask")
	verify(b.tip_ready() and b.suggestion.venue>=0,"directions for pocket tune")
	if not b.tip_ready() or b.suggestion.venue<0:return
	var site=b.suggestion
	print("OFFER ",site.title," ",site.address," ",site.base.origin)
	await key(KEY_E)
	await create_timer(.33).timeout
	verify(c.guide.playhouse==site and c.guide.band==4,"follow")
	if c.guide.band!=4:return
	verify(await carry(1,c.guide,w,demo.player),"walk to music")
	aim(w,site.base*Vector3(0,1.42,0))
	await create_timer(.33).timeout
	await shot("enter")
	verify(c.nearby==site,"at door")
	if c.nearby!=site:return
	await key(KEY_E)
	await create_timer(.71).timeout
	verify(c.room!=null and c.current==site and c.room.pocket==phrase,"room knows tune")
	if not c.room:return
	var room=c.room
	await shot("invite")
	await middle(w,c)
	verify(site.get("tune",[])==phrase and not piano.seeking,"teach tune")
	await walk_to(room,Vector2(0,.4))
	aim(room,Vector3(0,1.73,-3.4))
	await shot("music")
	await listen(room.bells[1],phrase,"inside")
	await go_out(c)
	aim(w,site.sign.position+Vector3.DOWN*.55)
	await create_timer(.8).timeout
	verify(c.roost.active==site,"doorway musician")
	if c.roost.active==site:
		await shot("outside")
		await listen(c.roost.birds[1].voice,phrase,"outside")
	await place(w,end+Vector3.BACK*1.6+Vector3.UP*.1,start)
	await walk_to(w,Vector2(start.x,start.z-1.25))
	var back=[4,2,7,9,12]
	verify(piano.phrase==back and site.get("tune",[])==phrase,"reverse leaves room intact")
	await place(w,site.base*Vector3(0,.12,1.54),site.base*Vector3(0,1.42,0))
	await key(KEY_E)
	await create_timer(.7).timeout
	verify(c.room!=null and c.room.pocket==back,"take reverse in")
	if not c.room:return
	await middle(w,c)
	verify(not site.has("tune") and not site.voices,"clear old score")
	await create_timer(.46).timeout
	await key(KEY_E)
	await create_timer(.33).timeout
	verify(site.get("tune",[])==back,"rearrange")
	await go_out(c)
	aim(w,site.sign.position+Vector3.DOWN*.55)
	await create_timer(.8).timeout
	verify(c.roost.active==site,"returns")
	if c.roost.active==site:
		await listen(c.roost.birds[1].voice,back,"reverse")
	await styles(w,c,site,back)
	verify(wallet==demo.errands.pennies,"free")


func styles(w,c,first,tune):
	var rooms={}
	for x in [-61,101,-112,56]:
		var hit=w.blocks.ground(Vector3(x,0,10))
		if not hit:continue
		stage(w,hit.position+Vector3.UP*.07,Vector3(x,1,4))
		for j in 132:await process_frame
		for entry in c.sites:
			if entry!=first and entry.address!="H84" and entry.venue>=0 and not rooms.has(entry.venue):
				rooms[entry.venue]=entry
	verify(rooms.size()==4,"four other salons")
	for i in rooms:
		var site=rooms[i]
		var target=site.sign.position+Vector3.DOWN*.45
		await place(w,site.base*Vector3(0,.1,1.54),target)
		verify(c.nearby==site,"other storefront "+site.address)
		await key(KEY_E)
		await create_timer(.72).timeout
		verify(c.current==site and not site.has("tune") and not site.voices,"fresh "+site.address)
		if c.current!=site:return
		await middle(w,c)
		verify(site.get("tune",[])==tune,"teach "+site.address)
		await walk_to(c.room,Vector2(0,1.3))
		aim(c.room,Vector3(0,1.72,-3.4))
		await shot("arrangement"+str(i))
		await listen(c.room.bells[1],tune,"style"+str(i))
		await go_out(c)
		aim(w,target)
		await create_timer(.8).timeout
		verify(c.roost.active==site,"sings outside "+site.address)
		await key(KEY_E)
		await create_timer(.72).timeout
		if c.current!=site:
			verify(false,"re-enter "+site.address)
			return
		await middle(w,c)
		verify(not site.has("tune") and first.tune==tune,"independent scores "+site.address)
		await go_out(c)
		await create_timer(.5).timeout
		verify(not c.roost.sessions.has(site.key),"bird rests "+site.address)


func middle(w,c):
	var room=c.room
	await walk_to(room,Vector2(0,-1.46))
	aim(room,room.MARKS[1]+Vector3.UP*.4)
	await create_timer(.4).timeout
	verify(c.focus==1,"middle instrument")
	await shot("offer"+str(c.current.address)+"_"+str(c.current.voices))
	await key(KEY_E)
	await create_timer(.37).timeout


func listen(voice,phrase,label):
	var bus=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus,"TestNotes")
	var original=voice.bus
	AudioServer.set_bus_send(bus,original)
	voice.bus="TestNotes"
	var recorder=AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus,recorder)
	recorder.set_recording_active(true)
	var notes=[]
	var deadline=Time.get_ticks_msec()+8200
	while Time.get_ticks_msec()<deadline:
		if voice.playing:
			var semitone=roundi(log(voice.pitch_scale)/log(2.)*12.)+7
			if notes.is_empty() or notes.back()!=semitone:notes.append(semitone)
		await process_frame
	recorder.set_recording_active(false)
	var audio=recorder.get_recording()
	if audio:audio.save_to_wav(folder+"/"+label+".wav")
	print("NOTES ",label," ",notes)
	verify(str(notes).contains(str(phrase).trim_prefix("[").trim_suffix("]")),"heard "+label)
	voice.bus=original
	AudioServer.remove_bus(bus)


func greet(w,b):
	print("WALKERS ",b.walkers.size()," sites ",w.calls.sites.size()," at ",w.row.eye," mouse ",Input.mouse_mode," zoom ",w.calls.shop.zoom," band ",w.calls.guide.band)
	for i in b.walkers.keys():
		if not b.walkers.has(i):continue
		var actor=b.walkers[i]
		var point=actor.node.position
		if not actor.node.visible:continue
		var dir=b.routes[i][1]*(1. if fposmod(actor.time,36.)<18. else -1.)
		var hit=b.ground(Vector3(point.x,0,point.z)+dir*2.)
		if not hit:continue
		var mark=point+Vector3.UP*actor.node.scale.y*.97
		stage(w,hit.position+Vector3.UP*.08,mark)
		await create_timer(.24).timeout
		aim(w,actor.node.position+Vector3.UP*actor.node.scale.y*.97)
		await create_timer(.3).timeout
		var gaze=actor.node.position+Vector3.UP*actor.node.scale.y*.97
		print("TRIAL ",i," ",w.row.eye," to ",gaze," score ",w.row.watching.dot(w.row.eye.direction_to(gaze))," sight ",w.trace(w.row.eye,gaze).is_empty()," near ",w.calls.nearby!=null," b ",b.neighbour," offer ",b.suggestion!=null," hint ",w.calls.shop.hint.text)
		if not b.tip_ready():await shot("trial"+str(i))
		if b.tip_ready():
			print("TIP ",b.neighbour," at ",w.to_local(demo.player.global_position)," to ",b.suggestion.address," ",b.suggestion.title," ",w.calls.shop.hint.text)
			return true
	return false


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
				"suite": "ward_relay",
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
