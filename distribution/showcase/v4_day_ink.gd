extends RefCounted
## Both seats are on the public side. Observe a whole exchange without
## setting the service clock, moving a player or forcing a rider to spawn.
const Trips = preload("res://showcase/ink_commute.gd")


func same_stop(first, second):
	var t = fposmod(first.age, Trips.HEADWAY)
	var u = fposmod(second.age, Trips.HEADWAY)
	return (
		t >= 10.45 and t <= 11.85 and u >= 10.45 and u <= 11.85
		and absf(first.age - second.age) <= .35
	)


func service_at(stop, run, open):
	if not stop.inside or not stop.station.is_visible_in_tree() or stop.last_run != run % 2:
		return false
	if stop.doors.is_empty() or stop.liveries[run % 2].is_empty():
		return false
	for side in 2:
		for part in stop.liveries[side]:
			if part.visible != (side == run % 2):
				return false
	for leaf in stop.doors:
		var travel = absf(leaf[0].position.x - leaf[1])
		if absf(travel - (.95 if open else 0.)) > .01:
			return false
	return true


func returning_seat(run):
	for slot in Trips.MANIFEST.size():
		var resident = Trips.MANIFEST[slot]
		var destination = slot + Trips.return_offset(resident)
		if posmod(destination - run, Trips.MANIFEST.size()) == 0:
			return resident
	return -1


func on_platform(city, seat):
	var actor = city.orchestra.neighbours.actors[seat]
	return (
		actor.travelling and actor.node.is_visible_in_tree()
		and actor.mark.get_meta("seat") == seat
		and actor.node.get_parent() == city.orchestra.neighbours
	)


func drawn_on_time(city, seat):
	var residents = city.orchestra.neighbours
	var t = residents.actors[seat].draw.get_instance_shader_parameter("street_time")
	if t == null:
		return false
	return (
		absf(t - residents.route_time) < .03
		and absf(t * 12. - roundf(t * 12.)) < .1
		and absf(t - city.street_scene.subway.age) < .22
	)


func position_of(city, seat):
	var stop = city.street_scene.subway
	return stop.station.to_local(city.orchestra.neighbours.actors[seat].node.global_position)


func compare(test, a, b):
	var first = a.street_scene.subway
	var second = b.street_scene.subway
	var mounted = first.inside and second.inside and first.train != second.train
	test.verify(mounted, "separate local trains and both public platforms open")
	if not mounted:
		return
	var arrived = await test.until(func(): return same_stop(first, second), 39.)
	test.verify(arrived, "same train arrives on both clocks")
	if not arrived:
		print("LOCAL missed stop ", first.age, " / ", second.age)
		return
	var run = floori(first.age / Trips.HEADWAY)
	var incoming = Trips.MANIFEST[run % Trips.MANIFEST.size()]
	var outgoing = returning_seat(run)
	print("LOCAL stop ", run, " ages ", first.age, " / ", second.age,
		" arriving ", incoming, " boarding ", outgoing)
	test.verify(
		service_at(first, run, true) and service_at(second, run, true),
		"matching livery and every train door open"
	)
	test.verify(
		first.train.position.distance_to(Vector3(1.31, 0., -4.92)) < .01
		and second.train.position.distance_to(first.train.position) < .01,
		"both trains stop on their platform marks"
	)
	var roster = true
	for city in [a, b]:
		var cast = city.orchestra.neighbours.actors
		roster = roster and cast.size() == 45 and cast.has(incoming) and cast.has(outgoing)
		test.verify(
			absf(city.street_scene.subway.age - city.neighbourhood_seconds()) < .25,
			("Moon" if city == a else "Sun") + " station follows the shared day"
		)
	test.verify(roster and incoming != outgoing, "both casts contain all 45 seats and both riders")
	if not roster:
		return
	for seat in [incoming, outgoing]:
		var role = "alighting" if seat == incoming else "boarding"
		test.verify(
			on_platform(a, seat) and on_platform(b, seat),
			"same visible " + role + " resident and touch socket"
		)
		test.verify(
			drawn_on_time(a, seat) and drawn_on_time(b, seat),
			role + " cels follow the shared 12 fps drawing"
		)
		test.verify(
			position_of(a, seat).distance_to(position_of(b, seat)) < .97,
			role + " resident within a walking step across views"
		)
	var start = position_of(a, incoming)
	var back = position_of(a, outgoing)
	await test.together("passenger")
	var at = run * Trips.HEADWAY
	var crossed = await test.until(
		func(): return minf(first.age, second.age) >= at + 14.15, 6.
	)
	for city in [a, b]:
		crossed = (
			crossed and on_platform(city, incoming) and on_platform(city, outgoing)
			and position_of(city, incoming).z > maxf(1., start.z + 1.)
			and position_of(city, outgoing).z < minf(.15, back.z - 1.)
		)
	test.verify(crossed, "both commuters cross the turnstiles in opposite directions")
	var away = await test.until(
		func(): return minf(first.age, second.age) >= at + 20.7, 11.
	)
	test.verify(
		away and service_at(first, run, false) and service_at(second, run, false)
		and first.train.position.x > 3. and second.train.position.x > 3.,
		"both trains close up and leave after the exchange"
	)
	for city in [a, b]:
		var cast = city.orchestra.neighbours.actors
		test.verify(
			not cast[incoming].node.visible and not cast[outgoing].node.visible,
			("Moon" if city == a else "Sun") + " has no ghost riders after departure"
		)
