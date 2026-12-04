extends Node
## Authored visit activity, beneath the existing clock, route and dialogue owners.
## Phase time selects a destination; only the route's actual arrival admits a
## performance. No evidence, trust, inventory, door key or calendar writes here.
const Momentum := preload("res://scripts/characters/momentum.gd")
const SOURCE := "res://data/temporal/performances.json"
const Encounters := preload("res://scripts/characters/loop_encounters.gd")
const MarginStationery := preload("res://scripts/characters/mail_margin_scene.gd")
const RadioListening := preload("res://scripts/characters/radio_listening_scene.gd")
const CourierPause := preload("res://scripts/characters/courier_pause_scene.gd")
const StudioCall := preload("res://scripts/characters/iris_studio_call.gd")
const StudioActing := preload("res://scripts/characters/iris_studio_acting.gd")
const PriceCoffee := preload("res://scripts/characters/price_coffee_scene.gd")
const PriceShelf := preload("res://scripts/building/orison_v2_price_landing_shelf.gd")
const Checkout := preload("res://scripts/characters/lobby_checkout_scene.gd")
const LaundryActing := preload("res://scripts/characters/laundry_cuff_acting.gd")
const VISIT_PAIRS := {"tea": ["mae_kessler", "nadia_quell"], "box": ["mae_kessler", "nadia_quell"],
		"drama": ["cal_dwyer", "juno_kells"]}
# Machine-local floor mark, measured against the actual table/neighbor stock.
# The route's final edge faces the machine; presentation never moves/turns her.
const SEWING_FEET := Vector3(.50, 0, -.52)
const SEWING_REACH_M := .08
const BENCH_REVEAL_FOCUS := "historical:bench_slide"
const PLATE_INSPECTION_FOCUS := "historical:plate_loupe"
const PLATE_STUDY_PLACE := "unit:plate_study"

static func sewing_position_ready(body: Node3D, machine: Node3D, require_facing := true) -> bool:
	if not is_instance_valid(body) or not is_instance_valid(machine) or not machine.is_visible_in_tree(): return false
	var feet := machine.to_local(body.global_position)
	if absf(feet.y) > .08 or Vector2(feet.x-SEWING_FEET.x, feet.z-SEWING_FEET.z).length() > SEWING_REACH_M: return false
	if not require_facing: return true
	var toward := (machine.global_position-body.global_position).slide(Vector3.UP).normalized()
	var facing := body.global_basis.z.slide(Vector3.UP).normalized()
	return not toward.is_zero_approx() and facing.dot(toward) >= .98

var world: Node3D
var loop: Node
var conversations: ResidentConversations
var data: Dictionary = {}
var errors: Array[String] = []
var _identity := ""
var _campaign: Dictionary = {}
var _ordinary_day := ""
var ordinary: RefCounted
var _talk_encounter: Dictionary = {}
var _standing_speaker: AnimatedResident
var _standing_yaw := 0.0
var _standing_elapsed := 0.0
var _standing_from := 0.0
var _standing_span := -1.0
var _standing_node := ""
var _standing_voice: LoopVoicePlayback
var _listener_attention: Node
var _listener_point := Vector3.ZERO
var _authored_listener_focus := false
var _heard: Dictionary = {}
var _phase_ends: Dictionary = {}
var _work_stations: Dictionary = {}
var _presenting: Dictionary = {}
var _gaze: Dictionary = {}
var _poll := 0.0
var _price_guest_received := false
var _price_coffee: PriceCoffee
var _price_coffee_cue := ""
var _margin: MarginStationery
var _margin_encounter: Dictionary = {}
var _margin_offer := ""
var _margin_reverse := ""
var _margin_turned := false
var _margin_until := 0.0
var _radio_listening: RadioListening
var _radio_listening_cues: Dictionary = {}
var _courier_pause: CourierPause
var _checkout: Node3D
var checkout_refusal := ""
var _courier_cues: Dictionary = {}
var _studio_call: StudioCall
var _studio_acting: StudioActing
var _laundry_acting: LaundryActing
var _talk_phase := ""
var _baseline_body_id := 0
var _guest_waits: Dictionary = {}


func setup(runtime: Node3D, temporal: Node, talk: ResidentConversations) -> bool:
	world = runtime
	loop = temporal
	conversations = talk
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if parsed is not Dictionary:
		errors.append("unreadable performance data")
		return false
	data = parsed
	if int(data.get("schema_version", 0)) != 1 or data.get("profiles") is not Dictionary \
			or data.get("anchors") is not Dictionary:
		errors.append("invalid performance schema")
		return false
	for resident: String in data.profiles:
		var profile: Variant = data.profiles[resident]
		if profile is not Dictionary or profile.get("topic") is not String or profile.get("line") is not String:
			errors.append("invalid profile: " + resident)
			continue
		var activities: Variant = profile.get("activities", {})
		if activities is not Dictionary:
			errors.append("invalid profile activities: " + resident)
			continue
		for activity: String in activities:
			var reply: Variant = activities[activity]
			if activity.is_empty() or reply is not Dictionary or not (reply.get("topic") is String) \
					or not (reply.get("line") is String) or reply.topic.strip_edges().is_empty() or reply.line.strip_edges().is_empty():
				errors.append("invalid activity reply: " + resident + "/" + activity)
	for anchor: String in loop.table.anchors:
		var spec: Variant = data.anchors.get(anchor)
		if spec is not Dictionary or spec.get("actors") is not Dictionary:
			errors.append("missing anchor: " + anchor)
			continue
		for resident: String in spec.actors:
			var phases: Variant = spec.actors[resident]
			if phases is not Array or phases.is_empty():
				errors.append("missing phases: " + anchor + "/" + resident)
				continue
			var ends := PackedFloat64Array()
			var previous := 0.0
			for phase: Variant in phases:
				if phase is not Dictionary or not (typeof(phase.get("until")) in [TYPE_INT, TYPE_FLOAT]):
					errors.append("invalid phase: " + anchor + "/" + resident)
					continue
				for field: String in ["place", "activity", "focus", "topic", "line"]:
					if phase.get(field) is not String:
						errors.append("missing phase field: " + field)
				if float(phase.until) <= previous:
					errors.append("non-increasing phases: " + anchor + "/" + resident)
				previous = float(phase.until)
				ends.append(previous)
			if not _phase_ends.has(anchor):
				_phase_ends[anchor] = {}
			_phase_ends[anchor][resident] = ends
			if not is_equal_approx(previous, float(loop.table.anchors[anchor].minutes)):
				errors.append("phases do not cover visit: " + anchor + "/" + resident)
	if not errors.is_empty():
		return false
	ordinary = Encounters.new()
	if not ordinary.setup(world, conversations, _arrived):
		errors.append_array(ordinary.errors)
		return false
	# These visits already exist in the timetable; reuse their hosts' actual
	# graph geometry, not an invented straight line through the flats.
	# Off-travel room endpoints keep a parked guest off the host's kitchen
	# path. Do not park them on a transit waypoint merely to compose a two-shot.
	_extend_visit("nadia_quell", "mae_kessler", "visit:6C", "tea_guest")
	_extend_visit("juno_kells", "cal_dwyer", "visit:5B", "alcove")
	_extend_visit("juno_kells", "cal_dwyer", "visit:5B:listening", "listening_guest")
	if world.has_method("unit_at_world") and world.get("campaign_clock") != null:
		var call := StudioCall.new()
		if call.setup(world):
			_studio_call = call
		_studio_acting = StudioActing.new()
		_studio_acting.setup(world, _studio_call)
		ordinary.readiness[StudioActing.ENCOUNTER] = _studio_acting.can_start.bind(_arrived)
		ordinary.readiness[Checkout.ENCOUNTER] = func(): return not Checkout.ready_routes(world).is_empty()
	add_to_group("loop_performances")
	loop.bind_study_shift_start(plate_study_start)
	loop.changed.connect(_sync_visit)
	if conversations != null:
		conversations.conversation_started.connect(_on_speaker_started)
		conversations.conversation_ended.connect(_on_speaker_ended)
	_sync_visit()
	return true


## Full V2 composition supplies the cast, calendar and collision world.
func install_yard_tableau() -> void:
	var tableau := preload("res://scripts/characters/adela_discovery_tableau.gd").new()
	tableau.configure(world, loop)
	add_child(tableau)


func _extend_visit(guest: String, host: String, place: String, arrival_node: String) -> void:
	var visitor: Node = world.resident_routes.get(guest)
	var resident: Node = world.resident_routes.get(host)
	if visitor == null or resident == null or visitor.places.has(place):
		return
	var target := int(resident.identities.get(arrival_node, -1))
	if target < 0:
		push_warning("loop visit has no arrival vertex: " + host + "/" + arrival_node)
		return
	var shared: Dictionary = {}
	for host_id: int in resident.graph.get_point_ids():
		for guest_id: int in visitor.graph.get_point_ids():
			if resident.graph.get_point_position(host_id).distance_squared_to(visitor.graph.get_point_position(guest_id)) < 0.000001:
				shared[host_id] = guest_id
				break
	if shared.is_empty():
		push_warning("loop visit has no shared route: " + guest + " -> " + host)
		return
	var mapped := shared.duplicate()
	for host_id: int in resident.graph.get_point_ids():
		if not mapped.has(host_id):
			mapped[host_id] = visitor._point(place + ":" + str(host_id), resident.graph.get_point_position(host_id))
	for host_id: int in resident.graph.get_point_ids():
		for next: int in resident.graph.get_point_connections(host_id):
			# Distinct host identities may share one physical point. Their
			# zero-length edge vanishes when both alias the same guest vertex.
			if int(mapped[host_id]) == int(mapped[next]):
				continue
			if not visitor.graph.are_points_connected(int(mapped[host_id]), int(mapped[next])):
				visitor.graph.connect_points(int(mapped[host_id]), int(mapped[next]))
	if not mapped.has(target):
		return
	# The identity may already have been a shared point, so explicitly alias it.
	var identity := place + ":arrival"
	visitor.identities[identity] = int(mapped[target])
	visitor.places[place] = identity
	for door: DoorProp in resident._doors:
		if is_instance_valid(door) and not visitor._doors.has(door):
			visitor._doors.append(door)
	# npc_set_open still requires real access. This grants no key or invitation.



## The phase selects the task; route/seat owners alone admit its physical posture.
func sewing_phase_requested(resident: String) -> bool:
	if resident != "lena_ortiz" or loop == null or str(loop.visit_anchor()) != "button": return false
	var route: Node = world.resident_routes.get(resident)
	if not is_instance_valid(route) or route.outside or route.force_destination != "" or route.destination != "unit:sewing": return false
	var phase := phase_for(resident)
	if phase.get("place") != "unit:sewing" or phase.get("activity") != "work" or phase.get("focus") != "2B_sewing_machine": return false
	var case_id := RealityCases.case_for_resident(resident)
	return case_id.is_empty() or str(RealityState.case_state(case_id).get("stage", "unseen")) not in ["active", "reopened"]


## Standing approach eligibility, before any chair lease has the body.
func sewing_work_target(resident: String) -> Node3D:
	if resident != "lena_ortiz" or loop == null or str(loop.visit_anchor()) != "button" or not _arrived(resident): return null
	var route: Node = world.resident_routes[resident]
	if route.actor.has_method("_loop_seated") and route.actor._loop_seated(): return null
	var phase := phase_for(resident)
	if route.destination != "unit:sewing" or phase.get("place") != "unit:sewing" or phase.get("activity") != "work" or phase.get("focus") != "2B_sewing_machine": return null
	if conversations != null and conversations._active_resident == resident: return null
	var case_id := RealityCases.case_for_resident(resident)
	if not case_id.is_empty() and str(RealityState.case_state(case_id).get("stage", "unseen")) in ["active", "reopened"]: return null
	var machine: Node3D = world.adapter.resolve("2B_sewing_machine") as Node3D
	return machine if sewing_position_ready(route.actor as Node3D, machine, false) else null


func phase_for(resident: String) -> Dictionary:
	if loop == null or not loop.in_visit():
		return {}
	return phase_at(str(loop.visit_anchor()), resident, float(loop.loop_minutes()))


## Pure sampling for live visits and out-of-order film pickups. The exclusive
## ends belong to the validated authored phases, including fractional minutes.
func phase_at(anchor: String, resident: String, minute: float) -> Dictionary:
	if not is_finite(minute) or minute < 0.0:
		return {}
	var ends: PackedFloat64Array = _phase_ends.get(anchor, {}).get(resident, PackedFloat64Array())
	var i := ends.bsearch(minute, false)
	if i == ends.size():
		return {}
	var phase: Dictionary = data.anchors[anchor].actors[resident][i].duplicate()
	phase["phase_id"] = "%s:%s:%d" % [anchor, resident, i]
	phase["start"] = ends[i - 1] if i > 0 else 0.0
	return phase


func plate_study_start() -> float:
	var start := 0.0
	for phase: Dictionary in data.anchors.get("plate", {}).get("actors", {}).get("sacha_reed", []):
		if phase.place == PLATE_STUDY_PLACE and phase.activity == "work":
			return start
		start = float(phase.until)
	return -1.0


## Empty means inherit the current agenda, including sleep and hard work blocks.
func whereabouts(resident: String) -> Dictionary:
	if _studio_call != null and not loop.in_visit() and resident in [StudioCall.HOST, StudioCall.GUEST]:
		var block := _studio_call.whereabouts(resident)
		if not block.is_empty():
			return block
	var phase := phase_for(resident)
	if phase.is_empty() or str(phase.place).is_empty():
		return {}
	var route: Node = world.resident_routes.get(resident)
	if route == null or not route.places.has(str(phase.place)):
		return {} # Never silently send an unsupported target to the away exit.
	var anchor: Dictionary = loop.table.anchors[loop.visit_anchor()]
	var parts := str(anchor.start).split(":")
	var minute := int(parts[0]) * 60 + int(parts[1])
	var destination := str(phase.place)
	# Teresa finds Adela first. A late or obstructed nurse cannot be overtaken
	# by Omar just because three clock minutes have passed.
	if destination == "visit:yard_electrician" and route.destination != destination and not witness_present("teresa_vale"):
		return {}
	var activity := str(phase.activity)
	# Hosts clear the shared approach while a scheduled guest comes through.
	# The guest yields to the real body, so a slow/blocked host never gets walked
	# through. Once the guest reaches the off-travel endpoint, normal work resumes.
	var guest := "nadia_quell" if resident == "mae_kessler" else "juno_kells" if resident == "cal_dwyer" else ""
	# A host in the middle of her own dedicated line stays put: her route is
	# halted for the reply, so yielding now would only read as a departure and
	# cut a sentence she has not moved away from. She makes room once it ends.
	var host_speaking := conversations != null and conversations.performance_active() \
			and conversations._active_resident == resident
	if not guest.is_empty() and not host_speaking:
		var visitor := phase_for(guest)
		if not visitor.is_empty() and str(visitor.place).begins_with("visit:") and not witness_present(guest):
			var key := str(visitor.phase_id)
			if not _guest_waits.has(key):
				_guest_waits[key] = 0.0
			# Make room for an arrival, but do not abandon the host's own work
			# forever when a real lock or obstruction prevents the visitor.
			if float(_guest_waits[key]) < 30.0:
				destination = "unit:kitchen"
				activity = "chores"
	return {"place": destination, "activity": activity,
			"start_min": minute + float(phase.start), "end_min": minute + float(phase.until),
			"source": "loop_performance"}


func allow_step(resident: String, next: Vector3) -> bool:
	if loop == null or not loop.in_visit():
		return true
	# Only the authored host/guest pair has a coordinated waiting destination.
	# Applying symmetric yielding to unrelated corridor traffic would stop both
	# approaching residents forever: this is not a general crowd controller.
	var pair: Array = VISIT_PAIRS.get(str(loop.visit_anchor()), [])
	if resident not in pair or not str(phase_for(str(pair[1])).get("place", "")).begins_with("visit:"):
		return true
	var route: Node = world.resident_routes.get(resident)
	if route == null or route.actor == null:
		return true
	var at: Vector3 = route.actor.global_position
	for other: String in pair:
		if other == resident or not world.resident_routes.has(other):
			continue
		var other_route: Node = world.resident_routes[other]
		var body: Node3D = other_route.actor as Node3D
		if body == null or other_route.outside or not body.is_visible_in_tree():
			continue
		if absf(next.y - body.global_position.y) > 0.65:
			continue
		var now_gap := Vector2(at.x - body.global_position.x, at.z - body.global_position.z).length()
		var next_gap := Vector2(next.x - body.global_position.x, next.z - body.global_position.z).length()
		if next_gap < 0.72 and next_gap < now_gap - 0.00001 and not route.squeeze.permits(route.actor, body):
			return false # Moving apart is always permitted; no new sidestep geometry.
	return true


func _visit_identity() -> String:
	if loop == null or not loop.in_visit():
		return ""
	var ledger: Dictionary = loop.ledger()
	var visit: Dictionary = ledger.visit
	var record: Dictionary = ledger.anchors.get(str(visit.anchor), {})
	return "%s|%s|%s|%d|%d" % [visit.anchor, str(float(visit.left_at)), str(float(visit.loop_started)),
			int(record.get("paid", 0)), int(record.get("loops", 0))]


func _sync_visit() -> void:
	var current := _visit_identity()
	var day := conversations.today() if conversations != null else ""
	if current == _identity and is_same(_campaign, RealityState.data) and day == _ordinary_day:
		return # A strict-object order fault is not a new visit or a new performance.
	# A validated live load replaces the document even when it returns to the
	# same visit and minute. Its transient presentation must match a fresh load.
	_campaign = RealityState.data
	_ordinary_day = day
	_identity = current
	_heard.clear()
	# A restored closed leaf stays closed after the brothers have met.
	# Each new date or distinct loop visit is a fresh appointment.
	var reception: Dictionary = _campaign.get("price_reception", {})
	_price_guest_received = not day.is_empty() and reception.get("day") == day and reception.get("visit") == current
	_guest_waits.clear()
	_talk_phase = ""
	_talk_encounter = {}
	_clear_price_coffee()
	_clear_margin()
	_clear_courier_pause()
	_clear_checkout()
	_clear_laundry_acting()
	if _studio_acting != null:
		_studio_acting.release()
	_release_listener()
	if conversations != null:
		conversations.cancel_for_transition()
	_clear_activities()
	var tableau: Node=get_node_or_null("AdelaDiscoveryTableau")
	if tableau!=null:tableau.refresh() # Includes validated same-visit load/data replacement.
	# Existing bodies walk from their actual positions toward the reconstructed
	# phase. No visible teleport on jump, home, load or immediate rerun.


## True when this visit's performance has sent `resident` to a place and their
## body has actually arrived there. A mystery thread that names a witness in
## `present` (S14: Nadia in 6C) asks this, so a line is never said by someone
## still on the stair.
func witness_present(resident: String) -> bool:
	var place := str(phase_for(resident).get("place", ""))
	if loop == null or not loop.in_visit() or place.is_empty():
		return false
	# Arrival must be at THIS phase's place: a body settled at an earlier
	# destination reads as arrived until the route next samples its schedule.
	var route: Node = world.resident_routes.get(resident)
	if route == null or str(route.destination) != place:
		return false
	return _arrived(resident)


func _arrived(resident: String) -> bool:
	var route: Node = world.resident_routes.get(resident)
	if not is_instance_valid(route) or not is_instance_valid(route.actor) or not route.actor.is_visible_in_tree() \
			or route.outside or route.desired_id < 0 or route.current_id != route.desired_id \
			or not route.path.is_empty() or route.force_destination != "":
		return false
	if resident == "mae_kessler" and route.has_method("appraisal_admitted") and route.appraisal_admitted(): return true
	if route.actor._walking: return false
	if route.has_method("sewing_seat_arrived") and route.sewing_seat_arrived(): return true
	return route.actor.global_position.distance_to(route.graph.get_point_position(route.desired_id)) < 0.15


func _can_address(block: Dictionary) -> bool:
	return str(block.get("place", "")) not in ["", "out"] and block.get("activity", "") not in ["sleeping", "dressing", "shower"]


func _line_for(resident: String, entry_admitted := false) -> Dictionary:
	return _line_with_history(resident, _heard, entry_admitted)


func _line_with_history(resident: String, heard: Dictionary, entry_admitted := false) -> Dictionary:
	if resident == "mina_vale":
		return {}
	if not _arrived(resident) and not (entry_admitted and not world.resident_routes.has(resident)):
		return {}
	var block: Dictionary = world.resident_whereabouts(resident)
	var activity := str(block.get("activity", ""))
	if not _can_address(block):
		return {}
	var phase := phase_for(resident)
	if not phase.is_empty():
		# Inherited travel/arrival phases deliberately have no replacement line.
		if str(phase.place).is_empty() or block.get("place", "") != phase.place:
			return {}
		var route: Node = world.resident_routes.get(resident)
		if route == null or route.destination != str(phase.place):
			return {}
	else:
		var encounter: Dictionary = ordinary.for_resident(resident, str(loop.visit_anchor()) if loop.in_visit() else "", heard)
		if not encounter.is_empty():
			return encounter
		var profile: Dictionary = data.profiles.get(resident, {})
		var body_route: Node = world.resident_routes.get(resident)
		var replies: Dictionary = profile.get("activities", {})
		# During a timetable change the old endpoint can still be settled.
		# Use its ordinary greeting until the actor reaches the new work.
		if body_route != null and body_route.destination != block.get("place", ""):
			phase = profile.duplicate()
		else:
			phase = (replies.get(activity, profile) as Dictionary).duplicate()
		phase["phase_id"] = "baseline:" + resident
	var key := str(phase.get("phase_id", ""))
	if heard.has(key) or str(phase.get("line", "")).is_empty() or str(phase.get("topic", "")).is_empty():
		return {}
	return phase


func conversation_prompt(resident: String) -> String:
	if world == null or loop == null or ordinary == null or conversations == null \
			or conversations.dialogue == null or conversations.dialogue.attention_active() or not conversations.has_tree(resident):
		return ""
	# A hover may arrive before the next visit tick. Sample its new history
	# without consuming a line, clearing activities, or cancelling dialogue.
	var same_visit := _visit_identity() == _identity and is_same(_campaign, RealityState.data) and conversations.today() == _ordinary_day
	var history: Dictionary = _heard if same_visit else {}
	return str(_line_with_history(resident, history).get("topic", ""))


func try_entry(resident: String, player: Node, rehearsal: Node3D = null) -> bool:
	_sync_visit()
	if world.resident_routes.has(resident):
		return false
	# Rhea/guests retain existing door entry, Stacy her staff/counter entry.
	# Use a dedicated bounded line, never copy it into a tree that can outlive
	# the visit. This does not create routes or historical bodies.
	return _begin_line(resident, _line_for(resident, true), player, rehearsal)


func try_conversation(resident: String, player: Node) -> bool:
	_sync_visit()
	return _begin_line(resident, _line_for(resident), player)


func _begin_line(resident: String, line: Dictionary, player: Node, rehearsal: Node3D = null) -> bool:
	if line.is_empty() or conversations == null:
		return false
	var lines: Array = line.get("sequence", [{"speaker": resident, "text": str(line.get("line", ""))}])
	var witnesses: Array = []
	var checkout: bool = line.phase_id == "ordinary:OY08"
	if checkout:
		checkout_refusal = ""
		_checkout = Checkout.new()
		add_child(_checkout)
		if not _checkout.mount(world):
			checkout_refusal = _checkout.refusal
			_clear_checkout()
			return false
		lines = lines.duplicate(true)
		lines[1]["continue_when"] = _checkout.point_done
		lines[2]["continue_when"] = _checkout.first_done
		lines[3]["continue_when"] = _checkout.second_done
		witnesses.append(Checkout.PARTNER)
	var accepted: bool = conversations.start_performance_sequence(resident, lines, player, witnesses, rehearsal)
	if not accepted:
		if checkout: _clear_checkout()
		return false
	_talk_phase = str(line.phase_id)
	_baseline_body_id = 0
	if _talk_phase.begins_with("baseline:"):
		var route: Node = world.resident_routes.get(resident)
		if is_instance_valid(route) and is_instance_valid(route.actor):
			_baseline_body_id = route.actor.get_instance_id()
	_talk_encounter = line.get("encounter", {})
	_heard[_talk_phase] = true # Presentation only; never a knowledge/visit grant.
	if _talk_phase == "ordinary:OY07":
		_begin_price_coffee(line.sequence)
	elif _talk_phase == "ordinary:OY01":
		_begin_margin(line.sequence)
	elif _talk_phase == "ordinary:OY02":
		_begin_courier_pause(line.sequence)
	elif _talk_phase == LaundryActing.PHASE:
		_begin_laundry_acting()
	elif _talk_phase == "ordinary:OY04":
		_begin_radio_listening(lines)
	elif _talk_phase == "ordinary:OY10":
		var route: Node = world.resident_routes.get(resident)
		if is_instance_valid(route) and route.has_method("begin_appraisal"):
			_release_activity(resident)
			route.begin_appraisal()
	_update_listener()
	# The opening signal ran synchronously, before the accepted cast was bound.
	# Only the clicked body already has a turn toward the player.
	var opening_speaker := conversations._active_resident
	if opening_speaker != resident and _talk_encounter.get("open_stance", false) and is_instance_valid(_listener_attention):
		_open_standing_reply(opening_speaker)
	return true


func appraisal_active() -> bool:
	return _talk_phase == "ordinary:OY10" and conversations.performance_active() and not loop.in_visit()


func appraisal_cue() -> bool:
	# The two authored exits both put the glove down. These ids retain their
	# existing normal and optional-refusal dialogue and recording positions.
	return conversations.dialogue.current_node_id in [
		ResidentConversations.performance_node_id(1), ResidentConversations.performance_node_id(2)]


func _on_speaker_started(resident: String, _entry: String) -> void:
	if not _talk_phase.is_empty():
		_update_listener()
		if _talk_encounter.get("open_stance", false) and is_instance_valid(_listener_attention):
			_open_standing_reply(resident)


## A routed resident turns when clicked. A second speaker inherits the panel
## without a click; open her stance to the caller while acknowledging her partner.
func _open_standing_reply(resident: String) -> void:
	var body := world.resident_routes[resident].actor as AnimatedResident
	var caller := world.get("player") as Node3D
	var partner := _listener_attention.get_parent() as Node3D
	if body == null or not body.face_interacting_player or caller == null or partner == null or not body.is_visible_in_tree():
		return
	var toward_caller := caller.global_position - body.global_position
	var toward_partner := partner.global_position - body.global_position
	if Vector2(toward_caller.x, toward_caller.z).length_squared() < .01 or Vector2(toward_partner.x, toward_partner.z).length_squared() < .01:
		return
	var caller_yaw := atan2(toward_caller.x, toward_caller.z)
	var partner_yaw := atan2(toward_partner.x, toward_partner.z)
	_standing_yaw = caller_yaw + clampf(angle_difference(caller_yaw, partner_yaw) * .5, -PI / 5.0, PI / 5.0)
	_standing_speaker = body
	_standing_elapsed = 0.0
	_standing_span = -1.0
	_standing_node = conversations.dialogue.current_node_id
	_standing_voice = world.get_node_or_null("LoopVoicePlayback") as LoopVoicePlayback


## Before playback, and on quiet lines, the body uses ordinary process time.
## Once this exact take is audible its timeline includes any frames missed
## during a slow render. Time already spent turning is counted only once.
func _advance_standing_turn(delta: float, audible: float) -> void:
	var elapsed := maxf(_standing_elapsed, audible) if audible >= 0.0 else _standing_elapsed + delta
	_standing_elapsed = elapsed
	# The turn is a minimum-jerk curve on that timeline: it starts gently,
	# carries through, and slows onto the listener, and a caught-up frame
	# lands where the curve already is rather than leaping at a fixed rate.
	if _standing_span < 0.0:
		_standing_from = _standing_speaker.global_rotation.y
		_standing_span = Momentum.turn_seconds(angle_difference(_standing_from, _standing_yaw), .35, .75)
	var share := Momentum.settle_curve(elapsed / maxf(_standing_span, .001))
	_standing_speaker.global_rotation.y = _standing_from + angle_difference(_standing_from, _standing_yaw) * share
	if share >= 1.0:
		_standing_speaker.global_rotation.y = _standing_yaw
		_standing_speaker = null
		_standing_span = -1.0


func _on_speaker_ended(_resident: String) -> void:
	_release_listener()
	if not conversations.performance_active():
		_clear_checkout()
		_clear_radio_listening()
		_clear_laundry_acting()
		if _talk_phase == StudioActing.PHASE and _studio_acting != null:
			_studio_acting.release()
		_talk_phase = ""
		_talk_encounter = {}


func _release_listener() -> void:
	_standing_speaker = null
	if is_instance_valid(_listener_attention) and _listener_attention.ensemble_target == _listener_point:
		_listener_attention.ensemble_target = null
	_listener_attention = null
	_authored_listener_focus = false


## Rebuilt residents expose their model's attention owner on the routed actor.
func _resident_attention(actor: Node) -> Node:
	if actor is AnimatedResident:
		return (actor as AnimatedResident).attention
	return actor.get_node_or_null("Attention")


func _update_listener() -> void:
	if _talk_phase.is_empty() or not conversations.performance_active():
		_release_listener()
		return
	var speaker: String = conversations._active_resident
	var pair: Array = _talk_encounter.get("actors", [])
	if not _talk_encounter.is_empty():
		if not ordinary.eligible(_talk_encounter, str(loop.visit_anchor()) if loop.in_visit() else ""):
			conversations.cancel_performance()
			return
		if _talk_phase == "ordinary:OY08":
			_release_listener()
			return
	elif not _talk_phase.begins_with("baseline:"):
		pair = VISIT_PAIRS.get(str(loop.visit_anchor()), [])
		if speaker in pair and witness_present(str(pair[0])) and witness_present(str(pair[1])):
			# The same body, proximity, case and sight checks as a street exchange.
			var places := [phase_for(str(pair[0])).place, phase_for(str(pair[1])).place]
			if not ordinary.eligible({"actors": pair, "places": places, "excluded_anchors": []}, str(loop.visit_anchor())):
				pair = []
		else:
			pair = []
	if pair.size() != 2 or speaker not in pair:
		_release_listener()
		return
	var listener := str(pair[1] if pair[0] == speaker else pair[0])
	var owner: Node = _resident_attention(world.resident_routes[listener].actor)
	var source: Node = _resident_attention(world.resident_routes[speaker].actor)
	if owner != _listener_attention:
		_release_listener()
	if owner == null or source == null or not is_instance_valid(source.pipeline) or source.pipeline.frames == 0:
		_release_listener()
		return
	if owner.ensemble_target != null and (owner != _listener_attention or owner.ensemble_target != _listener_point):
		_release_listener()
		return
	_listener_attention = owner
	_listener_point = source.pipeline.eye_world()
	_authored_listener_focus = false
	var marks: Dictionary = _talk_encounter.get("listener_marks", {})
	if not marks.is_empty() and marks.has(conversations.dialogue.current_node_id):
		var model: Node = world.resident_routes[speaker].actor.cast_body
		if is_instance_valid(model):
			var rig: Skeleton3D = model.skeleton
			if is_instance_valid(rig):
				var bone := rig.find_bone(marks[conversations.dialogue.current_node_id])
				if bone >= 0:
					_listener_point = rig.to_global(rig.get_bone_global_pose(bone).origin)
	if _talk_phase == "ordinary:OY01" and is_instance_valid(_margin):
		var node := conversations.dialogue.current_node_id
		if node == _margin_offer or node == _margin_reverse:
			_listener_point = _margin.focus_point(node == _margin_offer)
	if _talk_phase == "ordinary:OY02" and is_instance_valid(_courier_pause):
		var cue: String = _courier_cues.get(conversations.dialogue.current_node_id, "")
		var focus: Variant = _courier_pause.focus_point(cue)
		if focus is Vector3:
			_listener_point = focus
	if _talk_phase == "ordinary:OY04" and is_instance_valid(_radio_listening):
		var focus: Variant = _radio_listening.focus_point()
		if focus is Vector3:
			_listener_point = focus
	if _talk_phase == "ordinary:OY05":
		var leaf := _roof_leaf_focus(conversations.dialogue.current_node_id, owner)
		if leaf.is_finite():
			_listener_point = leaf
			_authored_listener_focus = true
	if _talk_phase == LaundryActing.PHASE and is_instance_valid(_laundry_acting):
		var wrist := _laundry_acting.focus_point(conversations.dialogue.current_node_id)
		if wrist.is_finite():
			_listener_point = wrist
			_authored_listener_focus = true
	owner.ensemble_target = _listener_point


func has_authored_listener_focus(attention: Node) -> bool:
	return _authored_listener_focus and _listener_attention == attention \
			and attention.ensemble_target == _listener_point


## Malcolm first redirects Sacha from the light to the plant. Her optional
## question recalls the same physical subject. Other turns keep partner focus.
func _roof_leaf_focus(node_id: String, attention: Node) -> Vector3:
	if node_id not in [ResidentConversations.performance_node_id(2), ResidentConversations.performance_node_id(5)]:
		return Vector3.INF
	var deck := world.adapter.resolve("ROOF_DECK_WEST") as Node3D
	if not is_instance_valid(deck):
		return Vector3.INF
	var bed := deck.get_node_or_null("CommunalHerbBed") as Node3D
	if not is_instance_valid(bed):
		return Vector3.INF
	var leaves := bed.find_child("RoofGarden_Leaves", true, false) as MeshInstance3D
	if not is_instance_valid(leaves) or not leaves.is_visible_in_tree():
		return Vector3.INF
	var leaf := leaves.to_global(leaves.get_aabb().get_center())
	var listener := attention.get_parent() as Node3D
	return leaf if is_instance_valid(listener) and leaf.distance_to(listener.global_position) <= 3.2 else Vector3.INF


## On Sunday the host opens his own door when both brothers reach their marks.
## Parked visitors acquire neither the apartment's door nor its private graph.
func _receive_price_guest() -> void:
	if _price_guest_received or conversations == null:
		return
	var host: Node = world.resident_routes.get("noel_price")
	var guest: Node = world.resident_routes.get("jonah_price")
	if host == null or guest == null or host.destination != "unit:doorway" or guest.destination != "visit:4C_doorway":
		return
	if not _arrived("noel_price") or not _arrived("jonah_price"):
		return
	# The schedule may already have changed in the interval between motor ticks.
	if world.resident_whereabouts("noel_price").get("place") != host.destination \
			or world.resident_whereabouts("jonah_price").get("place") != guest.destination:
		return
	for door: DoorProp in host._doors:
		if is_instance_valid(door) and door.name == &"F04_C_ENTRY_DOOR_Leaf":
			_price_guest_received = door.request_passage(host.actor, "noel_price")
			if _price_guest_received and not _ordinary_day.is_empty():
				_campaign["price_reception"] = {"day": _ordinary_day, "visit": _identity}
			return


func _price_marks_ready() -> bool:
	if not _price_guest_received or str(loop.visit_anchor()) == "notebook":
		return false
	for resident: String in ["noel_price", "jonah_price"]:
		var place := "unit:doorway" if resident == "noel_price" else "visit:4C_doorway"
		if not _arrived(resident) or world.resident_routes[resident].destination != place \
				or world.resident_whereabouts(resident).get("place") != place:
			return false
		var case_id := RealityCases.case_for_resident(resident)
		if not case_id.is_empty() and str(RealityState.case_state(case_id).get("stage", "unseen")) in ["active", "reopened"]:
			return false
	return true


func _begin_price_coffee(sequence: Array) -> void:
	if is_instance_valid(_price_coffee) or not _price_marks_ready():
		return
	var cue := ""
	for index in sequence.size():
		if sequence[index].get("beat") == "clear_corner":
			cue = ResidentConversations.performance_node_id(index)
			break
	if cue.is_empty():
		return
	var scene := PriceCoffee.new()
	scene.name = "PriceCoffeeScene"
	add_child(scene)
	if not scene.bind(world.resident_routes["noel_price"].actor, world.resident_routes["jonah_price"].actor,
			world.adapter.resolve(PriceShelf.ID) as StaticBody3D, world.adapter.resolve("6B_k_kmug") as Node3D):
		scene.queue_free()
		return
	_price_coffee = scene
	_price_coffee_cue = cue
	scene.advance(0.0, false)


func _clear_price_coffee() -> void:
	if is_instance_valid(_price_coffee):
		remove_child(_price_coffee)
		_price_coffee.queue_free()
	_price_coffee = null
	_price_coffee_cue = ""


func _begin_margin(sequence: Array) -> void:
	var evelyn: Node = world.resident_routes.get("evelyn_marsh")
	var peter: Node = world.resident_routes.get("peter_wren")
	if is_instance_valid(_margin) or evelyn == null or peter == null \
			or evelyn.destination != "mail_bank" or peter.destination != "mail_bank":
		return
	var writer := evelyn.actor as AnimatedResident
	var reader := peter.actor as AnimatedResident
	if writer == null or reader == null or writer.cast_body == null or reader.cast_body == null:
		return
	var writer_block: Dictionary = world.resident_whereabouts("evelyn_marsh")
	var reader_block: Dictionary = world.resident_whereabouts("peter_wren")
	var end := minf(float(writer_block.get("end_min", 0)), float(reader_block.get("end_min", 0)))
	if end <= conversations.minute_now():
		return
	var scene := MarginStationery.new()
	scene.name = "MailMarginScene"
	add_child(scene)
	if not scene.bind(writer, reader, world.adapter.resolve("5A_fold_rule") as Node3D):
		scene.queue_free()
		return
	_margin = scene
	_margin_encounter = _talk_encounter
	_margin_until = end
	_margin_turned = false
	for index in sequence.size():
		match sequence[index].get("beat", ""):
			"offer_rule": _margin_offer = ResidentConversations.performance_node_id(index)
			"turn_sheet": _margin_reverse = ResidentConversations.performance_node_id(index)
	scene.advance(0.0, false, false)


func _clear_margin() -> void:
	if is_instance_valid(_margin):
		remove_child(_margin)
		_margin.queue_free()
	_margin = null
	_margin_encounter = {}
	_margin_offer = ""
	_margin_reverse = ""
	_margin_until = 0.0


func _begin_courier_pause(sequence: Array) -> void:
	var cam: Node = world.resident_routes.get("cam_ortiz")
	var teresa: Node = world.resident_routes.get("teresa_vale")
	if is_instance_valid(_courier_pause) or not is_instance_valid(cam) or not is_instance_valid(teresa):
		return
	var source := world.adapter.resolve("1D_flask") as Node3D
	if not is_instance_valid(source):
		return
	var flask := source.find_child("1D_flask__nickel_plated", true, false) as MeshInstance3D
	var scene := CourierPause.new()
	scene.name = "CourierPauseScene"
	add_child(scene)
	if not scene.bind(cam.actor, teresa.actor, flask):
		scene.queue_free()
		return
	_courier_pause = scene
	for index in sequence.size():
		if sequence[index].has("beat"):
			_courier_cues[ResidentConversations.performance_node_id(index)] = sequence[index].beat
	scene.advance(0.0, "")


func _clear_courier_pause() -> void:
	if is_instance_valid(_courier_pause):
		remove_child(_courier_pause)
		_courier_pause.queue_free()
	_courier_pause = null
	_courier_cues.clear()


func _begin_radio_listening(sequence: Array) -> void:
	var cal: Node = world.resident_routes.get("cal_dwyer")
	var juno: Node = world.resident_routes.get("juno_kells")
	if not is_instance_valid(cal) or not is_instance_valid(juno) \
			or not cal.actor is AnimatedResident or not juno.actor is AnimatedResident \
			or not is_instance_valid(world.get("adapter")):
		return
	var radio := world.adapter.resolve("5B_story_radio") as Node3D
	var chair := world.adapter.resolve("5B_radio_chair") as Node3D
	if radio == null or chair == null:
		return
	var scene := RadioListening.new()
	scene.name = "RadioListeningScene"
	add_child(scene)
	var knob := radio.get_node_or_null("PowerTuningKnob") as Node3D
	if not scene.bind(cal.actor, knob, chair, get_node_or_null("/root/AudioPolicy")):
		scene.queue_free()
		return
	_radio_listening = scene
	for index in sequence.size():
		if sequence[index].has("beat"):
			_radio_listening_cues[ResidentConversations.performance_node_id(index)] = sequence[index].beat


func _clear_radio_listening() -> void:
	if is_instance_valid(_radio_listening):
		remove_child(_radio_listening)
		_radio_listening.queue_free()
	_radio_listening = null
	_radio_listening_cues.clear()


func _clear_checkout() -> void:
	if is_instance_valid(_checkout):
		remove_child(_checkout)
		_checkout.queue_free()
	_checkout = null

func _tick_checkout(delta: float) -> void:
	if not is_instance_valid(_checkout): return
	if _talk_phase != "ordinary:OY08" or not conversations.performance_active():
		_clear_checkout()
		return
	var panel := conversations.dialogue
	var node_id: String = panel.current_node_id
	var node: Dictionary = panel._tree.nodes.get(node_id, {})
	var line := int(node_id.trim_prefix("loop_business_")) if node_id.begins_with("loop_business_") else 0
	var speaker := str(node.get("presenter", node.get("actor", "")))
	if not _checkout.advance(delta, line, speaker):
		checkout_refusal = _checkout.refusal
		conversations.cancel_performance()


func _laundry_body(identity: String) -> AnimatedResident:
	var route: Node = world.resident_routes.get(identity)
	if not is_instance_valid(route) or route.get("destination") != "laundry" or not _arrived(identity):
		return null
	return route.actor as AnimatedResident


func _begin_laundry_acting() -> void:
	var omar := _laundry_body(LaundryActing.OMAR)
	if omar == null or _laundry_body(LaundryActing.LENA) == null:
		return
	var cue := LaundryActing.new()
	if cue.bind(omar):
		_laundry_acting = cue


func _tick_laundry_acting(delta: float) -> void:
	if _laundry_acting == null:
		return
	if _talk_phase != LaundryActing.PHASE or not conversations.performance_active() \
			or not _laundry_acting.owns_hand():
		_clear_laundry_acting()
		return
	var lena := _laundry_body(LaundryActing.LENA)
	if lena == null or _laundry_body(LaundryActing.OMAR) == null:
		_clear_laundry_acting()
		return
	var node := conversations.dialogue.current_node_id
	_laundry_acting.advance(delta, node, lena.global_position)
	# The ordinary listener owns the lease. Refresh its wrist target between
	# the existing eligibility polls so it follows the solved pose.
	var wrist := _laundry_acting.focus_point(node)
	if wrist.is_finite() and is_instance_valid(_listener_attention) \
			and _listener_attention.ensemble_target == _listener_point:
		_listener_point = wrist
		_listener_attention.ensemble_target = wrist
		_authored_listener_focus = true


func _clear_laundry_acting() -> void:
	if _laundry_acting != null:
		_laundry_acting.release()
		_laundry_acting = null


func _face_plate_desk(delta: float) -> void:
	if loop.visit_anchor() != "plate" or loop.here != "6A" or not _arrived("sacha_reed"):
		return
	if conversations != null and conversations._active_resident == "sacha_reed":
		return
	var route: Node = world.resident_routes["sacha_reed"]
	if route.destination != PLATE_STUDY_PLACE:
		return
	var desk := world.adapter.resolve("6A_deskwall") as Node3D
	if not is_instance_valid(desk):
		return
	var body := route.actor as Node3D
	var toward := (desk.global_position - body.global_position).slide(Vector3.UP)
	if toward.length_squared() > .0001:
		Momentum.turn_body(body, atan2(toward.x, toward.z), delta, .26, deg_to_rad(115.0))


func _process(delta: float) -> void:
	if data.is_empty() or not is_instance_valid(world) or not is_instance_valid(loop):
		return
	_tick_checkout(delta)
	_tick_laundry_acting(delta)
	_face_plate_desk(delta)
	if appraisal_active() and conversations.owns_dialogue_input(world.player):
		var route: Node = world.resident_routes.get("mae_kessler")
		if is_instance_valid(route) and route.has_method("frame_appraisal"):
			route.frame_appraisal(world.player,delta)
	if _studio_acting != null:
		if _talk_phase == StudioActing.PHASE and conversations.performance_active():
			_studio_acting.advance(delta, conversations.dialogue.current_node_id)
		elif not conversations.dialogue.attention_active():
			_studio_acting.face_partner(delta, _arrived)
	if is_instance_valid(_standing_speaker):
		if conversations._active_resident != _standing_speaker.resident_id or not conversations.owns_dialogue_input(world.get("player") as PlayerController):
			_standing_speaker = null
		else:
			var audible := -1.0
			if is_instance_valid(_standing_voice) and _standing_voice.playing() \
					and _standing_voice._bound.get("actor") == _standing_speaker.resident_id \
					and _standing_voice._bound.get("node") == _standing_node:
				# Playback seeks the speaker's face at priority -100, before this
				# owner. Read the same audible position without advancing its clock.
				audible = _standing_voice._last_clock
			_advance_standing_turn(delta, audible)
	if is_instance_valid(_price_coffee):
		if not _price_coffee.owns_hands() or not _price_marks_ready():
			_clear_price_coffee()
		else:
			_price_coffee.advance(delta, _talk_phase == "ordinary:OY07" \
					and conversations.dialogue.current_node_id == _price_coffee_cue)
	if is_instance_valid(_margin):
		if not _margin.owns_hands() or conversations.minute_now() >= _margin_until:
			_clear_margin()
		else:
			var node := conversations.dialogue.current_node_id if _talk_phase == "ordinary:OY01" else ""
			_margin_turned = _margin_turned or node == _margin_reverse
			_margin.advance(delta, node == _margin_offer, _margin_turned)
	if is_instance_valid(_courier_pause):
		if _talk_phase != "ordinary:OY02" or not conversations.performance_active() or not _courier_pause.owns_hands():
			_clear_courier_pause()
		else:
			_courier_pause.advance(delta, _courier_cues.get(conversations.dialogue.current_node_id, ""))
	if is_instance_valid(_radio_listening):
		if _talk_phase != "ordinary:OY04" or not conversations.performance_active() or not _radio_listening.owns_hand():
			_clear_radio_listening()
		else:
			_radio_listening.advance(delta, _radio_listening_cues.get(conversations.dialogue.current_node_id, ""))
	_poll += delta
	if _poll < 0.25:
		return
	var elapsed := _poll
	_poll = 0.0
	_sync_visit()
	_receive_price_guest()
	if _studio_call != null:
		_studio_call.tick(loop.in_visit(), _arrived)
	if is_instance_valid(_margin) and not ordinary.eligible(_margin_encounter, str(loop.visit_anchor()) if loop.in_visit() else ""):
		_clear_margin()
	# Route motors stop during conversation. A player taking time to read must
	# not consume the host's opportunity to clear the approach. Process time also
	# naturally stops with the scene tree, unlike a wall-clock deadline.
	var player: Node = world.get("player")
	if player == null or not bool(player.get("call_locked")):
		for key: String in _guest_waits:
			_guest_waits[key] = minf(30.0, float(_guest_waits[key]) + elapsed)
	if _talk_phase.begins_with("baseline:") and conversations.performance_active():
		var speaker: String = conversations._active_resident
		var route: Node = world.resident_routes.get(speaker)
		# Door/counter greetings can be admitted without a route. A greeting
		# opened face to face belongs to the original physical speaker.
		var departed: bool = _baseline_body_id != 0 and (not _arrived(speaker) or route.actor.get_instance_id() != _baseline_body_id)
		if departed or not _can_address(world.resident_whereabouts(speaker)) or not phase_for(speaker).is_empty():
			conversations.cancel_performance()
	if not _talk_phase.is_empty():
		_update_listener()
	if _identity.is_empty():
		return
	# Dedicated historical lines need their original speaker at the staged
	# place for the lifetime of the reply, even if the route has been removed.
	if conversations != null and not _talk_phase.is_empty() and conversations.performance_active() and _talk_encounter.is_empty() \
			and not _talk_phase.begins_with("baseline:"):
		var speaker: String = conversations._active_resident
		var live_phase := phase_for(speaker)
		if _talk_phase != live_phase.get("phase_id", "") or not witness_present(speaker) \
				or world.resident_whereabouts(speaker).get("place", "") != live_phase.place:
			conversations.cancel_performance()
	var plans := {}
	var contenders := {}
	var focuses := {}
	var sewing_surfaces := {}
	var bench_slide := _visible_bench_slide()
	var plate_loupe := _plate_inspection_mark()
	for resident: String in world.resident_routes:
		var route: Node = world.resident_routes[resident]
		var actor: Node = route.actor
		var phase := phase_for(resident)
		var talking := conversations != null and conversations._active_resident == resident
		if resident == "mina_vale" or actor == null or not actor.has_method("set_loop_activity"):
			continue
		# Bar seats have their own exact posture/route owner. Sleeping, unseen,
		# obstructed and moving residents keep their existing presentation.
		var block: Dictionary = world.resident_whereabouts(resident)
		var activity := str(block.get("activity", ""))
		var case_id := RealityCases.case_for_resident(resident)
		var case_active := not case_id.is_empty() and str(RealityState.case_state(case_id).get("stage", "unseen")) in ["active", "reopened"]
		if not _arrived(resident) or str(route.destination) != str(block.get("place", "")) \
				or talking or str(route.destination) == "harukiya_bar" \
				or case_active or activity in ["sleeping", "dressing", "shower"]:
			continue
		if route.has_method("sewing_seat_active") and route.sewing_seat_active(): continue
		plans[resident] = activity
		# A host clearing the approach may be doing chores in the kitchen
		# while her authored work surface is still in the front room.
		focuses[resident] = phase.get("focus", "") if route.destination == phase.get("place", "") else ""
		if (resident == "omar_bell" and is_instance_valid(bench_slide)
				and activity == "work" and route.destination == "unit:main"
				and phase.get("place", "") == route.destination
				and actor.global_position.distance_to(bench_slide.global_position) < 3.2):
			focuses[resident] = BENCH_REVEAL_FOCUS
		if resident == "sacha_reed" and is_instance_valid(plate_loupe) and activity == "work" \
				and route.destination == PLATE_STUDY_PLACE and phase.get("place", "") == route.destination \
				and actor.global_position.distance_to(plate_loupe.global_position) < 3.2:
			focuses[resident] = PLATE_INSPECTION_FOCUS
		# One authored standing handwork beat, not a global replacement of
		# work/chores with a prop-contact animation. Arrival remains route-owned.
		if resident == "lena_ortiz" and not phase.is_empty() and str(loop.visit_anchor()) == "button" \
				and route.destination == "unit:sewing" and activity == "work" and focuses[resident] == "2B_sewing_machine" \
				and not actor.has_method("set_sewing_seat_pose"):
			var work: Node3D = world.adapter.resolve("2B_sewing_machine") as Node3D
			if sewing_position_ready(actor as Node3D, work):
				sewing_surfaces[resident] = work
		# Two route graphs may name the same work surface differently. Use its
		# authored world endpoint; watching, listening and resting can be shared.
		if activity in ["work", "chores"]:
			var station: Vector3i = Vector3i((route.graph.get_point_position(route.desired_id) * 1000.0).round())
			if not contenders.has(station):
				contenders[station] = []
			contenders[station].append(resident)
	for resident: String in _presenting.keys():
		if not plans.has(resident):
			_release_activity(resident)
	var next_stations := {}
	for station: Vector3i in contenders:
		var candidates: Array = contenders[station]
		candidates.sort()
		var winner: String = _work_stations.get(station, candidates.front())
		if winner not in candidates:
			winner = candidates.front()
		next_stations[station] = winner
		for resident: String in candidates:
			if resident != winner:
				plans.erase(resident)
				_release_activity(resident)
	_work_stations = next_stations
	for resident: String in plans:
		var actor: Node3D = world.resident_routes[resident].actor
		if _presenting.has(resident) and not is_same(_presenting[resident], actor):
			_release_activity(resident)
		if sewing_surfaces.has(resident):
			actor.set_loop_activity(plans[resident], true, sewing_surfaces[resident])
		else:
			var visual: String = "bench_reveal" if focuses[resident] == BENCH_REVEAL_FOCUS else plans[resident]
			actor.set_loop_activity(visual)
		_presenting[resident] = actor
		# Optional authored gaze uses the existing attention owner, never IK grips.
		var attention: Node = _resident_attention(actor)
		var focus: String = focuses[resident]
		if focus.is_empty() or attention == null:
			_release_gaze(resident)
			continue
		var point := _focus_point(focus)
		var still_owned: bool = _gaze.has(resident) and _gaze[resident].owner == attention \
				and attention.staged_target == _gaze[resident].point
		if point.is_finite() and point.distance_to(actor.global_position) < 3.2 \
				and (attention.staged_target == null or still_owned):
			attention.staged_target = point
			_gaze[resident] = {"owner": attention, "point": point, "focus": focus}
		else:
			_release_gaze(resident)


## The caller and route hold their original authority. This returns only
## an active subject that the same arrived actor's attention owns.
func authored_study_focus(resident: String, attention: Node) -> String:
	if not is_instance_valid(attention):
		return ""
	var held: Dictionary = _gaze.get(resident, {})
	if held.get("owner") != attention or attention.staged_target != held.get("point"):
		return ""
	var focus: String = held.get("focus", "")
	if focus == BENCH_REVEAL_FOCUS and is_instance_valid(_visible_bench_slide()):
		return focus
	if focus == PLATE_INSPECTION_FOCUS and is_instance_valid(_plate_inspection_mark()):
		return focus
	return ""


func _plate_inspection_mark() -> Node3D:
	# The accepted lift hides the loupe when the hand sets it aside.
	# Sacha can still inspect the cleared spot until the drying-rack step.
	if loop == null or loop.visit_anchor() != "plate" \
			or loop.current_step().get("id") != "lift_6a_plant_print":
		return null
	var stage: Node = world.get("loop_stage")
	var player: Node3D = world.get("player")
	if not is_instance_valid(stage) or not is_instance_valid(player):
		return null
	var grips: Variant = stage.get("grips")
	if grips is not Dictionary:
		return null
	var grip: Node = grips.get("6A_loupe")
	var loupe := grip.get("part") as Node3D if is_instance_valid(grip) else null
	if not is_instance_valid(loupe):
		return null
	return loupe if player.global_position.distance_to(loupe.global_position) <= 2.4 else null


## The strict room and its visible card own disclosure. This presentation
## never tells the player which stock to move or accepts a step for them.
func _visible_bench_slide() -> Node3D:
	if loop == null or loop.visit_anchor() != "bench" or not loop.clue_ready():
		return null
	var stage: Node = world.get("loop_stage")
	if not is_instance_valid(stage):
		return null
	var cards: Variant = stage.get("cards")
	if cards is not Dictionary:
		return null
	var card := cards.get("dark_slide") as Node3D
	return card if is_instance_valid(card) and card.is_visible_in_tree() else null


func _focus_point(focus: String) -> Vector3:
	if focus == BENCH_REVEAL_FOCUS:
		var slide := _visible_bench_slide()
		return slide.global_position if is_instance_valid(slide) else Vector3.INF
	if focus == PLATE_INSPECTION_FOCUS:
		var loupe := _plate_inspection_mark()
		return loupe.global_position if is_instance_valid(loupe) else Vector3.INF
	if focus == "historical:adela_head":
		var tableau := get_tree().get_first_node_in_group("adela_discovery_tableau") if is_inside_tree() else null
		if tableau != null and tableau.has_method("head_world"):
			var head: Variant = tableau.call("head_world")
			return head if head is Vector3 else Vector3.INF
		return Vector3.INF
	if focus.begins_with("resident:"):
		var id := focus.trim_prefix("resident:")
		if witness_present(id):
			var attention := _resident_attention(world.resident_routes[id].actor)
			if attention != null and attention.get("pipeline") != null:
				return attention.pipeline.eye_world()
		return Vector3.INF
	var target := world.adapter.resolve(focus) as Node3D
	return target.global_position if is_instance_valid(target) and target.is_visible_in_tree() else Vector3.INF


func _release_gaze(resident: String) -> void:
	if not _gaze.has(resident):
		return
	var held: Dictionary = _gaze[resident]
	if is_instance_valid(held.owner) and held.owner.staged_target == held.point:
		held.owner.staged_target = null
	_gaze.erase(resident)


func _release_activity(resident: String) -> void:
	_release_gaze(resident)
	if _presenting.has(resident) and is_instance_valid(_presenting[resident]):
		_presenting[resident].clear_loop_activity()
	_presenting.erase(resident)


func _clear_activities() -> void:
	_work_stations.clear()
	for resident: String in _presenting.keys():
		_release_activity(resident)


func _exit_tree() -> void:
	_clear_laundry_acting()
	_release_listener()
	_clear_activities()
	if _studio_acting != null:
		_studio_acting.release()
	if is_instance_valid(conversations):
		conversations.cancel_performance()
