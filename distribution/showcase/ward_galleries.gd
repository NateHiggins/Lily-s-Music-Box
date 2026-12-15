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
	print("OPENED ",w.galleries.changed," glass ",w.galleries.panes)
	verify(w.galleries.changed>0,"opened galleries")
	var nearest=INF
	for at in w.galleries.supports:
		for path in b.routes:
			var v=Vector2(path[0].x,path[0].z)
			var d=Vector2(path[1].x,path[1].z)*9.44
			var pt=Vector2(at.x,at.z)
			nearest=minf(nearest,pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,v-d,v+d)))
	print("CLEARANCE ",nearest," posts ",w.galleries.supports.size()," paths ",b.routes.size())
	verify(nearest>=.699 and w.galleries.supports.size()>300 and b.routes.size()==279,"supports off pedestrian paths")
	var start=b.ground(Vector3(-226,0,-98))
	await place(w,start.position+Vector3.UP*.08,start.position+Vector3(0,1.45,8))
	await walk_to(w,Vector2(-226,-80))
	await shot("through")
	for z in [-98,-94,-92,-90,-86,-82,-78]:
		var pos=Vector3(-226,0,z)
		var hit=b.ground(pos)
		if not hit:continue
		var t=hit.position+Vector3.UP*1.42
		await place(w,hit.position+Vector3.UP*.05,t+Vector3.BACK*7)
		for i in 45:await process_frame
		await shot("lane"+str(z))
		for ray in [Vector3.LEFT,Vector3.RIGHT]:
			var wall=w.trace(t,t+ray*9)
			if not wall.is_empty():print("WALL ",z," ",wall.position," ",wall.collider.name," ",wall.shape)
		if z in [-92,-86,-78]:
			aim(w,t+Vector3.RIGHT*.9+Vector3.FORWARD*2.)
			await create_timer(.33).timeout
			await shot("look"+str(z))
	for loc in [Vector3(-80,0,-176.3),Vector3(-215.45,0,-20),Vector3(172,0,130.8)]:
		var hit=b.ground(loc)
		var away=Vector3.LEFT if loc.x>-120 else Vector3.BACK
		if loc.x>0:away=Vector3.RIGHT
		var spot=hit.position+away*2.32
		await place(w,spot+Vector3.UP*.14,hit.position+Vector3.UP*1.4)
		for j in 130:await process_frame
		for item in b.get_children():
			if item is MeshInstance3D and item.position.distance_to(hit.position)<6.:
				print("FITTING ",item.position," ",item.mesh.resource_name," ",item.mesh.get_aabb()," yaw ",item.rotation.y)
		await shot("fixture"+str(int(loc.x)))
		for child in w.get_children():
			if child is MultiMeshInstance3D:continue
			if child is Node3D and child.position.distance_to(hit.position)<3.:print("SIDE ",child.name)
	print("BOXES ",b.castings.count)
	verify(b.castings.count.mailbox>0 and b.castings.count.callbox>0,"fitted castings")
	for row in [[-199.82,-2.63,-99.,-1,0],[-192.34,-2.52,117.,-1,0],[-123.,-1.47,187.65,0,1],[27.,-.02,222.93,0,1],[111.,-.02,-219.2,0,1],[129.,-.02,187.65,0,1]]:
		var point=Vector3(row[0],row[1],row[2])
		var face=Vector3(row[3],0,row[4])
		await place(w,point+face*1.5+Vector3.UP*.16,point+Vector3.UP*1.46)
		for j in 130:await process_frame
		aim(w,point+Vector3.UP*1.5)
		await create_timer(.35).timeout
		await shot("gate"+str(int(point.x)))
		print("NEAR ",point," door ",c.nearby.address if c.nearby else "none")
		verify(c.nearby!=null,"reachable "+str(point))
		if not c.nearby:continue
		var entry=c.nearby
		await key(KEY_E)
		await create_timer(.62).timeout
		verify(c.room and c.current==entry,"enter "+entry.address)
		if not c.room:continue
		await walk_to(c.room,Vector2(0,1.2))
		await go_out(c)
		await shot("out"+str(int(point.x)))
	for i in [4,13,16,20,24,35,36,42,45,48]:
		var r=w.galleries.ROWS[i]
		var pos=Vector3((r[1]+r[3])*.5,0,(r[2]+r[4])*.5)
		var hit=b.ground(pos)
		if hit.is_empty() or pos.length()>246.:continue
		await place(w,hit.position+Vector3.UP*.12,hit.position+Vector3(4,2.6,7))
		for frame in 65:await process_frame
		await shot("interior"+str(i))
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
				"suite": "ward_galleries",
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
