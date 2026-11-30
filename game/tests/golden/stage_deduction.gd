extends "res://tests/golden/route_stairs.gd"

func walk_first_deduction() -> void:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	if not _tea_check("the witnessed campaign restores one filed and one carried clue",
			loop.filed("order_slip") and loop.carried() == ["nurse_note"] and not loop.in_visit()):
		return
	var home: Array[Vector3] = [
		Vector3(-8.3,9.6,0)]
	var frame: Transform3D = stage._wall_frame
	var wall_feet: Vector3 = world.adapter.root.to_local(frame.origin + frame.basis.z * .9)
	wall_feet.y = 9.6
	if not await _walk_all(home + [wall_feet]):
		return
	hand = Hand.new()
	add_child(hand)
	hand.player = player
	if not await _pin_and_file("nurse_note", "1D"):
		return
	for door_node: Node in world.find_children("*", "", true, false):
		if door_node is DoorProp and DoorKeyring.unit_for(door_node) in ["4A", "4C", "4D"]:
			print("FLAT DOOR ", door_node.name, " unit=", DoorKeyring.unit_for(door_node), " leaf=", door_node.leaf_state, " passage=", door_node.passage_allowed())
	var allowance_clock: CampaignClock = world.campaign_clock
	for n: int in range(6):
		if loop.bank_cents() + loop.economy.book().cash >= loop.fare_cents("friday"):
			break
		var day := int(allowance_clock.elapsed_minutes() / 1440.0) + 1
		var before: int = loop.bank_cents()
		var credit: int = loop.allowance_cents()
		var key := "stipend:%d" % day
		if not _tea_check("the companion banks the real allowance on day %d" % day,
				allowance_clock.advance_to(day * 1440.0) and await _until(func(): return loop.ledger().transactions.has(key))
				and loop.bank_cents() == before + credit):
			return
	var care_owner: Node = world.get_node("Caretaking")
	var open_care: Array = care_owner.economy.book().care.keys().filter(func(care_id: String) -> bool: return not str(care_owner.economy.book().care[care_id].request).is_empty())
	print("CARE REQUESTS OPEN ", open_care.size(), " ", open_care.slice(0, 8))
	var fare: int = loop.fare_cents("friday")
	var deposit: int = maxi(0, fare - loop.bank_cents())
	print("FARE STATE fare=", fare, " bank=", loop.bank_cents(), " cash=", loop.economy.book().cash, " deposit=", deposit, " unlocked=", loop.unlocked(), " today=", loop.today(), " minute=", world.campaign_clock.minute_of_day(), " elapsed=", world.campaign_clock.elapsed_minutes())
	if not _tea_check("the earlier transcript and ordinary funds provide the next fare",
			"friday" in loop.unlocked() and loop.economy.book().cash >= deposit):
		return
	if deposit > 0 and not await _command("deposit %d" % deposit):
		return
	var bank: int = loop.bank_cents()
	if not await _command("jump %d" % (loop.unlocked().find("friday") + 1)):
		return
	if not _tea_check("the normal JUMP opens July 19 and pays exactly its fare",
			loop.visit_anchor() == "friday" and loop.today() == "1929-07-19"
			and bank - loop.bank_cents() == fare and loop.steps_done() == 0):
		return
	await _clear_reading()
	if not _tea_check("the route book is not available before 18:40",
			world.campaign_clock.minute_of_day() < 1120 and not stage.cards["route_leaf"].visible):
		return
	# The live clock owner and its authored pacing, not a test-seeded date,
	# take the player to the wait target. Hold only after that gate is earned.
	CampaignTime.set_frozen_for_tests(false)
	var reached_gate := func():
		return loop.visit_anchor() == "friday" and world.campaign_clock.minute_of_day() >= 1120 and loop.steps_done() == 1
	var arrived: bool = await _until(reached_gate, 85.0)
	CampaignTime.set_frozen_for_tests(true)
	if not _tea_check("the companion's normal pacing reaches the 18:40 gate", arrived):
		return
	var across: Array[Vector3] = [Vector3(-8.3,9.6,0), Vector3(-6.65,9.6,0),
		Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,3.15),
		Vector3(-.85,9.6,3.15),Vector3(-.85,9.6,4.55),Vector3(-.85,9.6,7.05),
		Vector3(-.2,9.6,7.1),Vector3(1.2,9.6,7.1),Vector3(2.1,9.6,7.15),
		Vector3(2.1,9.6,8.55),Vector3(3.1,9.6,9.35)]
	if not await _walk_all(across):
		return
	if not _tea_check("walking through the real 4C door completes the arrival gate",
			world.player_unit() == "4C" and await _until(func(): return loop.steps_done() == 2)):
		return
	if not _tea_check("the actual jersey lift uncovers Cam's route leaf",
			await _lift_near(stage.grips["4C_jersey"]) and loop.clue_ready()):
		return
	var page: Node3D = stage.cards["route_leaf"]
	var grip: Node = page.get_meta("grip")
	var extra: Array[Vector3] = []
	var held: bool = await _lift_near(grip) and loop.holds("route_leaf")
	for stance: Vector3 in [Vector3(2.48,9.6,9.32), Vector3(2.59,9.6,9.86)]:
		if held:
			break
		if not await _walk(stance):
			return
		extra.append(stance)
		held = await _lift_near(grip) and loop.holds("route_leaf")
	if not _tea_check("the normal hand takes Cam's exposed route leaf", held):
		return
	across.reverse()
	extra.reverse()
	if not await _walk_all(extra.slice(1) + across):
		return
	if not await _command("home"):
		return
	await _clear_reading()
	if not _tea_check("HOME keeps both prior filings and the new leaf",
			not loop.in_visit() and loop.filed("nurse_note") and loop.filed("order_slip")
			and loop.carried() == ["route_leaf"]):
		return
	if not await _walk(wall_feet) or not await _pin_and_file("route_leaf", "4C"):
		return
	if not _tea_check("first string pull selects the actual filed order slip",
			await _lift_near(stage.wall_cards["order_slip"].get_meta("grip"))
			and stage.string_from == "order_slip"):
		return
	if not _tea_check("joining the physical route leaf makes the first deduction",
			await _lift_near(stage.wall_cards["route_leaf"].get_meta("grip"))
			and loop.joined("order_slip", "route_leaf") and "notebook" in loop.unlocked()):
		return
	RealityState.flush_background_saves()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	var evidence: Dictionary = saved.get("temporal", {})
	var items: Dictionary = evidence.get("items", {})
	var fully_filed := func(item: Dictionary):
		return item.get("pinned", false) and item.get("dated", false) and item.get("placed", false)
	_tea_check("the native save retains the first deduction and all three filings",
			"she_asked_first" in evidence.get("deductions", []) and items.size() == 3
			and items.values().all(fully_filed))


func _pin_and_file(id: String, where: String) -> bool:
	var loop: Node = world.temporal_loop
	var stage: Node = world.loop_stage
	if not _tea_check("the actual carried paper is pinned: " + id,
			stage.tucked_item == id and await _lift_near(stage.tucked_grip) and loop.pinned(id)):
		return false
	var tag: Node = stage.loose_tag_grip
	var day: int = loop.item_day(id)
	if not _tea_check("the physical timeline files the clue's date: " + id,
			await _move_grip(tag, stage.loose_tag.global_position,
				stage.year_length() * float(day) / loop.days_in_year()) and loop.dated(id)):
		return false
	if not _tea_check("the filed card yields its string: " + id,
			await _lift_near(stage.wall_cards[id].get_meta("grip")) and stage.string_from == id):
		return false
	return _tea_check("the physical map files the right apartment: " + where,
			await _lift_near(stage.cell_pins[where].get_meta("grip")) and loop.filed(id))
