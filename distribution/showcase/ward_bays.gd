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
	var bays=w.bays
	var clock=demo.preview_clock
	var day=floor(clock.position_minutes/1440.)*1440.
	for minute in [750,1370]:
		clock.seek(day+minute)
		demo.refresh_weather()
		for z in [-157.,-200.823,-207.683,-214.543]:
			var x=-3.1 if z> -180 else -4.93
			var at=Vector3(x,.34,z)
			var target=Vector3(-8,1.94,z)
			await place(w,at,target)
			for j in (130 if minute==750 else 28):await process_frame
			await shot(str(minute)+"_"+str(int(-z)))
			if z==-157.:
				var seen=0
				for clockwork in bays.clocks:
					if not clockwork.body.visible:continue
					seen+=1
					var now=clock.minute_of_day()
					verify(absf(angle_difference(clockwork.hands[1].rotation.z,-now*TAU/60.))<.002 and absf(angle_difference(clockwork.hands[0].rotation.z,-now*TAU/720.))<.002,"shop time "+str(minute))
				verify(seen>0,"clock on street")
			print("COUNTS ",bays.porches," ",bays.cabinets," ",bays.decks.size())
	verify(bays.porches>=3 and bays.cabinets>=1,"street fit")
	await place(w,Vector3(-4,.22,-192),Vector3(-5,1.45,-203))
	for mark in [Vector2(-6,-196),Vector2(-6,-199.25),Vector2(-5.09,-199.25),Vector2(-5.09,-203),Vector2(-5.09,-211),Vector2(-5.09,-216)]:
		await walk_to(w,mark)
		aim(w,Vector3(-6.4,1.54,mark.y-6))
		await create_timer(.21).timeout
		await shot("lane"+str(int(-mark.y)))
	for spot in [Vector3(-200,-2,-79),Vector3(4,.2,172),Vector3(139,.3,-142),Vector3(78,0,118)]:
		var hit=b.ground(spot)
		if not hit or not clear(w,hit.position):continue
		await place(w,hit.position+Vector3.UP*.18,spot+Vector3.UP*1.4+Vector3.BACK*4.)
		for j in 125:await process_frame
		print("POINT ",spot," ",hit.position," ",hit.collider.name," ",w.to_local(demo.player.global_position)," ",street.house.active)
		verify(not street.house.active,"outside")
		await shot("sample"+str(spot.x))
	await explore(street,w)
	print("COVERAGE ",bays.porches," ",bays.styles," ",bays.decks)
	verify(bays.porches>5 and bays.cabinets>=4,"other streets")
	if bays.decks.is_empty():
		verify(false,"no steps")
		return
	var selected
	for deck in bays.decks:
		var view=deck*Vector3(0,0,2.71)
		var hit=b.ground(view-Vector3.UP*.68)
		print("CANDIDATE ",deck.origin," ",view," ",hit.position if hit else null)
		if not hit or not clear(w,hit.position) or w.trace(hit.position+Vector3.UP*1.52,deck*Vector3(0,.74,1.18)):continue
		var target=deck*Vector3(0,.32,0)
		await place(w,hit.position+Vector3.UP*.11,target)
		await create_timer(.98).timeout
		print("CAT ",w.to_local(demo.player.global_position)," ",bays.perch," ",bays.awake," ",bays.rings)
		if bays.awake<.97 or not bays.kitten or not bays.kitten.visible:continue
		selected=[hit.position,target]
		await shot("cat")
		break
	verify(selected!=null,"alert")
	if not selected:return
	verify(bays.answer==[7,4],"first call")
	aim(w,selected[0]+Vector3.UP*1.4+(selected[0]-selected[1]).normalized()*2.)
	await create_timer(1.).timeout
	verify(bays.awake<.04,"dozes")
	var piano=w.galleries.piano
	var run=piano.strips[1]
	var start=run.front()[0].origin
	var end=run.back()[0].origin
	await place(w,start-Vector3.BACK*1.6+Vector3.UP*.12,end)
	for j in 135:await process_frame
	await walk_to(w,Vector2(end.x,end.z+1.1))
	verify(piano.phrase==[12,9,7,2,4],"kept five")
	var rings=bays.rings
	await place(w,selected[0]+Vector3.UP*.12,selected[1])
	await create_timer(1.85).timeout
	await shot("encore")
	verify(bays.answer==piano.phrase and bays.rings-rings==5,"cat plays five")
	await create_timer(.61).timeout
	verify(bays.rings-rings==5,"does not loop")

	await census(w)
	await visit_entries(w,c)


func clear(w,at):
	var pose=Transform3D(Basis.IDENTITY,w.to_global(at+Vector3.UP*.11))
	return not demo.player.test_move(pose,Vector3.UP*.05,null,.001,true)


func explore(street,w):
	var solid=w.blocks.ground(Vector3(-81,0,-93))
	verify(solid and not clear(w,solid.position),"reject ground inside sealed flat")
	var hit=w.blocks.ground(Vector3(-81,0,-84))
	verify(hit and clear(w,hit.position),"public approach")
	if not hit or not clear(w,hit.position):return
	await place(w,hit.position+Vector3.UP*.12,Vector3(-81,1.,-90))
	Input.action_press("move_forward")
	for j in 128:await physics_frame
	Input.action_release("move_forward")
	await create_timer(.27).timeout
	var pos=w.to_local(demo.player.global_position)
	print("APPROACH ",hit.position," ",pos," ",street.house.active)
	verify(not street.house.active and pos.y> -1.5 and pos.z> -88.46 and pos.z< -86.,"stopped on public side")
	await shot("inspect81")
	for marker in w.fitted.values():
		if marker.distance_to(Vector3(-81,0,-90.65))<3.1:
			print("PORCH AT ",marker," skipped ",w.bays.skipped.has(marker))
	for v in w.calls.sites:
		if v.base.origin.distance_to(Vector3(-81,0,-90.65))<3.1:
			print("ACTIVE ",v.base.origin," ",v.title," ",v.address)
	for label in w.labels:
		if label.position.distance_to(Vector3(-81,3.4,-90.65))<3.1:print("SIGN ",label.text," ",label.position)


func census(w):
	var bays=w.bays
	for j in 112:await process_frame
	for x in range(-11,11):
		for z in range(-11,11):
			var tile=Vector2i(x,z)
			if w.drawn.has(tile) or Vector2(x+.5,z+.5).length()>11.3:continue
			w.drawn[tile]=true
			for j in 16:w.sample_tile(tile,15-j)
			w.flush()
		await physics_frame
	var stairs=0
	var panes=0
	for cell in bays.houses:
		stairs+=bays.houses[cell].size()
		bays.finish(w,cell)
	for cell in bays.windows:
		panes+=bays.windows[cell].size()
		bays.finish(w,cell)
	print("CENSUS ",stairs," stairs ",panes," panes ",bays.porches," fitted ",bays.cabinets," cases ",bays.styles," perches ",bays.decks.size()," sites ",w.calls.sites.size())
	print("DETAILS ",bays.skipped.size()," protected ",bays.doors," paired ",bays.clocks.size()," clocks")
	verify(bays.skipped.size()>0 and bays.doors>0 and bays.clocks.size()>0,"retained steps and door details")
	verify(stairs==86 and panes==134,"index matches stock")
	verify(bays.porches>48 and bays.cabinets>=50 and bays.styles.min()>0,"ward coverage")
	var total=bays.porches+bays.cabinets
	for cell in bays.houses:bays.finish(w,cell)
	verify(total==bays.porches+bays.cabinets,"stable after revisit")


func visit_entries(w,c):
	var total=0
	var cases=w.bays.narrow
	verify(w.bays.fittings.size()==2,"two corner hydrants")
	for stock in w.bays.fittings:
		var before=stock[0][0]+Vector3.UP*.4
		var after=stock[0][1]+Vector3.UP*.4
		print("HYDRANT ",before," ",after," ",stock[1].size())
		verify(w.trace(before+Vector3.BACK*.45,before-Vector3.BACK*.45).is_empty(),"former approach clear")
		var hit=w.trace(after+Vector3.BACK*.45,after-Vector3.BACK*.45)
		verify(hit and hit.collider==stock[2].get_parent(),"retained iron collision")
		for part in stock[1]:
			verify(part[0].get_instance_transform(part[1]).origin.is_equal_approx(stock[0][1]),"body aligns")
	print("ENTRIES ",cases.size())
	verify(cases.size()>0,"narrow entries found")
	for item in cases.values():
		var site=item.site
		var target=item.frame*Vector3(0,1.59,.2)
		var start=site.base*Vector3(0,.12,1.45)
		var normal=site.base.basis.z
		var approach=start
		for length in [2.72,1.52,.88,.45]:
			var at=start+normal*length
			var ground=w.blocks.ground(at)
			if not ground or not clear(w,ground.position):continue
			if absf(ground.position.y-start.y)>.394:continue
			if not w.trace(at+Vector3.UP,start+Vector3.UP).is_empty():continue
			approach=ground.position+Vector3.UP*.12
			break
		print("SHOP TEST ",site.address," ",site.title," ",site.base.origin," approach ",approach," clearance ",absf(item.landing-item.shift)-1.86)
		verify(absf(item.landing-item.shift)>1.86,"awning clears stair "+site.address)
		await place(w,approach,target)
		await create_timer(.26).timeout
		await shot("porch"+str(total))
		if approach!=start:await walk_to(w,Vector2(start.x,start.z))
		print("DOOR STEP ",site.address," ",w.to_local(demo.player.global_position))
		aim(w,target)
		await create_timer(.31).timeout
		verify(c.nearby==site,"front door "+site.address)
		if c.nearby!=site:
			await shot("miss"+site.address)
			continue
		var before=demo.player.global_position
		await key(KEY_E)
		await create_timer(.57).timeout
		verify(c.room!=null and c.current==site,"inside "+site.address)
		if not c.room:continue
		await walk_to(c.room,Vector2(0,3.1))
		aim(c.room,Vector3(0,1.4,4.5))
		await create_timer(.28).timeout
		await key(KEY_E)
		await create_timer(.63).timeout
		verify(not c.room and demo.player.global_position.distance_to(before)<.42,"back outside "+site.address)
		if c.room:return
		total+=1
	print("WALKUPS ",total)
	verify(total==cases.size(),"all compact entries")

func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_bays",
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
