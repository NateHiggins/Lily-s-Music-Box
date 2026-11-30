extends "res://tests/golden/route_lead.gd"

func walk_duplicate() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var clock: CampaignClock = world.campaign_clock
	var performance: Node = world.loop_performances
	var predecessor: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	if not _tea_check("the prior native save supplies the actual earned balances", predecessor is Dictionary
			and predecessor.get("temporal", {}).has("bank_cents")
			and predecessor.get("caretaker_economy", {}).has("cash")):
		return
	if not _tea_check("the previous case save opens the sleeve check",
			loop.filed("button_leaf") and "duplicate" in loop.unlocked() and not loop.in_visit()
			and loop.bank_cents() == int(predecessor.temporal.bank_cents) and loop.economy.book().cash == int(predecessor.caretaker_economy.cash) and performance != null):
		return
	var starting_bank: int = loop.bank_cents()
	var credits := 0
	for n: int in range(6):
		if loop.bank_cents() >= loop.fare_cents("duplicate"):
			break
		var day := int(clock.elapsed_minutes() / 1440.0) + 1
		var before: int = loop.bank_cents()
		var credit: int = loop.allowance_cents()
		var key := "stipend:%d" % day
		if not _tea_check("the companion banks the real allowance on day %d" % day,
				clock.advance_to(day * 1440.0) and await _until(func(): return loop.ledger().transactions.has(key))
				and loop.bank_cents() == before + credit):
			return
		credits += credit
	var fare: int = loop.fare_cents("duplicate")
	if not _tea_check("earned credits and the remaining balance cover the next fare", starting_bank + credits >= fare):
		return
	if not await _command("jump %d" % (loop.unlocked().find("duplicate") + 1)):
		return
	await _clear_reading()
	if not _tea_check("typed JUMP pays the ordinary October 18 fare", loop.visit_anchor() == "duplicate"
			and loop.today() == "1929-10-18" and loop.bank_cents() == starting_bank + credits - fare):
		return
	if not _tea_check("the 19:45 gate starts closed", clock.minute_of_day() < 1185 and loop.steps_done() == 0):
		return
	CampaignTime.set_frozen_for_tests(false)
	var reached: bool = await _until(func(): return clock.minute_of_day() >= 1185 and loop.steps_done() == 1, 110)
	CampaignTime.set_frozen_for_tests(true)
	if not _tea_check("the companion's clock reaches 19:45 normally", reached):
		return
	var entry: Array[Vector3] = [Vector3(-11.95,9.6,7.25),Vector3(-9.8,9.6,7.25),Vector3(-9.8,9.6,5.5),
		Vector3(-10.05,9.6,4),Vector3(-10.05,9.6,2.25),Vector3(-10.8,9.6,2.25),Vector3(-10.8,9.6,0),
		Vector3(-8.3,9.6,0),Vector3(-6.65,9.6,0),Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),
		Vector3(1.925,9.6,-3.4)]
	for floor: float in [9.6, 12.8]:
		entry.append_array([Vector3(1.925,floor+1.6,1.3),Vector3(3.975,floor+1.6,1.3),Vector3(3.975,floor+3.2,-2.4),
			Vector3(3.85,floor+3.2,-3.3),Vector3(1.925,floor+3.2,-3.4)])
	entry.append_array([Vector3(-1.75,16,-3.4),Vector3(-1.75,16,0),Vector3(-4.65,16,0),
		Vector3(-6.65,16,0),Vector3(-7.1,16,.1)])
	if not await _walk_all(entry.slice(7)):
		return
	var study: Array[Vector3] = [Vector3(-7.1,16,-1.3),Vector3(-6.95,16,-2.225),
		Vector3(-9.0,16,-2.2),Vector3(-9.45,16,-3.45),Vector3(-9,16,-5),Vector3(-7.6,16,-5),Vector3(-6.95,16,-6.35),
		Vector3(-7.6,16,-7.5),Vector3(-9,16,-7.5),Vector3(-9.75,16,-7.85),Vector3(-9.7,16,-8.65),Vector3(-9.7,16,-10.05)]
	for point: Vector3 in study:
		if not await _walk(point, .035):
			return
	if not _tea_check("normal doors and movement reach the 6A study",
			world.player_unit() == "6A" and await _until(func(): return loop.steps_done() == 2)):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	if not await _walk(Vector3(-8.8,16,-10.08), .035):
		return
	var grip: Node = stage.grips["6A_archive_box_c"]
	var part: Node3D = grip.part
	var samples: Array[Vector3] = []
	for shape: CollisionShape3D in grip.area.get_children():
		samples.append(shape.global_position)
		if shape.shape is BoxShape3D:
			var size: Vector3 = shape.shape.size
			for fraction: float in [.25, .4]:
				for depth: float in [0., .28, -.28]:
					samples.append(shape.to_global(Vector3(0, size.y * fraction, size.z * depth)))
	print("6A grip active: ", not grip.grip().is_empty(), " area layer: ", grip.area.collision_layer)
	var contact_point := Vector3.ZERO
	for stance: Vector3 in [Vector3(-8.84,16,-10.23),Vector3(-8.71,16,-10.38)]:
		if not await _walk(stance, .035):
			return
		for point: Vector3 in samples:
			player.camera.look_at(point)
			await get_tree().physics_frame
			var target: Dictionary = player._grab.find_target()
			var collider: Node = player._grab.last_hit.get("collider") as Node
			print("6A RAY: ", point, " ", collider.get_path() if collider != null else "none",
					" range=", player.camera.global_position.distance_to(point))
			if target.get("owner") == grip:
				contact_point = point
				break
		if contact_point != Vector3.ZERO:
			break
	if not _tea_check("the known standing ray acquires archive box C", contact_point != Vector3.ZERO):
		return
	hand.click()
	await hand.move_to(grip.reach)
	if player._grab.active():
		hand.click()
	if not _tea_check("archive box C advances through ordinary pointer input", loop.steps_done() == 3):
		return
	for point: Vector3 in [Vector3(-9.75,16,-10.05),Vector3(-10.39,16,-10.54),Vector3(-10.64058,16,-10.48547)]:
		if not await _walk(point, .035):
			return
	var props: Array[String] = ["6A_archive_box_a","6A_archive_box_b","6A_loupe"]
	for index: int in props.size():
		if index == 1 and not await _walk(Vector3(-10.62348,16,-10.66376), .035):
			return
		if not _tea_check("normal pointer advances " + props[index],
				await _lift_archive(stage.grips[props[index]]) and loop.steps_done() == index + 4):
			return
	var page: Node3D = stage.cards["duplicate_negative"]
	if not _tea_check("the loupe exposes and the ordinary hand collects the negative",
			page.visible and loop.clue_ready() and await _lift_archive(page.get_meta("grip"))
			and loop.holds("duplicate_negative")):
		return
	# Go laterally around the tip of the open leaf before turning back
	# toward the doorway. The original diagonal contacted the solid leaf.
	for point: Vector3 in [Vector3(-9.75,16,-10.68), Vector3(-9.70,16,-10.05)]:
		if not await _walk(point, .035):
			return
	if not _tea_check("the live capsule circles the study leaf on the floor", player.is_on_floor() and not player.noclip):
		return
	var exit_route: Array[Vector3] = [Vector3(-9.7,16,-8.65),
		Vector3(-9.75,16,-7.85),Vector3(-9,16,-7.5),Vector3(-7.6,16,-7.5),Vector3(-6.95,16,-6.35),
		Vector3(-7.6,16,-5),Vector3(-9,16,-5),Vector3(-9.45,16,-3.45),Vector3(-9.0,16,-2.2),
		Vector3(-6.95,16,-2.225),Vector3(-7.1,16,-1.3),Vector3(-7.1,16,.1),
		Vector3(-6.65,16,0),Vector3(-4.65,16,0),Vector3(-1.75,16,0),Vector3(-1.75,16,-3.4),Vector3(1.925,16,-3.4)]
	for floor: float in [12.8,9.6]:
		exit_route.append_array([Vector3(3.85,floor+3.2,-3.3),Vector3(3.975,floor+1.6,1.3),
			Vector3(1.925,floor+1.6,1.3),Vector3(1.925,floor,-3.4)])
	exit_route.append_array([Vector3(-1.75,9.6,-3.4),Vector3(-1.75,9.6,0),Vector3(-4.65,9.6,0),
		Vector3(-6.65,9.6,0),Vector3(-8.3,9.6,0)])
	if not await _walk_all(exit_route):
		return
	if not await _command("home"):
		return
	await _clear_reading()
	if not _tea_check("HOME preserves the negative and six older filings", not loop.in_visit()
			and loop.carried() == ["duplicate_negative"] and loop.filed("button_leaf")):
		return
	var frame: Transform3D = stage._wall_frame
	var feet: Vector3 = world.adapter.root.to_local(frame.origin + frame.basis.z * .9)
	feet.y = 9.6
	if not await _walk(feet) or not await _pin_and_file("duplicate_negative", "6A"):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var item: Dictionary = evidence.get("items", {}).get("duplicate_negative", {})
	_tea_check("the native save retains seven filings including the negative",
			evidence.get("items", {}).size() == 7 and item.get("pinned", false) and item.get("dated", false)
			and item.get("placed", false) and int(evidence.get("bank_cents", -1)) == starting_bank + credits - fare)



func _walk(local_target: Vector3, arrival_tolerance: float=.1) -> bool:
	var target: Vector3 = world.adapter.root.to_global(local_target)
	var deadzone: float=0.
	for name in ["move_left","move_right","move_forward","move_back"]:deadzone+=InputMap.action_get_deadzone(name)*.25
	var started := Time.get_ticks_msec()
	var physics_started:=Engine.get_physics_frames()
	var travel_budget_ms := maxi(23000, int(player.global_position.distance_to(target) / player.WALK * 3000.0) + 6000)
	var contacts := {}
	var frames := 0
	while Time.get_ticks_msec() - started < travel_budget_ms:
		frames+=1
		var delta := target - player.global_position
		delta.y = 0
		if delta.length() < arrival_tolerance: break
		player.rotation.y = atan2(-delta.x, -delta.z)
		player.camera.rotation = Vector3.ZERO
		var strength:=minf(1.0,delta.length()/0.35)
		strength=lerpf(deadzone,1.,strength)
		Input.action_press("move_forward",strength)
		await get_tree().physics_frame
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
			"actual": [actual.x, actual.y, actual.z], "ok": ok, "wall_contacts": contacts, "elapsed_ms": Time.get_ticks_msec()-started, "arrival_tolerance": arrival_tolerance})
	if not ok:
		var label := "target %s actual %s" % [local_target, actual]
		failures.append(label)
		push_error(route_label + ": " + label)
		var residency: Dictionary=world.passage_region.residency.snapshot() if world.passage_region!=null and world.passage_region.residency!=null else {}
		print("ROUTE_COLLISION_DIAGNOSTIC ", JSON.stringify({"contacts":contacts,"frames":frames,"physics_ticks":Engine.get_physics_frames()-physics_started,"elapsed_ms":Time.get_ticks_msec()-started,"time_scale":Engine.time_scale,"physics_ticks_per_second":Engine.physics_ticks_per_second,"max_physics_steps_per_frame":Engine.max_physics_steps_per_frame,"mouse_released":player.mouse_released,"move_strength":Input.get_action_strength("move_forward"),"call_locked":player.call_locked,"inspecting":player.inspecting(),"physics":player.is_physics_processing(),"velocity":str(player.velocity),"host_memory":OS.get_memory_info(),"godot_static_bytes":OS.get_static_memory_usage(),"render_video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"passage_residency":residency}))
	return ok







func _lift_archive(grip: Node) -> bool:
	var part: Node3D = grip.part
	var samples: Array[Vector3] = [part.global_position + Vector3.UP * .008]
	for shape: CollisionShape3D in grip.area.get_children():
		samples.append(shape.global_position)
		if shape.shape is BoxShape3D:
			var extent: Vector3 = shape.shape.size * .5
			samples.append(shape.to_global(Vector3(0, extent.y * .75, 0)))
	for point: Vector3 in samples:
		player.camera.look_at(point)
		await get_tree().physics_frame
		var hit: Dictionary = player._grab.find_target()
		var first: Node = player._grab.last_hit.get("collider") as Node
		print("ARCHIVE RAY ", grip.name, " : ", first.get_path() if first != null else "none")
		if hit.get("owner") != grip:
			continue
		var before: int = hand.motion_events
		hand.click()
		await hand.move_to(grip.reach)
		if player._grab.active():
			hand.click()
		return int(hand.motion_events) > before
	return false

