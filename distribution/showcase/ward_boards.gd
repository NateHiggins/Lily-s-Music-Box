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
	var purse=demo.errands.pennies
	var counter
	for x in [-112,56,-61,101]:
		var south=x in [-112,56]
		var z=15.15 if south else 4.
		var hit=b.ground(Vector3(x,0,z+(2. if south else -2.)))
		verify(not hit.is_empty(),"standing "+str(x))
		if hit.is_empty():continue
		var target=Vector3(x,hit.position.y+1.71,z)
		stage(w,hit.position+Vector3.UP*.05,target)
		for j in 150:await process_frame
		for show in ([false,true] if x==101 else [true,false]):
			target.y=hit.position.y+(1.71 if show else .52)
			aim(w,target)
			await create_timer(.45).timeout
			print("MARKET ",x," ",show," ",street.hint.text," ",w.row.eye," ",w.row.watching)
			await shot("board"+str(x)+"_"+str(show))
			verify(b.tip_ready() and b.listing!=null and b.listing.music==show,"listing "+str(x)+" "+str(show))
			if not b.listing:continue
			var offer=b.suggestion
			verify(b.listing.label.text.contains(offer.address) and street.hint.text.contains(offer.address),"address on sign and prompt")
			verify((offer.venue>=0)==show and (show or not c.paid.has(offer.key)),"class of listing")
			await key(KEY_E)
			await create_timer(.4).timeout
			verify(c.guide.band==c.guide.COMPANY and c.guide.playhouse==offer and not b.tip_ready(),"guide launched")
			if c.guide.band<0:continue
			if (x==-61 and not show) or (x==101 and show):
				var reached=await carry(x,c.guide,w,demo.player)
				verify(reached,"walk to "+offer.address)
				if not reached:return
				aim(w,offer.base*Vector3(0,1.45,0))
				await create_timer(.55).timeout
				await shot("landing"+str(x))
				verify(c.nearby==offer,"right door")
				await key(KEY_E)
				await create_timer(.75).timeout
				verify(c.room!=null and c.current==offer and c.guide.band<0,"entered "+offer.address)
				await shot("inside"+str(x))
				if x==-61:counter=offer
				if c.room:c.leave()
				await create_timer(.55).timeout
				break
			await key(KEY_M)
			await create_timer(.4).timeout
			verify(c.guide.band<0 and not c.guide.visible and b.listing!=null,"cancel at stand")
			if b.listing:verify(b.listing.site.address!=offer.address,"new listing after cancellation")
	verify(demo.errands.pennies==purse and not c.letter_to,"unchanged wallet and post")


	if counter:await errand(street,w,c,counter)


func go_out(c):
	await walk_to(c.room,Vector2(0,3.1))
	aim(c.room,Vector3(0,1.4,4.5))
	await create_timer(.28).timeout
	await key(KEY_E)
	await create_timer(.65).timeout
	verify(not c.room,"street again")


func errand(street,w,c,source):
	var g=c.guide
	var wallet=demo.errands.pennies
	var door=source.base*Vector3(0,1.45,0)
	await place(w,source.base*Vector3(0,.1,1.65),door)
	await key(KEY_M)
	await create_timer(.45).timeout
	var original=g.band
	verify(original>=0 and original<g.COMPANY,"house route before shift")
	await key(KEY_E)
	await create_timer(.6).timeout
	verify(c.room and c.current==source,"workplace")
	if not c.room:return
	for goal in c.room.order+[3]:
		var mark=c.room.marks[goal]
		await walk_to(c.room,Vector2(signf(mark.x)*1.26,mark.z) if goal!=3 else Vector2(0,-1.45))
		aim(c.room,mark)
		await create_timer(.22).timeout
		verify(c.focus==goal,"work "+str(goal))
		await key(KEY_E)
	await create_timer(.6).timeout
	verify(c.offered!=null and demo.errands.pennies==wallet+2,"wages and offer")
	await key(KEY_E)
	await create_timer(.5).timeout
	var to=c.letter_to
	if not to:
		verify(false,"missing post")
		return
	await go_out(c)
	var post=to.base*Vector3(0,0,1.45)
	verify(g.goal()==post and g.held_band==original and g.band<0,"post first")
	await key(KEY_M)
	await create_timer(.6).timeout
	verify(g.band>=0 and g.goal()!=post and c.letter_to==to,"band detour")
	await shot("detour")
	await key(KEY_M)
	await create_timer(.6).timeout
	verify(g.band<0 and g.goal()==post and g.visible,"post resumed by key")
	await walk_to(w,Vector2(-61,2))
	aim(w,Vector3(-61,.95,4))
	await create_timer(.5).timeout
	await shot("withletter")
	var board=w.blocks.listing
	verify(board!=null and board.music and street.hint.text.contains(to.address),"poster while carrying")
	if not board:return
	var gig=board.site
	await key(KEY_E)
	await create_timer(.55).timeout
	verify(g.band==g.COMPANY and g.playhouse==gig and c.letter_to==to,"concert selected")
	if not await carry(5,g,w,demo.player):
		verify(false,"walk to concert")
		return
	aim(w,gig.base*Vector3(0,1.45,0))
	await create_timer(.45).timeout
	await key(KEY_E)
	await create_timer(.55).timeout
	verify(c.room and c.current==gig and g.band<0,"arrived "+gig.address)
	if not c.room:return
	await walk_to(c.room,Vector2(-1.36,1.08))
	aim(c.room,c.room.MARKS[0])
	await create_timer(.35).timeout
	await key(KEY_E)
	await create_timer(.5).timeout
	verify(gig.voices==1 and c.letter_to==to,"played with post")
	await shot("part")
	await go_out(c)
	verify(g.goal()==post and c.letter_from==source,"automatic return")
	await shot("resume")
	if not await carry(6,g,w,demo.player):
		verify(false,"walk to recipient")
		return
	aim(w,to.base*Vector3(0,1.45,0))
	await create_timer(.5).timeout
	await key(KEY_E)
	await create_timer(.55).timeout
	verify(c.room and c.current==to,"recipient "+to.address)
	if not c.room:return
	await walk_to(c.room,Vector2(0,-1.45))
	aim(c.room,c.room.marks[3])
	await create_timer(.3).timeout
	await key(KEY_E)
	await create_timer(.65).timeout
	await shot("received")
	await key(KEY_E)
	verify(c.letter_to==null and c.delivered==1 and demo.errands.pennies==wallet+3,"one delivery after music")
	await go_out(c)
	await create_timer(1.35).timeout
	verify(g.band==original and g.held_band<0 and g.goal()!=post and g.visible,"prior house trip restored")
	await shot("previous")
	await key(KEY_M)
	await create_timer(.4).timeout
	verify(g.band<0 and not g.visible and c.letter_to==null,"no phantom letter")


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
				"suite": "ward_boards",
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
