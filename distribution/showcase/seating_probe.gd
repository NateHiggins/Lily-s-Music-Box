extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

## Run against the isolated showcase with ORISON_SHOWCASE_QA set.
## Stage the aisle views and seek two beats of the live recording to
## exercise both intermission exits while a guest is on the dance floor.
## Pause with Escape and invoke the actual menu callbacks.
func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	capture(label)

func capture(label: String) -> void:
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
	if "window" in folder:
		await key(KEY_F11)
		await create_timer(.42).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	await key(KEY_R)
	await create_timer(.5).timeout
	var region=demo.world.bar_region
	var player=demo.player
	var audience=bar.audience_motion
	var homes={}
	for who in demo.world.visiting_patrons:
		var a=demo.world.resident_routes[who].actor
		homes[who]=a.global_transform
		print("SEAT ",who," ",region.to_local(a.global_position))
		var route=demo.world.resident_routes[who]
		var place=route.graph.get_point_position(route._bar_route._approach_id)
		var dir=(place-a.global_position).normalized()
		if who=="lena_ortiz":
			dir=bar.post.banter._torso_facing(a)
			dir.y=0.
			dir=dir.normalized()
			place=a.global_position+dir*.85
		var head=bar.post.banter._head(a)
		stage(region,region.to_local(place+dir*.6)+Vector3.UP*.045,region.to_local(head)-Vector3.UP*.38)
		await create_timer(.51).timeout
		await shot("seat-"+who)
		aim(region,region.to_local(a.global_position)+Vector3.UP*.24)
		await create_timer(.2).timeout
		await shot("feet-"+who)
	await shot("aisle")
	var tray=bar.ink_band.get_node_or_null("LoungeService")
	var porcelain=region.get_node("RetainedBarGeometry/F01_OWN_SHOP_BAR_furnish_porcelain")
	var landing=region.global_transform.affine_inverse()*porcelain.global_transform
	var original
	for pair in bar.ink_band.room_meshes:
		if pair[0]==porcelain:original=pair[1]
	if not tray or not original:
		verify(false,"tray and original mesh available")
	else:
		var source=original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var moved=porcelain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var counts=[0,0]
		var low=[INF,INF]
		var high=[-INF,-INF]
		var drift=0.
		var unrelated=0
		for index in source.size():
			var old=landing*source[index]
			var at=landing*moved[index]
			var island=-1
			for i in 2:
				var base=Vector3(2.45,-2.19,32.1+1.1*i)
				if old.distance_to(base+Vector3.UP*.05)<.12:
					island=i
					counts[i]+=1
					var local=tray.transform.affine_inverse()*at
					var anchor=Vector3(0,.006,-.078 if i==0 else .078)
					# Both displacements must be measured in bar axes. The
					# service tray faces the aisle at a quarter turn.
					var delta_in_room=tray.transform.basis*(local-anchor)
					drift=maxf(drift,delta_in_room.distance_to(old-base))
					low[i]=minf(low[i],local.y)
					high[i]=maxf(high[i],local.y)
			if island<0 and at.distance_to(old)>.00001:unrelated+=1
		print("CUPS source ",counts," bottom ",low," top ",high," max drift ",drift," other changes ",unrelated)
		verify(counts[0]+counts[1]==492 and drift<.0001 and unrelated==0,"every original cup vertex moved rigidly")
		for i in 2:
			verify(absf(low[i]-.006)<.0001 and absf(high[i]-.106)<.0001,"cup seated "+str(i))
	stage(region,Vector3(2.57,-2.56,31.97),Vector3(3.32,-1.829,32.224))
	await create_timer(.46).timeout
	await shot("tea")
	# Exercise occupancy synchronously, without moving visitors out of
	# their seats for a rendered frame or advancing the audio clock.
	var band=bar.ink_band
	for saved in band.room_meshes:
		var batch=saved[0]
		if batch==porcelain:continue
		var kind="chrome" if batch.name.ends_with("chrome") else "vinyl_oxblood"
		var total=batch.mesh.surface_get_array_index_len(0) if batch.visible else 0
		for item in band.stools:
			var piece=item[0].get_node_or_null("Seat_"+kind)
			if piece and piece.is_visible_in_tree():
				total+=piece.mesh.surface_get_array_index_len(0)
		verify(total==saved[1].surface_get_array_index_len(0),"one visible copy of "+kind)
	var original_player=player.global_transform
	var test_guest=demo.world.resident_routes["cam_ortiz"].actor
	var original_test_guest=test_guest.global_transform
	var first=band.stools[0][0]
	var second=band.stools[1][0]
	player.global_position=first.global_position
	test_guest.global_position=second.global_position
	band._pose(.5,1.,0.,0.,0.,1.,0.,0.,1.,"dance")
	for slot in [0,1]:
		var item=band.stools[slot]
		verify(not item[1][0].visible and not item[1][1].visible and is_zero_approx(item[0].rotation.z) and is_equal_approx(item[0].position.y,-2.8),"occupied stool still "+str(slot))
	test_guest.global_transform=original_test_guest
	player.global_transform=original_player
	stage(region,Vector3(-1.7,-2.76,32.04),Vector3(-1.7,-2.38,30.85))
	await create_timer(.27).timeout
	band._pose(.5,1.,0.,0.,0.,1.,0.,0.,1.,"dance")
	for slot in band.stools.size():
		var item=band.stools[slot]
		verify(item[1][0].visible and item[1][1].visible and item[0].position.y>-2.79,"free stool steps "+str(slot))
	verify(first.rotation.z<-.4 and second.rotation.z>.4,"partners lean together")
	await shot("stools")
	band.rest()
	for item in band.stools:
		verify(not item[1][0].visible and is_zero_approx(item[0].rotation.z) and is_equal_approx(item[0].position.y,-2.8),"stool settles")
	await shot("stools-rest")
	var spare=region.destination.get_node("Navigation/main_aisle_c")
	stage(region,region.to_local(spare.global_position)+Vector3.UP*.045,Vector3(-1.7,-1.32,37.5))
	for pass_id in 2:
		for i in 12:
			if bar.show_id=="pull_up_a_chair":break
			await key(KEY_T)
		verify(bar.show_id=="pull_up_a_chair" and bar.post.can_start_song(),"set available "+str(pass_id))
		await key(KEY_F)
		if not await until(func():return bar.act==bar.Act.LIVE,65):
			verify(false,"live "+str(pass_id))
			await shot("fault"+str(pass_id))
			break
		verify(not demo.gloves.visible or bar.director.walking,"director frame clear")
		var music=bar.session._transport._player
		var who="cam_ortiz" if pass_id==0 else "peter_wren"
		var beat=11 if pass_id==0 else 27
		var row=audience.rows[who]
		music.seek(bar.session._feel.beats[beat])
		await create_timer(1.38).timeout
		verify(row.layer.rise>.9,who+" takes floor")
		print("DANCE ",who," ",row.layer.rise," position ",region.to_local(row.actor.global_position))
		await shot("song"+str(pass_id))
		await key(KEY_ESCAPE)
		await create_timer(.15).timeout
		verify(paused and demo.pause_card.visible,"intermission")
		await shot("pause"+str(pass_id))
		if not paused:break
		if pass_id==0:
			demo.pause_card._curtain_call()
		else:
			demo.pause_card.skip_button.pressed.emit()
			await until(func():return bar.act==bar.Act.CREDITS and demo.gloves.gesture=="bravo",3.)
			verify(bar.act==bar.Act.CREDITS and demo.gloves.gesture=="bravo","applause")
			var near=9.
			var far=0.
			var closed=false
			var opened=false
			var cycles=0
			var margin=2.
			var gloves=demo.gloves
			var stop=Time.get_ticks_msec()+5200
			while gloves.gesture=="bravo" and gloves.age<2.7 and Time.get_ticks_msec()<stop:
				await RenderingServer.frame_post_draw
				var p=midpalm(gloves.arms[0])
				var q=midpalm(gloves.arms[1])
				var gap=p.distance_to(q)
				if gloves.age>.32 and gloves.age<1.99:
					near=minf(near,gap)
					far=maxf(far,gap)
					if gap<.065 and not closed:
						closed=true
						cycles+=1
						if cycles==1:capture("contact")
					elif gap>.18:
						closed=false
						if not opened:
							opened=true
							capture("open")
				var bottom=bar.explore_button.get_global_rect().end.y/root.get_visible_rect().size.y
				for arm in gloves.arms:
					var rig=arm.skeleton
					for id in [arm._fingers[1],arm._fingers[3],arm._fingers[5]]:
						var tip=rig.global_transform*rig.get_bone_global_pose(id)*Vector3(0,.041,0)
						margin=minf(margin,gloves.camera.unproject_position(tip).y/gloves.view.size.y-bottom)
			print("APPLAUSE ",near," ",far," contacts ",cycles," clearance ",margin)
			verify(near<.065 and near>.043 and far>.18 and cycles>=3,"palms close and reopen")
			verify(margin>0.,"clear of buttons")
			await shot("applause")
			if is_instance_valid(bar.explore_button): bar.explore_button.pressed.emit()
		await create_timer(1.65).timeout
		for id in homes:
			if not audience.rows.has(id):
				verify(false,id+" present")
				continue
			var guest=audience.rows[id]
			verify(not guest.has("home") and guest.layer.rise==0. and guest.actor._loop_seated() and guest.actor.global_position.distance_to(homes[id].origin)<.03,id+" seated "+str(pass_id))
		verify(player.is_physics_processing() and player.camera.current and demo.gloves.visible and not paused,"hands and camera restored")
		stage(region,Vector3(2.02,-2.55,31.94),Vector3(3.39,-1.83,31.88))
		await create_timer(.5).timeout
		await shot("row"+str(pass_id))
		stage(region,region.to_local(spare.global_position)+Vector3.UP*.045,Vector3(-1.7,-1.32,37.5))
		await create_timer(.35).timeout
	var receipt := FileAccess.open(folder+"/seats.json",FileAccess.WRITE)
	if receipt:
		receipt.store_string(JSON.stringify(checks,"  "))
		receipt.close()
	quit(failures)
func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())

func stage(parent,at,target):
	demo.player.global_position=parent.to_global(at)
	demo.player.velocity=Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent,target)

func aim(parent,target):
	var body=demo.player
	var dir=parent.to_global(target)-body.camera.global_position
	body.global_rotation.y=atan2(-dir.x,-dir.z)
	body.camera.rotation=Vector3(atan2(dir.y,Vector2(dir.x,dir.z).length()),0,0)

func midpalm(arm) -> Vector3:
	var rig=arm.skeleton
	return rig.global_transform*rig.get_bone_global_pose(arm._hand)*(Vector3.UP*arm.PALM_FROM_WRIST)
