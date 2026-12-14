extends SceneTree
## External Windows player probe. Use a separate profile and a fresh capture
## directory. The first two Moth victories are presentation fixtures only.
## The matching game, all three postal trays and the show exit take real input.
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
	demo._minute.value=1
	await create_timer(.25).timeout
	verify(demo._minute.get_line_edit().text=="01","minute")
	demo._begin_tour()
	await until(func():return demo._sky_index>=0,10)
	await create_timer(.7).timeout
	await shot("tour")
	demo._step_tour(1)
	await create_timer(3.1).timeout
	await shot("bright")
	await key(KEY_ESCAPE)
	await create_timer(.25).timeout
	await shot("guide")
	verify(demo._jump_beacon.visible or demo.world.adapter.root.to_local(demo.player.global_position).z<demo.FRONT_JUMP_ZONE_Z,"front waypoint")
	await key(KEY_ESCAPE)
	verify(demo._roof_panel.visible,"sky shortcut")
	for i in demo._stops.size():
		if demo._stops[i].get("id","")=="tornado":
			demo._view_weather(i)
			await until(func():return demo._sky_index==i and demo._travel_age<0 and not demo._travel_waiting,12)
			break
	await create_timer(.4).timeout
	await shot("twister")
	await key(KEY_ESCAPE)
	await create_timer(.25).timeout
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
	await create_timer(.5).timeout
	var arc_mask=arc.rain_layer
	await shot("arrival")
	verify(arc.house_bill.visible and not p.camera.get_cull_mask_value(19),"marquee and sheltered")
	for item in demo.programme.machines: verify(item.title in arc.house_bill.text,"advertised "+item.title)
	verify(bar.selection() in arc.house_bill.text,"show listed")
	for i in [7,8,0,5,6,4]:
		var mark=arc.MARKS[i]
		p.global_position=arc.to_global(Vector3(14,.03,mark.z))
		p.global_basis=arc.global_basis*Basis(Vector3.UP,PI*.5 if mark.x<14 else -PI*.5)
		p.camera.rotation.x=-.11
		await create_timer(.35).timeout
		await shot("approach%d"%i)
		await key(KEY_E)
		verify(c.mode==i,"open "+str(i))
		if c.mode!=i: quit(5); return
		await key(KEY_ENTER)
		await create_timer(.25).timeout
		await shot("game%d"%i)
		if i==6:
			var m=c.machines[2]
			for j in 3:
				if j>0: await key(KEY_ENTER)
				var g=m.game
				g.tray=g.letters.slice(0,8)
				m.queue_redraw()
				for k in 8:
					if k in [2,4] and j==0:
						await create_timer(.5).timeout
						await shot("letter%d"%k)
					m.dial=m.bins.find(g.current().answer)
					if j==2 or (j==0 and k==4): m.dial=(m.dial+1)%m.bins.size()
					await key(KEY_ENTER)
				await create_timer(.52).timeout
				verify(m.phase==m.BELL and g.at==8 and g.filed==[7,8,0][j],"score "+str(j))
				await shot("tray%d"%j)
		if i==4:
			var m=c.machines[0]
			for j in 3:
				if j>0:
					await key(KEY_E)
					await key(KEY_ENTER)
				if j==2:
					var g=m.game
					for id in 8:
						g.cursor=g.deck.find(id)
						await key(KEY_ENTER)
						if id in [0,1,4]:
							await create_timer(.25).timeout
							await shot("symbol%d"%id)
						g.cursor=g.deck.rfind(id)
						await key(KEY_ENTER)
				else:
					m.game.state=m.game.State.WON
				await create_timer(.5).timeout
				verify(m.phase==m.BELL,"art "+str(j))
				await shot("art%d"%j)
		await key(KEY_ESCAPE)
	await key(KEY_R)
	await create_timer(.6).timeout
	verify(p.camera.get_cull_mask_value(19)==arc_mask,"restore camera")
	await shot("bar")
	p.camera.look_at(bar.guest.global_position+Vector3.UP*1.42)
	await create_timer(.4).timeout
	verify(bar.guest.in_sight,"Akane reachable at entry")
	await shot("akane")
	var dart=bar.post.darts
	dart.play_akane()
	var mouse=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	dart.handle_overlay_input(mouse)
	await create_timer(.7).timeout
	var release=dart.mark
	mouse.pressed=false
	dart.handle_overlay_input(mouse)
	await create_timer(.45).timeout
	verify(dart.target==release and dart.darts[0].global_position.distance_to(dart._world(release))<.002,"dart at release")
	await shot("impact")
	dart.put_down()
	await create_timer(.35).timeout
	await key(KEY_F)
	await create_timer(.8).timeout
	await key(KEY_ESCAPE)
	verify(demo.pause_card.visible and demo.pause_card.curtain_button.visible,"pause during walk-on")
	demo.pause_card.curtain_button.pressed.emit()
	await create_timer(.55).timeout
	verify(bar.post.can_start_song() and bar.act==bar.Act.BEFORE_SHOW and not bar.whole_song_heard,"walk-on exit restores cue")
	await shot("walk-on-return")
	await key(KEY_F)
	await create_timer(2.).timeout
	await shot("title")
	verify(await until(func():return bar.act==bar.Act.LIVE,35),"band live")
	await create_timer(1.).timeout
	await shot("performance")
	await key(KEY_ESCAPE)
	await create_timer(.3).timeout
	await shot("pause")
	verify(demo.pause_card.skip_button.visible,"credits option preserved")
	verify(demo.pause_card.curtain_button.text=="Back to the bar","direct exit")
	demo.pause_card.curtain_button.pressed.emit()
	await create_timer(.6).timeout
	await shot("back")
	verify(bar.post.active and not paused and p.is_physics_processing() and p.camera.current and not bar.whole_song_heard,"walk again without false credit")
	verify(bar.post.can_start_song() and bar.act==bar.Act.BEFORE_SHOW,"live exit restores cue")
	await key(KEY_T)
	await key(KEY_F)
	verify(await until(func():return bar.act==bar.Act.LIVE,35),"other song starts after two interruptions")
	await shot("replay")
	var receipt=FileAccess.open(folder+"/runtime_contract.json",FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"schema_version":2,"kind":"runtime_contract","selector":"v2","production_runtime":true,"suite":"BlindRegression","scope":"Scripted placements, seeded trays and forced first two art end states","source":{"bill":demo.programme,"pack":FileAccess.get_sha256(OS.get_executable_path().get_base_dir()+"/Orison.pck")},"checks":checks,"status":"PASS" if not failures else "FAIL"},"  "))
	receipt.close()
	quit(0 if not failures else 8)
func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
