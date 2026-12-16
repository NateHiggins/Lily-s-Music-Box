extends "v4_pose_match.gd"
## Reuse the live ink library, real tabletop show and audio. Compare a dancer
## following a different body to the same dancer solving every step alone.


class Stage:
	extends "res://showcase/ink_stage.gd"
	var bells = []

	func put(x, y, z, w, h, d, finish):
		box(self, x, y, z, w, h, d, ["Black", "Gold", "Pearl"][finish])


func performer(city, look, role):
	var p = Player.new()
	root.add_child(p)
	p.fit(city, role, look)
	return p


func fingerprint(p):
	var items = PackedStringArray()
	sleeves = 0
	invalid = false
	collect(p, items)
	if invalid or sleeves != 2 or items.size() < 12:
		return ""
	items.sort()
	return "\n".join(items).sha256_text()


func steps(city):
	var lead = performer(city, [1, 7, 2, 1, 3], 1)
	for index in FORMS.size():
		var look = [index, index % 8, index % 7, index % 6, index % 6]
		var solo = performer(city, look, index % 2)
		var together = performer(city, look, index % 2)
		# Vary phase, age and side. Include the wrap, a missed beat, wave
		# and walked exit so last frame's string bend cannot be left behind.
		for t in [0., 2.378, 5.418, 6.018, 6.06, 6.322, 8.41, 14.39, 15.99, 0.1, -1.]:
			var row = ["roof", Vector3.ZERO, PI, t == 6.06, look, 85, t >= 0., false, 1]
			lead.follow(DT, row, false, t)
			solo.play(row, t + 16.)
			together.play(row, t + 16.)
			solo.follow(DT, row, false, t)
			together.follow(DT, row, false, t, false, -1., lead)
			var alone = fingerprint(solo)
			verify(
				alone != "" and alone == fingerprint(together), "%s at %s" % [FORMS[index][0], t]
			)
		solo.free()
		together.free()
	lead.free()


func run():
	var camera = Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(-2.67, 1.86, .18)
	camera.make_current()
	camera.fov = 45.
	var sun = DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-27, -38, 0)
	var city = City.new()
	root.add_child(city)
	if not preload("res://showcase/ink_band.gd").load_castings(
		"res://showcase/ink_city.glb", city.parts
	):
		quit(2)
		return
	for tag in city.parts:
		for j in city.parts[tag].size():
			names[city.parts[tag][j]] = "%s.%d" % [tag, j]
	city.sleeve.height = 1.
	city.sleeve.material = city.parts.StemBlack[0].surface_get_material(0)
	names[city.sleeve] = "sleeve"
	steps(city)
	var host = Stage.new()
	root.add_child(host)
	host.conductor = city
	var dance = preload("res://showcase/ward_lindy.gd").new()
	dance.mount(host, host.put)
	verify(dance.pair.size() == 2 and not city.lindy_live, "stage prepared")
	dance.toggle()
	await create_timer(.35).timeout
	verify(dance.music.playing and city.lindy_live, "live record starts")
	var before = dance.music.get_playback_position()
	for index in FORMS.size():
		var guest = performer(city, [index, index % 8, index % 7, index % 6, index % 6], index % 2)
		guest.queue_free()
		await process_frame
		dance.animate(DT)
		host.tick(DT)
		verify(city.lindy_live and dance.music.playing, "removal %d keeps street mix" % index)
	await create_timer(.2).timeout
	dance.animate(DT)
	host.tick(DT)
	var after = dance.music.get_playback_position()
	verify(after > before and dance.clock > 0., "song advances during departures")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder + "/lindy.jpg", .93)
	dance.toggle()
	verify(not city.lindy_live and not dance.music.playing, "show stops on request")
	dance.toggle()
	verify(city.lindy_live and dance.music.playing, "show restarts")
	host.free()
	verify(not city.lindy_live, "actual stage releases street music")
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"kind": "runtime_contract",
		"schema_version": 2,
		"suite": "v4_floor_show",
		"selector": "v4",
		"production_runtime": false,
		"checks": checks,
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"scope":
		"Real Lindy stage and song, actor departures and deterministic shared steps in isolation.",
		"before": before,
		"after": after,
		"status": "FAIL" if failures else "PASS"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
	print("FLOOR SHOW ", checks.size(), " failures ", failures)
	quit(1 if failures else 0)
