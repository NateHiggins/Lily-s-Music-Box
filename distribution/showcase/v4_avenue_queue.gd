extends "v4_traffic_queue.gd"
## Two independent views of each lane. A live pedestrian delays an actual
## departure before Sun connects. Never seed, freeze or replace a journey.
var journey = -1
var row = {}
var stop_p = 0.
var curb_z = 0.
var sign_x = 1.
var guest_identity = PackedByteArray()


func _live_road(city):
	var jam = city.stand.jam
	return jam.seat > 0 and jam.avenue_data.size() == 292 and city.avenue.authoritative


func _find_car(road):
	for v in road._live:
		if v.id == journey:
			return v
	return {}


func _waiting(v):
	return not v.is_empty() and v.phase == "street" and v.hand == "stop" and (
		v.has("velocity") and v.velocity == 0. and v.speed < .1
	)


func _settled_stop():
	# The drawn body may briefly wait for the next sample during braking.
	# Require a stationary report and a stationary bonnet for the entire hold.
	var deadline = Time.get_ticks_msec() + 16000
	var since = -1
	var anchor = 0.
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var v = _find_car(west)
		if not _live_road(demo) or not _waiting(v):
			since = -1
			continue
		var stamp = Time.get_ticks_msec()
		if since < 0 or absf(v.p - anchor) > .01:
			since = stamp
			anchor = v.p
		elif stamp - since >= 600:
			row["settled_ms"] = stamp - since
			row["stop"] = [v.p, v.speed, v.velocity]
			return true
	return false


func _candidate(required):
	for v in west._live:
		if v.phase != "street" or (required and v.dir != required) or v.speed < 1.25:
			continue
		var kind = west._kinds[v.kind]
		if kind.get("rail", false) or kind.get("signal_arm", []).is_empty():
			continue
		var stand = v.p + kind.extent[1] + 12.
		if stand < -21. or stand > 21. or v.hand != "":
			continue
		var clear = true
		for front in west._live:
			if front.lane_west != v.lane_west or front.phase not in ["street", "stop"]:
				continue
			if front.p > v.p and front.p + west._kinds[front.kind].extent[0] < stand + 5.:
				clear = false
				break
		if clear:
			return v
	return {}


func printing():
	west = demo.world.period_traffic
	east = sun.world.period_traffic
	for city in [demo, sun]:
		var road = city.world.period_traffic
		locate(city, road, Vector3(-3., .1, 3.32))
		look_from(city, road.to_global(Vector3(2., 1., 10.)))
	if not await sign_in(demo):
		return
	a = demo.stand.jam
	verify(await until(func(): return _live_road(demo), 12.), "Moon receives the live avenue")
	metrics["owner"] = a.seat
	metrics["open_house"] = a.open_house
	for lap in 2:
		if failures:
			break
		await _lane_trial(0 if lap == 0 else -sign_x)
		if not failures:
			await tap(panel, KEY_F4)
			await tap(panel, KEY_0)
			verify(await until(func(): return (
				demo.neighbourhood_walkers().is_empty() and sun.neighbourhood_seconds() < 0.
				and not sun.avenue.active and _live_road(demo)
			), 10.), "Sun leaves and Moon keeps driving service")
	if not failures:
		verify(metrics.has("east") and metrics.has("west"), "late arrivals in both directions")
		await _changing_room()
	if failures:
		_report_lane()


func _lane_trial(required):
	verify(sun.neighbourhood_seconds() < 0. and not sun.avenue.active,
		"Sun starts outside Moon's service")
	var found = await until(func(): return not _candidate(required).is_empty(), 115.)
	verify(found, "available lead driver in direction " + str(required))
	if not found:
		return
	var v = _candidate(required)
	journey = v.id
	sign_x = v.dir
	curb_z = 3.5 if v.lane_west else 15.8
	var kind = west._kinds[v.kind]
	var stand = v.p + kind.extent[1] + 12.
	var x = stand * sign_x
	crossing = Vector3(x, west.road_height(x, v.lane_z) + .12, v.lane_z)
	var lane = "west" if v.lane_west else "east"
	row = {"lane": lane, "journey": journey, "kind": kind.id, "speed": v.speed,
		"crossing": str(crossing), "start_time": demo.neighbourhood_seconds()}
	metrics[lane] = row
	locate(sun, east, Vector3(x + sign_x * 2., .1, curb_z))
	locate(demo, west, crossing)
	_face_lane(-3.)
	var braked = await _settled_stop()
	verify(braked, lane + " driver stops for Moon")
	if not braked:
		return
	stop_p = _find_car(west).p
	row["clearance"] = stand - stop_p - kind.extent[1]
	verify(row.clearance > west.PLAYER_RADIUS and row.clearance < 2.6, lane + " bonnet clear")
	if failures:
		return
	await _hold_and_join()
	if failures:
		return
	await together("avenue-" + lane + "-held")
	await _compare_lane()
	if not failures:
		await _pull_away()


func _face_lane(offset):
	var target = Vector3(crossing.x + offset * sign_x, 1.05, crossing.z)
	look_from(demo, west.to_global(target))
	look_from(sun, east.to_global(target))


func _hold_and_join():
	var start = Time.get_ticks_msec()
	var clock = demo.neighbourhood_seconds()
	var boundary = 120. - fposmod(clock + 60., 120.)
	var seconds = maxf(6.4, boundary + .5) if boundary < 12. else 6.4
	row["host_drift"] = 0.
	process_frame.connect(_observe_join)
	while Time.get_ticks_msec() - start < seconds * 1000.:
		await process_frame
	row["held_ms"] = Time.get_ticks_msec() - start
	verify(row.host_drift < .25 and sun.neighbourhood_seconds() < 0.,
		row.lane + " Moon alone holds the original car for over six seconds")
	var joined = not failures and await sign_in(sun)
	if joined:
		b = sun.stand.jam
		if guest_identity.is_empty():
			guest_identity = b.confirmed_id.duplicate()
		row["guest"] = b.seat
		verify(b.seat > 0 and b.seat != a.seat and guest_identity == b.confirmed_id
			and guest_identity.size() == 32 and a.confirmed_id != b.confirmed_id,
			row.lane + " independent, persistent Sun identity")
		verify(await until(func(): return (
			_live_road(sun) and _live_road(demo) and demo.neighbourhood_walkers().size() == 1
			and sun.neighbourhood_walkers().size() == 1 and row.has("arrival")
		), 14.), row.lane + " two active street feeds")
	process_frame.disconnect(_observe_join)
	row["arrival_time"] = demo.neighbourhood_seconds()
	row["crossed_window"] = floori((clock + 60.) / 120.) != floori((row.arrival_time + 60.) / 120.)
	print("AVENUE arrival ", row)
	verify(row.host_drift < .25 and row.get("first_stop", false),
		row.lane + " first authoritative guest frame shows the same held car")


func _observe_join():
	var v = _find_car(west)
	if not _live_road(demo) or not _waiting(v):
		row.host_drift = INF
	else:
		row.host_drift = maxf(row.host_drift, absf(v.p - stop_p))
	if row.has("arrival") or not sun.stand.dedicated or not _live_road(sun):
		return
	var w = _find_car(east)
	row["arrival"] = [] if w.is_empty() else [w.id, w.p, w.speed, w.hand, w.get("velocity")]
	row["first_stop"] = _waiting(w) and absf(w.p - stop_p) < .1


# The native renderer batches bodies and arms by stock, not journey. Look
# near the exact body and shoulder, not merely for any car of the same kind.
func _drawn(road, v):
	if not _waiting(v):
		return false
	var kind = road._kinds[v.kind]
	var pose = road._world_pose(v)
	var frame = road.road_frame(pose[0], pose[1], pose[2])
	var arm = kind.signal_arm
	var shoulder = frame * Vector3(arm[0], arm[1], arm[2])
	var focus = road.to_global(frame.origin + Vector3.UP)
	var camera = road.get_viewport().get_camera_3d()
	return camera.is_position_in_frustum(focus) and (
		_near_instance(road._batches[kind.stock], frame.origin)
		and _near_instance(road._batches["signal_arm"], shoulder)
	)


func _near_instance(batch, at):
	if not batch.is_visible_in_tree():
		return false
	var mesh = batch.multimesh
	for i in mesh.visible_instance_count:
		if mesh.get_instance_transform(i).origin.distance_to(at) < .16:
			return true
	return false


func _compare_lane():
	var held = true
	var peak = 0.
	var speed_gap = 0.
	var samples = 0
	for frame in 24:
		await process_frame
		var v = _find_car(west)
		var w = _find_car(east)
		held = held and _live_road(demo) and _live_road(sun) and _waiting(v) and _waiting(w)
		if not held:
			break
		held = v.paint == w.paint and v.kind == w.kind and v.lane_west == w.lane_west and (
			absf(v.p - stop_p) < .25 and absf(w.p - stop_p) < .1
		)
		for m in west._live:
			for n in east._live:
				if m.id != n.id or m.phase != "street" or n.phase != "street":
					continue
				peak = maxf(peak, absf(m.p - n.p))
				speed_gap = maxf(speed_gap, absf(m.speed - n.speed))
				samples += 1
	row["settled"] = {"samples": samples, "peak_m": peak, "peak_mps": speed_gap}
	print("AVENUE settled ", row.lane, " ", row.settled)
	verify(held and samples >= 24 and peak < 1.5, row.lane + " stopped car and street agree")
	verify(_drawn(west, _find_car(west)) and _drawn(east, _find_car(east)),
		row.lane + " native body and driver stop arm drawn in both views")


func _pull_away():
	locate(demo, west, Vector3(crossing.x - sign_x * 2., .1, curb_z))
	_face_lane(0.)
	# Compare movement to that screen's previous frame. The arrival
	# comparison above checks the two absolute positions independently.
	var last = [_find_car(west).p, _find_car(east).p]
	var now = Time.get_ticks_msec()
	var end = now + 10500
	var excess = 0.
	var gap = 0.
	var moved = false
	var continuous = true
	while now < end and not moved and continuous:
		await process_frame
		var stamp = Time.get_ticks_msec()
		var dt = (stamp - now) * .001
		now = stamp
		moved = true
		for i in 2:
			var v = _find_car(west if i == 0 else east)
			if v.is_empty():
				continuous = false
				break
			var delta_p = v.p - last[i]
			excess = maxf(excess, delta_p - 11. * dt)
			continuous = continuous and delta_p > -.2
			last[i] = v.p
			moved = moved and v.p > stop_p + 3. and v.speed > .9 and v.hand != "stop"
		gap = maxf(gap, absf(last[0] - last[1]))
	row["release"] = {"peak_m": gap, "excess_m": excess, "positions": last}
	print("AVENUE release ", row.lane, " ", row.release)
	verify(moved and continuous and gap < 1.5 and excess < .8,
		row.lane + " original driver pulls away in both views without jumping")
	_face_lane(4.)
	await together("avenue-" + row.lane + "-release")


func _changing_room():
	# Both viewports share a SceneTree. Test the remaining live resident's
	# pause after Sun has left, never claim independent client pausing here.
	var seat = a.seat
	await tap(root, KEY_F5)
	await create_timer(.65).timeout
	verify(paused and a.resting, "changing room suspends the street resident")
	await tap(root, KEY_ESCAPE)
	verify(not paused and await until(func(): return _live_road(demo) and not a.resting, 8.)
		and a.seat == seat, "same seat recovers live avenue after changing")


func _report_lane():
	for city in [demo, sun]:
		var road = city.world.period_traffic
		var cars = []
		for v in road._live:
			cars.append([v.id, v.kind, v.phase, v.p, v.speed, v.hand, v.lane_z, v.get("velocity")])
		var label = "Moon" if city == demo else "Sun"
		metrics[label] = {"transform": str(road.global_transform), "cars": cars,
			"feet": str(road.to_local(city.player.global_position)),
			"time": city.neighbourhood_seconds(), "walkers": str(city.neighbourhood_walkers())}
		print("AVENUE failure ", label, " ", row, " ", metrics[label])


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for file in ["v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel",
		"v4_shared_day", "v4_traffic_queue"]:
		source[file] = FileAccess.get_sha256(folder + "/" + file + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_avenue_queue",
		"scope": "Two rendered views, fresh admission per lane, staged pedestrian approaches.",
		"source": source, "metrics": metrics, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
