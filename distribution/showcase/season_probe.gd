extends SceneTree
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
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	await key(KEY_R)
	await create_timer(.5).timeout
	var calendar=load("res://showcase/programme.gd")
	var original=bar.show_id
	for i in 12:
		var bill=calendar.calendar(demo.programme,{"year":2027,"month":i+1})
		verify(calendar.valid(bill) and bill.performance==calendar.ORDER[i],"month "+str(i+1))
		await key(KEY_T)
		var id=bar.show_id
		var row=calendar.arrangement(id)
		if row.has("cuts"):
			var success=load("res://showcase/cloudburst.gd").arrange(bar.session,bar.director,id)
			verify(success and bar.director.cuts==row.cuts and bar.session._transport._player.stream.resource_path.ends_with(id+".ogg"),id)
			verify(bar.instruments.bell_keys.size()==13 and bar.instruments.registers_by_type.Jingle[0].visible==row.jingle,"hardware "+id)
			if id in ["glass_orchard","under_the_canopy"]:
				bar.director.make_current()
				for cut in row.cuts:
					if cut[1] in ["bells","jingle","reeds"]:
						bar.director.sample(cut[0]+.45)
						await shot(cut[1])
				bar.player.camera.make_current()
	verify(bar.show_id==original,"return to calendar")
	# Reset the rehearsal rig before a real-time show.
	bar._show_credits("",true)
	await create_timer(.7).timeout
	for _step in 12:
		if bar.show_id=="the_third_thread" or not bar.post.can_start_song(): break
		await key(KEY_T)
	verify(bar.show_id=="the_third_thread","September selected")
	await key(KEY_F)
	verify(await until(func():return bar.act==bar.Act.LIVE,50),"live")
	await shot("live")
	verify(await until(func():return bar.whole_song_heard,55),"full song")
	await shot("credits")
	var receipt=FileAccess.open(folder+"/runtime_contract.json",FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"schema_version":2,"kind":"runtime_contract","selector":"v2","production_runtime":true,"suite":"SeasonRehearsal","scope":"Calendar and score binding, selected frames and one live performance","source":{"bill":demo.programme,"pack":FileAccess.get_sha256(OS.get_executable_path().get_base_dir()+"/Orison.pck")},"checks":checks,"status":"PASS" if not failures else "FAIL"},"  "))
	receipt.close()
	quit(0 if not failures else 8)
func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
