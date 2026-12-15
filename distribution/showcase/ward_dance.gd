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
	var extra=b.SIDE_BACK.size()+b.SIDE_RIGHT.size()
	verify(extra==41 and b.routes.size()==279,"routes")
	for i in range(b.routes.size()-extra,b.routes.size()):
		var axis=b.routes[i][1]
		var centre=b.routes[i][0]
		var safe=true
		var previous
		for j in range(-19,20):
			var probe=centre+axis*clampf(j*.5,-9.44,9.44)
			var hit=b.ground(probe)
			if probe.length()>=246. or hit.is_empty() or not w.trace(hit.position+Vector3.UP*.14,hit.position+Vector3.UP*1.9).is_empty():
				print("CLEARANCE ",i," ",probe)
				safe=false
				break
			if previous!=null:
				var delta=hit.position-previous
				var pose=Transform3D(Basis.IDENTITY,w.to_global(previous+Vector3.UP*.12))
				if absf(delta.y)>.2 or demo.player.test_move(pose,w.global_basis*delta):
					print("STEP ",i," ",probe," ",delta)
					safe=false
					break
			previous=hit.position
		verify(safe,"clear route "+str(i))
		if i%8==0:await physics_frame
	for centre in [Vector3(-42,0,-46),Vector3(-170,0,124),Vector3(-226,0,-86),Vector3(198,0,120)]:
		var hit=b.ground(centre)
		if hit.is_empty():continue
		var id=-1
		for j in b.routes.size():
			if b.routes[j][0]==centre:id=j
		var axis=b.routes[id][1]
		var start=b.ground(centre-axis*6.)
		if start.is_empty():continue
		await place(w,start.position+Vector3.UP*.08,hit.position+Vector3.UP)
		for j in 95:await process_frame
		verify(b.walkers.has(id) and b.walkers[id].node.visible,"walkable "+str(id))
		await shot("side"+str(id))
		var finish=centre+axis*6.
		await walk_to(w,Vector2(finish.x,finish.z))
		verify(b.walkers.size()<=10,"local budget")
	await block(street,w,c,Vector3(170.,-.02,128.6),Vector3.RIGHT)
	await block(street,w,c,Vector3(-76.6,-.02,-171.34))
	await block(street,w,c,Vector3(-216.9,-2.88,-24.05),Vector3.BACK)
	await block(street,w,c,Vector3(150.,-.02,105.35))
	await block(street,w,c,Vector3(160.,-.02,54.35),Vector3.BACK)
	await block(street,w,c,Vector3(150.23,-.02,-39.30))
	await block(street,w,c,Vector3(44.,-.02,-69.79))


func block(street,w,c,spot,outward=Vector3.LEFT):
	var b=w.blocks
	var r=c.roost
	await place(w,spot+outward*4.2+Vector3.UP*.15,spot+Vector3.UP*1.5)
	for j in 180:await process_frame
	var site
	for candidate in c.sites:
		if Vector2(candidate.base.origin.x-spot.x,candidate.base.origin.z-spot.z).length()<.45:site=candidate
	verify(site!=null,"music frontage "+str(spot))
	if not site:return
	spot=site.base.origin
	var wallet=demo.errands.pennies
	print("SITE ",site.address," routes ",b.walkers.keys())
	verify(b.dancer<0 and not r.active,"quiet pavement")
	await place(w,site.base*Vector3(0,.1,1.65),spot+Vector3.UP*1.5)
	await key(KEY_E)
	await create_timer(.65).timeout
	verify(c.room and c.current==site,"inside")
	if not c.room:return
	for j in 3:
		var at=c.room.MARKS[j]
		await walk_to(c.room,Vector2(at.x*.49,at.z*.49))
		aim(c.room,at+Vector3.UP*.43)
		await create_timer(.22).timeout
		await key(KEY_E)
	verify(site.voices==7,"three parts")
	await go_out(c)
	var road=spot+outward*4.38
	await walk_to(w,Vector2(road.x,road.z))
	aim(w,spot+Vector3.UP*1.4)
	print("WALKERS ",b.walkers.keys()," ear ",r.active!=null)
	for i in b.walkers:print("ROUTE ",i," ",b.walkers[i].node.position)
	# Approach as the four-beat phrase starts, allowing a full turn if
	# the last dance already began during the exit walk.
	aim(w,spot+outward*10.+Vector3.UP)
	var found=await until(func():return b.dancer>=0 and b.dance_time>2.85,48.)
	verify(found,"caught the beat")
	if not found:return
	var id=b.dancer
	var a=b.walkers[id]
	var mark=a.node.position
	print("LISTENER ",id," ",mark)
	# Stand on the road side of the dancer, keeping both them and the music in view.
	var target=mark+Vector3.UP*a.node.scale.y*.97
	# Survey the player's whole sidestep, including the shoulder on either side.
	var place_at
	for angle in [0.,-.37,.37,-.7,.7,-1.04,1.04,-1.4,1.4,PI]:
		var approach=outward.rotated(Vector3.UP,angle)
		var across=Vector3.UP.cross(approach)
		var test=mark+approach*2.32
		var clear=true
		for lateral in [-.68,0.,.68]:
			var ground=test+across*lateral
			var floor_hit=w.trace(ground+Vector3.UP*1.93,ground-Vector3.UP*.65)
			if floor_hit.is_empty() or absf(floor_hit.position.y-mark.y)>.32 or not w.trace(ground+Vector3.UP*1.43,target).is_empty():
				clear=false
				break
		if clear:
			place_at=test
			break
	verify(place_at!=null,"space to join")
	if place_at==null:
		await shot(site.address+"blocked")
		return
	await place(w,place_at+Vector3.UP*.12,target)
	await create_timer(.32).timeout
	print("AT ",w.to_local(demo.player.global_position)," music ",r.active!=null," remaining ",b.dance_time)
	print("JOIN ",b.dancer," neighbour ",b.neighbour," origin ",b.partner_origin," ",street.hint.text)
	verify(b.dancer==id and b.neighbour==id and b.tip_ready(),"can still ask")
	if b.dancer!=id or b.neighbour!=id:
		await shot(site.address+"missed")
		return
	verify(street.hint.text.contains("Sidestep"),"dance cue")
	await shot(site.address+"together")
	var start=a.time
	var roll=[0.,0.]
	var stride=[0.,0.]
	for frame in 38:
		await create_timer(.07).timeout
		var tilt=a.draw.rotation.z
		var kick=a.draw.get_instance_shader_parameter("stride")
		roll=[minf(roll[0],tilt),maxf(roll[1],tilt)]
		stride=[minf(stride[0],kick),maxf(stride[1],kick)]
	verify(roll[0]<-.04 and roll[1]>.04 and stride[0]<-.5 and stride[1]>.5,"both feet and sway")
	verify(b.dancer==id and absf(a.time-start)<.05,"player extends the break")
	var centre=demo.player.global_position
	var right=demo.player.camera.global_basis.x
	for side in ["move_left","move_right"]:
		Input.action_press(side)
		for frame in (9 if side=="move_left" else 18):
			aim(w,target)
			await physics_frame
		Input.action_release(side)
		for frame in 17:
			aim(w,target)
			await physics_frame
		print("LEAD ",side," ",b.mirror," ",a.draw.rotation.z," at ",w.to_local(demo.player.global_position))
		await shot(site.address+side)
		# Project the actual body axis onto the original camera right.
		var lean=a.draw.global_basis.y.normalized().dot(right)
		var displacement=(demo.player.global_position-centre).dot(right)
		print("VISIBLE ",side," lean ",lean," displaced ",displacement)
		verify(absf(displacement)>.2 and lean*signf(displacement)>.035,"mirrors "+side)
	var tip=b.suggestion
	await key(KEY_E)
	await create_timer(.38).timeout
	verify(b.dancer<0 and a.reply>0. and a.draw.rotation.z==0.,"hands back to greeting")
	verify(c.guide.band==c.guide.COMPANY and c.guide.playhouse==tip,"directions")
	await shot(site.address+"tip")
	await create_timer(1.94).timeout
	verify(a.time>start+.2,"resumed walking")
	await key(KEY_M)
	await place(w,road+Vector3.UP*.14,spot+outward*10.+Vector3.UP)
	verify(await until(func():return b.dancer>=0,32.),"another dance")
	verify(await until(func():return b.dancer<0,7.),"leaves without player")
	verify(demo.errands.pennies==wallet and not c.letter_to,"unchanged wallet and post")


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
				"suite": "ward_dance",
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
