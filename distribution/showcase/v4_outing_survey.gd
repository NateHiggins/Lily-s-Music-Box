extends "v4_walk.gd"
## One solo city. Exercise venue transitions and the real local train once.
## Stage the feet within each district. This probes playable standing room
## and input at the marks, not an end-to-end pedestrian route between them.
const Score = preload("res://showcase/v4/outing_score.gd")
const VENUES = ["roof", "street", "shop", "arcade", "bar", "overlook"]
const SIZES = [6, 9, 8, 7, 7, 6]
const OFFSETS = [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]


class TestDaybook:
	extends "res://showcase/v4/daybook.gd"
	var edition = 0

	func day(_d):
		return edition


var calendar = TestDaybook.new()
var card
var road
var dates = [{}, {}, {}, {}, {}, {}]
var survey = {}
var unreachable = []
var offsets = []
var count = 0


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810.):
		verify(false, "world ready")
		_finish()
		return
	await press(KEY_1)
	card = demo.bill.daily
	verify(demo.table.mode == Table.SOLO and not demo.bill.menu and not demo.negative.visible
		and not demo.table.net and not demo.stand.jam.net, "solo roof without sockets")
	demo.daybook = calendar
	calendar.start(demo)
	for day in 365:
		var page = Score.page(day)
		if not dates[page.place].has(page.spot):
			dates[page.place][page.spot] = day
	verify(dates.map(func(group): return group.size()) == SIZES, "all six district lists")
	if failures:
		_finish()
		return
	demo._finish_roof(false)
	var landed = await until(func(): return (demo.street_scene
		and demo.street_scene.phase == demo.street_scene.Phase.WALK), 24.)
	verify(landed, "roof jump finishes at street level")
	if not landed:
		_finish()
		return
	road = demo.street_scene
	road.house.next_practice = 99999.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _district(1)
	await _district(2)
	await _indoors(3)
	await _indoors(4)
	await _overlook()
	verify(survey.size() == 37 and count == 37, "37 physical stops and 37 open and fold cycles")
	verify(not demo.table.net and not demo.stand.jam.net, "no connection during survey")
	_finish()


func _indoors(index):
	var arcade = index == 3
	var zone = VENUES[index]
	var entrance = road.gateway if arcade else Vector3(4.875, .03, 27.)
	await place(road.bar, entrance + Vector3.UP * .08, entrance + Vector3(0., 1.4, 3.))
	if not demo.bar_scene:
		road._enter(false, arcade)
	var ready = await until(func(): return (demo.district() == zone
		and demo.player.is_physics_processing()), 5.)
	verify(ready, "admitted to " + zone)
	if ready:
		if not arcade:
			verify(demo.bar_scene.act == demo.bar_scene.Act.BEFORE_SHOW, "pre-show bar")
		await _district(index)
		if not arcade:
			verify(not demo.bar_scene.post.on_stage, "bar visit stayed off stage")
	if demo.bar_scene:
		if demo.bar_scene.post.encore:
			demo.bar_scene.post.encore.leave(true)
		else:
			demo.return_to_street(true)
	verify(await until(func(): return road.phase == road.Phase.WALK, 3.),
		"return to street from " + zone)


func _overlook():
	var rail = road.house.exterior.railway
	await place(rail, Vector3(79., 16.8, 5.87), Vector3(79., 18., 9.2))
	Input.action_press("move_forward")
	var boarded = await until(func(): return rail.riding, 5.)
	Input.action_release("move_forward")
	verify(boarded, "board Eastern Plaza local on foot")
	if not boarded:
		return
	var arrived = await until(func(): return rail.at_far and not rail.riding, 42.)
	verify(arrived, "local arrives at Overlook")
	if arrived:
		await _district(5)


func _district(index):
	for spot in dates[index]:
		var day = dates[index][spot]
		calendar.edition = day
		var page = Score.page(day)
		var checks_here = []
		var ok = false
		for axis in OFFSETS:
			var offset = axis * minf(.92, page.radius * .83)
			var result = await _try_stance(day, page, offset)
			checks_here.append(result)
			ok = result.opened and result.folded
			if ok or not result.folded:
				break
		survey[spot] = {
			"day": day, "wanted": VENUES[index], "target": str(page.target),
			"radius": page.radius, "attempts": checks_here
		}
		print("OUTING SURVEY ", spot, " ", JSON.stringify(survey[spot]))
		verify(ok, "%s / %s floor, range, arrival, End and fold" % [VENUES[index], spot])
		if ok:
			count += 1
			if checks_here.size() > 1:
				offsets.append(spot)
		else:
			unreachable.append(spot)
			await shot("unreachable_%03d" % day)


func _try_stance(day, page, offset):
	var target = page.target
	var here = target + offset
	var face = target + Vector3.UP * 1.15
	if offset == Vector3.ZERO:
		face += Vector3.FORWARD * 2.
	var frame = demo.world.bar_region
	stage(frame, frame.to_local(here + Vector3.UP * .13), frame.to_local(face))
	# A little over a free fall from the staging height plus a full
	# physics and presentation tick to update the district and arrival.
	await create_timer(.24).timeout
	await process_frame
	var p = demo.player
	var feet = p.global_position
	var distance = feet.distance_to(target)
	var result = {
		"offset": str(offset), "zone": demo.district(), "feet": str(feet),
		"metres": distance, "floor": p.is_on_floor(), "day": card.day,
		"arrival": card.arrival, "available": card.available(demo.bill),
		"opened": false, "folded": not card.showing
	}
	if not (result.floor and result.zone == VENUES[page.place]
			and distance <= page.radius and absf(feet.y - target.y) < .31
			and card.day == day and card.page.spot == page.spot
			and card.arrival == 1 and not card.showing):
		return result
	_end_key()
	await process_frame
	await process_frame
	result.opened = (card.showing and card.arrival == 1 and card.turn == 1
		and card.day == day and demo.district() == VENUES[page.place]
		and p.is_on_floor() and p.global_position.distance_to(target) <= page.radius)
	if card.showing:
		_end_key()
		await process_frame
	result.folded = not card.showing
	return result


func _end_key():
	for down in [true, false]:
		var e = InputEventKey.new()
		e.keycode = KEY_END
		e.physical_keycode = KEY_END
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func _finish():
	print("OUTING TOTAL ", count, " / 37, adjusted ", offsets, ", failed ", unreachable)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_outing_survey",
		"scope": "Solo feet staged at 37 non-roof stops with venue and train transitions",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"metrics": {"count": count, "adjusted": offsets, "failed": unreachable, "marks": survey},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
	quit(failures)
