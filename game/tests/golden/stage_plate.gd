extends "res://tests/golden/route_lead.gd"

func walk_plate() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	var clock: CampaignClock = world.campaign_clock
	var performance: Node = world.loop_performances
	var predecessor: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	if not _tea_check("the prior native save supplies the actual earned balances", predecessor is Dictionary
			and predecessor.get("temporal", {}).has("bank_cents")
			and predecessor.get("caretaker_economy", {}).has("cash")):
		return
	if not _tea_check("the nine-clue save and deed deduction open the plate visit",
			loop.filed("dark_slide") and "plate" in loop.unlocked() and not loop.in_visit()
			and loop.bank_cents() == int(predecessor.temporal.bank_cents) and loop.economy.book().cash == int(predecessor.caretaker_economy.cash) and performance != null):
		return
	var starting_bank: int = loop.bank_cents()
	var credits := 0
	for n: int in range(6):
		if loop.bank_cents() >= loop.fare_cents("plate"):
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
	var fare: int = loop.fare_cents("plate")
	if not _tea_check("earned credits and the remaining balance cover the next fare", starting_bank + credits >= fare):
		return
	if not await _command("jump %d" % (loop.unlocked().find("plate") + 1)):
		return
	await _clear_reading()
	if not _tea_check("typed JUMP pays the ordinary October 29 fare", loop.visit_anchor() == "plate"
			and loop.today() == "1929-10-29" and loop.bank_cents() == starting_bank + credits - fare):
		return
	if not _tea_check("the 19:15 plate gate starts closed", clock.minute_of_day() < 1155 and loop.steps_done() == 0):
		return
	CampaignTime.set_frozen_for_tests(false)
	var ready: bool = await _until(func(): return clock.minute_of_day() >= 1155 and loop.steps_done() == 1, 110)
	CampaignTime.set_frozen_for_tests(true)
	if not _tea_check("the installed clock reaches 19:15 under companion pacing", ready):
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
	var hall: Array[Vector3] = [Vector3(-7.1,16,-1.3),Vector3(-6.95,16,-2.225),Vector3(-9,16,-2.2),
		Vector3(-9.45,16,-3.45),Vector3(-9,16,-5),Vector3(-7.6,16,-5),Vector3(-6.95,16,-6.35),
		Vector3(-7.6,16,-7.5),Vector3(-9,16,-7.5)]
	var to_study: Array[Vector3] = [Vector3(-9.75,16,-7.85),Vector3(-9.7,16,-8.65),
		Vector3(-9.7,16,-10.05),Vector3(-9.7,16,-10.37)]
	var to_kitchen: Array[Vector3] = [Vector3(-9.7,16,-10.05),Vector3(-9.7,16,-8.65),Vector3(-9.75,16,-7.8)]
	if not await _walk_all(entry.slice(7) + hall + to_study):
		return
	var page: Node3D = stage.cards["plate_half"]
	if not _tea_check("ordinary doors reach Sacha's study with the plate covered",
			world.player_unit() == "6A" and await _until(func(): return loop.steps_done() == 2) and not page.visible):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	if not await _plate_step("6A_plate_box", 3) or not await _plate_step("6A_cans", 4):
		return
	if not await _walk_all(to_kitchen) or not await _plate_step("6A_light_box", 5):
		return
	if not await _walk_all(to_study) or not await _plate_step("6A_loupe", 6):
		return
	var rack: Array[Vector3] = [Vector3(-9,16,-7.5),Vector3(-7.6,16,-7.5),Vector3(-6.95,16,-6.35),
		Vector3(-7.6,16,-5),Vector3(-9,16,-5),Vector3(-9.45,16,-3.45),Vector3(-9.58,16,-1.82)]
	if not await _walk_all(to_kitchen + rack) or not await _plate_step("6A_plant_print", 7):
		return
	if not _tea_check("the revealed shelf half comes away under the actual pointer", loop.clue_ready() and page.visible
			and await _lift_archive(page.get_meta("grip")) and loop.holds("plate_half")):
		return
	if not _tea_check("typed HOME preserves the half plate and closes the visit", await _command("home")
			and not loop.in_visit() and loop.carried() == ["plate_half"]):
		return
	await _clear_reading()
	entry.reverse()
	if not await _walk_all([Vector3(-9,16,-2.2),Vector3(-6.95,16,-2.225),Vector3(-7.1,16,-1.3)]
			+ entry.slice(0,entry.size()-7)):
		return
	var wall_frame: Transform3D = stage._wall_frame
	var feet: Vector3 = world.adapter.root.to_local(wall_frame.origin + wall_frame.basis.z * .9)
	feet.y = 9.6
	if not await _walk(feet) or not await _pin_and_file("plate_half","6A"):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var item: Dictionary = evidence.get("items", {}).get("plate_half", {})
	_tea_check("the native save retains ten filings and unlocks the last box",
			evidence.get("items", {}).size() == 10 and item.get("pinned",false) and item.get("dated",false)
			and item.get("placed",false) and "box" in loop.unlocked()
			and int(evidence.get("bank_cents",-1)) == starting_bank + credits - fare)

func _plate_step(id: String, expected: int) -> bool:
	return _tea_check("normal pointer advances " + id, await _lift_archive(world.loop_stage.grips[id])
			and world.temporal_loop.steps_done() == expected)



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



