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
		Vector3(-11.95,9.6,7.25), Vector3(-9.8,9.6,7.25), Vector3(-9.8,9.6,5.5),
		Vector3(-10.05,9.6,4.0), Vector3(-10.05,9.6,2.25),Vector3(-10.8,9.6,2.25),
		Vector3(-10.8,9.6,0), Vector3(-8.3,9.6,0), Vector3(-6.65,9.6,0),
		Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),Vector3(1.925,9.6,-3.4)]
	var stairs: Array[Vector3] = []
	for floor: float in [6.4, 3.2, 0.0]:
		stairs.append_array([Vector3(3.975,floor+3.2,-3.4),Vector3(3.975,floor+1.6,1.3),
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
