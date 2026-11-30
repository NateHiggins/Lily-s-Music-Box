extends "res://tests/golden/route_lead.gd"

func walk_drain() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var clock: CampaignClock = world.campaign_clock
	var performance: Node = world.loop_performances
	var predecessor: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	if not _tea_check("the prior native save supplies the actual earned balances", predecessor is Dictionary
			and predecessor.get("temporal", {}).has("bank_cents")
			and predecessor.get("caretaker_economy", {}).has("cash")):
		return
	if not _tea_check("the seven-clue save opens the yard drain",
			loop.filed("nurse_note") and "drain" in loop.unlocked() and not loop.in_visit()
			and loop.bank_cents() == int(predecessor.temporal.bank_cents) and loop.economy.book().cash == int(predecessor.caretaker_economy.cash) and performance != null):
		return
	var starting_bank: int = loop.bank_cents()
	var credits := 0
	for n: int in range(6):
		if loop.bank_cents() >= loop.fare_cents("drain"):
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
	var fare: int = loop.fare_cents("drain")
	if not _tea_check("earned credits and the remaining balance cover the next fare", starting_bank + credits >= fare):
		return
	if not await _command("jump %d" % (loop.unlocked().find("drain") + 1)):
		return
	await _clear_reading()
	if not _tea_check("typed JUMP pays the ordinary August 7 fare", loop.visit_anchor() == "drain"
			and loop.today() == "1929-08-07" and loop.bank_cents() == starting_bank + credits - fare):
		return
	if not _tea_check("the 09:10 gate starts closed", clock.minute_of_day() < 550 and loop.steps_done() == 0):
		return
	CampaignTime.set_frozen_for_tests(false)
	var ready: bool = await _until(func(): return clock.minute_of_day() >= 550 and loop.steps_done() == 1, 100)
	CampaignTime.set_frozen_for_tests(true)
	if not _tea_check("the normal companion pace opens the 09:10 gate", ready):
		return
	var path: Array[Vector3] = [Vector3(-11.95,9.6,7.25),Vector3(-9.8,9.6,7.25),Vector3(-9.8,9.6,5.5),
		Vector3(-10.05,9.6,4),Vector3(-10.05,9.6,2.25),Vector3(-10.8,9.6,2.25),Vector3(-10.8,9.6,0),
		Vector3(-8.3,9.6,0),Vector3(-6.65,9.6,0),Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),
		Vector3(1.925,9.6,-3.4)]
	for floor: float in [6.4,3.2,0.0,-3.2]:
		path.append_array([Vector3(3.85,floor+3.2,-3.3),Vector3(3.975,floor+1.6,1.3),
			Vector3(1.925,floor+1.6,1.3),Vector3(1.925,floor,-3.4)])
	var boiler: Array[Vector3] = [Vector3(1.925,-3.2,-3.1),Vector3(5,-3.2,-3.1),Vector3(5,-3.2,-.4),
		Vector3(7.4,-3.2,-.4),Vector3(10.95,-3.2,-.4),Vector3(10.6,-3.2,-3.8),Vector3(10.45,-3.2,-4.618)]
	if not await _walk_all(path.slice(7) + boiler):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	var plug: Node = world.find_child("YardDrainCleanOut", true, false)
	if not _tea_check("the boiler-room clean-out yields the glove flag to the real hand",
			plug != null and await _draw_clean_out(plug)
			and await _until(func(): return loop.clue_ready() and RealityState.has_knowledge("m_glove_scrap"))):
		return
	if not await _walk(Vector3(10.5,-3.2,-1.61), .045):
		return
	var card: Node3D = stage.cards["glove_scrap"]
	if not _tea_check("the actual pointer takes the ash-can clue", card.visible
			and await _lift_near(card.get_meta("grip")) and loop.holds("glove_scrap")):
		return
	if not _tea_check("the companion's HOME closes the visit and keeps the glove", await _command("home")
			and not loop.in_visit() and loop.carried() == ["glove_scrap"]):
		return
	await _clear_reading()
	# Follow the original witnessed return to the south landing, then align
	# behind the guard before approaching the first stair line.
	var return_to_landing: Array[Vector3] = [Vector3(10.95,-3.2,-.4),Vector3(7.4,-3.2,-.4),
		Vector3(5,-3.2,-.4),Vector3(5,-3.2,-3.1)]
	if not await _walk_all(return_to_landing):
		return
	for point: Vector3 in [Vector3(3.20,-3.2,-3.18),Vector3(3.20,-3.2,-3.52),Vector3(1.925,-3.2,-3.52)]:
		if not await _walk(point, .035):
			return
	var ascent: Array[Vector3] = []
	for floor: float in [-3.2,0.0,3.2,6.4]:
		ascent.append_array([Vector3(1.925,floor+1.6,1.3),Vector3(3.975,floor+1.6,1.3),Vector3(3.975,floor+3.2,-2.4),
			Vector3(3.85,floor+3.2,-3.3),Vector3(1.925,floor+3.2,-3.4)])
	ascent.append_array([Vector3(-1.75,9.6,-3.4),Vector3(-1.75,9.6,0),Vector3(-4.65,9.6,0),
		Vector3(-6.65,9.6,0),Vector3(-8.3,9.6,0)])
	if not await _walk_all(ascent):
		return
	var frame: Transform3D = stage._wall_frame
	var feet: Vector3 = world.adapter.root.to_local(frame.origin + frame.basis.z * .9)
	feet.y = 9.6
	if not await _walk(feet) or not await _pin_and_file("glove_scrap", "B1"):
		return
	if not _tea_check("the first real string links Teresa's note without opening the bench", await _join_wall("nurse_note","glove_scrap")
			and "bench" not in loop.unlocked()):
		return
	if not _tea_check("the second real string links the button and opens the bench", await _join_wall("glove_scrap","button_leaf")
			and "bench" in loop.unlocked()):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var item: Dictionary = evidence.get("items", {}).get("glove_scrap", {})
	_tea_check("the native save retains eight filings and the glove deduction",
			evidence.get("items", {}).size() == 8 and item.get("pinned",false) and item.get("dated",false)
			and item.get("placed",false) and "the_glove" in evidence.get("deductions", [])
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
			"actual": [actual.x, actual.y, actual.z], "ok": ok, "wall_contacts": contacts, "elapsed_ms": Time.get_ticks_msec()-started, "arrival_tolerance": arrival_tolerance})
	if not ok:
		var label := "target %s actual %s" % [local_target, actual]
		failures.append(label)
		push_error(route_label + ": " + label)
		var residency: Dictionary=world.passage_region.residency.snapshot() if world.passage_region!=null and world.passage_region.residency!=null else {}
		print("ROUTE_COLLISION_DIAGNOSTIC ", JSON.stringify({"contacts":contacts,"frames":frames,"physics_ticks":Engine.get_physics_frames()-physics_started,"elapsed_ms":Time.get_ticks_msec()-started,"time_scale":Engine.time_scale,"physics_ticks_per_second":Engine.physics_ticks_per_second,"max_physics_steps_per_frame":Engine.max_physics_steps_per_frame,"mouse_released":player.mouse_released,"move_strength":Input.get_action_strength("move_forward"),"call_locked":player.call_locked,"inspecting":player.inspecting(),"physics":player.is_physics_processing(),"velocity":str(player.velocity),"host_memory":OS.get_memory_info(),"godot_static_bytes":OS.get_static_memory_usage(),"render_video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"passage_residency":residency}))
	return ok








func _draw_clean_out(plug: Node) -> bool:
	player.camera.look_at(plug.part.global_position)
	await get_tree().physics_frame
	if player._grab.find_target().get("owner") != plug:
		return false
	hand.click()
	var moved: bool = await hand.move_to(plug.reach)
	if player._grab.active():
		hand.click()
	return moved
