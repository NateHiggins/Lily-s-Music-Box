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


func route(street,w,c):
	var b=w.blocks
	var purse=demo.errands.pennies
	for k in 2:
		var station=[Vector3(68,.12,-170),Vector3(84,.12,160)][k]
		stage(w,station,station+Vector3.BACK*8.)
		for j in 120:await process_frame
		var met=await greet(w,b)
		verify(met,"met passer "+str(k))
		if not met:return
		verify(street.hint.text.contains("Ask the way"),"visible offer "+str(k))
		await shot("ask"+str(k))
		var offer=b.suggestion
		var actor=b.walkers[b.neighbour]
		await key(KEY_E)
		await create_timer(.28).timeout
		verify(c.guide.band==c.guide.COMPANY and c.guide.playhouse==offer,"guide starts")
		verify(actor.reply>0. and not b.tip_ready(),"acknowledgement")
		await shot("answer"+str(k))
		if c.guide.band<0:return
		if k==0:
			await key(KEY_M)
			await create_timer(.3).timeout
			verify(c.guide.band<0 and not c.guide.visible,"cancel")
			verify(b.tip_ready() and b.suggestion!=offer,"fresh tip")
			if not b.tip_ready():return
			var pad=InputEventJoypadButton.new()
			pad.button_index=JOY_BUTTON_A
			pad.pressed=true
			Input.parse_input_event(pad)
			await process_frame
			pad=pad.duplicate()
			pad.pressed=false
			Input.parse_input_event(pad)
			await create_timer(.3).timeout
			verify(c.guide.band==c.guide.COMPANY,"accept by pad")
			if c.guide.band>=0:await key(KEY_M)
			continue
		var reached=await carry(8,c.guide,w,demo.player)
		verify(reached,"walk to recommendation")
		if not reached:return
		aim(w,offer.base*Vector3(0,1.45,0))
		await create_timer(.55).timeout
		await shot("landing")
		verify(c.nearby==offer,"door wins")
		await key(KEY_E)
		await create_timer(.75).timeout
		verify(c.room!=null and c.current==offer and c.guide.band<0 and b.visited.has(offer.key),"entered and filed")
		await shot("discovery")
	verify(demo.errands.pennies==purse and not c.letter_to,"no money or post changes")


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
				"suite": "ward_tips",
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
