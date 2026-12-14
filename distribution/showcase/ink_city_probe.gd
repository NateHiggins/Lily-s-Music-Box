extends SceneTree
## Run on the QA desktop against a portable pack with ORISON_SHOWCASE_QA set.
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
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
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	var music=demo.orchestra
	if music==null:quit(5);return
	await create_timer(.85).timeout
	print("TOWN ",music.horizon.sites.slice(0,8),music.room,music.player.playing)
	shot("spawn")
	verify(music.room==0 and music.player.playing,"roof")
	# Cross the wrap point twice. The audio and presentation threads can
	# observe the end of a record in different frames.
	for change in 6:
		var first=music.track
		var expected=music.TRACKS[0][(music.sides[0]+1)%music.TRACKS[0].size()]
		music.player.seek(music.player.stream.get_length()-.22)
		var advanced=await until(func():return music.player.playing and music.track!=first,3.)
		verify(advanced and music.track==expected,"next record %d %s"%[change,expected])
		await create_timer(.36).timeout
	for stop in demo._stops.size():
		if demo._stops[stop].title=="Rain":
			demo._visit_stop(stop,true)
			break
	await create_timer(4.5).timeout
	verify(music.road!=null and music.deck.rain,"weather input")
	shot("weather")
	demo._set_scope(true)
	await create_timer(.92).timeout
	verify(music.room==2 and music.player.playing,"telescope")
	shot("scope")
	demo._set_scope(false)
	demo._sky_speed=-60.
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.cull_mask=demo.player.camera.cull_mask
	camera.make_current()
	camera.fov=65
	await view(camera,music.deck,"deck",Vector3(-2,21,-10),Vector3(-5,20,-7))
	await view(camera,music.deck,"keys",Vector3(-3.99,20.85,-8.38),Vector3(-5.24,20.67,-6.7))
	await view(camera,music.deck,"cups",music.deck.lead.transform*Vector3(1.38,1.16,1.84),music.deck.lead.transform*Vector3(1.4,.69,0))
	await until(func():return fposmod(music.deck.b,4.)<.21,5.)
	shot("pour")
	verify(music.deck.lead.get_node("Cascade").get_child_count()>=20,"rain cup assembly")
	await view(camera,music.horizon,"sky",music.horizon.sites[0]+Vector3.UP*8.+music.horizon.lead.basis.z.normalized()*17.,music.horizon.sites[0]+Vector3.UP*7.)
	await view(camera,music.horizon.bridge,"iron",Vector3(473,53,35),Vector3(492,69,10))
	await view(camera,music.horizon.bridge,"river",Vector3(601,16,113),Vector3(467,51,0))
	await view(camera,music.deck,"parapet",Vector3(-4,21,-9),Vector3(-5,20,-12))
	camera.clear_current()
	demo.player.camera.make_current()
	demo._finish_roof(false)
	await create_timer(.97).timeout
	shot("fall")
	await create_timer(4.).timeout
	print("TOWN street ",music.room,music.player.playing)
	shot("landing")
	verify(music.room==1 and music.player.playing,"street")
	camera.make_current()
	await view(camera,music.road,"block",Vector3(7,1.9,22),Vector3(8.4,1.7,28))
	await view(camera,music.road,"street",Vector3(2,4,14),Vector3(4,1.9,28))
	await view(camera,music.road,"entryway",Vector3(4.14,1.76,26.71),Vector3(4.,1.74,28.1))
	await create_timer(.49).timeout
	shot("horn")
	verify(music.road.get_node("Escutcheon/Cornet").scale.x>.31,"door greeting")
	await view(camera,music.road,"paper",Vector3(-6.83,1.57,23.61),Vector3(-6.66,.91,27))
	await until(func():return fposmod(music.road.b,16.)>6.48 and fposmod(music.road.b,16.)<7.11,14.)
	shot("boat")
	verify(music.road.get_node("Stand/Skiff").visible,"paper boat afloat")
	await view(camera,music.road,"left",Vector3(-3,1.9,21),Vector3(-4,1.3,27))
	demo.player.camera.make_current()
	demo.player.global_position=demo.street_scene.bar.to_global(demo.street_scene.gateway+Vector3(0,.19,-.41))
	demo.street_scene._enter()
	if not await until(func():return is_instance_valid(music.hall),90):quit(4);return
	await create_timer(1.).timeout
	print("TOWN hall ",music.room,music.player.playing)
	shot("entry")
	verify(music.room==3 and music.player.playing and not demo.street_scene.hud.visible,"arcade")
	camera.make_current()
	await view(camera,music.hall,"bank",Vector3(14,1.5,44.6),Vector3(11,1.2,44.8))
	await view(camera,music.hall,"band",Vector3(14,1.55,54),Vector3(17,1.3,53.86))
	var at_band=music.player.volume_db
	await view(camera,music.hall,"aisle",Vector3(14,1.6,41),Vector3(14,2,52))
	var entry_level=music.player.volume_db
	print("LISTEN band / entrance ",at_band," ",entry_level)
	verify(entry_level>=-16.1 and at_band>entry_level+2.5 and at_band<=-10.9,"gallery ambience follows listening distance")
	await view(camera,music.hall,"rack",Vector3(13.02,1.85,50.56),Vector3(11.14,2.25,50.49))
	await view(camera,music.hall,"chair",Vector3(13.56,1.48,45.63),Vector3(11.74,.645,46.34))
	await create_timer(2.7).timeout
	shot("invite")
	print("CHAIR ",music.hall.get_node("FoldingChair").position)
	verify(music.hall.get_node("KeyRack").position.x<12.,"keys at locksmith")
	for i in range(4,music.hall.anchors.size()):
		music.hall.counter.open(i)
		await process_frame
		await process_frame
		verify(not music.hall.pending,"no false jackpot "+str(i))
		music.hall.counter.close()
		await process_frame
	await view(camera,music.hall,"wyrm",Vector3(14,2,51.5),Vector3(11,1.7,51.6))
	music.hall.counter.open(0)
	await process_frame
	await process_frame
	verify(not music.player.playing,"cabinet priority")
	# Inject a known outcome in the isolated profile to exercise the win response.
	music.hall.counter.score=5
	await process_frame
	await process_frame
	verify(music.hall.pending,"win held during play")
	music.hall.counter.close()
	await view(camera,music.hall,"salute",Vector3(14,1.73,53.63),Vector3(14,3.1,46.63))
	verify(music.hall.celebration>=0.,"jackpot after return")
	await create_timer(.8).timeout
	verify(music.player.playing,"resume")
	shot("ripple")
	demo.player.camera.make_current()
	music.hall.get_parent().leave()
	await create_timer(.92).timeout
	verify(not music.player.playing and not is_instance_valid(music.hall),"silent in bar")
	var bar=demo.bar_scene
	for j in 12:
		if bar.show_id=="pull_up_a_chair":break
		await key(KEY_T)
	verify(bar.show_id=="pull_up_a_chair","feature selected")
	await key(KEY_F)
	if not await until(func():return bar.act==bar.Act.LIVE,65):
		shot("no-show")
		quit(6)
		return
	await create_timer(.8).timeout
	verify(music.track=="live/pull_up_a_chair" and not music.player.playing,"live sync")
	verify(is_instance_valid(bar.ink_band.crest),"stage sign")
	verify(bar.instruments.cymbals.size()>0,"hi-hat bound")
	verify(bar.ink_band.wave_cues.size()>0,"fills scheduled")
	var t=bar.session._transport
	for seconds in [4.2,44.1,48.45,51.8,101.76,134.,173.,176.]:
		t._player.seek(seconds)
		await create_timer(.43 if seconds==101.76 else .81).timeout
		if seconds==101.76:
			verify(bar.ink_band.spray.any(func(bead):return bead.visible),"foam on downbeat")
			verify(bar.director.cuts[bar.director.mark][1]=="breaker","wave on camera")
		shot("show"+str(int(seconds)))
		print("TOWN song ",bar.ink_band.last," ",music.beat," ",music.horizon.bow)
	verify(music.beat>120.,"show seek")
	var catalog=load("res://showcase/programme.gd")
	for id in catalog.ORDER:
		if not catalog.arrangement(id).has("beats"):continue
		music.arrange(id)
		var strikes=0
		var sung=0
		for sec in range(0,int(music.score.duration*12)):
			music.sample(sec/12.)
			if music.lips.y>.02 or music.harmony.y>.02:sung+=1
			for amount in music.keys:
				if amount>.1:strikes+=1
		verify(strikes>0 and music.beat>20.,id+" instrument timing")
		verify(sung>0,id+" sung shapes")
	var file=FileAccess.open(folder+"/ink_city.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(checks,"  "))
	file.close()
	quit(failures)

func view(camera,parent,id,at,target):
	camera.global_position=parent.to_global(at)
	camera.look_at(parent.to_global(target))
	await create_timer(.48).timeout
	shot(id)

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
