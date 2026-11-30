extends "res://tests/golden/route_lead.gd"

func walk_drama() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var clock: CampaignClock = world.campaign_clock
	var performance: Node = world.loop_performances
	var predecessor: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	if not _tea_check("the notebook save in this campaign opens the twelfth record",
			predecessor is Dictionary and loop.filed("jonah_page") and "drama" in loop.unlocked() and not loop.in_visit()
			and loop.bank_cents() == int(predecessor.temporal.bank_cents) and loop.economy.book().cash == int(predecessor.caretaker_economy.cash)
			and performance != null):
		return
	var starting_bank: int = loop.bank_cents()
	var credits := 0
	for n: int in range(6):
		if loop.bank_cents() >= loop.fare_cents("drama"):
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
	var fare: int = loop.fare_cents("drama")
	if not _tea_check("earned credits and the remaining balance cover the next fare", starting_bank + credits >= fare):
		return
	if not await _command("jump %d" % (loop.unlocked().find("drama") + 1)):
		return
	await _clear_reading()
	if not _tea_check("typed JUMP pays the ordinary August 24 fare", loop.visit_anchor() == "drama"
			and loop.today() == "1929-08-24" and loop.bank_cents() == starting_bank + credits - fare):
		return
	var entry: Array[Vector3] = [Vector3(-8.3,9.6,0),Vector3(-6.65,9.6,0),Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),
		Vector3(1.925,9.6,-3.4),Vector3(1.925,11.2,1.3),Vector3(3.975,11.2,1.3),Vector3(3.975,12.8,-2.4),
		Vector3(3.975,12.8,-3.4),Vector3(1.925,12.8,-3.4),Vector3(-1.75,12.8,-3.4),Vector3(-1.75,12.8,0),
		Vector3(-4.65,12.8,0),Vector3(-6.65,12.8,0),Vector3(-7.1,12.8,0),Vector3(-7.1,12.8,1.3)]
	if not await _walk_all(entry):
		return
	var interior: Array[Vector3] = [Vector3(-7.1,12.8,1.55),Vector3(-7.4,12.8,2.0),Vector3(-7.9,12.8,1.85),
		Vector3(-10,12.8,1.85),Vector3(-10.65,12.8,2.1)]
	for point: Vector3 in interior:
		if not await _walk(point, .035):
			return
	if not _tea_check("real movement into 5B sets only the first gate", world.player_unit() == "5B"
			and await _until(func(): return loop.steps_done() == 1)):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	var page: Node3D = stage.cards["disc_label"]
	if not await _walk(Vector3(-11.8,12.8,2.13), .035):
		return
	if not _tea_check("the west approach reaches the headphones around the set",
			await _lift_near(stage.grips["5B_story_headphones"]) and loop.steps_done() == 2 and not page.visible):
		return
	for point: Vector3 in [Vector3(-12.25,12.8,2.23),Vector3(-11.7,12.8,2.15),interior[-1]]:
		if not await _walk(point, .035):
			return
	for id: String in ["5B_tapes_a1", "5B_tapes_a2", "5B_tape_plain"]:
		if id == "5B_tape_plain" and not await _walk(Vector3(-10.38295,12.8,2.675065), .035):
			return
		var before: int = loop.steps_done()
		if not _tea_check("the real strict sequence advances at " + id,
				await _lift_near(stage.grips[id]) and loop.steps_done() == before + 1):
			return
	if not _tea_check("the strict sequence exposes the installed timing card", loop.clue_ready() and page.visible):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("timing_card.png"))
	if not _tea_check("the normal pointer collects Cal's timing card", await _lift_near(page.get_meta("grip")) and loop.holds("disc_label")):
		return
	if not await _walk(interior[-1], .035):
		return
	var arrived := func() -> bool:
		var visitor: Node = world.resident_routes.get("juno_kells")
		var host: Node = world.resident_routes.get("cal_dwyer")
		return visitor != null and host != null and visitor.destination == "visit:5B" \
				and host.destination == "unit:main" and performance._arrived("juno_kells") and performance._arrived("cal_dwyer")
	var shown: bool = await _until(arrived, 160)
	_tea_check("Juno and Cal both reach their ordinary endpoints during the player's visit", shown)
	var snapshot := {}
	for id: String in ["juno_kells","cal_dwyer"]:
		var route: Node = world.resident_routes.get(id)
		snapshot[id] = {"place": route.destination, "position": str(route.actor.global_position),
			"remaining": route.path.size(), "arrived": performance._arrived(id)}
	FileAccess.open(OS.get_environment("SHOT_DIR").path_join("pair.json"), FileAccess.WRITE).store_string(JSON.stringify(snapshot, "\t"))
	interior.reverse()
	entry.reverse()
	if not await _walk_all(interior.slice(1) + entry.slice(0, 17)):
		return
	if not await _command("home"):
		return
	await _clear_reading()
	if not _tea_check("HOME preserves the timing card and Jonah's filed page", not loop.in_visit()
			and loop.carried() == ["disc_label"] and loop.filed("jonah_page")):
		return
	var frame: Transform3D = stage._wall_frame
	var feet: Vector3 = world.adapter.root.to_local(frame.origin + frame.basis.z * .9)
	feet.y = 9.6
	if not await _walk(feet) or not await _pin_and_file("disc_label", "5B"):
		return
	if not _tea_check("the physical string starts on Jonah's page",
			await _lift_near(stage.wall_cards["jonah_page"].get_meta("grip")) and stage.string_from == "jonah_page"):
		return
	if not _tea_check("linking the timing card proves the broadcast deduction",
			await _lift_near(stage.wall_cards["disc_label"].get_meta("grip")) and loop.joined("jonah_page", "disc_label")):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var item: Dictionary = evidence.get("items", {}).get("disc_label", {})
	_tea_check("the native save retains five filings and the broadcast deduction",
			evidence.get("items", {}).size() == 5 and item.get("pinned", false) and item.get("dated", false)
			and item.get("placed", false) and "the_evening_was_made" in evidence.get("deductions", [])
			and int(evidence.get("bank_cents", -1)) == starting_bank + credits - fare)



func _walk(local_target: Vector3, arrival_tolerance: float=.1) -> bool:
	var target: Vector3 = world.adapter.root.to_global(local_target)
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
		if arrival_tolerance<.01:
			# Encode precise low speed through the production Input.get_vector deadzone.
			var deadzone: float=0.
			for name in ["move_left","move_right","move_forward","move_back"]:deadzone+=InputMap.action_get_deadzone(name)*.25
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


