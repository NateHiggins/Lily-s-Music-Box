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
	var controls = {KEY_M:JOY_BUTTON_DPAD_UP, KEY_G:JOY_BUTTON_DPAD_DOWN, KEY_I:JOY_BUTTON_RIGHT_STICK, KEY_ENTER:JOY_BUTTON_A, KEY_E:JOY_BUTTON_A, KEY_ESCAPE:JOY_BUTTON_B}
	var e := InputEventJoypadButton.new()
	e.button_index = controls[code]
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
	print("PRACTICE ",h.next_practice)
	await route(road,w,c)
	_save_checks()
	quit(failures)


func route(street,w,c):
	var j=demo.errands
	var wallet=j.pennies
	await place(w,Vector3(35.,.15,-183.52),Vector3(31.,1.7,-183.52))
	demo.preview_clock.seek(85.)
	verify(await until(func():return j.passers.size()==2 and j.passers[0].display_name=="Nadia Quell",30.),"Nadia on street")
	print("ROSTER ",j.shifts.hour," ",j.shifts.current_ids)
	if j.passers[0].display_name!="Nadia Quell":return
	await meet(j,street)
	verify(j.client=="Nadia Quell" and j.order==11,"request milk")
	await shot("work")
	if j.order!=11:return
	var shop=street.grocery
	await place(shop, Vector3(.32, .07, -2.25), shop.till.position)
	await key(KEY_G)
	verify(j.fetched and j.pennies == 3, "collect milk paid on account")
	await shot("counter")
	# Measure the release before the counter's continuous focus resumes.
	var released = {}
	var cam = demo.player.camera
	j.bag.visibility_changed.connect(
		func():
			if not j.bag.visible:
				released["restored"] = (
					is_equal_approx(cam.fov, j.bag.lens)
					and cam.global_transform.is_equal_approx(j.bag.home)
				)
				print("BAG RELEASE ", cam.fov, " saved ", j.bag.lens)
	)
	await key(KEY_I)
	await create_timer(.34).timeout
	await shot("carry")
	await create_timer(.46).timeout
	await shot("drop")
	await create_timer(.86).timeout
	verify(j.bag.visible and j.bag.focus == 11 and paused, "paused on selected milk")
	await shot("case")
	await key(KEY_ENTER)
	await create_timer(.46).timeout
	await shot("grip")
	await create_timer(.40).timeout
	await shot("lift")
	await create_timer(1.88).timeout
	verify(
		not paused and j.selected == 11 and released.get("restored", false),
		"milk in hand and lens restored"
	)
	if paused:
		await key(KEY_ESCAPE)
		await create_timer(2.).timeout
	await meet(j, street)
	verify(j.client == "" and j.pennies == 6 and not j.has_good(11), "delivered once for 3 pennies")
	await shot("paid")
	verify(j.requests.size()==1 and j.requests[0].title=="Milk Train","dedication")
	if j.requests.is_empty():return
	await key(KEY_M)
	verify(c.guide.band==0,"requested guide")
	await place(w,Vector3(85.91,.12,137.24),Vector3(85.91,1.52,135.7))
	for t in 111:await process_frame
	var entry
	for e in c.sites:
		if e.address=="B161":entry=e
	if not entry:verify(false,"no B161");return
	await place(w,entry.base*Vector3(0,.13,1.62),entry.base*Vector3(0,1.5,0))
	await key(KEY_E)
	await create_timer(.7).timeout
	verify(c.wing and c.wing.request,"tune present")
	if not c.wing:return
	var a=c.wing
	var r=c.room
	var z=a.position.z
	await walk_to(r,Vector2(1.2,z))
	aim(r,Vector3(a.threshold,1.6,z))
	await shot("door")
	await walk_to(r,Vector2(a.position.x,z))
	aim(a,Vector3(0,1.6,-2.))
	verify(a.keepsake.is_visible_in_tree() and a.marquee_line.text.contains("NADIA"),"miniature and name")
	await shot("band")
	for item in 12:
		a.display_item(j.bag.models[item])
		await create_timer(.12).timeout
		verify(a.keepsake.is_visible_in_tree() and a.keepsake.global_basis.y.normalized().dot(a.global_basis.z)>.98,"face out "+str(item))
		await shot("item%02d"%item)
	for i in a.melody.duplicate():
		aim(a,a.players[i].position+Vector3.UP*.48)
		await create_timer(.35).timeout
		verify(c.focus==i+6,"note "+str(i))
		await key(KEY_E)
	aim(a,Vector3(0,1.6,-2.))
	await create_timer(.62).timeout
	verify(a.round_no==1 and j.requests[0].played,"song played")
	await shot("played")
	await walk_to(r,Vector2(1.2,z))
	await walk_to(r,Vector2(0,3.2))
	aim(r,Vector3(0,1.55,4.5))
	await create_timer(.31).timeout
	await key(KEY_E)
	await create_timer(.67).timeout
	verify(not c.room,"outside")
	demo.preview_clock.seek(22*60.+15.)
	verify(await until(func():return j.passers[1].display_name=="Nadia Quell",30.),"Nadia grocery shift")
	print("ROSTER ",j.shifts.hour," ",j.shifts.current_ids)
	await create_timer(.45).timeout
	var at=shop.to_local(j.passers[1].global_position)
	await place(shop,Vector3(.19,.05,at.z-1.96),at+Vector3.UP*1.29)
	await create_timer(.4).timeout
	print("HEARD ",j.nearby," ",j.toast," ",j.location," ",j.merchant," ",shop.action," player ",shop.to_local(demo.player.global_position)," resident ",shop.to_local(j.passers[1].global_position)," relative ",demo.player.camera.to_local(j.passers[1].global_position+Vector3.UP*1.32))
	verify(j.nearby=="Nadia Quell" and j.requests.is_empty() and "bottles" in j.toast,"heard in Half Baked")
	await shot("reply")
	verify(j.pennies==wallet+3 and j.finished.get("Nadia Quell",0)==1 and not j.has_good(11),"wallet stable")
	await key(KEY_G)
	verify(j.client=="Nadia Quell" and j.order==5,"next job")
	await shot("next")
	# Exercise the queue separately from the played shift.
	var tunes = {}
	var counts = [0,0,0,0]
	for item in 12:
		var who = "test_" + str(item)
		var req = j.dedicate(who,item)
		counts[req.house]+=1
		tunes[req.title]=true
		j.dedicate(who,item)
	verify(j.requests.size()==12 and tunes.size()==12 and counts==[3,3,3,3],"twelve requests spread across four stages, no repeat")
	for house in 4:
		var req = j.next_request(house)
		verify(req.house==house,"house "+str(house))
		req.played=true
		verify(j.next_request(house).who!=req.who,"advance queue "+str(house))
	verify(j.pennies==wallet+3,"no extra pay")


func meet(j, street):
	var at = street.bar.to_local(j.passers[0].global_position) + Vector3.UP * 1.29
	await place(street.bar, Vector3(at.x, .04, at.z + 1.96), at)
	aim(street.bar, street.bar.to_local(j.passers[0].global_position) + Vector3.UP * 1.29)
	await process_frame
	await key(KEY_G)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_request",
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
