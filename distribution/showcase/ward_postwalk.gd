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
	await post_run(c,w,p)
	_save_checks()
	quit(failures)


func post_run(c,w,p):
	var g=c.guide
	await place(w,Vector3(85.91,.15,137.25),Vector3(85.91,1.5,135.7))
	for j in 120:await process_frame
	var site
	for e in c.sites:
		if e.address=="B161":site=e
	verify(site!=null,"Sunday Best")
	if not site:return
	for n in 5:
		var k=site.kind
		var returning=c.paid.has(site.key)
		print("SITE ", site.address, site.base.origin)
		var base = site.base
		if n==0:
			await place(w, base * Vector3(0, .12, 1.72), base * Vector3(0, 1.5, 0))
		else:
			aim(w,base * Vector3(0,1.5,0))
			await create_timer(.4).timeout
		verify(c.nearby == site, "door " + str(k))
		if c.nearby != site:
			continue
		await shot("door" + str(k))
		await key(KEY_E)
		await create_timer(.54).timeout
		verify(c.room != null and p.is_on_floor(), "entered " + str(k))
		if not c.room:
			continue
		if n>0 and n!=1:
			var before=demo.errands.pennies
			await walk_to(c.room, Vector2(0,-1.45))
			aim(c.room,c.room.marks[3])
			await create_timer(.3).timeout
			await shot("receiving"+str(n))
			await key(KEY_E)
			verify(demo.errands.pennies==before+1 and c.delivered==n and c.letter_to==null,"delivered once")
			await create_timer(.6).timeout
			await shot("stamped"+str(n))
			await key(KEY_E)
			verify(demo.errands.pennies==before+1 and c.progress==0,"no duplicate")
		var wallet = demo.errands.pennies
		for goal in c.room.order + [3]:
			var mark = c.room.marks[goal]
			var standing = (
				Vector3(signf(mark.x) * 1.26, .06, mark.z) if goal != 3 else Vector3(0, .06, -1.45)
			)
			await walk_to(c.room, Vector2(standing.x, standing.z))
			aim(c.room, mark)
			await create_timer(.13).timeout
			verify(c.focus == goal, "focus " + str(k) + " " + str(goal))
			await key(KEY_E)
		verify(demo.errands.pennies == wallet + (0 if returning else 2), "pay " + str(k))
		await create_timer(.68).timeout
		if n==1:
			verify(c.letter_to==site and c.offered==null and site.sign.text.begins_with("POST"),"incoming priority")
			var sender=c.letter_from.address
			await shot("unpaid_post")
			await key(KEY_E)
			verify(c.delivered==1 and demo.errands.pennies==wallet+3,"post after wages")
			verify(c.room.postmark.text=="FROM "+sender,"correct sender")
			await create_timer(.6).timeout
		if n==0:
			var dest=c.offered
			await walk_to(c.room,Vector2(0,3.1))
			aim(c.room,Vector3(0,1.4,4.5))
			await create_timer(.25).timeout
			await key(KEY_E)
			await create_timer(.6).timeout
			verify(not c.room,"left envelope behind")
			aim(w,base*Vector3(0,1.5,0))
			await create_timer(.4).timeout
			await key(KEY_E)
			await create_timer(.54).timeout
			verify(c.room!=null and c.offered==dest,"same envelope on return")
			if not c.room:return
			await walk_to(c.room,Vector2(0,-1.45))
			aim(c.room,c.room.marks[3])
			await create_timer(.3).timeout
		await shot("offer"+str(n))
		verify(c.offered and c.room.envelope.visible and c.room.envelope_label.text==c.offered.address,"destination on envelope")
		verify(c.offered!=null,"keeper asks")
		await key(KEY_E)
		if not c.letter_to:verify(false,"no destination");return
		verify(c.letter_to.kind!=k and not c.room.envelope.visible,"accepted")
		verify(not c.outbox.has(site.key),"outbox cleared")
		site=c.letter_to
		await walk_to(c.room, Vector2(0, 3.1))
		aim(c.room, Vector3(0, 1.4, 4.5))
		await create_timer(.14).timeout
		await key(KEY_E)
		await create_timer(.37).timeout
		verify(not c.room and p.global_position.distance_to(c.last_place) < .66, "return " + str(k))
		if c.room:
			c.leave()

		print("POST ",c.post_hint())
		await shot("bearing"+str(n))
		if n<4:
			var ok=await carry(n,g,w,p)
			verify(ok,"walk to "+site.address)
			if not ok:return
	verify(c.delivered==4,"full post run")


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
	for step in 6800:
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
				"suite": "ward_postwalk",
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
