extends "v4_walk.gd"
## Staged approaches, real wardrobe, walk-on, concert and service change.
## The extra eye shares the live stage. It never writes the actors or steals
## the player camera, and has no CanvasLayers for titles or first-person UI.
const TRIO = ["adela_voss", "stacy", "lily"]
const BONES = ["Head", "Hips", "LeftHand", "RightHand"]
const SONG = "pull_up_a_chair"
var bar
var proof: SubViewport
var lens: Camera3D
var marks = {}
var originals = {}
var travel = {}
var evidence = []
var struck = false
var plucked = false
var brushed = false


func run():
	create_timer(460.).timeout.connect(_abort)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 260.), "bill opens")
	if not failures:
		await press(KEY_1)
		demo._finish_roof(false)
		await create_timer(8.).timeout
		demo.street_scene.house.next_practice = 99999.
		await enter_stage()
	if not failures:
		bar = demo.bar_scene
		await first_booking()
	_release_eye()
	_save_checks()
	quit(failures)


func _abort():
	verify(false, "rehearsal time budget")
	_save_checks()
	quit(4)


func enter_stage():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var road = demo.street_scene
	await place(road.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		road._enter()
	verify(await until(func(): return (demo.district() == "bar" and demo.bar_scene
		and demo.bar_scene.post.can_start_song()), 10.), "admitted to the floor")


func first_booking():
	demo.select_performance(SONG)
	verify(bar.show_id == SONG and bar.post.can_start_song(), "Pull Up a Chair selected")
	_install_eye()
	for id in TRIO:
		var actor = bar.actors[id]
		originals[id] = actor.get_instance_id()
		actor.skeleton.skeleton_updated.connect(_sample.bind(id, actor.skeleton))
	verify(await until(func(): return marks.size() == 3, 6.), "final skin transforms sampled")
	if marks.size() != 3:
		return
	for id in TRIO:
		dress(id, "house", false)
		var wing = bar.actors[id].global_basis * Vector3(.24, .12, 1.44)
		if id == "lily":
			wing = bar.room.global_basis * Vector3(-.5, .1, -.81)
		if id == "stacy":
			wing = bar.room.global_basis * Vector3(.14, .21, -.96)
		await portrait(id, "arrival", wing, true)
	await press(KEY_F)
	verify(await until(func(): return bar.director.current, 5.), "F cues the walk-on")
	await shot("walk-on")
	verify(await until(func(): return bar.act == bar.Act.LIVE, 58.), "transfer to live music")
	if bar.act != bar.Act.LIVE:
		return
	var transport = bar.session._transport
	verify(transport._player.playing and transport._running and bar.post.on_stage,
		"stage and music running")
	await live_shots(transport)
	await return_to_work(transport)


func _install_eye():
	proof = SubViewport.new()
	proof.name = "DressFitting"
	proof.size = Vector2i(1200, 1440)
	proof.render_target_update_mode = SubViewport.UPDATE_DISABLED
	proof.world_3d = demo.player.get_world_3d()
	root.add_child(proof)
	lens = Camera3D.new()
	proof.add_child(lens)
	lens.current = true
	lens.near = .035
	lens.far = 100.
	lens.cull_mask = bar.director.cull_mask
	lens.set_cull_mask_value(19, false)


func _release_eye():
	if is_instance_valid(proof):
		proof.queue_free()
	if is_instance_valid(bar):
		for id in TRIO:
			var rig = bar.actors[id].skeleton
			var note = _sample.bind(id, rig)
			if rig.skeleton_updated.is_connected(note):
				rig.skeleton_updated.disconnect(note)


func _sample(id, rig):
	# Called after stage contacts and skirt modifiers, before bone restoration.
	var at = {}
	for bone in BONES:
		var n = rig.find_bone(bone)
		if n == -1:
			return
		at[bone] = rig.global_transform * rig.get_bone_global_pose(n).origin
	marks[id] = at
	if bar.act != bar.Act.LIVE:
		return
	if not travel.has(id):
		travel[id] = {"first": at, "max_m": 0.}
		_save_pose(id, rig)
	var entry = travel[id]
	for hand in ["LeftHand", "RightHand"]:
		entry.max_m = maxf(entry.max_m, entry.first[hand].distance_to(at[hand]))
	match id:
		"adela_voss":
			for key in bar.instruments.hands.values():
				struck = struck or key.depth > .05
		"stacy":
			var pair = bar.session._contacts.brushes
			brushed = brushed or pair.Left.is_visible_in_tree() and pair.Right.is_visible_in_tree()
		"lily":
			for wire in bar.instruments.wires:
				plucked = plucked or absf(wire.offset) > .00001


func dress(id, phase, sitting):
	var actor = bar.actors[id]
	var tag = id + " " + phase
	var gown = actor.get_node_or_null("Midnight")
	verify(actor.get_instance_id() == originals[id] and "p_top" in actor.worn_parts(),
		tag + " stage wardrobe on the same performer")
	verify(is_instance_valid(gown) and gown.is_visible_in_tree(), tag + " dress visible")
	if not gown:
		return
	var active = ["Bodice", "Pumps", "Seated" if sitting else "Skirt"]
	for name in active:
		var panel = gown.get_node_or_null(name)
		verify(panel is MeshInstance3D and panel.is_visible_in_tree()
			and panel.mesh and panel.mesh.get_surface_count() > 0, tag + " " + name)
		if panel is MeshInstance3D and panel.mesh:
			verify(panel.get_node_or_null(panel.skeleton) == actor.skeleton,
				tag + " " + name + " follows original skeleton")
	var retired = gown.get_node_or_null("Skirt" if sitting else "Seated")
	verify(retired is MeshInstance3D and not retired.is_visible_in_tree(), tag + " one hemline")


func _save_pose(id, rig):
	var ref = rig.get_node("p_top_seated_DressSkirt").skin
	var poses = {}
	for i in ref.get_bind_count():
		var joint = ref.get_bind_name(i)
		var index = rig.find_bone(joint) if joint else ref.get_bind_bone(i)
		var tx = rig.get_bone_global_pose(index) * ref.get_bind_pose(i)
		poses[str(rig.get_bone_name(index))] = [
			Array(PackedFloat32Array([tx.basis.x.x, tx.basis.y.x, tx.basis.z.x, tx.origin.x])),
			Array(PackedFloat32Array([tx.basis.x.y, tx.basis.y.y, tx.basis.z.y, tx.origin.y])),
			Array(PackedFloat32Array([tx.basis.x.z, tx.basis.y.z, tx.basis.z.z, tx.origin.z])),
			[0., 0., 0., 1.]
		]
	var file = FileAccess.open(folder + "/" + id + "_pose.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(poses))
	file.close()


func portrait(id, label, offset, long_shot = false):
	var at = marks[id]
	var target = at.Head.lerp(at.Hips, .5)
	var span = 1.20
	if long_shot:
		var foot = bar.actors[id].global_position
		target = at.Head.lerp(foot, .44)
		span = absf(at.Head.y - foot.y) + .51
	lens.global_position = target + offset
	lens.look_at(target)
	lens.fov = rad_to_deg(2. * atan(span * .5 / offset.length()))
	lens.environment = demo.player.camera.environment
	lens.reset_physics_interpolation()
	var tag = id + "-" + label
	proof.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var frame = proof.get_texture().get_image()
	verify(frame and frame.get_size() == proof.size
		and frame.save_jpg(folder + "/" + tag + ".jpg", .96) == OK, tag + " portrait")
	verify(lens.is_position_in_frustum(at.Head) and lens.is_position_in_frustum(at.Hips),
		tag + " frames face to waist")
	var t = bar.director.score_time if bar.act == bar.Act.LIVE else -1.
	evidence.append({"shot": tag, "seconds": t, "target": str(bar.room.to_local(target)),
		"camera": str(bar.room.to_local(lens.global_position)), "fov": lens.fov})
	print("FITTING ", evidence.back())


func live_shots(transport):
	await create_timer(.38).timeout
	await shot("director-house")
	for id in TRIO:
		dress(id, "performing", id != "lily")
	# Room-local eye offsets, aiming between the actual posed head and hips.
	# Sample both sides of the upright and the two seated players at work.
	var cuts = [
		[1.23, "lily", "pluck", Vector3(.84, .18, -1.34)],
		[2.18, "adela_voss", "keys", Vector3(.56, .20, -1.32)],
		[3.06, "lily", "neck", Vector3(-1.15, .26, -.78)],
		[4.12, "lily", "standing", Vector3(1.1, .35, -1.69)],
		[6.15, "stacy", "brushes", Vector3(.62, .48, -1.27)],
		[7.60, "adela_voss", "profile", Vector3(.04, .19, -1.30)],
		[8.52, "adela_voss", "seam", Vector3(1.02, .16, -.50)],
		[10.1, "stacy", "snare", Vector3(1.15, .18, -.43)],
		[12.7, "stacy", "sweep", Vector3(-.92, .31, -.65)],
		[13.5, "stacy", "seat", Vector3(.94, .06, -.15)],
		[14.5, "adela_voss", "pedals", Vector3(.26, .05, -1.84)]
	]
	for cut in cuts:
		if not await until(func(): return transport._seconds >= cut[0], 6.):
			verify(false, "live score advances to " + cut[2])
			return
		var full = cut[2] in ["standing", "seat", "pedals"]
		await portrait(cut[1], cut[2], bar.room.global_basis * cut[3], full)
	for id in TRIO:
		verify(travel.has(id) and travel[id].max_m > .008, id + " hands move in contact pose")
		dress(id, "floor verse", id != "lily")
	verify(struck and plucked and brushed, "piano press, bass deflection and both brushes")
	verify(bar.act == bar.Act.LIVE and bar.director.score_time > 12.,
		"production transport and camera still playing")


func return_to_work(transport):
	# Seek only the test profile's recording. Its normal finished signal
	# owns credits, costume change and release of the stage pose.
	transport._player.seek(transport.score.duration - 4.8)
	verify(await until(func(): return bar.director.score_time > 177., 4.), "seek to bow")
	await shot("director-bow")
	verify(await until(func(): return bar.act == bar.Act.CREDITS and bar.whole_song_heard,
		10.), "audio completion leads to credits")
	if bar.act != bar.Act.CREDITS:
		return
	await create_timer(.6).timeout
	bar.explore_button.pressed.emit()
	var duty = bar.post.stacy_bar
	verify(await until(func(): return duty.behind_counter(), 8.), "Stacy back at work")
	var stacy = bar.actors.stacy
	var old = stacy.get_node_or_null("Midnight")
	verify("work_top" in stacy.worn_parts() and "p_top" not in stacy.worn_parts()
		and (not old or not old.is_visible_in_tree()), "work uniform only")
	await create_timer(.35).timeout
	await portrait("stacy", "counter", bar.room.global_basis * Vector3(.25, .15, 1.52))
	demo.return_to_street(true)
	await create_timer(.45).timeout
	demo.select_performance(SONG)
	await enter_stage()
	verify(demo.bar_scene == bar and not duty.at_counter and not bar.whole_song_heard,
		"street rebooking restores the same trio")
	for id in TRIO:
		dress(id, "rebooked", false)
	await portrait("stacy", "rebooked", stacy.global_basis * Vector3(-.3, .2, 1.5), true)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var distances = {}
	for id in travel:
		distances[id] = travel[id].max_m
	var sources = {"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")}
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_dress_show",
		"scope": "Staged bar entry. F walk-on, live portraits, audio seek to bow and rebooking.",
		"source": sources, "camera": evidence, "hand_metres": distances, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
