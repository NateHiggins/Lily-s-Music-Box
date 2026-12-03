extends RefCounted
## Mina's ordinary caption-work presentation. The timetable selects work,
## the route walks to the chair, and the chair registry grants shared custody.
const CaptionPose := preload("res://scripts/characters/mina_caption_pose.gd")
const Motion := preload("res://scripts/characters/momentum.gd")
const CHAIR := "2A_desk_dkch"
const PAPER := "mina_caption_cards"
const TRANSFER_SECONDS := 1.25
const STREET_CUES := [&"traffic.klaxon", &"traffic.bulb_horn", &"traffic.foot_gong", &"traffic.brake_shriek"]
const LISTEN_PAUSE := 0.85

var route: Node3D
var chair: Node3D
var paper: Node3D
var paper_binding: Node3D
var seats: Node3D
var pose: CaptionPose
var phase := ""
var _approach := Vector3.ZERO
var _chair_transform := Transform3D.IDENTITY
var _old_face_turn := false
var _time := 0.0
var _retry := 0.0
var _interaction: WeakRef
var _torso := CapsuleShape3D.new()
var _listen_left := 0.0
var _gaze: Variant = null

func configure(owner: Node3D) -> void:
	route = owner
	_torso.radius = 0.21
	_torso.height = 0.76
	AudioPolicy.cue_presented.connect(_hear_street)

func detach() -> void:
	close(false)
	if AudioPolicy.cue_presented.is_connected(_hear_street):
		AudioPolicy.cue_presented.disconnect(_hear_street)

func _hear_street(cue: StringName, item: Dictionary) -> void:
	if phase != "seated" or pose.working < 0.9 or _listen_left > 0.0 or cue not in STREET_CUES:
		return
	var position: Variant = item.get("at")
	if position is not Vector3 or position.y > _chair_transform.origin.y - 1.2 \
			or position.distance_squared_to(_chair_transform.origin) > 576.0:
		return
	_listen_left = LISTEN_PAUSE

func _refresh_fixtures() -> bool:
	var world: Node3D = route.world
	if not is_instance_valid(chair):
		chair = world.adapter.resolve(CHAIR) as Node3D
	if not is_instance_valid(paper):
		paper = world.case_props.get("props", {}).get(PAPER) as Node3D
		paper_binding = world.case_props.get("drivers", {}).get(PAPER) as Node3D
	seats = world.seat_gestures
	return is_instance_valid(chair) and is_instance_valid(paper) and is_instance_valid(paper_binding) \
		and is_instance_valid(seats) and chair.is_visible_in_tree() and paper.is_visible_in_tree() \
		and seats.seats.has(CHAIR) and is_instance_valid(seats.seats[CHAIR].area) \
		and seats.seats[CHAIR].area.get_parent() == chair

func wants_desk() -> bool:
	var actor: AnimatedResident = route.actor
	var world: Node3D = route.world
	if actor == null or actor.cast_body == null or world.temporal_loop == null or world.temporal_loop.in_visit() \
			or world.first_shift_director == null or world.first_shift_director.ritual_phase() != FirstShiftDirector.PHASE_COMPLETE \
			or route.force_destination != "" or route.destination != "unit:desk" or route.activity != "work":
		return false
	var stage := str(RealityState.case_state("mina_caption_crisis").get("stage", "unseen"))
	if stage not in ["unseen", "resolved"] or not actor.cast_body._drapes.has("a_bottom"):
		return false
	if actor.cast_body.wardrobe.worn.get("feet") != "a_feet":
		return false
	if not _refresh_fixtures() or not paper_binding.is_at_rest_for_presentation(paper):
		return false
	if chair is RigidBody3D and not (chair as RigidBody3D).sleeping and not (chair as RigidBody3D).freeze:
		return false
	var rest: Vector3 = world.adapter.root.to_global(Vector3(-13.7, 3.2, 7.50))
	var sheet := chair.to_local(paper.global_position)
	return chair.global_position.distance_to(rest) < 0.05 and chair.global_basis.y.normalized().dot(Vector3.UP) > 0.995 \
		and is_equal_approx(chair.global_basis.determinant(), 1.0) \
		and sheet.distance_to(Vector3(0.05, 0.735, -0.75)) < 0.065 \
		and seats.can_reserve(CHAIR, route.resident, actor)

func intercept(player: Node) -> bool:
	if phase.is_empty():
		return false
	_interaction = weakref(player)
	return true

func tick(delta: float) -> bool:
	if not is_instance_valid(route.world) or not is_instance_valid(route.actor):
		return false
	if phase.is_empty():
		_retry = maxf(0.0, _retry - delta)
		if _retry <= 0.0 and route.path.is_empty() and route.current_id == route.identities.get("caption_chair_side") \
				and route.desired_id == route.current_id and not route._talking() and wants_desk():
			_begin()
		return not phase.is_empty()
	route._sample -= delta
	if route._sample <= 0.0:
		route._sample = 0.5
		route._select_destination()
	var wanted: bool = _interaction == null and not route._talking() and wants_desk() \
		and chair.global_transform.is_equal_approx(_chair_transform)
	if not wanted and phase != "rising":
		phase = "rising"
	var body: AnimatedResident = route.actor
	body._set_walking(false)
	if phase == "turning":
		var yaw := atan2(pose.forward.x, pose.forward.z)
		if Motion.turn_body(body, yaw, delta):
			phase = "sitting"
		return true
	if phase == "seated":
		pose.working = move_toward(pose.working, 1.0, delta * 3.0)
		if _listen_left > 0.0:
			_listen_left = maxf(0.0, _listen_left - delta)
			var progress := smoothstep(0.0, LISTEN_PAUSE, LISTEN_PAUSE - _listen_left)
			var line_end := pose.paper + pose.forward.cross(Vector3.UP) * lerpf(-0.045, 0.045, lerpf(pose.trace, 1.0, progress))
			_set_gaze(line_end)
			return true
		_set_gaze(pose.paper)
		_time += delta
		var pass_time := fposmod(_time, 5.2)
		pose.trace = smoothstep(0.0, 3.8, pass_time) * (1.0 - smoothstep(4.35, 5.2, pass_time))
		return true
	if phase == "rising":
		pose.working = move_toward(pose.working, 0.0, delta * 5.0)
		_set_gaze(null)
		if pose.working > 0.0:
			return true
	var amount := move_toward(pose.amount, 0.0 if phase == "rising" else 1.0, delta / TRANSFER_SECONDS)
	var target := _approach.lerp(_chair_transform.origin, smoothstep(0.0, 1.0, amount))
	if not target.is_equal_approx(body.global_position) and not _motion_clear(body.global_position, target):
		if phase != "rising":
			phase = "rising"
		return true
	body.global_position = target
	pose.amount = amount
	if phase == "rising" and amount <= 0.0:
		close()
		return true
	if phase == "sitting" and amount >= 1.0:
		phase = "seated"
		_time = 0.0
		_listen_left = 0.0
		_set_gaze(pose.paper)
	return true

func _begin() -> void:
	var body: AnimatedResident = route.actor
	if not _motion_clear(body.global_position, chair.global_position) or body.attention == null \
			or body.attention.ensemble_target != null \
			or not seats.reserve(CHAIR, route.resident, body):
		_retry = 2.0
		return
	_chair_transform = chair.global_transform
	_approach = body.global_position
	_old_face_turn = body.face_interacting_player
	body.face_interacting_player = false
	pose = CaptionPose.new()
	pose.seat = chair.to_global(Vector3(0, 0.468, 0))
	pose.paper = paper.global_position
	pose.forward = (pose.paper - pose.seat).slide(Vector3.UP).normalized()
	var pipeline: SkeletonModifier3D = body.attention.pipeline
	var skeleton: Skeleton3D = body.cast_body.skeleton
	var index := pipeline.get_index()
	skeleton.add_child(pose)
	skeleton.move_child(pose, index)
	phase = "turning"

func _motion_clear(from: Vector3, to: Vector3) -> bool:
	if not route._initial_peer_clear(to):
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _torso
	query.collision_mask = 1
	query.transform.origin = from + Vector3.UP * 1.15
	query.motion = to - from
	var space: PhysicsDirectSpaceState3D = route.get_world_3d().direct_space_state
	var reaches := space.cast_motion(query)
	if reaches.size() != 2 or reaches[0] < 1.0:
		return false
	query.transform.origin += query.motion
	query.motion = Vector3.ZERO
	return space.intersect_shape(query, 1).is_empty()

func _set_gaze(point: Variant) -> void:
	var body: AnimatedResident = route.actor
	if is_instance_valid(body.attention) and body.attention.ensemble_target == _gaze:
		body.attention.ensemble_target = point
		_gaze = point

func close(allow_interaction := true) -> void:
	if phase.is_empty():
		return
	var body: AnimatedResident = route.actor
	var caller := _interaction.get_ref() as Node3D if _interaction != null else null
	if is_instance_valid(body):
		_set_gaze(null)
		body.face_interacting_player = _old_face_turn
		if is_instance_valid(seats):
			seats.release(CHAIR, route.resident, body)
	if is_instance_valid(pose):
		pose.active = false
		pose.queue_free()
	phase = ""
	pose = null
	_gaze = null
	_interaction = null
	_retry = 4.0
	if allow_interaction and is_instance_valid(caller) and is_instance_valid(body) \
			and caller.global_position.distance_to(body.global_position) <= 2.15:
		body.interact(caller)
