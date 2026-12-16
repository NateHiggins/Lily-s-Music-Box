extends RefCounted
## Replay the period drivers on a common timetable. Passenger journeys,
## braking, opposing traffic, turns, hoof beats and warnings remain the
## native road's. No player can submit a vehicle pose or a departure time.
const HZ = 30
const STEP = 1. / HZ
const OPENING = 19 * 120  # world.gd OPENING_BELL, including private tables
const HISTORY = 120
const YEAR_MINUTES = 365 * 1440
const DAYS = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
var now = -1.
var active = false
var tick = 0
var walkers: Array[Vector3] = []
var rebuild_ms = 0
var warming = false
var authoritative = false
var _club
var _service = preload("res://showcase/v4/avenue_service.gd").new()
var _prefix: Array[Dictionary] = []
var _branches: Array[Dictionary] = []
var _requested = -1
var _cost_us = 0
var _dispatch = {}
var _civil = -1.


func publish(demo):
	now = demo.neighbourhood_seconds()
	_club = demo.stand.jam if demo.stand.dedicated else null
	_civil = demo.civil_minute() if demo.has_method("civil_minute") else -1.
	walkers.clear()
	if now < 0. or demo.district() != "street":
		return
	var road = demo.world.period_traffic
	walkers.append(road.to_local(demo.player.global_position))
	for point in demo.neighbourhood_walkers():
		walkers.append(road.to_local(point))


# Roll exactly once per departure slot. A local horn, a trolley spark or
# a longer queue must not consume a later cab's colour or destination.
func dispatch(road, second):
	var live = _civil >= 0.
	var civil = floori(second / 2.)
	if live:
		# Subtract elapsed seconds before flooring, including the fractional
		# minute of arrival. Wrap negative prelude dates in the playable year.
		# Epsilon only absorbs cancellation at a whole minute.
		civil = posmod(floori(_civil + (second - now) / 60. + 1e-8), YEAR_MINUTES)
	if _dispatch.get("elapsed", -1) != civil or _dispatch.live != live:
		# November 10, 1928 was a Saturday. Older tables stay on scaled time.
		var date = floori(civil / 1440.)
		_dispatch = {
			"elapsed": civil,
			"live": live,
			"day": DAYS[posmod(date + (5 if live else 0), DAYS.size())],
			"minute_of_day": posmod(civil, 1440),
			"month": preload("res://showcase/v4/daybook.gd").month_for(date) if live else 11
		}
	var personal = road._now
	road._now = _dispatch
	var flow = road._flow_per_minute()
	var rng = road._rng
	var capacity = int(road.data.timing.max_vehicles)
	# The two tracks carry opposite services. In the shared city the
	# trolley headways follow the roster, compressed for a walking visit.
	if road.rail:
		var hour = floori(_dispatch.minute_of_day / 60.)
		var gap = maxi(1, int(road.rail.data.headway_minutes[hour]) * 15)
		for track in 2:
			if posmod(second - track * (gap >> 1), gap) != 0:
				continue
			if road._live.size() >= capacity:
				break
			rng.seed = second * 317 + 1789 + track
			road._live.append(road.rail_journey(road.rail.kind_index, track == 0))
	# Even at closing time keep the native maximum-wait guarantee.
	var pitch = maxi(2, mini(int(road.data.timing.max_wait), roundi(60. / maxf(1., flow))))
	if posmod(second, pitch) == 0 and road._live.size() < capacity:
		rng.seed = second * 883 + 2917
		var index = road._pick()
		if index >= 0:
			road._live.append(road._journey(index, rng.randf() < .5))
	rng.seed = second * 641 + 1823
	if rng.randf() < flow * road.data.lod.cross_flow_scale / 60.:
		var remaining = road._cross_accum
		road._cross_accum = 0.
		road._spawn_cross(STEP)
		road._cross_accum = remaining
	road._now = personal


# No live nodes, meshes or voices in the replay. These arrays only ever
# contain one road's worth of moving traffic. The native random stream is
# restored after each slice, so going offline needs no clock or RNG repair.
func reset(_road):
	authoritative = false
	_service.reset()
	active = false
	warming = false
	tick = 0
	_requested = -1
	_prefix = []
	_branches = []
	_dispatch = {}


func _begin(road, restart):
	if restart:
		# Even a single extra horse at 1.4 m/s can change the queue for many
		# departures. Every arrival starts before the same opening bell.
		tick = (OPENING - HISTORY) * HZ
		_prefix = []
		_branches = []
		_dispatch = {}
	else:
		# Resuming the same session after a long pause: the last simulated tick
		# is already a checkpoint. Do not replay the entire club from day one.
		_prefix = road._live.duplicate(true)
		_branches = road._cross.duplicate(true)
	active = true
	warming = true
	_cost_us = 0
	rebuild_ms = 0


func _steps(road, target, deadline):
	while tick < target:
		tick += 1
		road._rng.seed = tick * 997 + 1909
		road._advance(STEP)
		road._advance_cross(STEP)
		if tick % HZ == 0:
			dispatch(road, floori(float(tick) / HZ))
		if deadline and Time.get_ticks_usec() >= deadline:
			break


# Never transfer the hidden queue through a crossing pedestrian. Give it
# another frame to pass while the visible road continues yielding normally.
func _clear(road):
	if road._live.is_empty():
		return false
	for person in walkers:
		if not road._shares_road_level(person):
			continue
		for car in road._live:
			if car.phase != "street" and car.phase != "stop":
				continue
			var kind = road._kinds[car.kind]
			if absf(person.z - car.lane_z) > kind.width * .5 + .5:
				continue
			var along = car.dir * person.x - car.p
			if along > kind.extent[0] - .5 and along < kind.extent[1] + 1. + car.speed * .4:
				return false
	return true


func _catch_up(road, target, delta):
	var start = Time.get_ticks_usec()
	var shown = road._live
	var crossing = road._cross
	var here = walkers
	road._live = _prefix
	road._cross = _branches
	# A person here now could not hold up yesterday's departures.
	walkers = []
	# Standalone, unmounted simulations have no frame loop or visible drivers.
	# In the city keep the working native road on screen throughout the replay.
	var budget = clampi(roundi(delta * 150000.), 2500, 6000)
	_steps(road, target, start + budget if road.is_inside_tree() else 0)
	walkers = here
	_cost_us += Time.get_ticks_usec() - start
	rebuild_ms = ceili(_cost_us * .001)
	if tick >= target and _clear(road):
		warming = false
		_prefix = []
		_branches = []
		return
	_prefix = road._live
	_branches = road._cross
	road._live = shown
	road._cross = crossing


func advance(road, delta):
	if now >= 0. and _club and not _club.avenue_data.is_empty():
		if not authoritative:
			reset(road)
		if _service.update(road, _club, now, delta):
			authoritative = true
			active = true
			return true
		reset(road)
	elif authoritative:
		reset(road)
	if now < 0.:
		if active:
			reset(road)
		return false
	var target = floori(now * HZ)
	if not active or target < _requested - HZ:
		_begin(road, true)
	elif not warming and target > tick + 4 * HZ:
		_begin(road, false)
	_requested = target
	var personal = road._rng.state
	if warming:
		_catch_up(road, target, delta)
	else:
		_steps(road, target, 0)
	road._rng.state = personal
	if warming:
		# The owner runs _step(delta) on the original cars, including warnings,
		# pedestrian safety and trolley arrivals, until the single handoff.
		return false
	road._shove_cooldown = maxf(0., road._shove_cooldown - delta)
	return true
