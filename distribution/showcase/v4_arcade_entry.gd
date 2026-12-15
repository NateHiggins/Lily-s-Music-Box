extends "v4_walk.gd"
## Start outside each approach. Only walk input crosses the sill.
var region
var hall


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_arcade_entry",
				"scope": "One rendered game, staged approaches and real movement",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	f.close()


func survey(label, x, z, tx, tz, ty = 1.7):
	await place(region, Vector3(x, .08, z), Vector3(tx, ty, tz))
	print("SURVEY ", label, " ", demo.district(), " ", region.to_local(demo.player.global_position))
	await shot(label)


func advance_axis(action, axis, goal, sign_of_walk):
	var end = Time.get_ticks_msec() + 8800
	Input.action_press(action)
	while Time.get_ticks_msec() < end:
		await physics_frame
		var at = region.to_local(demo.player.global_position)
		if (at[axis] - goal) * sign_of_walk >= 0.:
			break
	Input.action_release(action)
	await create_timer(.34).timeout
	print(
		"REACHED ",
		action,
		" ",
		region.to_local(demo.player.global_position),
		" ",
		demo.district(),
		" active ",
		hall.is_visible_in_tree()
	)


func live():
	return demo.district() == "arcade" and hall.is_visible_in_tree() and hall.can_process()


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 785.):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	region = demo.world.passage_region
	hall = demo.parked_bar.post.resident_hall
	print("PASSAGE ", region.global_transform, " gateway ", demo.street_scene.gateway)
	await survey("street", 14, 25.4, 14, 36, 2.65)
	aim(region, Vector3(14, 1.61, 14))
	await advance_axis("move_back", 2, 41., 1)
	aim(region, Vector3(14, 1.74, 53.))
	await create_timer(.52).timeout
	await shot("backwards")
	verify(live(), "backwards arrival activates games")
	await advance_axis("move_back", 2, 25.8, -1)
	verify(demo.district() == "street", "back to pavement")
	await place(region, Vector3(14, .06, 25.4), Vector3(24, 1.6, 25.4))
	await advance_axis("move_right", 2, 32., 1)
	verify(live(), "sideways arrival activates games")
	aim(region, Vector3(14, 1.71, 51))
	await advance_axis("move_back", 2, 25.8, -1)
	await place(region, Vector3(14, .06, 25.4), Vector3(14, 1.67, 55.))
	await advance_axis("move_forward", 2, 41., 1)
	verify(live(), "forward arrival activates games")
	await shot("inside")
	if live():
		verify(
			hall.shops.doors.size() == 11 and hall.shops.castings.size() == 11,
			"eleven shops stocked"
		)
		verify(hall.MARKS.size() == 9, "seven permanent stations and two guest stations")
		verify(hall.walkers.size() >= 2, "promenade has walkers")
		print("CARTS ", region.finish.pushcarts.size())
		for i in hall.MARKS.size():
			var mark = hall.MARKS[i]
			await place(hall, Vector3(14., .06, mark.z), mark + Vector3.UP * 1.3)
			verify(hall.target == i, "target " + hall.TITLES[i])
			await shot("station" + str(i))
		await survey("cross", 14, 55., 14, 64.)
		verify(
			(
				region.finish.pushcarts.is_empty()
				and get_nodes_in_group("passage_pushcarts").is_empty()
				and get_nodes_in_group("passage_cart_chains").is_empty()
			),
			"no carts, locks or chains"
		)
		for side in [-1, 1]:
			var tag = "west" if side < 0 else "east"
			var mouth = 59.15 if side < 0 else 59.90
			await survey(tag + "In", 14 + side * 7., mouth, 14 + side * 16., mouth, 1.96)
			await survey(tag + "Wall", 14 + side * 9., mouth, 14 + side * 6., mouth - 1.36, 1.8)
			await survey(tag + "Sill", 14 + side * 11., mouth, 14 + side * 16., mouth)
			await advance_axis("move_forward", 0, 14 + side * 14.46, side)
			verify(
				demo.district() == "street" and not hall.can_process(),
				tag + " walk out into street"
			)
			await survey(tag + "Out", 14 + side * 17., mouth, 14 + side * 11., mouth, 2.42)
			verify(
				demo.district() == "street" and hall.is_visible_in_tree(),
				tag + " street sees into arcade"
			)
			await survey(
				tag + "Corner", 14 + side * 16.7, mouth - 2.46, 14 + side * 11.6, mouth + .97, 2.05
			)
			await place(region, Vector3(14 + side * 15.36, .074, mouth), Vector3(14, 1.62, mouth))
			await advance_axis("move_forward", 0, 14 + side * 9.1, -side)
			verify(live() and demo.bar_scene.post.encore == hall, tag + " enter from pavement")
			await shot(tag + "Return")
			aim(region, Vector3(14, 1.55, mouth))
			await advance_axis("move_forward", 0, 14., -side)
			verify(
				absf(region.to_local(demo.player.global_position).x - 14.) < .58 and live(),
				tag + " cross aisle clear"
			)
		for i in hall.shops.doors.size():
			var door = hall.shops.doors[i]
			var frame = hall.global_transform.affine_inverse() * door.global_transform
			var ctr = frame * Vector3.RIGHT
			var to_counter = hall.shops.marks[i].origin + Vector3.UP * .26
			await place(
				hall,
				ctr + frame.basis.z * (1.23 if i >= 8 else 1.38) + Vector3.UP * .061,
				ctr - frame.basis.z * 2. + Vector3.UP * 1.58
			)
			var axis = 2 if i >= 8 else 0
			var travel = -signf(frame.basis.z[axis])
			await advance_axis("move_forward", axis, ctr[axis] + travel * .91, travel)
			var at = hall.to_local(demo.player.global_position)
			verify(
				hall.shops.room(at) == i and hall.shops.castings[i].is_visible_in_tree(),
				"walk into " + hall.shops.TRADES[i][1]
			)
			aim(hall, to_counter)
			await create_timer(.22).timeout
			await shot("shop" + str(i))
	_save_checks()
	quit(failures)
