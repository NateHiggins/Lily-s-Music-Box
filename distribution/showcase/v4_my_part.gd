extends SceneTree


class Room:
	extends Node
	var player
	var stand = load("res://showcase/v4/bandstand.gd").new()
	var bill = {"menu": false, "signal_time": 0.}
	var atelier = {"visible": false}


func _initialize():
	run.call_deferred()


func run():
	var folder = OS.get_environment("ORISON_SHOWCASE_QA")
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	var room = Room.new()
	root.add_child(room)
	room.add_child(room.stand)
	var gloves = load("res://showcase/gloves.gd").new()
	room.add_child(gloves)
	gloves.setup(room)
	gloves.set_process(false)
	gloves.set_physics_process(false)
	var city = {"parts": {}}
	if not load("res://showcase/ink_band.gd").load_castings(
		"res://showcase/ink_city.glb", city.parts
	):
		quit(2)
		return
	var part = load("res://showcase/v4/my_part.gd").new()
	part.mount(gloves, city)
	var jam = room.stand.jam
	jam.net = StreamPeerTCP.new()
	jam.seat = 1
	jam.pattern = 85
	jam.here = ["roof"]
	gloves.gesture = "idle"
	var fails = 0
	for voice in 4:
		jam.instrument = voice
		for frame in 32:
			jam.clock = frame / 48.
			part.prepare(gloves, 1. / 48.)
			for i in 2:
				if part.uses(i):
					part.hold(gloves, gloves.arms[i], i, 1. / 48.)
				else:
					gloves._animate(i, 1. / 48., 0.)
			if not part.visible or part.voice != voice:
				fails += 1
			if frame in [19, 25]:
				await process_frame
				await RenderingServer.frame_post_draw
				var image = gloves.view.get_texture().get_image()
				image.resize(1000, int(1000. * image.get_height() / image.get_width()))
				image.save_png(folder + "/hand%d-%d.png" % [voice, frame])
	for gesture in [
		"lens",
		"read",
		"cabinet",
		"cue",
		"darts",
		"wind",
		"umbrella",
		"carpetbag",
		"fall",
		"tap",
		"push",
		"quart",
		"keepsake",
		"menu"
	]:
		gloves.gesture = gesture
		part.prepare(gloves, .016)
		if part.visible:
			fails += 1
	jam.net = null
	print("FIRST PERSON failures ", fails)
	quit(0 if fails == 0 else 1)
