extends "v4_walk.gd"
const Jam = preload("res://showcase/v4/plaza.gd")
var band = []
var points = []


func _process(delta):
	for j in band.size():
		band[j].step(delta, points[j], [27 + j, 4, 2, j % 6, 0], 0.)
	return false


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await press(KEY_4)
	var stage = demo.stand
	var base = demo.player.global_transform
	print("VIEW ", root.size, " ", RenderingServer.get_video_adapter_name(), " ", Engine.max_fps)
	await sample("empty", 4.)
	for j in 15:
		var peer = Jam.new()
		var spot = base * Vector3((j % 5 - 2) * 1.28, 0, -3.8 - floorf(j / 5.) * 1.7)
		points.append(["roof", spot, base.basis.get_euler().y + PI, false])
		peer.start(false, "127.0.0.1", stage.jam.code)
		peer.pattern = 1 << (j % 8)
		peer.instrument = j % 4
		peer.dancing = true
		band.append(peer)
	await sample("joining", 3.)
	verify(stage.actors.size() == 15, "fifteen arrived")
	await sample("playing", 8.)
	await shot("crowd")
	for j in 15:
		points[j][0] = "street"
	await create_timer(1.).timeout
	verify(stage.actors.is_empty(), "rooftop clears")
	for j in 15:
		points[j][0] = "roof"
	await sample("returning", 3.)
	verify(stage.actors.size() == 15, "fifteen returned")
	await sample("reprise", 6.)
	await shot("reprise")
	for peer in band:
		peer.stop()
	band.clear()
	await press(KEY_F4)
	await press(KEY_1)
	_save_checks()
	quit(failures)


func sample(label, seconds):
	var start = Time.get_ticks_usec()
	var last = start
	var frames = []
	while last - start < seconds * 1e6:
		await process_frame
		var now = Time.get_ticks_usec()
		frames.append(
			[
				(now - last) * .001,
				demo.stand.actors.size(),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			]
		)
		last = now
	var f = FileAccess.open(folder + "/" + label + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(frames))
	f.close()
	print("SAMPLE ", label, " ", frames.size())
