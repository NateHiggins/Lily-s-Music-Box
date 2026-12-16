extends "v4_enamel.gd"
## Two independent street views, staggered admission and different personal
## skies. Stage the kerbs, never a vehicle, schedule, rider or network clock.
var metrics = {}
var west
var east


func printing():
	verify(demo.neighbourhood_seconds() < 0. and sun.neighbourhood_seconds() < 0.,
		"solo streets use their original clocks")
	for city in [demo, sun]:
		var road = city.world.period_traffic
		locate(city, road, Vector3(-3. if city == demo else 3., .1, 3.32))
		look_from(city, road.to_global(Vector3(2., 1., 10.)))
	if not await sign_in(demo):
		return
	a = demo.stand.jam
	await create_timer(4.2).timeout
	verify(demo.neighbourhood_seconds() > 0. and sun.neighbourhood_seconds() < 0.,
		"first city in service before the guest arrives")
	if not await sign_in(sun):
		return
	b = sun.stand.jam
	for city in [demo, sun]:
		city.skywatch.take_back(city)
		city.preview_clock.seek(380. if city == demo else 1280.)
	look_from(demo, demo.player.global_position + Vector3(0, 9, 1))
	look_from(sun, sun.player.global_position + Vector3(0, 9, 1))
	var present_now = await until(func(): return (
		demo.neighbourhood_walkers().size() == 1 and sun.neighbourhood_walkers().size() == 1
	), 6.)
	verify(present_now, "one other street walker per client")
	await create_timer(2.).timeout
	print("DAY clocks ", demo.neighbourhood_seconds(), " ", sun.neighbourhood_seconds(),
		" sky ", demo.preview_clock.minute_of_day(), " ", sun.preview_clock.minute_of_day(),
		" public ", demo.public_minute(), " ", sun.public_minute())
	verify(absf(demo.preview_clock.minute_of_day() - sun.preview_clock.minute_of_day()) > 500.,
		"separate preview skies")
	verify(absf(demo.public_minute() - sun.public_minute()) < .35, "public hands agree")
	verify(absf(demo.neighbourhood_seconds() - sun.neighbourhood_seconds()) < .18,
		"late street clock matches")
	west = demo.street_scene.house.exterior.blocks
	east = sun.street_scene.house.exterior.blocks
	verify(west.timetable and east.timetable and west.timetable != east.timetable,
		"separate motor controllers")
	verify(west.motors.size() == 21 and east.motors.size() == 21, "all outer services present")
	if not west.timetable or not east.timetable:
		return
	await avenue()
	await cross()
	await trains()
	await cast()
	await crossing_main()
	var old = a.coins
	sun.stand.clear()
	verify(await until(func(): return demo.neighbourhood_walkers().is_empty(), 4.),
		"no ghost walker on departure")
	await create_timer(.6).timeout
	verify(sun.neighbourhood_seconds() < 0. and not sun.avenue.active and not east.timetable
		and sun.errands.shifts.shared_seconds < 0., "guest resumes local drivers and shifts")
	verify(demo.neighbourhood_seconds() > 0. and demo.avenue.active and a.coins == old,
		"remaining city keeps its service without a charge")


func avenue():
	var r = demo.world.period_traffic
	var t = sun.world.period_traffic
	for city in [demo, sun]:
		look_from(city, city.world.period_traffic.to_global(Vector3(12., 1., 9.)))
	await together("avenue")
	var same = 0
	var common = 0
	var total = 0
	var far = 0.
	var skid = 0.
	for frame in 60:
		await process_frame
		var cars = {}
		for item in r._live:
			cars[item.id] = item
		for car in t._live:
			total += 1
			if not cars.has(car.id):
				continue
			common += 1
			var other = cars[car.id]
			var p = r._world_pose(other)
			var q = t._world_pose(car)
			var diff = Vector2(p[0],p[1]).distance_to(Vector2(q[0],q[1]))
			if car.kind == other.kind and car.paint == other.paint and diff < 1.5:
				same += 1
			far = maxf(far, diff)
		for i in west.motors.size():
			var m = west.motors[i]
			var span = m.half_road
			var gap = wrapf(m.travel - east.motors[i].travel, -span, span)
			skid = maxf(skid, absf(gap))
	metrics["avenue"] = [same, common, total, far, skid, demo.avenue.rebuild_ms, sun.avenue.rebuild_ms]
	print("DAY road ", metrics.avenue)
	verify(r != t and r.timetable.active and t.timetable.active, "two live period streets")
	verify(total >= 60 and same >= .95 * total, "same main road vehicles and liveries in motion")
	verify(skid < .95, "all 21 outer journeys agree within a metre")


func approaching():
	for vehicle in demo.world.period_traffic._live:
		if vehicle.phase != "street" or absf(vehicle.p) > 24. or vehicle.speed < 4.5:
			continue
		for other in sun.world.period_traffic._live:
			if vehicle.id == other.id and other.phase == "street" and absf(vehicle.p - other.p) < 1.:
				return [vehicle, other]
	return []


func crossing_main():
	var road = demo.world.period_traffic
	var there = sun.world.period_traffic
	var moving = await until(func(): return not approaching().is_empty(), 35.)
	verify(moving, "matching free driver at central crossing")
	if not moving:
		return
	var pair = approaching()
	var v = pair[0]
	var w = pair[1]
	var hood = road._kinds[v.kind].extent[1]
	var stand = v.p + hood + 12.
	var x = stand * v.dir
	locate(demo, road, Vector3(x + v.dir * 2., .09, 3.5 if v.lane_west else 15.8))
	locate(sun, there, Vector3(x, .1, v.lane_z))
	look_from(demo, road.to_global(Vector3(x - v.dir * 3., .94, v.lane_z)))
	look_from(sun, there.to_global(Vector3(x - v.dir * 5., 1.18, v.lane_z)))
	var halted = await until(func(): return (
		v.speed < .08 and w.speed < .08 and v.hand == "stop" and w.hand == "stop"
	), 6.)
	print("DAY central ", road._kinds[v.kind].id, " stop ", halted,
		" front gaps ", stand - hood - v.p, " ", stand - hood - w.p,
		" feet ", there.to_local(sun.player.global_position))
	verify(halted, "both native drivers stop for Sun in the road")
	if halted:
		await together("traffic")
		verify(absf(v.p - w.p) < .4 and stand > v.p + hood and stand > w.p + hood,
			"both bonnets remain clear")
		metrics["central"] = [road._kinds[v.kind].id, stand - hood - v.p, stand - hood - w.p]
	locate(sun, there, Vector3(x, .09, 3.5 if v.lane_west else 15.8))
	verify(halted and await until(func(): return v.speed > 1. and w.speed > 1., 4.),
		"both central drivers pull away")


func clear_lane():
	for i in [7] + west.motors[7].peers:
		var m = west.motors[i]
		if not m.car.visible or m.speed < 3.:
			continue
		var at = west.road_pose(m.line, m.travel)
		var ahead = at.origin + at.basis.x * 11.
		if absf(at.basis.x.z) > .99 and ahead.z > -216. and ahead.z < -155.:
			return i
	return -1


func cross():
	for city in [demo, sun]:
		var blocks = city.street_scene.house.exterior.blocks
		locate(city, blocks, Vector3(-4.2, .11, -184.))
		look_from(city, blocks.to_global(Vector3(0, 1., -178.)))
	var clear = await until(func(): return clear_lane() >= 0, 22.)
	verify(clear, "moving car on the western straight")
	if not clear:
		return
	var i = clear_lane()
	var car = west.motors[i]
	var other = east.motors[i]
	var pose = west.road_pose(car.line, car.travel)
	var stop = pose.origin + pose.basis.x * 11.
	locate(sun, east, stop + Vector3.UP * .12)
	locate(demo, west, Vector3(-4.6, .12, stop.z + pose.basis.x.z * 3.))
	look_from(sun, east.to_global(pose.origin + Vector3.UP))
	look_from(demo, west.to_global(stop - pose.basis.x * 3. + Vector3.UP))
	var halted = await until(func(): return (
		car.signal == "stop" and car.speed < .1 and other.signal == "stop" and other.speed < .1
	), 6.)
	print("DAY brake ", i, " ", car.speed, "/", other.speed, " ", car.signal, "/", other.signal,
		" ", west.to_local(demo.player.global_position), " ", east.to_local(sun.player.global_position),
		" car ", car.car.position, " ", other.car.position)
	verify(halted, "both drivers signal and stop for the same walker")
	if halted:
		await together("brake")
		var gap = (car.car.transform.affine_inverse() * stop).x - car.spec.extent[1]
		metrics["crossing"] = [gap, car.car.position.distance_to(other.car.position)]
		verify(gap > .68 and gap < 2.5, "visible front clearance at the crossing")
		verify(car.car.position.distance_to(other.car.position) < .6,
			"both sides agree where the bumper stopped")
	locate(sun, east, Vector3(-4.3, .12, stop.z))
	verify(halted and await until(func(): return car.speed > 2. and other.speed > 2., 4.),
		"both drivers resume after the walker clears")
	await together("release")


func trains():
	for city in [demo, sun]:
		var station = city.street_scene.subway
		station.enter()
		locate(city, station.station, Vector3(.25 if city == demo else -.25, .05, 4.34))
		look_from(city, station.station.to_global(Vector3(0, 1., -2.)))
	await create_timer(.8).timeout
	var ink = load(folder + "/v4_day_ink.gd").new()
	await ink.compare(self, demo, sun)
	var obs = demo.street_scene.subway
	locate(demo, obs.station, Vector3(0, .05, 1.76))
	look_from(demo, obs.station.to_global(Vector3(0, 1., 0.)))
	await process_frame
	await tap(root, KEY_E)
	verify(obs.inside and obs.refused > 0. and sun.street_scene.subway.refused <= 0.,
		"pass refusal belongs to its holder and neither player boards")
	for city in [demo, sun]:
		city.street_scene.subway.leave()


func aligned():
	for i in 2:
		var one = demo.errands.passers[i]
		var two = sun.errands.passers[i]
		var duty = demo.errands.shifts.current_ids
		if duty.size() < 2 or duty != sun.errands.shifts.current_ids or one.resident_id != duty[i]:
			return false
		if (one.resident_id != two.resident_id
			or one.global_position.distance_to(two.global_position) > .65):
			return false
	return true


func cast():
	var first = demo.errands
	var second = sun.errands
	for city in [demo, sun]:
		var road = city.world.period_traffic
		locate(city, road, Vector3(0., .1, 3.32))
		look_from(city, road.to_global(Vector3(0, 8., 3.)))
	var ready = await until(
		func(): return first.passers.size() == 2 and second.passers.size() == 2, 7.
	)
	verify(ready, "both city and shop shifts staffed")
	if not ready:
		return
	var same = await until(aligned, 25.)
	verify(first.shifts.hour == second.shifts.hour and first.shifts.hour ==
		posmod(floori(demo.neighbourhood_seconds() / 120.), 24), "work shifts independent of sky")
	for i in 2:
		var x = first.passers[i]
		var y = second.passers[i]
		print("DAY walker ", x.resident_id, " ", y.resident_id, " ", x.global_position, " ",
			y.global_position, " ", x.get_meta("walk_time"), " ", y.get_meta("walk_time"))
	verify(same, "current roster and both routes on both screens")
	metrics["roster"] = [first.shifts.hour, first.passers[0].resident_id, first.passers[1].resident_id]
	for city in [demo, sun]:
		look_from(city, city.errands.passers[0].global_position + Vector3.UP * 1.3)
	await together("neighbour")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_shared_day",
		"scope": "Two street views in one Windows process. Staged pedestrian and camera approaches.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "metrics": metrics, "status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
