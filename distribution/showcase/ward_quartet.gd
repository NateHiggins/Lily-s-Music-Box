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
	var wallet = demo.errands.pennies
	for dest in ["B161","H91","H94","H114","B161"]:
		var at={"B161":Vector3(85.91,0,137.2),"H91":Vector3(76.19,0,-217.7),"H94":Vector3(-91.87,-1,-217.75),"H114":Vector3(0,0,239.45)}[dest]
		await place(w,at+Vector3.UP*.18,at+Vector3.FORWARD)
		for j in 111:await process_frame
		var entry
		for e in c.sites:
			if e.address==dest:entry=e
		verify(entry!=null,"stream "+dest)
		if not entry:continue
		await place(w,entry.base*Vector3(0,.13,1.62),entry.base*Vector3(0,1.5,0))
		verify(c.nearby==entry,"knock "+dest)
		await key(KEY_E)
		await create_timer(.7).timeout
		verify(c.wing!=null,"annex "+dest)
		if not c.wing:continue
		var r=c.room
		var a=c.wing
		var z=a.position.z
		await walk_to(r,Vector2(1.2,z))
		aim(r,Vector3(a.threshold,1.6,z))
		await shot("arch"+dest)
		await walk_to(r,Vector2(a.position.x,z))
		aim(a,Vector3(0,1.6,-2.))
		await shot("band"+dest)
		var old=a.round_no
		verify(old==(1 if c.chorus.size()==4 else 0),"previous visit "+dest)
		var sequence=a.melody.duplicate()
		sequence.push_front((sequence[0]+1)%3)
		var first_note=true
		for i in sequence:
			aim(a,a.players[i].position+Vector3.UP*.48)
			await create_timer(.34).timeout
			verify(c.focus==i+6,"look "+str(i))
			await key(KEY_E)
			if first_note:
				verify(a.played==0 and a.time_left>0.,"retry "+dest)
				first_note=false
		await create_timer(.36).timeout
		verify(a.round_no==old+1,"chorus "+dest)
		await shot("song"+dest)
		await create_timer(2.1).timeout
		verify(a.echo_count==2*c.chorus.size(),"answer "+dest)
		await walk_to(r,Vector2(1.2,z))
		if dest=="B161":
			await walk_to(r,Vector2(0,-1.58))
			aim(r,r.marks[3])
			await create_timer(.35).timeout
			verify(c.focus==3,"keeper accessible")
			await shot("keeper")
		await walk_to(r,Vector2(0,3.2))
		aim(r,Vector3(0,1.5,4.5))
		await create_timer(.31).timeout
		await key(KEY_E)
		await create_timer(.61).timeout
		verify(not c.room and p.is_on_floor(),"out "+dest)
		if c.room:c.leave()
	verify(c.chorus.size()==4 and demo.errands.pennies==wallet,"four houses free")
	_save_checks()
	quit(failures)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_quartet",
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
