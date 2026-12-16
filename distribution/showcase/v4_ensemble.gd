extends "v4_club.gd"


## One packaged city plus independent miniature stages for the other seats.
class Connection:
	extends "res://showcase/v4/club.gd"
	var index

	func household_key_path():
		return "user://ensemble_%d.key" % index


class Stage:
	extends Node3D
	var street_scene
	var player = Node3D.new()
	var eye = Camera3D.new()
	var stand = load("res://showcase/v4/bandstand.gd").new()
	var book = {"outfit": [0, 0, 0, 0, 0]}
	var bill = {"signal_time": 0., "cues": {"pinned": false}}
	var preview_clock = {"position_minutes": 1140.}
	var orchestra
	var place = "roof"

	func district():
		return place

	func start(city, i, base, code):
		orchestra = city
		add_child(player)
		player.add_child(eye)
		eye.position.y = 1.55
		eye.make_current()
		var sun = DirectionalLight3D.new()
		add_child(sun)
		sun.rotation_degrees = Vector3(-48, 30, 0)
		player.global_position = (
			base * Vector3(((i - 1) % 5 - 2) * 1.65, 0, -4.2 - floorf((i - 1) / 5.) * 1.65)
		)
		player.look_at(base.origin)
		book.outfit = [i, i % 8, i % 7, i % 6, (i + 2) % 6]
		add_child(stand)
		stand.dedicated = true
		var j = Connection.new()
		stand.jam = j
		j.index = i
		for voice in 4:
			for note in 8:
				var audio = stand.Pit.make(stand, voice, note)
				audio.bus = "Music"
				stand.instruments.append(audio)
		return j.connect_club("127.0.0.1", code) == OK

	func _process(dt):
		if stand.jam.net:
			stand.update(self, dt, false)

	func _exit_tree():
		stand.jam.stop()


var stages = []
var stands = []
var intervals = {}


## Keep capture, logging and setup outside the monotonic interval samples.
## The camera-off section is a diagnostic only. Each club socket, actor,
## pose, note and district stays active, then all 16 views draw again.
func measure(tag, seconds):
	await create_timer(.45).timeout
	var count = stands.size()
	var music = []
	for stand in stands:
		music.append(stand.played)
	var us = []
	var draws = []
	var vertices = []
	await process_frame
	var first = Time.get_ticks_usec()
	var prior = first
	while prior - first < seconds * 1000000.:
		await process_frame
		var t = Time.get_ticks_usec()
		us.append(t - prior)
		prior = t
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		vertices.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var playing = 0
	for i in count:
		if stands[i].played > music[i]:
			playing += 1
	verify(full(count) and playing == count, "all seats active " + tag)
	intervals[tag] = {
		"dt_us": us,
		"draws": draws,
		"primitives": vertices,
		"elapsed_us": prior - first,
		"rosters": count,
		"playing": playing,
		"root_size": str(root.size),
		"camera": str(root.get_camera_3d().global_transform),
		"minute": demo.preview_clock.position_minutes,
		"fps_cap": Engine.max_fps,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT))
	}
	var line = us.duplicate()
	line.sort()
	print(
		"TIMED ",
		tag,
		" frames ",
		us.size(),
		" median us ",
		line[line.size() >> 1],
		" draws ",
		draws[0],
		" nodes ",
		intervals[tag].nodes
	)


func full(n):
	for b in stands:
		if b.jam.count != n or b.actors.size() != n - 1:
			return false
	return true


func tags(b):
	var count = 0
	for actor in b.actors.values():
		if actor.get_node("PlayerTag").visible:
			count += 1
	return count


func group(n):
	var code = FileAccess.get_file_as_string(folder + "/invite")
	var base = demo.player.global_transform
	for i in range(stands.size(), n):
		var screen = SubViewport.new()
		screen.size = Vector2i(320, 180)
		screen.own_world_3d = true
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(screen)
		var stage = Stage.new()
		screen.add_child(stage)
		stages.append(stage)
		stands.append(stage.stand)
		verify(stage.start(demo.orchestra, i, base, code), "dial %d" % i)
		await process_frame
	verify(await until(func(): return full(n), 18.), "all %d see every other player" % n)
	if failures:
		for b in stands:
			print("SEAT ", [b.jam.seat, b.jam.count, b.actors.size(), b.jam.message])
		return
	var music = []
	var seats = {}
	for b in stands:
		seats[b.jam.seat] = true
		b.jam.instrument = b.jam.seat % 4
		b.jam.pattern = 1 << (b.jam.seat % 8)
		b.jam.dancing = true
		music.append(b.played)
	verify(seats.size() == n, "distinct households %d" % n)
	await create_timer(3.).timeout
	for i in n:
		var b = stands[i]
		var seen = 0
		for id in b.actors:
			if b.actors[id].is_visible_in_tree() and b.jam.roster[id][6]:
				seen += 1
		verify(seen == n - 1 and b.played > music[i], "dance and music %d seat %d" % [n, i])
	verify(tags(demo.stand) == 0, "quiet frame %d" % n)
	await measure("band%d" % n, 4.)
	if n == 16:
		for stage in stages:
			stage.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED
		await measure("city_only", 3.)
		for stage in stages:
			stage.get_viewport().render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await measure("return16", 4.)
	await shot("band%d" % n)
	if n == 16:
		for voice in [0, 2, 3, 1]:
			demo.stand.jam.instrument = voice
			await create_timer(.65).timeout
			var part = demo.gloves.jam_part
			verify(part.visible and part.voice == voice, "player instrument %d" % voice)
			await shot("instrument%d" % voice)
	for s in stages:
		s.bill.signal_time = 10.
	await create_timer(.75).timeout
	print("WAVE TAGS ", tags(demo.stand))
	verify(tags(demo.stand) in [1, 2, 3], "limit simultaneous greetings %d" % n)
	for b in stands:
		verify(tags(b) <= 3, "labels bounded %d seat %d" % [n, b.jam.seat])
	demo.stand.selected = stages.back().stand.jam.seat
	await process_frame
	await process_frame
	verify(
		demo.stand.actors[demo.stand.selected].get_node("PlayerTag").visible,
		"picked player stays visible %d" % n
	)
	await shot("wave%d" % n)
	var sheet = Image.create(1280, 720, false, Image.FORMAT_RGB8)
	for i in stages.size():
		var frame = stages[i].get_viewport().get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(frame, Rect2i(0, 0, 320, 180), Vector2i(i % 4 * 320, floori(i / 4.) * 180))
		stages[i].bill.signal_time = 0.
	sheet.save_jpg(folder + "/stages%d.jpg" % n, .93)
	var guest = stages.back()
	var seat = guest.stand.jam.seat
	demo.stand.selected = seat
	demo.stand.toggle_mute()
	await process_frame
	await process_frame
	verify(not demo.stand.actors.has(seat) and stands[1].actors.has(seat), "private mute %d" % n)
	demo.stand.toggle_mute()
	demo.stand.selected = 0
	guest.place = "street"
	verify(
		await until(
			func(): return guest.stand.actors.is_empty() and not stands[1].actors.has(seat), 5.
		),
		"separate district %d" % n
	)
	guest.place = "roof"
	verify(await until(func(): return full(n), 8.), "rejoin %d" % n)


func duet():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	stands.append(demo.stand)
	await group(8)
	if not failures:
		await group(16)
	for s in stages:
		s.stand.jam.stop()
		s.get_viewport().queue_free()
	verify(
		await until(func(): return demo.stand.jam.count == 1 and demo.stand.actors.is_empty(), 7.),
		"solo again"
	)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_ensemble",
		"scope": "One full city, 15 small stages, one renderer, separate sockets.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"intervals": intervals,
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
