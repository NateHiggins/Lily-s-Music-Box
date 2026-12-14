extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# ORISON_NIGHT_SONG selects either original bill. Stage the approach and
# use the real show clock. ORISON_CHECK_VEIL=1 seeks both sides of the
# first listener cut instead of testing the natural ending.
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

func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	var id = OS.get_environment("ORISON_NIGHT_SONG")
	if id.is_empty():id="pull_up_a_chair"
	demo._finish_roof(false)
	await create_timer(5.6).timeout
	var street = demo.street_scene
	var door = street.door
	var knob = door.get_node("HingedLeaf").to_global(Vector3(door.lock_x(),1.19,0))
	var mark=street.bar.to_local(knob)
	var jamb=street.bar.to_local(door.global_position)
	print("NIGHT DOOR ",mark,jamb)
	stage(street.bar,Vector3(4.94,jamb.y+.05,mark.z),mark)
	await create_timer(.64).timeout
	print("NIGHT PUSH ",street.bar.to_local(demo.player.global_position),demo.gloves.gesture)
	await key(KEY_E)
	await shot("push")
	verify(demo.gloves.gesture=="door","reaches red door")
	if not await until(func(): return demo.bar_scene!=null,3.):quit(9);return
	await create_timer(1.25).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post: quit(4);return
	var p=demo.player
	for step in 12:
		if bar.show_id==id: break
		await key(KEY_T)
	verify(bar.show_id==id and bar.post.can_start_song(),"selected "+id)
	if bar.show_id!=id:quit(5);return
	var audience=bar.audience_motion
	var homes={}
	for who in demo.world.visiting_patrons:
		homes[who]=demo.world.resident_routes[who].actor.global_transform
	verify(homes.size()==5,"all five seated at start")
	await key(KEY_F)
	if not await until(func():return bar.act==bar.Act.LIVE,65):quit(6);return
	var show=bar.director
	var t=bar.session._transport
	var storm=bar.storm_set
	verify(storm==show.storm and storm==(bar.show_id=="waiting_for_the_cloudburst"),"headline selection")
	verify(is_equal_approx(show.duration,t._player.stream.get_length()) or abs(show.duration-t._player.stream.get_length())<.02,"track duration")
	verify(not storm or not demo.borrowed_sky.is_empty(),"borrow storm")
	if OS.get_environment("ORISON_CHECK_VEIL")=="1":
		await check_veil(show,t)
		return
	var history=[]
	var awake=[]
	var last=-1
	var lock=p.camera.global_transform
	var deadline=Time.get_ticks_msec()+255000
	var moved=false
	var lead=false
	var hits=false
	var had_control=false
	while is_instance_valid(t) and not bar.whole_song_heard and Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(t) or bar.act==bar.Act.CREDITS: break
		if bar.act!=bar.Act.LIVE or show.mark<0: continue
		var idx=show.mark
		var time=t._seconds
		if not awake.has(idx) and time-float(show.cuts[idx][0])>.32:
			awake.append(idx)
			print("LIGHT ",show.cuts[idx][1]," ",show.stage_rims.size()," ",demo.manager.current.get("thunderstorm"))
		if idx!=last:
			var shot_name=show.cuts[idx][1]
			if show.walking:
				verify(p.camera.current and bar.post.active,"listener "+str(idx))
				if last>=0:
					verify(p.camera.global_position.distance_to(lock.origin)<.08 and p.camera.global_basis.z.dot(lock.basis.z)>.999,"eye preserved "+str(idx))
				had_control=true
			else:
				verify(show.current and not bar.post.active,"directed "+shot_name)
				lock=p.camera.global_transform
			history.append({"i":idx,"shot":shot_name,"time":time,"camera":str(root.get_camera_3d().global_transform),"vfov":root.get_camera_3d().fov})
			last=idx
			if shot_name=="floor" and not moved:
				await shot("first-floor")
				var before=p.global_position
				Input.action_press("move_left")
				await create_timer(.27).timeout
				Input.action_release("move_left")
				moved=p.global_position.distance_to(before)>.03
				await shot("left-step")
				Input.action_press("move_right")
				await create_timer(.55).timeout
				Input.action_release("move_right")
				await shot("right-step")
			await create_timer(.49).timeout
			await shot("live-%02d-%s" % [idx,shot_name])
		if not bar.actors.adela_voss.face.get("_mouth").is_empty(): lead=true
		for hand in bar.instruments.hands.values():
			if hand.depth>.3: hits=true
	verify(had_control and moved,"floor travel")
	verify(lead,"lead mouth active")
	verify(hits,"piano keys moved")
	verify(history.size()==show.cuts.size(),"saw all shots")
	verify(bar.whole_song_heard and demo.borrowed_sky.is_empty(),"end and sky restoration")
	if bar.whole_song_heard:
		await until(func():return demo.gloves.gesture=="bravo",1.)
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
			var left=midpalm(gloves.arms[0])
			var q=midpalm(gloves.arms[1])
			var gap=left.distance_to(q)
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
				for bone in [arm._fingers[1],arm._fingers[3],arm._fingers[5]]:
					var tip=rig.global_transform*rig.get_bone_global_pose(bone)*Vector3(0,.041,0)
					margin=minf(margin,gloves.camera.unproject_position(tip).y/gloves.view.size.y-bottom)
		print("APPLAUSE ",near," ",far," contacts ",cycles," clearance ",margin)
		verify(near<.065 and near>.043 and far>.18 and cycles>=3,"palms close and reopen")
		verify(margin>0.,"clear of buttons")
		await shot("applause")
		if is_instance_valid(bar.explore_button): bar.explore_button.pressed.emit()
		await create_timer(2.4).timeout
		for who in homes:
			if not audience.rows.has(who):
				verify(false,who+" present")
				continue
			var guest=audience.rows[who]
			verify(not guest.has("home") and guest.layer.rise==0. and guest.actor._loop_seated() and guest.actor.global_position.distance_to(homes[who].origin)<.03,who+" seated after complete show")
		var shift=bar.post.stacy_bar
		var rap=bar.room.to_local(shift.rap_point())
		stage(bar.room,Vector3(rap.x,-2.76,rap.z+1.16),rap)
		await create_timer(.75).timeout
		aim(bar.room,rap)
		await create_timer(.23).timeout
		await shot("counter")
		print("NIGHT STACY ",bar.room.to_local(p.global_position),rap,shift.aim_target(),shift.behind_counter())
		var dialog=demo.world.conversations.dialogue
		await key(KEY_E)
		verify(shift.is_open() and not dialog.attention_active(),"reserved without a reply")
		await key(KEY_ESCAPE)
		await create_timer(.53).timeout
		verify(not shift.is_open() and not dialog.attention_active() and p.is_physics_processing() and not paused,"cancel before answer")
		await key(KEY_E)
		await process_frame
		await shot("rap")
		verify(shift.is_open() and not dialog.attention_active() and shift.last_rap_sounded,"sound and gesture before panel")
		verify(demo.gloves.gesture=="rap" and demo.gloves.visible,"knock reaches counter")
		var closest=1.
		var g=demo.gloves
		var limit=Time.get_ticks_msec()+1100
		while shift.rap_age<.36 and Time.get_ticks_msec()<limit:
			await RenderingServer.frame_post_draw
			if g.gesture=="rap":
				var palm=g.camera.unproject_position(g.arms[1].palm_position())/Vector2(g.view.size)
				var at=p.camera.unproject_position(shift.rap_point())/root.get_visible_rect().size
				if palm.distance_to(at)<closest:
					closest=palm.distance_to(at)
					capture("rap-contact")
		print("RAP distance ",closest," sound ",shift.last_rap_sounded)
		verify(closest<.065,"knock lands at brass")
		await create_timer(.54).timeout
		await shot("answer")
		verify(shift.is_open() and dialog.attention_active() and not demo.gloves.visible,"dialogue takes over")
		await key(KEY_ESCAPE)
		await create_timer(.56).timeout
		verify(not shift.is_open() and demo.gloves.visible and p.is_physics_processing(),"leave Stacy and walk")
	var file=FileAccess.open(folder+"/concert.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"cuts":history},"  "))
	file.close()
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

func capture(label: String) -> void:
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)

func midpalm(arm) -> Vector3:
	var rig=arm.skeleton
	return rig.global_transform*rig.get_bone_global_pose(arm._hand)*(Vector3.UP*arm.PALM_FROM_WRIST)

func check_veil(show,t):
	var g=demo.gloves
	var first=-1
	for i in show.cuts.size():
		if show.cuts[i][1]=="floor":
			first=i
			break
	if first<1:quit(7);return
	var music=t._player
	var start=float(show.cuts[first][0])
	var finish=float(show.cuts[first+1][0])
	for edge in [start,finish]:
		music.seek(edge-.74)
		var samples=0
		var issue=0.
		var dark=1.
		var full=0.
		var outside=false
		var stamp="in" if edge==start else "out"
		var stop=Time.get_ticks_msec()+5500
		var saved=false
		while Time.get_ticks_msec()<stop:
			await RenderingServer.frame_post_draw
			var sec=t._seconds-edge
			if absf(sec)>.6:continue
			if show.walking:
				var alpha=1.-show.veil.modulate.a if show.veil.visible else 1.
				var value=g.overlay.self_modulate.a
				issue=maxf(issue,absf(value-alpha))
				issue=maxf(issue,absf(g.prop.self_modulate.a-alpha))
				dark=minf(dark,value)
				full=maxf(full,value)
				if value<.45 and not saved:
					saved=true
					capture(stamp+"-dim")
				if value>.99 and full==value and samples==0:capture(stamp+"-visible")
				samples+=1
			elif not g.visible:outside=true
			if sec>.47:break
		print("VEIL ",stamp," frames ",samples," min ",dark," max ",full," error ",issue," cut ",outside)
		verify(samples>=3 and dark<.5 and full>.98 and issue<.02 and outside,"matched "+stamp)
	await key(KEY_ESCAPE)
	await create_timer(.16).timeout
	if paused:demo.pause_card.skip_button.pressed.emit()
	await create_timer(.62).timeout
	verify(g.visible and g.overlay.self_modulate.a==1.,"hands recover after show")
	quit(failures)
