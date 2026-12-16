extends "v4_walk.gd"
## Play a real-time first evening with no seeks, no hard cuts and no other profiles.
const RATE = 12
var samples = []
var fired = {}
var camera
var clock
var frames = 0
var sequences = []
var film


func key(code):
	var e = InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)


func at(mark, sec, code):
	if film.beat == mark and film.t >= sec and not fired.has([mark, sec]):
		fired[[mark, sec]] = true
		key(code)


func perform():
	at("car", 5.5, KEY_E)
	at("mirror", 10., KEY_RIGHT)
	at("mirror", 13., KEY_RIGHT)
	at("mirror", 16., KEY_RIGHT)
	at("mirror", 18., KEY_RIGHT)
	at("mirror", 20., KEY_UP)
	at("mirror", 23., KEY_Q)
	at("mirror", 26., KEY_E)
	at("company", 10.7, KEY_E)
	at("work", 3.5, KEY_E)
	at("home", 4.5, KEY_E)
	at("improvement", 5., KEY_E)
	for k in [2., 2.25, 3.25, 4.]:
		at("freedom", k, KEY_E)
	at("portrait", 9., KEY_LEFT)
	at("portrait", 18., KEY_E)
	at("revisions", 5., KEY_E)
	at("collection", 9., KEY_E)
	at("phone", 3.4, KEY_E)
	at("roof", 10., KEY_E)


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 290):
		quit(3)
		return
	film = demo.negative
	await create_timer(.6).timeout
	verify(film.fresh, "isolated first run")
	var tap = AudioEffectRecord.new()
	tap.format = AudioStreamWAV.FORMAT_16_BITS
	var fx = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, tap)
	camera = FileAccess.open(folder + "/picture.mjpeg", FileAccess.WRITE)
	tap.set_recording_active(true)
	clock = Time.get_ticks_msec()
	key(KEY_1)
	var done = -1.
	while true:
		await RenderingServer.frame_post_draw
		var sec = (Time.get_ticks_msec() - clock) / 1000.
		if sec >= 300. or (done >= 0. and sec - done > 2.):
			break
		if frames > sec * RATE:
			continue
		var plane = root.get_texture().get_image()
		var wh = plane.get_size()
		var crop = minf(wh.x / 16., wh.y / 9.)
		var bounds = Vector2i(int(16 * crop), int(9 * crop))
		plane = plane.get_region(Rect2i((wh - bounds) / 2, bounds))
		plane.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
		var buf = plane.save_jpg_to_buffer(.92)
		while frames <= sec * RATE:
			camera.store_buffer(buf)
			frames += 1
		if film.visible:
			if film.beat not in sequences:
				sequences.append(film.beat)
				samples.append({"scene": film.beat, "second": sec})
				print("REALTIME ", film.beat, " ", sec)
			if film.beat == "roof" and film.t < 1. and film.sound.delivered.size() != 13:
				print("VOICE COUNT ", film.sound.delivered)
			perform()
		elif sec > .75 and done < 0.:
			done = sec
	camera.close()
	tap.set_recording_active(false)
	var wav = tap.get_recording()
	AudioServer.remove_bus_effect(0, fx)
	verify(
		wav and wav.get_length() > 198. and wav.save_to_wav(folder + "/mix.wav") == OK,
		"full local audio"
	)
	verify(
		sequences.size() == 12 and done > 200. and done < 260.,
		"all twelve scenes without seeking or skipping"
	)
	verify(
		not film.visible and demo.district() == "roof" and demo.player.is_physics_processing(),
		"returned to live roof"
	)
	verify(
		film.print_data.size() == 5 and film.print_data[1] == -1 and film.print_data[3],
		"framing and wave kept"
	)
	verify(
		demo.personal == 0 and demo.table.state.chapter == 0, "Mina and private evening untouched"
	)
	print(
		"REALTIME end fps ",
		frames,
		" audio ",
		wav.get_length(),
		" clock ",
		(Time.get_ticks_msec() - clock) / 1000.
	)
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_negative_run",
				"scope":
				"Packaged solo opening at normal speed with keyboard, capture and in-game mix",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"samples": samples,
				"frames": frames,
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()
	quit(failures)
