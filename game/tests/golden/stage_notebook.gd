extends "res://tests/golden/route_lead.gd"

func walk_notebook() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var clock: CampaignClock = world.campaign_clock
	if not _tea_check("the same campaign arrives with the first deduction and the notebook lead",
			"notebook" in loop.unlocked() and loop.filed("order_slip") and loop.filed("route_leaf")
			and loop.filed("nurse_note")):
		return
	var jump_command := "jump %d" % (loop.unlocked().find("notebook") + 1)
	var start_bank: int = loop.bank_cents()
	var start_cash: int = loop.economy.book().cash
	await _clear_reading()
	var credits := 0
	var days := 0
	while loop.bank_cents() < loop.fare_cents("notebook") and days < 6:
		var day := int(clock.elapsed_minutes() / 1440.0) + 1
		var initial: int = loop.bank_cents()
		# Calendar positioning only. The ordinary home companion owns each credit.
		if not clock.advance_to(float(day) * 1440.0):
			_tea_check("the authorized clock reaches the next allowance day", false)
			return
		var key := "stipend:%d" % day
		if not _tea_check("the home companion credits allowance on day %d" % day,
				await _until(func(): return loop.ledger().transactions.has(key))
				and loop.bank_cents() == initial + loop.allowance_cents()):
			return
		credits += loop.allowance_cents()
		days += 1
	if not await _command("allowance"):
		return
	if not _tea_check("the same-day allowance cannot double and pocket cash is intact",
			loop.bank_cents() == start_bank + credits and loop.bank_cents() >= loop.fare_cents("notebook") and loop.economy.book().cash == start_cash):
		return
	var price: int = loop.fare_cents("notebook")
	if not await _command(jump_command):
		return
	await _clear_reading()
	if not _tea_check("typed JUMP spends precisely the quoted fare for August 6",
			loop.visit_anchor() == "notebook" and loop.today() == "1929-08-06"
			and loop.bank_cents() == start_bank + credits - price and loop.steps_done() == 0):
		return
	var hall: Array[Vector3] = [
		Vector3(-8.3,9.6,0), Vector3(-6.65,9.6,0),
		Vector3(-4.65,9.6,0), Vector3(-1.75,9.6,0), Vector3(-1.75,9.6,-3.4), Vector3(1.925,9.6,-3.4)]
	if not await _walk_all(hall):
		return
	var stairs: Array[Vector3] = []
	for floor: float in [9.6, 12.8]:
		stairs.append_array([Vector3(1.925,floor+1.6,1.3), Vector3(3.975,floor+1.6,1.3),
			Vector3(3.975,floor+3.2,-2.4), Vector3(3.85,floor+3.2,-3.3), Vector3(1.925,floor+3.2,-3.4)])
	var sixth: Array[Vector3] = [Vector3(-1.75,16,-3.4), Vector3(-1.75,16,0),
		Vector3(-4.65,16,0), Vector3(-6.65,16,0), Vector3(-7.1,16,0), Vector3(-7.1,16,1.3),
		Vector3(-7.1,16,1.55), Vector3(-7.4,16,2.0), Vector3(-7.9,16,1.85),
		Vector3(-10,16,1.85), Vector3(-11.2,16,1.83)]
	if not await _walk_all(stairs + sixth):
		return
	if not _tea_check("real movement enters 6B without the dated-book flag",
			world.player_unit() == "6B" and not RealityState.has_knowledge("m_notebook_spine")
			and await _until(func(): return loop.steps_done() == 1)):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	var books: Node = world.get_node_or_null("JonahCompositionBooks")
	if not _tea_check("the July 19 book grip grants the flag", books != null and await _lift_composition_book(books)
			and RealityState.has_knowledge("m_notebook_spine") and await _until(func(): return loop.steps_done() == 2)):
		return
	var study: Array[Vector3] = [Vector3(-11.4,16,2.63), Vector3(-11.6,16,3.53),
		Vector3(-11.7,16,4.42), Vector3(-11.3,16,5.18)]
	if not await _walk_all(study):
		return
	if not _tea_check("lifting the story draft advances the third gate",
			await _lift_near(stage.grips["6B_story_draft"]) and await _until(func(): return loop.steps_done() == 3)):
		return
	var basket_points: Array[Vector3] = []
	var basket_hit := false
	for point: Vector3 in [Vector3(-10.25,16,5.5),
			Vector3(-9.72,16,5.34), Vector3(-9.8,16,5.29)]:
		if not await _walk(point, 0.035):
			return
		basket_points.push_front(point)
		if await _lift_near(stage.grips["6B_wastebasket"]) and loop.clue_ready():
			basket_hit = true
			break
	var page: Node3D = stage.cards["jonah_page"]
	if not _tea_check("the wastebasket exposes Jonah's page", basket_hit and loop.clue_ready() and page.visible):
		return
	if not _tea_check("ordinary pickup puts the struck page in custody",
			await _lift_near(page.get_meta("grip")) and loop.holds("jonah_page")):
		return
	study.reverse()
	sixth.reverse()
	stairs.reverse()
	hall.reverse()
	if not await _walk_all(basket_points.slice(1) + study.slice(1) + sixth + stairs + hall.slice(0, 6)):
		return
	if not await _command("home"):
		return
	await _clear_reading()
	if not _tea_check("HOME brings the struck page back with the existing case", not loop.in_visit()
			and loop.carried() == ["jonah_page"] and loop.filed("route_leaf")):
		return
	var frame: Transform3D = stage._wall_frame
	var wall_feet: Vector3 = world.adapter.root.to_local(frame.origin + frame.basis.z * 0.9)
	wall_feet.y = 9.6
	if not await _walk(wall_feet) or not await _pin_and_file("jonah_page", "6B"):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var items: Dictionary = evidence.get("items", {})
	var retained: Dictionary = items.get("jonah_page", {})
	var transactions: Dictionary = evidence.get("transactions", {})
	var signed_total := 0
	for amount: Variant in transactions.values():
		signed_total += int(amount)
	_tea_check("the native save keeps four filings and reconciles Jonah's fare with the allowance",
			items.size() == 4 and retained.get("pinned", false) and retained.get("dated", false)
			and retained.get("placed", false) and retained.get("anchor", "") == "notebook"
			and int(transactions.get("fare:notebook:1", 0)) == -price
			and int(evidence.get("bank_cents", -1)) == start_bank + credits - price and signed_total == start_bank + credits - price)




func _lift_composition_book(books: Node3D) -> bool:
	var part: Node3D = books.part
	var area := part.get_node_or_null("ManipulationTarget")
	var targets: Array[Vector3] = [part.global_position + Vector3.UP * 0.008]
	if area != null:
		for shape: CollisionShape3D in area.get_children():
			targets.append(shape.global_position)
	for point: Vector3 in targets:
		player.camera.look_at(point)
		await get_tree().physics_frame
		if player._grab.find_target().get("owner") != books:
			continue
		var before: int = hand.motion_events
		hand.click()
		await hand.move_to(books.reach)
		if player._grab.active():
			hand.click()
		return int(hand.motion_events) > before
	return false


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


