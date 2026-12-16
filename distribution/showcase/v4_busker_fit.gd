extends "v4_walk.gd"
## One rendered V4 client plus one ENet neighbour. The second camera shares
## the actual roof, but no player CanvasLayers or local invitation text.
const Jam = preload("res://showcase/v4/plaza.gd")
const VOICES = ["bell", "bass", "clarinet", "brushes"]
const LOOK = [4, 4, 2, 0, 0]
const PATTERN = 85
var peer = Jam.new()
var point = []
var player_part
var soloist
var portrait: SubViewport
var lens: Camera3D
var pictures = []


func _process(delta):
	if peer.net:
		peer.step(delta, point, LOOK, 0.)
	return false


func run():
	create_timer(440.).timeout.connect(_expired)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 350.), "playbill opens")
	if not failures:
		# The entire normal instrument viewport stays visible. Omit the
		# invitation overlay from all review images, even on a pinned guide.
		var opacity = demo.bill.modulate.a
		demo.bill.modulate.a = 0.
		await press(KEY_4)
		await _jam()
		demo.bill.modulate.a = opacity
	peer.stop()
	if portrait:
		portrait.queue_free()
	_save_checks()
	quit(1 if failures else 0)


func _expired():
	peer.stop()
	verify(false, "busker timeout")
	_save_checks()
	quit(4)


func _jam():
	var stand = demo.stand
	var host = stand.jam
	verify(host.net and host.hosting and host.seat == 1 and not demo.table.mode, "4 hosts jam")
	if not host.net:
		return
	var base = demo.player.global_transform
	point = ["roof", base * Vector3(1.92, 0., -2.65), base.basis.get_euler().y + PI, false]
	verify(peer.start(false, "127.0.0.1", host.code) == OK, "scripted jam client starts")
	var joined = await until(func(): return peer.seat == 2 and stand.actors.has(2), 8.)
	verify(joined, "neighbour takes second seat on the roof")
	if not joined:
		return
	soloist = stand.actors[2]
	player_part = demo.gloves.jam_part
	verify(not player_part.visible and not soloist.playing, "no instrument without notes")
	_mount_eye()
	peer.pattern = PATTERN
	for k in [KEY_1, KEY_3, KEY_5, KEY_7]:
		await press(k)
	verify(host.pattern == PATTERN, "keyboard enters four alternate beats")
	for bank in 4:
		if bank:
			await press(KEY_9)
		peer.instrument = bank
		var ready = await until(func(): return _together(bank), 4.)
		verify(ready, VOICES[bank] + " voice and score on both sides")
		if ready:
			await _pair(bank)
	verify(pictures.size() == 8, "four pairs of attacks and recoveries")
	await _release(host)
	peer.stop()
	verify(await until(func(): return stand.actors.is_empty(), 4.), "departed player removed")
	await press(KEY_F4)
	await press(KEY_1)
	verify(not host.net and demo.table.mode == 1 and not player_part.visible, "back to solo")


func _together(bank):
	var remote = peer.roster.get(1, [])
	return (
		remote.size() == 9 and remote[8] == bank and remote[5] == PATTERN
		and player_part.is_visible_in_tree() and player_part.entry == 1.
		and player_part.voice == bank and player_part.mask == PATTERN
		and soloist.playing and soloist.voice == bank and soloist.mask == PATTERN
		and soloist.rig.is_visible_in_tree()
	)


func _release(host):
	point[3] = true
	await press(KEY_F6)
	var loose = await until(func(): return (
		not soloist.rig.visible and not player_part.visible and peer.roster.has(1)
		and peer.roster[1][3] and not soloist.playing
	), .95)
	verify(loose and host.pattern == PATTERN, "waving frees both sets of hands without erasing")
	point[3] = false
	verify(await until(func(): return _together(3), 4.), "brushes return after both waves")
	peer.pattern = 0
	await press(KEY_0)
	verify(await until(func(): return (
		not host.pattern and not player_part.visible and not soloist.rig.visible
		and peer.roster.has(1) and not peer.roster[1][5]
	), 2.), "zero clears the part on both sides")
	await press(KEY_9)
	verify(host.instrument == 0 and not player_part.visible, "silent wrap to bell")
	await press(KEY_1)
	verify(await until(func(): return (
		player_part.visible and player_part.entry == 1. and player_part.voice == 0
		and not soloist.rig.visible and peer.roster.has(1) and peer.roster[1][5] == 1
	), 2.), "first note brings only the player instrument back")
	await press(KEY_0)


func _mount_eye():
	portrait = SubViewport.new()
	portrait.name = "NeighbourFit"
	portrait.size = Vector2i(1200, 1280)
	portrait.render_target_update_mode = SubViewport.UPDATE_DISABLED
	portrait.world_3d = demo.player.get_world_3d()
	root.add_child(portrait)
	lens = Camera3D.new()
	portrait.add_child(lens)
	lens.current = true
	lens.near = .035
	lens.far = demo.player.camera.far
	lens.cull_mask = demo.player.camera.cull_mask
	lens.environment = demo.player.camera.environment


func _pair(bank):
	# Actor faces +Z. Work around the fingerboard, then lift over the snare
	# rim. Keep the camera still between contact and recovery.
	var torso = soloist.actor.torso
	var target = torso.to_global(Vector3(.04 if bank == 0 else 0., .20, .17))
	var side = [.84, -.86, .94, .63][bank]
	var rise = .74 if bank == 3 else .15
	lens.global_position = target + soloist.global_basis * Vector3(side, rise, 1.52)
	lens.look_at(target)
	lens.fov = rad_to_deg(2. * atan(.79 / lens.global_position.distance_to(target)))
	lens.reset_physics_interpolation()
	portrait.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	var before = demo.stand.played
	for label in ["hit", "rest"]:
		var done = false
		var limit = Time.get_ticks_msec() + 4200
		while Time.get_ticks_msec() < limit:
			await RenderingServer.frame_post_draw
			if not _together(bank):
				continue
			# Every other eighth note sounds. Sample real rendered poses,
			# never move the music clock or instrument to get a photograph.
			var phase = fposmod(player_part.pulse_at, 2.)
			if label == "hit":
				if phase > .075 or demo.stand.played <= before:
					continue
			elif phase < 1.02 or phase > 1.47:
				continue
			var stem = VOICES[bank] + "-" + label
			var first = _photo(root, "player-" + stem)
			var third = _photo(portrait, "neighbour-" + stem)
			verify(first and third, stem + " both images saved")
			pictures.append({
				"stem": stem, "host_step": player_part.pulse_at, "guest_step": soloist.pulse_at,
				"host_camera": str(demo.player.camera.global_position),
				"observer": str(lens.global_position), "target": str(target), "fov": lens.fov,
				"played": demo.stand.played, "skin": _skin(bank)
			})
			print("BUSKER ", stem, " phase ", phase, " peer ", fposmod(soloist.pulse_at, 2.))
			done = true
			break
		verify(done, VOICES[bank] + " " + label + " in beat window")
	portrait.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _skin(bank):
	# Preserve the rendered pose relative to each grip for the offline skin
	# audit. In particular, the two brush handles rotate independently.
	var result = []
	for i in 2:
		if not player_part.uses(i):
			continue
		var rig = demo.gloves.arms[i].skeleton
		var item = player_part.tools[i] if bank == 3 else player_part.rig
		var local = item.global_transform.affine_inverse() * rig.global_transform
		var bones = {}
		for k in rig.get_bone_count():
			var tr = local * rig.get_bone_global_pose(k)
			bones[str(rig.get_bone_name(k))] = [
				[tr.basis.x.x, tr.basis.y.x, tr.basis.z.x, tr.origin.x],
				[tr.basis.x.y, tr.basis.y.y, tr.basis.z.y, tr.origin.y],
				[tr.basis.x.z, tr.basis.y.z, tr.basis.z.z, tr.origin.z],
				[0., 0., 0., 1.]
			]
		var hand = {"side": i, "bones": bones, "scale": item.global_basis.x.length()}
		if bank == 1:
			var strings = []
			for j in 8:
				var segment = player_part.strings[0].get_instance_transform(j)
				var end = segment.origin + segment.basis.y
				strings.append([[segment.origin.x, segment.origin.y, segment.origin.z],
					[end.x, end.y, end.z]])
			hand.strings = strings
		if bank == 2:
			hand.key_depth = []
			for j in 3:
				hand.key_depth.append(player_part.keys[3 * i + j].position.z + .0035)
		result.append(hand)
	return result


func _photo(viewport, label):
	var image = viewport.get_texture().get_image()
	if not image or image.is_empty():
		return false
	if image.get_width() > 1920:
		var height = roundi(1920. * image.get_height() / image.get_width())
		image.resize(1920, height, Image.INTERPOLATE_LANCZOS)
	return image.save_jpg(folder + "/" + label + ".jpg", .97) == OK


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var sources = {"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")}
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_busker_fit", "source": sources,
		"scope": "One rendered jam host and one scripted ENet loopback guest. " +
			"Attack and recovery images are for visual review.",
		"pictures": pictures, "checks": checks, "status": "FAIL" if failures else "PASS"
	}, "  "))
	receipt.close()
