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
	var selection = {}
	for at in [Vector3(84,.12,160),Vector3(68,.12,-170),Vector3(-86,-.75,100)]:
		stage(w,at,at+Vector3.BACK*10.)
		for j in 120:await process_frame
		for site in c.sites:
			if site.venue<0 and not selection.has(site.kind):selection[site.kind]=site
		if selection.size()==12:break
	verify(selection.size()==12,"all trades")
	var wallet=demo.errands.pennies
	for k in selection:
		var site=selection[k]
		var last=[]
		for visit in (2 if k==10 else 3):
			print("VISIT ",k," ",visit," ",site.address)
			await place(w,site.base*Vector3(0,.12,1.72),site.base*Vector3(0,1.5,0))
			verify(c.nearby==site,"entrance "+site.address)
			if c.nearby!=site:return
			await key(KEY_E)
			await create_timer(.55).timeout
			if not c.room:
				verify(false,"enter "+site.address)
				return
			var room=c.room
			var extra=visit>0 and k!=10
			verify((room.ticket!=null)==extra and room.encore==(k==10 and visit>0),"shift type")
			verify(last!=room.order,"fresh order")
			last=room.order.duplicate()
			if extra:
				verify(room.ticket.holes.size()==last.size(),"card size")
				print("JOB ",room.ticket.job)
			for goal in room.order+[3]:
				var mark=room.marks[goal]
				var foot=Vector3(signf(mark.x)*1.26,.06,mark.z) if goal!=3 else Vector3(0,.06,-1.45)
				if k==7 and visit>0:
					await walk_to(room,Vector2(foot.x,foot.z))
					aim(room,mark)
					await create_timer(.15).timeout
				else:
					await place(room,foot,mark)
				verify(c.focus==goal,"station "+str(goal))
				if c.focus!=goal:return
				await key(KEY_E)
				if extra and goal!=3:
					verify(room.ticket.count==c.progress and room.ticket.holes[c.progress-1].visible,"punch")
			if visit==0:wallet+=2
			verify(demo.errands.pennies==wallet,"single wage")
			if extra:
				verify(c.returns.get(site.key,0)==visit and room.ticket.completed,"filed")
				verify(c.banner==room.ticket.job[2],"reply")
				await create_timer(1.28).timeout
				verify(room.ticket.melody.is_empty(),"turnaround")
				if k in [0,3,7,9] and visit==1:
					aim(room,room.ticket.position)
					await shot("card"+str(k))
			verify(c.offered!=null and room.envelope_label.text==c.offered.address,"next delivery")
			await place(room,Vector3(0,.06,3.1),Vector3(0,1.4,4.5))
			await key(KEY_E)
			await create_timer(.38).timeout
			verify(not c.room,"exit")
			if c.room:return
	verify(c.returns.size()==11 and c.stamps.size()==12,"return rounds")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_tickets",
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
