extends "res://tests/golden/route_lead.gd"

func walk_bench() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var clock: CampaignClock = world.campaign_clock
	var performance: Node = world.loop_performances
	var predecessor: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	if not _tea_check("the prior native save supplies the actual earned balances", predecessor is Dictionary
			and predecessor.get("temporal", {}).has("bank_cents")
			and predecessor.get("caretaker_economy", {}).has("cash")):
		return
	if not _tea_check("the eight-clue save and glove deduction open the bench",
			loop.filed("glove_scrap") and "bench" in loop.unlocked() and not loop.in_visit()
			and loop.bank_cents() == int(predecessor.temporal.bank_cents) and loop.economy.book().cash == int(predecessor.caretaker_economy.cash) and performance != null):
		return
	var starting_bank: int = loop.bank_cents()
	var credits := 0
	for n: int in range(6):
		if loop.bank_cents() >= loop.fare_cents("bench"):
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
	var fare: int = loop.fare_cents("bench")
	if not _tea_check("earned credits and the remaining balance cover the next fare", starting_bank + credits >= fare):
		return
	if not await _command("jump %d" % (loop.unlocked().find("bench") + 1)):
		return
	await _clear_reading()
	if not _tea_check("typed JUMP pays the ordinary September 23 fare", loop.visit_anchor() == "bench"
			and loop.today() == "1929-09-23" and loop.bank_cents() == starting_bank + credits - fare):
		return
	if not _tea_check("the 12:20 bench gate starts closed", clock.minute_of_day() < 740 and loop.steps_done() == 0):
		return
	CampaignTime.set_frozen_for_tests(false)
	var ready: bool = await _until(func(): return clock.minute_of_day() >= 740 and loop.steps_done() == 1, 110)
	CampaignTime.set_frozen_for_tests(true)
	if not _tea_check("the companion normally paces the visit to the 12:20 gate", ready):
		return
	var entry: Array[Vector3] = [Vector3(-11.95,9.6,7.25),Vector3(-9.8,9.6,7.25),Vector3(-9.8,9.6,5.5),
		Vector3(-10.05,9.6,4),Vector3(-10.05,9.6,2.25),Vector3(-10.8,9.6,2.25),Vector3(-10.8,9.6,0),
		Vector3(-8.3,9.6,0),Vector3(-6.65,9.6,0),Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),
		Vector3(1.925,9.6,-3.4),Vector3(3.85,9.6,-3.3),Vector3(3.975,8,1.3),Vector3(1.925,8,1.3),Vector3(1.925,6.4,-3.4),
		Vector3(4.96,6.4,-3.25),Vector3(6.7,6.4,-3.25),Vector3(8.68,6.4,-3.25),
		Vector3(10.2,6.4,-3.25),Vector3(10.8,6.4,-2.65),Vector3(12.2,6.4,-2.5)]
	if not await _walk_all(entry.slice(7)):
		return
	var aisle: Array[Vector3] = [Vector3(12.62,6.4,-2.77),Vector3(12.7,6.4,-2.92),
		Vector3(13.15,6.4,-3.97),Vector3(13.3,6.4,-4.12),Vector3(14.07331,6.4,-4.045988)]
	for spot: Vector3 in aisle:
		if not await _walk(spot,.035):
			return
	var slide: Node3D = stage.cards["dark_slide"]
	if not _tea_check("normal movement arrives at the 3B bench with the slide concealed",
			world.player_unit() == "3B" and await _until(func(): return loop.steps_done() == 2) and not slide.visible):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	if not _tea_check("normal pointer lifts Omar's parts crate", await _lift_archive(stage.grips["3B_partscrate"])
			and loop.steps_done() == 3 and not slide.visible):
		return
	for spot: Vector3 in [Vector3(13.3,6.4,-4.12),Vector3(13.15,6.4,-3.97),Vector3(12.7,6.4,-2.92),
			Vector3(12.6,6.4,-2.47),Vector3(12.6,6.4,-1.36),Vector3(13.60627,6.4,-1.351859)]:
		if not await _walk(spot,.035):
			return
	if not _tea_check("both normal tray lifts expose the installed slide",
			await _lift_archive(stage.grips["3B_tray1"]) and loop.steps_done() == 4
			and await _lift_archive(stage.grips["3B_tray2"]) and loop.clue_ready() and slide.visible):
		return
	if not _tea_check("normal pointer collects Omar's dark slide", await _lift_archive(slide.get_meta("grip"))
			and loop.holds("dark_slide")):
		return
	if not _tea_check("typed HOME ends the visit and keeps Omar's slide", await _command("home")
			and not loop.in_visit() and loop.carried() == ["dark_slide"]):
		return
	await _clear_reading()
	entry.reverse()
	if not await _walk_all([Vector3(12.6,6.4,-1.36),Vector3(12.6,6.4,-2.47)] + entry.slice(0,entry.size()-7)):
		return
	var frame: Transform3D = stage._wall_frame
	var feet: Vector3 = world.adapter.root.to_local(frame.origin + frame.basis.z * .9)
	feet.y = 9.6
	if not await _walk(feet) or not await _pin_and_file("dark_slide","3B"):
		return
	if not _tea_check("the physical link to the negative unlocks the plate lead",
			await _join_wall("duplicate_negative","dark_slide") and "plate" in loop.unlocked()):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var item: Dictionary = evidence.get("items", {}).get("dark_slide", {})
	_tea_check("the native save retains nine filings and the deed deduction",
			evidence.get("items", {}).size() == 9 and item.get("pinned",false) and item.get("dated",false)
			and item.get("placed",false) and "the_reason" in evidence.get("deductions", [])
			and int(evidence.get("bank_cents",-1)) == starting_bank + credits - fare)



func _join_wall(first: String, second: String) -> bool:
	var stage: Node = world.loop_stage
	return await _lift_near(stage.wall_cards[first].get_meta("grip")) and stage.string_from == first \
		and await _lift_near(stage.wall_cards[second].get_meta("grip")) and world.temporal_loop.joined(first,second)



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
			"actual": [actual.x, actual.y, actual.z], "ok": ok, "wall_contacts": contacts})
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


