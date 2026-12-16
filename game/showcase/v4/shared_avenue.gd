extends RefCounted
## Replay the period drivers on a common timetable. Passenger journeys,
## braking, opposing traffic, turns, hoof beats and warnings remain the
## native road's. No player can submit a vehicle pose or a departure time.
const HZ = 30
const STEP = 1. / HZ
const HISTORY = 120
const DAYS = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
var now = -1.
var active = false
var tick = 0
var walkers: Array[Vector3] = []
var rebuild_ms = 0
var _random_state = 0
var _dispatch = {}
var _civil = -1.


func publish(demo):
	now = demo.neighbourhood_seconds()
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
	var civil = floori(_civil + (second - now) / 60.) if live else floori(second / 2.)
	if _dispatch.get("elapsed", -1) != civil:
		# November 10, 1928 was a Saturday. A reconstruction uses the hour
		# of each departure, even when the last two minutes cross midnight.
		var date = floori(civil / 1440.)
		_dispatch = {
			"elapsed": civil,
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


func advance(road, delta):
	if now < 0.:
		if active:
			active = false
			road._rng.state = _random_state
		return false
	var target = floori(now * HZ)
	var resync = not active or target < tick - HZ or target > tick + 4 * HZ
	var started = 0
	var here = walkers
	if resync:
		started = Time.get_ticks_msec()
		if not active:
			_random_state = road._rng.state
		active = true
		# Rebuild a bounded moving street for late arrivals. A person
		# present today cannot have blocked yesterday's departing bus.
		road._live.clear()
		road._cross.clear()
		walkers = []
		# Use the same first dispatch for arrivals in the same two-minute
		# window. A sliding start could admit an extra trolley whose queue
		# changes every following turn. Centre a window on the opening bell.
		# Keep at least two minutes of history, with under four to replay.
		var window = HISTORY * HZ
		tick = target - posmod(target + (window >> 1), window) - window
	road._shove_cooldown = maxf(0., road._shove_cooldown - delta)
	while tick < target:
		tick += 1
		if tick == target:
			walkers = here
		road._rng.seed = tick * 997 + 1909
		road._advance(STEP)
		road._advance_cross(STEP)
		if tick % HZ == 0:
			dispatch(road, floori(float(tick) / HZ))
	if resync:
		rebuild_ms = Time.get_ticks_msec() - started
	return true
