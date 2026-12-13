extends Node3D

const Midway := preload("res://showcase/lily_midway.gd")
const Programme := preload("res://showcase/programme.gd")
var failures := 0
var checks := []
var folder := OS.get_environment("ORISON_SHOWCASE_QA")

func check(ok: bool, why: String) -> void:
	checks.append({"claim":why,"passed":ok})
	if not ok:
		failures += 1
		push_error(why)

func _ready() -> void:
	var bill: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Programme.BASE))
	bill.machines = [{"game":"lily","id":"lily_midway","title":"Lily's Midway","rounds":[3],"bay":"east"}]
	check(Programme.valid(bill),"bill")
	check(not Programme._rounds("lily",[2]),"invalid tickets")
	var miss := Midway.Track.new(3,1927)
	for tick in 240: miss.step()
	check(miss.tickets==2 and miss.obstacles[0].compression==1.,"one contact per collapsing drum")
	var course := Midway.Track.new(1,1927)
	var seen := {}
	for tick in 24000:
		for item in course.obstacles:
			seen[item.kind] = true
			if item.kind==Midway.Track.PAIR and course.distance+item.x<4199.:
				check(false,"pair before belt acceleration")
				get_tree().quit(1)
				return
			var lead: float = (item.x-Midway.Track.RUNNER)/course.speed
			if lead>.41 and lead<=.42: course.jump()
		course.step()
	check(seen.size()==3 and course.speed==420. and course.cleared>120 and course.notes>=course.cleared and course.tickets==1,"full-speed route")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/station.glb"),"",state)!=OK:
		get_tree().quit(1)
		return
	var station := doc.generate_scene(state)
	var box := Node3D.new()
	add_child(box)
	var glass: MeshInstance3D
	for part in station.find_children("Moth_*","MeshInstance3D",true,false):
		part.owner = null
		part.reparent(box,false)
		if str(part.name).begins_with("Moth_Screen_"): glass = part
	station.free()
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 38.
	camera.position = Vector3(0,1.277,1.25)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-24,-15,0)
	var board := Midway.new()
	if folder.is_empty(): folder = "user://"
	board.record_path = folder.path_join("midway-%d.cfg"%Time.get_ticks_usec())
	board.install(self,glass,bill.machines[0])
	check(board.art.size()==18 and board.bell.stream!=null and board.pedal.stream!=null,"cast and sound")
	for frame in 45: board.exhibit(1./12.)
	check(board.track.notes>0 and not board.bell.playing and not FileAccess.file_exists(board.record_path),"silent exhibition")
	for fps in [24,30,60,90,120,144]:
		board.begin()
		board.set_process(false)
		for i in fps: board._process(1./fps)
		check(absf(board.track.distance-245.)<3.,"one second %d fps"%fps)
	board.best = 0
	board.reset(true)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	board.handle(key,Vector2.ZERO)
	board.set_process(false)
	for tick in 182: board._process(Midway.Track.STEP)
	board.handle(key,Vector2.ZERO)
	for tick in 50: board._process(Midway.Track.STEP)
	check(board.track.height>135. and board.track.notes==1,"jump and collect")
	var directory := OS.get_environment("SHOT_DIR")
	if directory!="":
		DirAccess.make_dir_recursive_absolute(directory)
		board.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 5: await RenderingServer.frame_post_draw
		check(board.view.get_texture().get_image().save_png(directory.path_join("plate.png"))==OK,"plate")
		check(get_viewport().get_texture().get_image().save_png(directory.path_join("glass.png"))==OK,"glass")
	check(board.bell.playing or board.chime>0.,"chime")
	for tick in 1400: board._process(Midway.Track.STEP)
	check(board.phase==Midway.BELL and board.track.tickets==0,"end credit")
	var final_score := board.track.score()
	board.best = 0
	board.read_record()
	check(board.best==final_score,"record from disk")
	check(board.bow>=.54,"curtain call")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	board.handle(pad,Vector2.ZERO)
	check(board.phase==Midway.PLAY and board.track.score()==0,"retry")
	board.reset(false)
	check(not board.is_processing() and board.phase==Midway.CARD,"release")
	var f := FileAccess.open(folder.path_join("runtime_contract.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"kind":"runtime_contract","schema_version":2,"selector":"v2","suite":"LilyMidway","production_runtime":true,"checks":checks,"status":"PASS" if failures==0 else "FAIL","sha256":FileAccess.get_sha256("res://showcase/lily_midway.gd")},"  "))
	f.close()
	print("LilyMidwayTest: ",failures," failures; ",course.cleared," cleared")
	get_tree().quit(1 if failures else 0)
