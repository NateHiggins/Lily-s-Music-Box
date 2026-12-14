extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0
var alternate := false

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
	demo._roof_menu(true)
	await create_timer(.4).timeout
	await shot("menu")
	for b in demo._roof_panel.find_children("*","Button",true,false):
		if b.text.begins_with("Visit Vantry"):
			b.grab_focus()
			await key(KEY_ENTER)
			break
	await create_timer(.9).timeout
	if not demo.bar_scene or not demo.bar_scene.post or not demo.bar_scene.post.encore:
		print("NO ARCADE")
		quit(4)
		return
	var bar=demo.bar_scene
	var arc=bar.post.encore
	var p=bar.player
	var c=arc.counter
	var j=bar.post.jukebox
	verify(bar.post.darts.trivia.players[1].name==demo.programme.patrons[0].get_slice("_",0).capitalize(),"visiting host")
	var rules=load("res://showcase/programme.gd")
	verify(rules.valid(demo.programme),"valid bill")
	var broken=demo.programme.duplicate(true)
	broken.records[0]=broken.records[1]
	verify(not rules.valid(broken),"reject duplicate")
	verify(arc.MARKS.size()==7+demo.programme.machines.size(),"machine count")
	verify(c.tracks==j.tracks and c.tracks==demo.programme.records,"shared edition "+demo.programme.edition)
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://showcase/record_shelf.json")):
		verify(j.cabinet._jukebox_catalog.has(id) and load(j.cabinet._jukebox_catalog[id].path) is AudioStream,"pack "+id)
	c._play_record(7)
	c.music.seek(c.music.stream.get_length()-.25)
	await create_timer(.8).timeout
	verify(c.current==0 and c.music.playing,"counter wraps")
	# Reenter the original cabinets after the guest plates are installed.
	for i in [0,1,3,4,5,6]:
		var mark=arc.MARKS[i]
		p.global_position=arc.to_global(Vector3(14,.02,mark.z))
		p.global_basis=arc.global_basis*Basis(Vector3.UP,PI*.5 if mark.x<14 else -PI*.5)
		p.camera.rotation.x=-.11
		await create_timer(.2).timeout
		await key(KEY_E)
		verify(c.mode==i,"original cabinet "+str(i))
		if i==3:
			await create_timer(.5).timeout
			verify(c.hush.shell!=null and c.hush_panel.material_override.get_shader_parameter("picture")==c.hush.view.get_texture(),"organ glass shows interactive match")
			var sightline_ok = not arc.walkers.is_empty()
			var start_age = arc.age
			var closest = INF
			for step_idx in 280:
				arc._passers(.1)
				for passer in arc.walkers:
					var relative = arc.counter.signal_boxes[i].to_local(passer.global_position)
					if absf(relative.x)<.85 and relative.z<1.95:
						sightline_ok=false
					if absf(relative.x)<closest:
						closest=absf(relative.x)
			verify(sightline_ok and closest<.1,"organ sightline through full 28 second promenade")
			arc.age=start_age
			arc._passers(0.)
			await shot("organ")
			await key(KEY_E)
			verify(c.mode<0 and c.hush_panel.material_override.get_shader_parameter("picture")==c.idle_picture,"organ resumes attract")
			continue
		if i==1:
			await key(KEY_DOWN)
			await create_timer(.15).timeout
			verify(c.pick==1,"advance radiogram selector")
			await shot("radiogram")
			await key(KEY_ESCAPE)
			continue
		await key(KEY_ENTER)
		await key(KEY_UP)
		if i==0: verify(c.running,"Wyrm Stack starts")
		else: verify(c.machines[i-4].phase==c.machines[i-4].PLAY,"penny machine starts "+str(i))
		await create_timer(.2).timeout
		await shot("house"+str(i))
		if i==4:
			for reel in 2:
				await key(KEY_E)
				await key(KEY_ENTER)
				await create_timer(.25).timeout
				verify(c.machines[0].choice==reel+1 and c.machines[0].phase==c.machines[0].PLAY,"Moth reel "+str(reel+1))
				await shot("moth"+str(reel))
		await key(KEY_ESCAPE)
		verify(c.mode<0,"return to promenade "+str(i))
	for i in range(7,arc.MARKS.size()):
		var mark=arc.MARKS[i]
		p.global_position=arc.to_global(Vector3(14,.02,mark.z))
		p.global_basis=arc.global_basis*Basis(Vector3.UP,PI*.5 if mark.x<14 else -PI*.5)
		p.camera.rotation.x=-.11
		await create_timer(.5).timeout
		await shot("floor"+str(i))
		if i==7:
			await create_timer(1.35).timeout
			await shot("promenade")
		await key(KEY_E)
		await create_timer(.35).timeout
		verify(c.mode==i,"cabinet "+str(i))
		var m=c.machines[i-4]
		var kind=demo.programme.machines[i-7].game
		if kind=="pinball":
			m.record_path=folder+"/table.cfg"
			m.best=0
			await shot("guest"+str(i))
			var pos=p.camera.unproject_position(m.target_point(Vector2(499,390)))
			await click(true,pos)
			var motion=InputEventMouseMotion.new()
			motion.position=p.camera.unproject_position(m.target_point(Vector2(499,435)))*Vector2(root.size)/root.get_visible_rect().size
			Input.parse_input_event(motion)
			await process_frame
			await process_frame
			verify(m.manual and m.charge>.5 and m.charge<.9,"draw spring on glass")
			await shot("spring")
			await click(false,pos)
			await create_timer(.19).timeout
			verify(not m.waiting and not m.waltz.playing and c.music.playing,"launch under counter record")
			await pad(JOY_BUTTON_START)
			var frozen=m.ball
			await process_frame
			verify(paused and m.ball==frozen,"pause ball")
			if paused: await key(KEY_ESCAPE)
			verify(not paused and c.mode==i,"resume")
			await key(KEY_A)
			await pad(JOY_BUTTON_RIGHT_SHOULDER)
			await shot("inplay")
			await until(func()->bool:return m.points>0 or m.waiting,6.)
			await shot("first-stamp")
			var score=m.best
			await key(KEY_ESCAPE)
			verify(c.mode<0 and not m.is_processing() and not m.waltz.playing,"leave table")
			c.music.stop()
			await key(KEY_E)
			m.best=0
			m.read_record()
			verify(score>0 and score==m.best and m.points==0 and m.balls==3,"reopen with record")
			await pad(JOY_BUTTON_A)
			verify(m.waltz.playing and not m.waiting,"controller serve and waltz")
			await shot("replay")
		else:
			if kind=="lily" and m.has_method("exhibit"):
				m.record_path=folder+"/table.cfg"
				m.best=0
				await shot("playbill")
			await key(KEY_ENTER)
			await shot("guest"+str(i))
			if kind=="lily":
				verify(m.phase==m.PLAY,"play midway")
				await until(func()->bool:return m.track.distance>=360.,3.)
				await key(KEY_SPACE)
				await create_timer(.37).timeout
				await shot("leap")
				verify(m.track.notes==1,"keyboard jump earns a note")
				if m.has_method("exhibit"):
					await until(func()->bool:return m.phase==m.BELL,12.)
					await create_timer(.6).timeout
					await shot("bow")
					verify(m.phase==m.BELL and not m.is_processing(),"last ticket bows and stops")
					var total=m.track.score()
					await pad(JOY_BUTTON_A)
					verify(m.phase==m.PLAY and m.track.score()<total,"gamepad replay")
					await pad(JOY_BUTTON_A)
					verify(m.track.airtime>0.,"gamepad jump")
					await pad(JOY_BUTTON_B)
					verify(c.mode<0 and not m.is_processing(),"release midway")
					await key(KEY_E)
					m.best=0
					m.read_record()
					verify(m.best==total and m.phase==m.READY,"midway record reload")
					await tap_plate(p,m,Vector2(360,220))
					await tap_plate(p,m,Vector2(350,200))
					verify(m.track.airtime>0.,"mouse replay and jump")
			else:
				if not m.track: await tap_plate(p,m,Vector2(323,212))
				else: await key(KEY_ENTER)
				verify(m.moves==1,"play "+str(i))
		await key(KEY_ESCAPE)
	await key(KEY_R)
	await create_timer(.6).timeout
	verify(bar.post.can_start_song(),"return")
	var chosen=bar.selection()
	await key(KEY_T)
	verify(chosen!=bar.selection(),"choose alternate show")
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(chosen==bar.selection(),"restore default show")
	if alternate: await key(KEY_T)
	var saved=p.global_transform
	var eye=p.camera.transform
	p.set_physics_process(false)
	var aim=j.aim_point()
	p.global_position+=aim+j.cabinet.global_basis.z*1.1+Vector3.UP*.38-p.camera.global_position
	p.camera.look_at(aim)
	await key(KEY_E)
	verify(j.is_open(),"aim at phonograph")
	if not j.is_open():
		# A forced panel can overlap another modal and leave the transport
		# waiting forever for a record that never received its input.
		quit(6)
		return
	await key(KEY_8)
	await create_timer(.4).timeout
	await shot("records")
	verify(j.current==7 and j.pickup.playing,"play 8")
	j.pickup.seek(j.pickup.stream.get_length()-.25)
	await create_timer(.9).timeout
	verify(j.current==0 and j.pickup.playing,"wrap to one")
	j._request(-1)
	await create_timer(.6).timeout
	verify(j.current==-1 and not j.pickup.playing,"stop")
	j._request(3)
	j._request(5)
	await key(KEY_ESCAPE)
	p.global_transform=saved
	p.camera.transform=eye
	await key(KEY_F)
	await create_timer(.65).timeout
	verify(not bar.post.before_show and j.current==-1 and not j.pickup.playing,"band overrides pending")
	var show=bar.director
	var t=bar.session._transport
	var storm=bar.storm_set
	verify(storm==show.storm and storm==(bar.show_id=="waiting_for_the_cloudburst"),"headline selection")
	verify(is_equal_approx(show.duration,t._player.stream.get_length()) or abs(show.duration-t._player.stream.get_length())<.02,"track duration")
	verify(not storm or not demo.borrowed_sky.is_empty(),"borrow storm")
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
				var before=p.global_position
				Input.action_press("move_left")
				await create_timer(.27).timeout
				Input.action_release("move_left")
				moved=p.global_position.distance_to(before)>.03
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
		await create_timer(.45).timeout
		await shot("credit")
		bar.explore_button.grab_focus()
		await key(KEY_ENTER)
		await key(KEY_Q)
		await create_timer(.5).timeout
		verify(bar.post.encore!=null,"back to arcade")
		await key(KEY_R)
		verify(bar.post.active and not bar.post.before_show,"post-show floor")
	var player_files := {}
	for filename in ["Orison.exe","Orison.pck","Hushbreakers.pck"]:
		var digest := FileAccess.get_sha256(OS.get_executable_path().get_base_dir().path_join(filename))
		verify(digest.length()==64,"read "+filename)
		player_files[filename]=digest
	var receipt=FileAccess.open(folder+"/runtime_contract.json",FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"schema_version":2,"kind":"runtime_contract","selector":"v2","production_runtime":true,"suite":"VantryHub","scope":"Packaged route with accelerated placement and audio seeks","checks":checks,"status":"PASS" if not failures else "FAIL","shots":history,"source":{"calendar":demo.programme.month,"player_sha256":player_files,"bill":demo.programme,"performance":bar.selection(),"table":FileAccess.get_sha256("res://showcase/paper_jam.gd"),"midway":FileAccess.get_sha256("res://showcase/lily_midway.gd"),"edit":FileAccess.get_sha256("res://showcase/live_set.gd"),"score":FileAccess.get_sha256("res://showcase/cloudburst.json"),"scripts":FileAccess.get_sha256("res://showcase/jukebox.gd")}},"  "))
	receipt.close()
	if not alternate and DirAccess.dir_exists_absolute(folder+"/alternate"):
		alternate=true
		folder+="/alternate"
		checks=[]
		reload_current_scene()
		await scene_changed
		run.call_deferred()
	else:
		quit(failures)

func pad(code):
	for down in [true,false]:
		var e=InputEventJoypadButton.new()
		e.button_index=code
		e.pressed=down
		Input.parse_input_event(e)
		await process_frame
func tap_plate(p,m,at):
	var pos=p.camera.unproject_position(m.target_point(at))
	await click(true,pos)
	await click(false,pos)

func click(on,at):
	var e=InputEventMouseButton.new()
	e.position=at*Vector2(root.size)/root.get_visible_rect().size
	e.global_position=e.position
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=on
	Input.parse_input_event(e)
	await process_frame
	await process_frame

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
