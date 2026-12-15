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
	var jobs = {}
	var wallet = demo.errands.pennies
	for at in [Vector3(41.,.13,6.), Vector3(-61.,.13,6.), Vector3(35.,.13,-183.52)]:
		await place(w,at,at+Vector3.FORWARD)
		for frame in 122:await process_frame
		for site in c.sites:
			if site.venue >= 0:continue
			var n = site.lot%3 if site.lot>=0 else site.kind%3+3
			if not jobs.has(n):jobs[n]=site
		if jobs.size()==6:break
	print("JOBS ",jobs.keys()," ",c.sites.size())
	verify(jobs.size()==6,"all sets")
	var follow
	for visit in 7:
		var n = 3+follow.kind%3 if follow else [3,4,5,3,0,1,2][visit]
		if not jobs.has(n):continue
		var address=follow if follow else jobs[n]
		var total=c.troupe.size()
		var tag=str(n)+"_"+str(total)
		print("VISIT ",address.address," ",address.base.origin)
		if follow:
			verify(await carry(visit,c.guide,w,demo.player),"walked to next act "+tag)
			aim(w,address.base*Vector3(0,1.45,0))
			follow=null
		else:
			await place(w,address.base*Vector3(0,.1,1.72),address.base*Vector3(0,1.52,0))
		await create_timer(.83).timeout
		if n>=3:
			print("ON STREET ",c.shop.hint.text)
			verify(c.Room.ROOMS[n] in c.shop.hint.text,"door programme "+tag)
		await key(KEY_E)
		await create_timer(.66).timeout
		verify(c.room!=null and c.room.lodging==n,"lodging "+tag)
		if not c.room:continue
		var r=c.room
		verify(c.guide.band==-1,"arrived "+tag)
		if n>=3:
			verify(r.ROOMS[n] in c.banner,"lobby "+tag)
			await shot("foyer"+tag)
		await walk_to(r,Vector2(-6.25,3.25))
		aim(r,r.keepsake_at)
		await create_timer(.27).timeout
		verify(c.focus==5,"find "+tag)
		await shot("control"+tag)
		await key(KEY_E)
		verify(c.discoveries.has(address.key) and c.progress==0,"inspect "+tag)
		if n>=3:
			var act=r.company
			verify(c.troupe.has(n-3),"joined "+tag)
			aim(r,Vector3(-6.25,1.68,0.))
			await create_timer(.81).timeout
			await shot("scene"+tag)
			verify(act.time>0. and act.beat>0,"song "+tag)
			if c.troupe.size()==3:
				verify(act.bird.visible and act.car.visible and act.flower.visible,"all actors "+tag)
			var end=Time.get_ticks_msec()+3100
			var gap=INF
			while Time.get_ticks_msec()<end:
				if act.bird.visible and act.flower.visible:
					gap=minf(gap,absf(act.bird.position.x-act.flower.position.x))
				await process_frame
			verify(gap>1.,"no overlap "+tag)
			verify(act.beat==act.score.size(),"cadence "+tag)
			aim(r,r.keepsake_at)
			await create_timer(.25).timeout
			await key(KEY_E)
			verify(act.direction==-1 and act.time>=0.,"reverse "+tag)
			if c.troupe.size()<3:
				await create_timer(.75).timeout
				follow = act.next_stop
				await key(KEY_M)
				verify(follow and c.guide.band==4 and c.guide.title_text().contains(follow.address),"follow "+tag)
			else:
				verify(act.next_stop.address=="H84","complete "+tag)
				await create_timer(.78).timeout
				if visit==2:
					await key(KEY_M)
					verify(c.guide.band==4 and "H84" in c.guide.title_text(),"invitation")
					await shot("invitation")
		else:
			await create_timer(.8).timeout
			await key(KEY_E)
			verify(c.banner==r.FINDS[n][2],"original "+tag)
		await walk_to(r,Vector2(0,3.25))
		aim(r,Vector3(0,1.4,4.5))
		await create_timer(.3).timeout
		await key(KEY_E)
		verify(not c.room,"exit "+tag)
		if c.room:c.leave()
		await create_timer(.52).timeout
		if visit==2:
			await dance(c,w)
	verify(demo.errands.pennies==wallet,"unchanged wallet")


func dance(c,w):
	verify(await carry(3,c.guide,w,demo.player),"cross-town walk")
	var hall
	for site in c.sites:
		if site.address=="H84":hall=site
	if not hall:
		verify(false,"no H84")
		return
	aim(w,hall.base*Vector3(0,1.4,0))
	await create_timer(.42).timeout
	await shot("ballroom")
	verify(c.nearby==hall,"reached H84")
	await key(KEY_E)
	await create_timer(.63).timeout
	verify(c.room and c.guide.band==-1,"entered and dismissed trail")
	if not c.room:return
	await walk_to(c.room,Vector2(-1.,.11))
	await walk_to(c.room,Vector2(-2.6,-1.13))
	aim(c.room,c.room.lindy.position+Vector3.UP*.76)
	await create_timer(.3).timeout
	await key(KEY_E)
	await create_timer(3.).timeout
	verify(c.room.lindy.music.playing,"from the three acts to the dance")
	await shot("finale")
	await walk_to(c.room,Vector2(-1.,-.11))
	await walk_to(c.room,Vector2(0.,3.25))
	aim(c.room,Vector3(0,1.44,4.55))
	await create_timer(.3).timeout
	await key(KEY_E)
	await create_timer(.65).timeout
	verify(not c.room and not demo.orchestra.lindy_live,"music clears")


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


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_company",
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
