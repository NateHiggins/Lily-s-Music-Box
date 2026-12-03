extends RefCounted
## Iris receives Rhea at her own door. Admission belongs to this actual call.
const HOST := "iris_bell"
const GUEST := "rhea_sato"
const WAIT := "visit:5C:reception"
const STUDIO := "visit:5C:studio_call"
const GREET := "unit:studio_reception"
const HOST_STUDIO := "unit:studio"
const START := 970.0
const END := 1000.0
const HOST_ROUTE := ["f03_stair_clear", "f03_stair_foot", "f04_half_west", "f04_half_east",
		"f04_stair_top", "f04_stair_clear", "f04_stair_foot", "f05_half_west", "f05_half_east",
		"f05_stair_top", "f05_stair_clear", "f05_core_south_via_f05_stair_clear", "f05_core_south",
		"f05_core_lane", "entry_out", "entry_in", "vestibule", "f05_c_vestibule_main_opening_a",
		"f05_c_vestibule_main_opening_b", "wp_4", "main", "f05_c_main_studio_opening_a"]
const GUEST_STUDIO := [Vector3(-4.0, 12.8, 5.95), Vector3(-5.04, 12.8, 5.55), Vector3(-5.04, 12.8, 4.60)]

enum Phase { WAITING, GREETING, RECEIVED, LEAVING, FINISHED }
var _world: Node3D
var _host: Node
var _guest: Node
var _door: DoorProp
var _phase := Phase.WAITING
var _day := ""
var _campaign: Dictionary = {}
var _inside_called := false
var _host_at_exit := false
var _in_window := false
var _visit := false


func setup(world: Node3D) -> bool:
	var host := world.resident_routes.get(HOST) as Node
	var guest := world.resident_routes.get(GUEST) as Node
	if host == null or guest == null or not guest.identities.has(HOST_ROUTE[0]):
		return false
	for mark: String in HOST_ROUTE:
		if not host.identities.has(mark):
			return false
	var shared_mark: String = HOST_ROUTE[0]
	var first: int = host.identities[shared_mark]
	if not host.graph.get_point_position(first).is_equal_approx(
			guest.graph.get_point_position(guest.identities[shared_mark])):
		return false
	for index in range(1, HOST_ROUTE.size()):
		if not host.graph.are_points_connected(host.identities[HOST_ROUTE[index - 1]],
				host.identities[HOST_ROUTE[index]]):
			return false
	for leaf: DoorProp in host._doors:
		if is_instance_valid(leaf) and leaf.unit == "5C" and leaf.door_kind == "apartment_entry":
			_door = leaf
			break
	if not is_instance_valid(_door):
		return false
	_world = world
	_host = host
	_guest = guest
	_install_route()
	return true


func _install_route() -> void:
	var frame: Node3D = _world.adapter.root
	var prior: int = _guest.identities[HOST_ROUTE[0]]
	for index in range(1, HOST_ROUTE.size()):
		var mark: String = HOST_ROUTE[index]
		var host_id: int = _host.identities[mark]
		var vertex: int = _guest._point("iris_call:" + mark, _host.graph.get_point_position(host_id))
		if mark == "f05_core_lane":
			# On the public approach, off the sweep of the outward-swinging leaf.
			var wait: int = _guest._point("iris_call:wait", frame.to_global(Vector3(-1.75, 12.8, 2.58)))
			_guest.graph.connect_points(prior, wait)
			prior = wait
			_guest.places[WAIT] = "iris_call:wait"
		_guest.graph.connect_points(prior, vertex)
		prior = vertex
	for index in GUEST_STUDIO.size():
		var vertex: int = _guest._point("iris_call:studio_%d" % index, frame.to_global(GUEST_STUDIO[index]))
		_guest.graph.connect_points(prior, vertex)
		prior = vertex
	_guest.places[STUDIO] = "iris_call:studio_2"
	_host.places[GREET] = "vestibule"
	_guest._doors.append(_door)


func _case_available(resident: String) -> bool:
	var case_id := RealityCases.case_for_resident(resident)
	return case_id.is_empty() or str(RealityState.case_state(case_id).get("stage", "unseen")) not in ["active", "reopened"]


func _matches_overlap(info: Dictionary, minute: float) -> bool:
	if info.get("day") != "sat" or minute < START or minute >= END:
		return false
	var timetable: ScheduleDirector = _world.resident_presence
	var iris := timetable.resolve(HOST, "sat", minute, int(info.doy), bool(info.first_sat), info)
	var rhea := timetable.resolve(GUEST, "sat", minute, int(info.doy), bool(info.first_sat), info)
	return iris.get("place") == HOST_STUDIO and iris.get("activity") == "work" \
			and rhea.get("place") == "unit" and rhea.get("activity") == "rest" \
			and _case_available(HOST) and _case_available(GUEST)


func _guest_inside() -> bool:
	var feet: Vector3 = _guest.actor.global_position
	if _world.unit_at_world(feet) == "5C":
		return true
	var local := _door.to_local(feet)
	var inner: Vector3 = _host.graph.get_point_position(_host.identities["entry_in"])
	var side := signf(_door.to_local(inner).z)
	return absf(local.y) < .3 and local.x >= -.28 and local.x <= _door.width + .28 \
			and absf(local.z) < .55 and local.z * side > -.30


func tick(historical: bool, arrived: Callable) -> void:
	if not is_instance_valid(_door) or not is_instance_valid(_host.actor) or not is_instance_valid(_guest.actor):
		return
	var clock: CampaignClock = _world.campaign_clock
	var info := clock.day_info()
	var day := "%s/%s" % [info.get("year", 0), info.get("doy", 0)]
	var inside := _guest_inside()
	if day != _day or not is_same(_campaign, RealityState.data) or historical != _visit:
		_day = day
		_campaign = RealityState.data
		_visit = historical
		_phase = Phase.LEAVING if inside else Phase.WAITING
		_inside_called = false
		_host_at_exit = false
	_in_window = not historical and info.get("valid", false) and _matches_overlap(info, clock.minute_of_day())
	if historical:
		return
	if not _in_window and _phase in [Phase.GREETING, Phase.RECEIVED]:
		_phase = Phase.LEAVING if inside else Phase.FINISHED
	match _phase:
		Phase.WAITING:
			if _in_window and _guest.destination == WAIT and arrived.call(GUEST):
				_phase = Phase.FINISHED if _door.leaf_state == "locked" else Phase.GREETING
		Phase.GREETING:
			if _door.leaf_state == "locked":
				_phase = Phase.FINISHED
			elif _host.destination == GREET and arrived.call(HOST) \
					and _door.request_passage(_host.actor, HOST) and _door.is_ready_for_passage():
				_phase = Phase.RECEIVED
		Phase.RECEIVED:
			if not inside and _door.leaf_state == "locked":
				_phase = Phase.FINISHED
			elif _host.destination == HOST_STUDIO and arrived.call(HOST):
				_inside_called = true
		Phase.LEAVING:
			if not inside:
				_phase = Phase.FINISHED
			elif _door.leaf_state == "locked":
				_host_at_exit = true
				if _host.destination == GREET and arrived.call(HOST):
					_door.request_passage(_host.actor, HOST)
			elif _host_at_exit and _door.is_ready_for_passage():
				_host_at_exit = false


func whereabouts(resident: String) -> Dictionary:
	if _visit or _phase == Phase.FINISHED or (not _in_window and _phase != Phase.LEAVING):
		return {}
	if resident == HOST:
		if _phase == Phase.GREETING or _host_at_exit:
			return _block(GREET, "receives Rhea at her own door")
		if _phase in [Phase.WAITING, Phase.RECEIVED] or (_phase == Phase.LEAVING and _host.destination == GREET):
			return _block(HOST_STUDIO, "makes room for Rhea in the studio")
	elif resident == GUEST:
		if (_phase == Phase.RECEIVED and _inside_called) or (_phase == Phase.LEAVING and _host_at_exit):
			return _block(STUDIO, "calls on Iris for a few minutes")
		return _block(WAIT, "waits for Iris at the entry")
	return {}


func _block(place: String, detail: String) -> Dictionary:
	return {"place": place, "activity": "socializing", "outfit": "street", "detail": detail,
		"start_min": START, "end_min": END, "source": "iris_studio_call"}
