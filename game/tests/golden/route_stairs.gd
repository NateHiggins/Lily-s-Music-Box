extends "res://tests/golden/route_first_clue.gd"

func walk_second_clue() -> void:
	var loop: Node = world.temporal_loop
	if not _tea_check("the original filed tea order restores the 1D lead",
			loop.filed("order_slip") and "stairs" in loop.unlocked() and not loop.holds("nurse_note")
			and not loop.in_visit() and not player.noclip):
		return
	var price: int = loop.fare_cents("stairs")
	var deposit: int = maxi(0, price - loop.bank_cents())
	if deposit > 0 and not await _command("deposit %d" % deposit):
		return
	var bank: int = loop.bank_cents()
	if not _tea_check("the actual balance covers the earned lead", bank >= price):
		return
	if not await _command("jump %d" % (loop.unlocked().find("stairs") + 1)):
		return
	if not _tea_check("the typed JUMP pays the real July 20 fare",
			loop.visit_anchor() == "stairs" and loop.today() == "1929-07-20"
			and bank - loop.bank_cents() == price and loop.steps_done() == 0):
		return
	await _clear_reading()
	var hall: Array[Vector3] = [
		Vector3(-8.3,9.6,0), Vector3(-6.65,9.6,0),
		Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),Vector3(1.925,9.6,-3.4)]
	var stairs: Array[Vector3] = []
	for floor: float in [6.4, 3.2, 0.0]:
		stairs.append_array([Vector3(3.85,floor+3.2,-3.3),Vector3(3.975,floor+1.6,1.3),
				Vector3(1.925,floor+1.6,1.3),Vector3(1.925,floor,-3.4)])
	var ground: Array[Vector3] = [Vector3(4.96,0,-3.4),Vector3(4.96,0,0),
		Vector3(6.7,0,0),Vector3(8.85,0,0),Vector3(8.65,0,-3.25),Vector3(10.2,0,-3.25),
		Vector3(10.8,0,-2.65),Vector3(12.2,0,-2.5),Vector3(13.65,0,-1.68)]
	if not await _walk_all(hall + stairs + ground):
		return
	if not _tea_check("the ordinary stair and apartment passage register the 1D arrival",
			world.player_unit() == "1D" and await _until(func(): return loop.steps_done() == 1)):
		return
	var stage: Node = world.loop_stage
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	var flask: Node = stage.grips["1D_flask"]
	var watch: Node = stage.grips["1D_fob_watch"]
	var note: Node3D = stage.cards["nurse_note"]
	if not _tea_check("normal grip on the flask advances only its own step",
			await _lift_near(flask) and loop.steps_done() == 2 and not note.visible):
		return
	var bedside: Array[Vector3] = [Vector3(13.58,0,-1.95),Vector3(14.2,0,-3.5),Vector3(14.2,0,-4.9),
		Vector3(14.225,0,-6.775),Vector3(13.5,0,-8.85),Vector3(12.1,0,-8.85),Vector3(11.8,0,-8.9),
		Vector3(11.65,0,-9.05),Vector3(11.35,0,-9.25),Vector3(11.83,0,-9.72),Vector3(11.55,0,-9.88),
		Vector3(11.2,0,-9.9),Vector3(10.96,0,-9.94)]
	if not await _walk_all(bedside):
		return
	if not _tea_check("the watch grip reveals the nurse note", await _lift_near(watch) and loop.clue_ready() and note.visible):
		return
	if not _tea_check("ordinary pickup retains the nurse note", await _lift_near(note.get_meta("grip")) and loop.holds("nurse_note")):
		return
	bedside.reverse()
	ground.reverse()
	stairs.reverse()
	hall.reverse()
	if not await _walk_all(bedside.slice(1) + ground + stairs + hall.slice(0,5)):
		return
	if not await _command("home"):
		return
	if not _tea_check("HOME retains the first filing and the second real clue",
			not loop.in_visit() and loop.filed("order_slip") and loop.carried() == ["nurse_note"]):
		return
	await _clear_reading()
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var items: Dictionary = saved.get("temporal", {}).get("items", {})
	_tea_check("both clues are owned by the validated campaign save",
			items.get("order_slip", {}).get("placed", false)
			and items.get("nurse_note", {}).get("anchor", "") == "stairs"
			and not items.get("nurse_note", {}).get("pinned", false))


func _lift_near(grip: Node) -> bool:
	var targets: Array[Vector3] = [grip.part.global_position + Vector3.UP * .008]
	for shape: CollisionShape3D in grip.area.get_children():
		targets.append(shape.global_position)
	for point: Vector3 in targets:
		player.face_world_point(point)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if player._grab.find_target().get("owner") == grip:
			return await _move_grip(grip, point, grip.reach)
	return false


func _walk(local_target: Vector3, arrival_tolerance: float=.1) -> bool:
	if absf(world.adapter.root.to_local(player.global_position).y - local_target.y) < .5 and not (absf(local_target.x - 3.975) < .01 and absf(local_target.z - 1.3) < .01) and not local_target.is_equal_approx(Vector3(1.925, 3.2, -3.4)):
		return await super._walk(local_target, arrival_tolerance)
	var target: Vector3 = world.adapter.root.to_global(local_target)
	var started := Time.get_ticks_msec()
	var physics_started:=Engine.get_physics_frames()
	var travel_budget_ms := maxi(6000, int(player.global_position.distance_to(target) / player.WALK * 1000.0) + 2000)
	var original_budget_ms := travel_budget_ms
	travel_budget_ms = maxi(travel_budget_ms, 18000)
	var first_limit := {}
	var contacts := {}
	var frames := 0
	while Time.get_ticks_msec() - started < travel_budget_ms:
		frames+=1
		if first_limit.is_empty() and Time.get_ticks_msec() - started >= original_budget_ms:
			first_limit = {"at": str(world.adapter.root.to_local(player.global_position)),
				"ticks": Engine.get_physics_frames() - physics_started, "wall_contacts": contacts.duplicate()}
		var delta := target - player.global_position
		delta.y = 0
		if delta.length() < arrival_tolerance: break
		player.rotation.y = atan2(-delta.x, -delta.z)
		player.camera.rotation = Vector3.ZERO
		var strength:=minf(1.0,delta.length()/0.35)
		if arrival_tolerance<.01:
			# Encode precise low speed through the production Input.get_vector deadzone.
			var deadzone: float=0.
			for name in ["move_left","move_right","move_forward","move_back"]:deadzone+=InputMap.action_get_deadzone(name)*.25
			strength=lerpf(deadzone,1.,strength)
		Input.action_press("move_forward",strength)
		await get_tree().physics_frame
		if frames % 15 == 1:
			_sample_flight(local_target, Time.get_ticks_msec() - started)
		for index in player.get_slide_collision_count():
			var contact := player.get_slide_collision(index)
			var collider := contact.get_collider() as Node
			if collider != null and absf(contact.get_normal().y) < .7:
				contacts[str(collider.get_path())] = str(contact.get_position())
	Input.action_release("move_forward")
	await get_tree().physics_frame
	var actual: Vector3 = world.adapter.root.to_local(player.global_position)
	var ok := Vector2(actual.x - local_target.x, actual.z - local_target.z).length() < 0.18 \
			and absf(actual.y - local_target.y) < 0.15 and not player.noclip \
			and (player.collision_mask & 1) == 1 and player.is_physics_processing()
	trace.append({"target": [local_target.x, local_target.y, local_target.z],
			"actual": [actual.x, actual.y, actual.z], "ok": ok, "wall_contacts": contacts})
	if not ok:
		var label := "target %s actual %s" % [local_target, actual]
		failures.append(label)
		push_error(route_label + ": " + label)
		var residency: Dictionary=world.passage_region.residency.snapshot() if world.passage_region!=null and world.passage_region.residency!=null else {}
		print("ROUTE_COLLISION_DIAGNOSTIC ", JSON.stringify({"contacts":contacts,"frames":frames,"physics_ticks":Engine.get_physics_frames()-physics_started,"elapsed_ms":Time.get_ticks_msec()-started,"time_scale":Engine.time_scale,"physics_ticks_per_second":Engine.physics_ticks_per_second,"max_physics_steps_per_frame":Engine.max_physics_steps_per_frame,"mouse_released":player.mouse_released,"move_strength":Input.get_action_strength("move_forward"),"call_locked":player.call_locked,"inspecting":player.inspecting(),"physics":player.is_physics_processing(),"velocity":str(player.velocity),"host_memory":OS.get_memory_info(),"godot_static_bytes":OS.get_static_memory_usage(),"render_video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"passage_residency":residency}))
	var witness := {"at_original_limit": first_limit, "final": str(actual), "passed": ok,
		"elapsed_ms": Time.get_ticks_msec() - started, "physics_ticks": Engine.get_physics_frames() - physics_started,
		"wall_contacts": contacts}
	var output := FileAccess.open(OS.get_environment("SHOT_DIR").path_join("stair_witness.jsonl"),
		FileAccess.READ_WRITE if FileAccess.file_exists(OS.get_environment("SHOT_DIR").path_join("stair_witness.jsonl")) else FileAccess.WRITE_READ)
	if output == null:
		return _tea_check("stair waypoint witness was written", false)
	output.seek_end()
	output.store_line(JSON.stringify(witness))
	output.close()
	print("STAIR WAYPOINT WITNESS ", JSON.stringify(witness))
	return ok

func _sample_flight(target: Vector3, elapsed_ms: int) -> void:
	var path := OS.get_environment("SHOT_DIR").path_join("flight_motion.jsonl")
	var stream := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE_READ)
	if stream == null:
		return
	var base: Node3D = world.adapter.root
	var others := {}
	for node: Node in get_tree().get_nodes_in_group("animated_residents"):
		if not node is Node3D or not node.is_visible_in_tree():
			continue
		var occupancy: Dictionary = preload("res://scripts/characters/standing_occupancy.gd").read(node)
		var invalid := bool(occupancy.get("invalid", false))
		if invalid or node.global_position.distance_to(player.global_position) < 2.5:
			others[str(node.name)] = {"position": str(base.to_local(node.global_position)),
				"invalid": invalid, "occupancy": str(occupancy)}
	var contacts := {}
	for index in player.get_slide_collision_count():
		var hit := player.get_slide_collision(index)
		var node := hit.get_collider() as Node
		if node != null:
			contacts[str(node.get_path())] = str(hit.get_normal())
	stream.seek_end()
	stream.store_line(JSON.stringify({"target": str(target), "position": str(base.to_local(player.global_position)),
		"velocity": str(player.velocity), "elapsed_ms": elapsed_ms, "grounded": player.is_on_floor(),
		"crouched": player.crouched, "seated": is_instance_valid(player.seated_on), "locked": player.call_locked,
		"inspecting": player.inspecting(), "input": Input.get_action_strength("move_forward"),
		"door_steering": player._door_passage.active(), "peers": others,
		"courtesy": player._squeeze._contacts, "collisions": contacts}))
	stream.close()


func _command(text: String) -> bool:
	var ok: bool = await super._command(text)
	if not ok:
		var c: Node = world.service_set_carrier
		var s: Node = c.session
		print("COMMAND STATE ", text, " typing=", s.typing, " opening=", s.opening, " reading=", c.reading,
				" available=", s.available(), " powered=", c.device.radio_powered, " arm_busy=", c.arm_busy(),
				" incoming=", c.device.incoming_call, " paused=", get_tree().paused,
				" protected=", player.protected_input_active(), " mouse_released=", player.mouse_released,
				" text_owner=", player.text_input_owner, " sleep_onset=", c._sleep_onset,
				" camera_current=", player.camera.is_current(), " capture_hidden=", c.is_capture_hidden(),
				" inspecting=", player.inspecting(), " grab=", player._grab.active(),
				" printing=", c.device.teletype.printing, " typing_ready=", c.rig.typing_ready(), " call_locked=", player.call_locked)
	return ok
