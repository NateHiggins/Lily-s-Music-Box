extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var failures := 0
var checks := []

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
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

func through(body: Node3D, direction: Vector3, arrived: Callable, label: String) -> bool:
	body.global_rotation.y = atan2(-direction.x, -direction.z)
	Input.action_press("move_forward")
	var begin := Time.get_ticks_msec()
	var limit := begin+38000
	var checkpoint := body.global_position
	var moved := begin
	var frames := 0
	while not arrived.call() and Time.get_ticks_msec()<limit:
		await physics_frame
		frames+=1
		if body.global_position.distance_to(checkpoint)>.35:
			checkpoint=body.global_position
			moved=Time.get_ticks_msec()
		elif Time.get_ticks_msec()-moved>3500:
			for i in body.get_slide_collision_count():
				print("OBSTRUCTION ",body.get_slide_collision(i).get_collider().get_path())
			break
	print("CROSSING ", label," ms ",Time.get_ticks_msec()-begin," physics ticks ",frames)
	Input.action_release("move_forward")
	await create_timer(.45).timeout
	var ok: bool = arrived.call()
	verify(ok, label)
	print("SHOWCASE THROUGH ", label, " ", ok, " ", current_scene.world.bar_region.to_local(body.global_position))
	if not ok: await shot("failed-"+label)
	return ok


func walk_mark(street, mark: Vector2, tolerance := .32) -> bool:
	var stop_at := Time.get_ticks_msec() + 12000
	var body = street.player
	var where := Vector3.ZERO
	while Time.get_ticks_msec() < stop_at and is_instance_valid(street):
		where = street.bar.to_local(body.global_position)
		var flat := Vector2(where.x, where.z)
		if mark.distance_to(flat) < tolerance:
			Input.action_release("move_forward")
			print("SHOWCASE WALK reached ",mark," actual ",where)
			return true
		var direction: Vector3 = street.bar.global_basis * Vector3(mark.x-flat.x, 0, mark.y-flat.y)
		body.global_rotation.y = atan2(-direction.x, -direction.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	var hits := []
	for i in body.get_slide_collision_count():
		var contact: KinematicCollision3D = body.get_slide_collision(i)
		hits.append(str(contact.get_collider().get_path()))
	print("SHOWCASE WALK end local ",where," toward ",mark," enabled=",body.is_physics_processing(),
		" paused=",paused," velocity=",body.velocity," hits=",hits," hint=",street.hint.text)
	return not is_instance_valid(street)

func palms(label:String, falling:bool) -> Vector2:
	var g=current_scene.gloves
	if g.arms.size()!=2:
		verify(false,"missing glove "+label)
		return Vector2.ZERO
	var valid=g.visible and (g.gesture=="fall")==falling
	var heights=Vector2.ZERO
	for i in 2:
		var arm=g.arms[i]
		var at=g.camera.unproject_position(arm.palm_position())/Vector2(g.view.size)
		valid=valid and arm.get_parent().get_parent()==g.camera and Rect2(0.,0.,1.,1.).has_point(at)
		valid=valid and (at.x<.5 if i==0 else at.x>.5)
		heights[i]=at.y
	print("PALMS ",label," ",g.gesture," ",heights)
	verify(valid,"two hands "+label)
	return heights

func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	await shot("marquee")
	var deadline := Time.get_ticks_msec() + 300000
	while not demo.get("ready_for_input") and Time.get_ticks_msec() < deadline:
		await process_frame
	if not demo.get("ready_for_input"):
		print("SHOWCASE CHECK startup failed")
		quit(2)
		return
	verify((not is_instance_valid(demo.world.sanity) or not demo.world.sanity.enabled) and (not is_instance_valid(demo.world.organism_incidents) or not demo.world.organism_incidents.enabled), "unrelated campaign events disabled")
	verify(demo.world.adapter.root.find_child("F04_B_BATH_DOOR_Leaf",true,false) == null, "closed apartment door mechanisms omitted")
	verify(demo.world.find_child("VentilationDucts",true,false) == null, "interior ventilation network omitted")
	for id: String in ["A","B","C","D"]:
		var fan = demo.world.adapter.resolve("ROOF_VENT_FAN_"+id)
		verify(fan != null and fan.has_node("PlantCollision") and fan._duct_emitters.is_empty(), "roof fan retains plant and omits interior emitters "+id)
	print("SHOWCASE FIRST INPUT engine_seconds=", Time.get_ticks_msec() / 1000.0)
	await shot("roof")
	if OS.get_environment("ORISON_TEST_TREAD")=="1":
		for stop in demo._stops.size():
			if demo._stops[stop].title=="Rain":
				demo._visit_stop(stop,true)
				break
		await create_timer(4.5).timeout
	verify(demo._stops.size() >= 40, "weather catalogue")
	demo.player.camera.look_at(demo._bot.global_position)
	await key(KEY_E)
	verify(demo._roof_panel.visible, "Vantry interaction")
	await shot("menu")
	if demo._roof_panel.visible: await key(KEY_ESCAPE)
	verify(not demo._roof_panel.visible,"return to roof")
	var deck = demo.world.adapter.root
	var walking_bill := not FileAccess.file_exists(folder.path_join("expected.json"))
	if not walking_bill:
		demo.player.global_position = deck.to_global(Vector3(3,19.43,-11.38))
	demo.player.global_basis = deck.global_basis.orthonormalized()
	demo.player.velocity = Vector3.ZERO
	demo.player.camera.rotation = Vector3.ZERO
	await create_timer(.7).timeout
	Input.action_press("move_forward")
	if not walking_bill:
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		Input.action_release("jump")
	var leap_deadline := Time.get_ticks_msec() + 4000
	while demo.street_scene == null and Time.get_ticks_msec() < leap_deadline:
		await process_frame
	Input.action_release("move_forward")
	verify(demo.street_scene != null, "jump clears the front parapet")
	if walking_bill: verify(demo.street_scene != null, "walk from spawn over front parapet")
	if demo.street_scene == null:
		print("SHOWCASE CHECK blocked at ", deck.to_local(demo.player.global_position))
		quit(3)
		return
	await create_timer(.85).timeout
	await shot("fall")
	var fall_y=palms("fall",true)
	var street = demo.street_scene
	var landed := Time.get_ticks_msec()+20000
	while street.phase < 2 and Time.get_ticks_msec()<landed:
		await process_frame
	if street.phase<2:
		quit(3)
		return
	while street.phase == 2 and street.elapsed < .34:
		await process_frame
	await shot("catch")
	var catch_y=palms("catch",true)
	while street.phase == 2 and street.elapsed < .67:
		await process_frame
	await shot("rebound")
	var rebound_y=palms("rebound",true)
	while street.phase < 3 and Time.get_ticks_msec()<landed:
		await process_frame
	verify(street.phase>=3,"rubber landing complete")
	verify(street.player.is_physics_processing(), "street control returns")
	verify(maxf(catch_y.distance_to(fall_y),catch_y.distance_to(rebound_y))>.085,"gloves react to rebound")
	await create_timer(.42).timeout
	await shot("street")
	palms("street",false)
	var headline=street.bar.find_child("Tonight",true,false)
	var games=street.bar.find_child("ArcadeBill",true,false)
	var art=street.bar.find_child("StreetShowbill",true,false)
	var calendar = load("res://showcase/programme.gd")
	var id = demo.programme.performance
	verify(headline!=null and headline.text==calendar.arrangement(id).title.to_upper(),"street headline")
	verify(art!=null and art.get_meta("performance")==id and art.texture!=null,"cover art")
	var posters = art.get_parent().prints
	verify(posters.size()==12 and not posters.values().has(art.get_parent().Cover),"twelve original posters")
	var coming = calendar.ORDER[(calendar.ORDER.find(id)+1)%12]
	verify(art.get_parent().get_node("Playbill_"+coming).get_meta("offset")==1,"next month beside headliner")
	for machine in demo.programme.machines:
		verify(games!=null and machine.title.to_upper() in games.text,"street advertises "+machine.title)
	var announced: String = headline.text if headline else ""
	var home: Transform3D = street.player.camera.transform
	street.player.camera.look_at(street.bar.to_global(Vector3(-.4,1.65,28.32)))
	await shot("showbill")
	street.player.camera.look_at(art.global_position,Vector3.UP)
	await shot("playbills")
	street.player.camera.transform = home
	await key(KEY_ESCAPE)
	verify(demo.pause_card.visible and paused, "street intermission")
	if demo.pause_card.visible:
		await shot("street-pause")
		demo.pause_card.quit_button.pressed.emit()
		verify(demo.pause_card.confirming, "quit requires confirmation")
		await key(KEY_ESCAPE)
		verify(demo.pause_card.visible and not demo.pause_card.confirming, "cancel quit returns to pause")
		await key(KEY_ESCAPE)
		verify(not paused and not demo.pause_card.visible, "resume walking")
	demo.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	verify(demo.pause_card.visible, "street focus loss pauses")
	if demo.pause_card.visible: await key(KEY_ESCAPE)
	verify(not paused and not demo.pause_card.visible and street.player.is_physics_processing(), "focus-out then Esc restores street movement")
	demo.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	verify(paused and demo.pause_card.visible,"second street focus loss pauses")
	demo.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	verify(paused and demo.pause_card.visible,"focus-in awaits player resume")
	if demo.pause_card.visible: await key(KEY_ESCAPE)
	verify(not paused and not demo.pause_card.visible and street.player.is_physics_processing(),"focus-out then focus-in then Esc restores street movement")
	# Walk to the boundary from the actual landing and deliberately push against
	# it. A position set outside the street cannot exercise the player's route.
	var edge := Vector2(street.FRONTAGE.end.x-.15,21.)
	verify(await walk_mark(street,edge),"walk from landing to east frontage")
	var east: Vector3 = street.bar.global_basis.x
	street.player.global_rotation.y = atan2(-east.x,-east.z)
	Input.action_press("move_forward")
	for step in 18: await physics_frame
	Input.action_release("move_forward")
	var edge_at: Vector3 = street.bar.to_local(street.player.global_position)
	print("SHOWCASE EAST EDGE local=",edge_at," body enabled=",street.player.is_physics_processing())
	verify(edge_at.x >= street.FRONTAGE.end.x-.40 and edge_at.x <= street.FRONTAGE.end.x+.02,"street boundary")
	if OS.get_environment("ORISON_TEST_TREAD")=="1":
		var music=demo.orchestra
		var trail=music.tread
		verify(not music.wet_weather("rainbow dust storm") and music.wet_weather("rainbow rain") and music.wet_weather("thunderstorm"),"sky labels keep dry and wet distinct")
		verify(music.road.struck==-1,"camera alone leaves keys silent")
		print("TEST TREAD weather ",music.weather," damp ",trail.damp)
		verify(await walk_mark(street,Vector2(8.,22.)),"reach street centre")
		street.player.global_rotation.y+=PI
		street.player.camera.rotation.x=-.87
		await shot("road-trail")
		street.player.camera.rotation.x=0.
		verify(await walk_mark(street,Vector2(8.,25.62),.14),"mount pavement")
		verify(await walk_mark(street,Vector2(12.,25.62),.14),"play pavement on foot")
		verify(music.road.struck>=0,"pavement note")
		verify(trail.prints.size()==12 and trail.damp==5,"rain collects on shoes")
		street.player.global_rotation.y+=PI
		street.player.camera.rotation.x=-.84
		await shot("tread")
		await create_timer(.29).timeout
		var cursor=trail.next
		await create_timer(.66).timeout
		verify(cursor==trail.next,"stationary shoes")
		street.player.camera.rotation.x=0.
		verify(await walk_mark(street,Vector2(12.,22.)),"leave pavement")
	# Approach the arch on foot twice. Check that returning to the pavement
	# preserves the same floor, its pre-show state and the stair entrance.
	var arch: Vector3 = street.gateway
	print("SHOWCASE GATEWAY ",arch)
	var prior_mask: int = street.player.camera.cull_mask
	var venue: Node
	for trip in 2:
		if trip == 0:
			verify(await walk_mark(street,Vector2(arch.x,22.)), "walk to arcade frontage")
		street.player.camera.rotation = Vector3.ZERO
		street.player.global_rotation.y = street.bar.global_rotation.y + PI
		await shot("arch"+str(trip))
		if trip == 0:
			Input.action_press("move_forward")
			var limit := Time.get_ticks_msec()+5000
			while street.phase == 3 and Time.get_ticks_msec()<limit:
				await physics_frame
			Input.action_release("move_forward")
		else:
			verify(await walk_mark(street,Vector2(arch.x,arch.z-1.65)), "approach arch again")
			await key(KEY_E)
		await create_timer(.6).timeout
		if not is_instance_valid(demo.bar_scene) or demo.bar_scene.post.encore == null:
			print("SHOWCASE GATE FAILED ",street.bar.to_local(street.player.global_position))
			await shot("gate-failed")
			quit(3)
			return
		if trip == 0: venue = demo.bar_scene
		verify(venue == demo.bar_scene and venue.post.before_show, "street opens same arcade before show "+str(trip))
		await shot("from-street"+str(trip))
		palms("from-street"+str(trip),false)
		if trip == 0:
			if OS.get_environment("ORISON_TEST_TREAD")=="1":
				var trail=demo.orchestra.tread
				Input.action_press("move_forward")
				for frame in 40:
					await physics_frame
					if trail.damp<=1:break
				Input.action_release("move_forward")
				street.player.global_rotation.y+=PI
				street.player.camera.rotation.x=-.95
				await shot("wet-entry")
				verify(trail.damp<5 and trail.damp>0,"water follows into hall")
				var sole=trail.prints[(trail.next+trail.prints.size()-1)%trail.prints.size()]
				print("SHELTER last strength ",sole[3]," remaining ",trail.damp)
				verify(not sole[4] and not sole[1].visible and sole[3]<=.61,"no new water under arch")
				Input.action_press("move_back")
				for frame in 72:
					await physics_frame
					if trail.damp==0:break
				Input.action_release("move_back")
				verify(trail.damp==0,"shoes dry inside")
				await shot("last-print")
				await create_timer(4.2).timeout
				verify(trail.prints.all(func(item):return not item[0].visible),"prints evaporate")
				street.player.camera.rotation.x=0.
			await through(street.player,-venue.post.encore.global_basis.z,func(): return street.phase==3,"walk-out-of-arcade")
		else:
			await key(KEY_Q)
		await create_timer(.6).timeout
		verify(street.phase==3 and demo.bar_scene==null and street.player.is_physics_processing() and street.player.camera.cull_mask==prior_mask and not venue.post.active,"return to street "+str(trip))
		await shot("outside"+str(trip))
		palms("outside"+str(trip),false)
	verify(await walk_mark(street,Vector2(arch.x,21.)), "leave arcade frontage")
	var marks := [Vector2(5.14, 21.0), Vector2(5.14, 28.08), Vector2(5.14, 30.7), Vector2(5.14, 33.8)]
	for mark: Vector2 in marks:
		if not await walk_mark(street, mark):
			verify(false, "walk the frontage and stair to " + str(mark))
			break
		if is_instance_valid(street) and (is_equal_approx(mark.y, 28.08) or is_equal_approx(mark.y, 30.7)):
			verify(street.player.camera.get_cull_mask_value(19)==(mark.y<29. and (prior_mask & (1<<18))!=0),"stair cover "+str(mark.y))
			var aim := Vector3(5.78,.7,29.55) if is_equal_approx(mark.y, 28.08) else Vector3(5.45,-2.4,34.95)
			demo.player.camera.look_at(street.bar.to_global(aim),Vector3.UP)
			await shot("printed-bills" if is_equal_approx(mark.y, 28.08) else "delivery-crates")
			demo.player.camera.look_at(street.bar.to_global(Vector3(4.32,1.05,31.16)),Vector3.UP)
			await shot("stair-bills" if is_equal_approx(mark.y,28.08) else "stair-past")
			demo.player.camera.rotation = Vector3.ZERO
	if is_instance_valid(street):
		verify(street._near_leaf(), "arrive at red leaf on foot")
		if not street._near_leaf():
			quit(3)
			return
	await through(street.player, -street.bar.global_basis.x, func(): return street.phase != 3, "walk-into-bar")
	demo = current_scene
	if not demo.bar_scene:
		print("SHOWCASE CHECK bar failed at ", street.player.global_position, " door ",street.door.global_position)
		quit(3)
		return
	var bar = demo.bar_scene
	verify(not street.player.camera.get_cull_mask_value(19),"sheltered on bar entry")
	await shot("bar")
	demo.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	verify(demo.pause_card.visible and paused, "bar focus loss pauses")
	if demo.pause_card.visible: await key(KEY_ESCAPE)
	var end := Time.get_ticks_msec()+45000
	while (not bar.post or not bar.post.can_start_song()) and Time.get_ticks_msec()<end:
		await process_frame
	verify(bar.post!=null and bar.post.can_start_song(),"free walk before show")
	var expected_path := folder.path_join("expected.json")
	if not FileAccess.file_exists(expected_path): expected_path = "res://showcase/programme.json"
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string(expected_path))
	verify(expected is Dictionary and calendar.calendar(expected,Time.get_date_dict_from_system())==demo.programme,"complete bill after restart")
	verify(bar.selection().to_upper()==announced,"stage agrees with street")
	await shot("before-show")
	var exit_vector: Vector3 = street.bar.to_global(bar.post.threshold) - street.player.global_position
	if not await through(street.player, exit_vector, func(): return street.phase == 3, "walk-out-of-bar"):
		quit(3)
		return
	await shot("stairs-out")
	verify(not street.player.camera.get_cull_mask_value(19),"under shelter leaving bar")
	if OS.get_environment("ORISON_TEST_TREAD")=="1":
		verify("Up the steps" in street.hint.text,"exit points toward street")
	for point in [Vector2(5.14,26.5),Vector2(5.14,22.),Vector2(arch.x,22.)]:
		if not await walk_mark(street,point):
			await shot("failed-stairs")
			quit(3)
			return
	verify(street.player.camera.cull_mask==prior_mask,"open pavement restored")
	if not await through(street.player, street.bar.global_basis.z, func(): return street.phase != 3, "walk-into-arcade"):
		quit(3)
		return
	verify(bar.post.encore!=null and demo.bar_scene==bar,"bar to arcade")
	await shot("arcade")
	await through(street.player,bar.post.encore.global_basis.z,func(): return bar.post.encore==null,"walk-through-hall-to-bar")
	verify(bar.post.can_start_song(),"arcade to bar before show")
	verify(not street.player.camera.get_cull_mask_value(19),"sheltered from hall into bar")
	var hashes := {}
	for filename in ["Orison.exe","Orison.pck","Hushbreakers.pck"]:
		var digest := FileAccess.get_sha256(OS.get_executable_path().get_base_dir().path_join(filename))
		verify(digest.length()==64,"read "+filename)
		hashes[filename] = digest
	var f:=FileAccess.open(folder+"/runtime_contract.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema_version":2,"kind":"runtime_contract","selector":"v2",
		"production_runtime":true,"suite":"VantryRoute","scope":"Packaged V3. Base bill walks from spawn, alternate bill jumps at the rail. Walking exits and return trips below.",
		"source":{"calendar":demo.programme.month,"bill":demo.programme,"player_sha256":hashes,"expected_sha256":FileAccess.get_sha256(expected_path),"frontage":FileAccess.get_sha256("res://showcase/frontage.gd"),"street":FileAccess.get_sha256("res://showcase/street.gd")},
		"checks":checks,"status":"PASS" if not failures else "FAIL"},"  "))
	f.close()
	quit(failures)
