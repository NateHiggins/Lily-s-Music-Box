extends "v4_club_lift.gd"
## A host opens the lift and the guest finds it from the opposite end.
func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	var bill = sun.bill.marquee
	verify(await until(func(): return a.lift_enabled and b.lift_enabled, 5.), "eight machines available")
	for side in [-1., 1.]:
		var edge = bill.Doors.WEST if side < 0 else bill.Doors.EAST
		var centre = (bill.Doors.REAR + (bill.Doors.NEWS if side < 0 else bill.Doors.PAWN)) * .5
		var step = bill._street_stop(Vector3(edge + side * 2., 0., 48.))
		verify(is_equal_approx(step.z, centre) and (step.x-edge)*side > 0., "stay on side pavement")
		verify(bill.Doors.admits(bill._street_stop(step)), "side guide leads inside")
	await _approach_lift(demo)
	if failures:
		return
	var hall = sun.parked_bar.post.resident_hall
	var street = sun.world.passage_region
	for side in [-1., 1.]:
		await _side_door(street, hall, bill, side)
		if failures:
			return
	locate(sun, street, Vector3(14., .06, 24.))
	look_from(sun, street.to_global(Vector3(14., 1.35, 29.)))
	verify(await until(func(): return sun.district() == "street" and bill.directions(sun).size() == 8, 7.), "street route ready")
	if failures:
		return
	await tap(root, KEY_F9)
	verify(await until(func(): return b.lift_opening == 0x21, 4.), "public vacancy")
	await tap(panel, KEY_HOME)
	verify(bill.showing, "Home opens the directory")
	await tap(panel, KEY_DOWN)
	verify(bill.follow == 7, "keyboard skips machines without openings")
	await tap(panel, KEY_HOME)
	verify(not bill.showing and bill.follow == 7, "street keeps selected game")
	verify(bill.directions(sun)[7][0].y < -.95, "blue arch is ahead")
	await together("street-compass")
	await reach(sun, street, Vector2(14., 30.))
	verify(await until(func(): return sun.district() == "arcade" and bill.directions(sun).size() == 8, 7.), "eight actual cabinet anchors")
	if failures:
		return
	verify(bill.follow == 7, "keeps the game across front threshold")
	await reach(sun, hall, Vector2(14., 36.))
	await reach(sun, hall, Vector2(14., 40.9))
	var target = hall.to_global(CAR + Vector3.UP * 1.31)
	look_from(sun, target)
	await tap(panel, KEY_HOME)
	var before = bill.directions(sun)[7]
	verify(before[0].y < -.95 and before[1] > 12, "lift ahead across the hall")
	await together("directions")
	await tap(panel, KEY_ESCAPE)
	verify(not bill.showing and bill.follow == -1, "escape clears the guide")
	await _click(JOY_BUTTON_LEFT_STICK)
	await _click(JOY_BUTTON_DPAD_UP)
	verify(bill.showing and bill.follow == 7, "pad selects from the other end")
	await _click(JOY_BUTTON_LEFT_STICK)
	verify(not bill.showing and bill.follow == 7, "fold and keep the bearing")
	look_from(sun, hall.to_global(Vector3(14., 1.31, 38.)))
	await create_timer(.3).timeout
	verify(bill.directions(sun)[7][0].y > .95, "turning around reverses the bearing")
	await together("behind")
	look_from(sun, target)
	await reach(sun, hall, Vector2(14., 48.))
	look_from(sun, target)
	var closer = bill.directions(sun)[7]
	verify(closer[1] < before[1] - 4 and bill.follow == 7, "walk toward the game")
	await together("follow")
	verify(hall.following_game and not hall.house_bill.visible and not hall.post.hint.text.begins_with("Visiting"), "no rival arcade directions")
	await tap(root, KEY_F9)
	verify(await until(func(): return b.lift_opening == 0 and bill.follow == -1, 4.), "withdrawn offer clears the guide")
	verify(await until(func(): return not hall.following_game, 2.), "restore arcade tips on cancellation")
	await tap(root, KEY_F9)
	verify(await until(func(): return b.lift_opening == 0x21, 4.), "second invitation")
	await tap(panel, KEY_HOME)
	await tap(panel, KEY_UP)
	await tap(panel, KEY_HOME)
	await reach(sun, hall, Vector2(14., CAR.z + .18))
	look_from(sun, target)
	verify(await until(func(): return hall.target == MODE and bill.directions(sun)[7][2], 3.), "aim confirms the selected cabinet")
	await together("here")
	await tap(panel, KEY_E)
	verify(await until(func(): return hall.counter.mode == MODE and bill.follow < 0, 3.), "walking up folds the guide")
	await _click(JOY_BUTTON_X)
	verify(await until(func(): return b.lift.phase == 2 and a.lift.phase == 2, 4.), "both players take their seats")
	stats = {"start_metres": before[1], "mid_metres": closer[1]}

func _side_door(street, hall, bill, side):
	var edge = bill.Doors.WEST if side < 0 else bill.Doors.EAST
	var z = (bill.Doors.REAR + (bill.Doors.NEWS if side < 0 else bill.Doors.PAWN)) * .5
	var approach = Vector3(edge + side * 1.5, .06, z)
	locate(sun, street, approach)
	look_from(sun, street.to_global(Vector3(14., 1.35, z)))
	verify(await until(func(): return sun.district() == "street", 4.), "outside side door")
	await tap(root, KEY_F9)
	verify(await until(func(): return b.lift_opening == 0x21, 4.), "side vacancy")
	await tap(panel, KEY_HOME)
	await tap(panel, KEY_DOWN)
	await tap(panel, KEY_HOME)
	verify(bill.follow == 7, "side approach follows game")
	await reach(sun, street, Vector2(edge - side * 2., z))
	verify(await until(func(): return sun.district() == "arcade", 4.), "walked in side entrance")
	if failures:
		return
	var guide = bill.directions(sun)[7]
	verify(bill.follow == 7 and guide[3] and guide[0].y < -.96, "guide keeps clear of side shops")
	await together("west" if side < 0 else "east")
	await reach(sun, hall, Vector2(14. + side * 6., z))
	await reach(sun, hall, Vector2(14., z))
	verify(not bill.directions(sun)[7][3], "guide switches to machine at centre")
	await tap(root, KEY_F9)
	verify(await until(func(): return bill.follow == -1 and bill.flash.contains("Seat gone"), 5.), "withdrawal tells guest to pick again")
	await reach(sun, hall, Vector2(14. + side * 6., z))
	await reach(sun, hall, Vector2(edge - side * 2., z))
	await reach(sun, hall, Vector2(approach.x, z))
	verify(sun.district() == "street", "walked back onto pavement")


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for helper in ["v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel", "v4_club_memory", "v4_club_lift"]:
		source[helper] = FileAccess.get_sha256(folder + "/" + helper + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_arcade_compass",
				"scope": "Two rendered cities, staged street approach, live invitation, walk through arch and join.",
				"source": source,
				"metrics": stats,
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
