extends Node3D
## Optional checkout acting. The route owners keep the actors' feet, attendance and keys.
const CONTACT := preload("res://scripts/characters/price_prop_grip.gd")
const STOCK := preload("res://scripts/building/orison_v2_native_domestic_objects.gd")
const GUEST := "transient_guests"
const PARTNER := "transient_guests_b"
const NADIA := "nadia_quell"
const ENCOUNTER := "OY08"
const HANDLE_HEIGHT := .453
const LIFT_SECONDS := 2.05
const CASE_VARIANT := "DomesticObject29"

class LuggageGrip extends "res://scripts/characters/price_prop_grip.gd":
	var bend := 0.
	var hip_drop := 0.
	var reach_sample := {}
	var pelvis := -1
	var legs: Array[Array] = []

	func bind_stance(body: Skeleton3D) -> bool:
		pelvis = body.find_bone("Hips")
		if pelvis < 0: return false
		for side: String in ["Left", "Right"]:
			var leg := [body.find_bone(side + "UpLeg"), body.find_bone(side + "Leg"), body.find_bone(side + "Foot")]
			if leg.has(-1) or body.get_bone_parent(leg[1]) != leg[0] or body.get_bone_parent(leg[2]) != leg[1]: return false
			legs.append(leg)
		return true

	# The existing seated base-pose slot runs before gaze and hand contacts.
	# Checkout borrows the slot only while a stationary guest owns this act.
	func apply_base(body: Skeleton3D, _delta: float) -> void:
		if hip_drop <= .001: return
		var feet: Array[Transform3D] = []
		for leg in legs:
			feet.append(body.get_bone_global_pose(leg[2]))
		var hips := body.get_bone_global_pose(pelvis)
		var forward := (body.to_local(arms[0].target.origin) - hips.origin).slide(Vector3.UP).normalized()
		hips.origin += Vector3.DOWN * hip_drop - forward * hip_drop * .24
		body.set_bone_global_pose(pelvis, hips)
		for i: int in legs.size():
			_plant(body, legs[i], feet[i], forward)

	func _plant(body: Skeleton3D, leg: Array, foot: Transform3D, forward: Vector3) -> void:
		var thigh := body.get_bone_global_pose(leg[0])
		var shin := body.get_bone_global_pose(leg[1])
		var ankle := body.get_bone_global_pose(leg[2]).origin
		var upper := thigh.origin.distance_to(shin.origin)
		var lower := shin.origin.distance_to(ankle)
		var reach := foot.origin - thigh.origin
		var distance := reach.length()
		if distance > upper + lower - .001 or distance < absf(upper - lower) + .001: return
		var along := reach / distance
		var pole := forward.slide(along).normalized()
		if pole.is_zero_approx(): return
		var hip_projection := (upper * upper + distance * distance - lower * lower) / (2. * distance)
		var knee := thigh.origin + along * hip_projection + pole * sqrt(maxf(0., upper * upper - hip_projection * hip_projection))
		var turn := Quaternion((shin.origin - thigh.origin).normalized(), (knee - thigh.origin).normalized())
		body.set_bone_global_pose(leg[0], Transform3D(Basis(turn) * thigh.basis, thigh.origin))
		shin = body.get_bone_global_pose(leg[1])
		ankle = body.get_bone_global_pose(leg[2]).origin
		turn = Quaternion((ankle - shin.origin).normalized(), (foot.origin - shin.origin).normalized())
		body.set_bone_global_pose(leg[1], Transform3D(Basis(turn) * shin.basis, shin.origin))
		body.set_bone_global_pose(leg[2], foot)

	func posture_turn(body: Skeleton3D) -> Quaternion:
		var hips := body.find_bone("Hips")
		var direction := (body.to_local(arms[0].target.origin) - body.get_bone_global_pose(hips).origin).slide(Vector3.UP).normalized()
		return Quaternion(Vector3.UP.cross(direction).normalized(), bend) if not direction.is_zero_approx() else Quaternion.IDENTITY

	func apply(body: Skeleton3D, write: Callable) -> void:
		super.apply(body, write)
		var arm: Dictionary = arms[0]
		if arm.weight <= 0.: return
		var shoulder := body.get_bone_global_pose(arm.shoulder).origin
		var elbow := body.get_bone_global_pose(arm.elbow).origin
		var wrist := body.get_bone_global_pose(arm.wrist)
		var target: Transform3D = body.global_transform.affine_inverse() * arm.target
		var wrist_goal: Vector3 = target.origin - target.basis.orthonormalized() * arm.frame * arm.grip
		reach_sample = {"needed_m": shoulder.distance_to(wrist_goal),
			"available_m": shoulder.distance_to(elbow) + elbow.distance_to(wrist.origin),
			"error_m": wrist.origin.distance_to(wrist_goal)}

var world: Node3D
var routes: Dictionary = {}
var _actors: Dictionary = {}
var _orientation: Dictionary = {}
var _directions: Dictionary = {}
var _grips: Dictionary = {}
var _cases: Dictionary = {}
var _gaze: Dictionary = {}
var _clock := 0.
var _line := -1
var _finished := {}
var _pointed := false
var _bag_box := BoxShape3D.new()
var refusal := ""

static func ready_routes(root: Node3D) -> Dictionary:
	var guest: Node = root.resident_routes.get(GUEST)
	var nadia: Node = root.resident_routes.get(NADIA)
	if not is_instance_valid(guest) or not is_instance_valid(nadia) or not is_instance_valid(guest.checkout_partner):
		return {}
	var partner: Node = guest.checkout_partner
	for route: Node in [guest, partner, nadia]:
		if route.destination != "lobby" or route.current_id != route.desired_id or not route.path.is_empty() \
				or not is_instance_valid(route.actor) or not route.actor.is_visible_in_tree() or route.actor.cast_body == null:
			return {}
	if root.campaign_clock.day_info().get("day") != "sat":
		return {}
	var space := root.get_world_3d().direct_space_state
	for resident: Node3D in [guest.actor, nadia.actor]:
		var ray := PhysicsRayQueryParameters3D.create(resident.global_position + Vector3.UP * 1.35,
				partner.actor.global_position + Vector3.UP * 1.35, 1, [root.player.get_rid()])
		if not space.intersect_ray(ray).is_empty(): return {}
	return {GUEST: guest, PARTNER: partner, NADIA: nadia}

func mount(root: Node3D) -> bool:
	world = root
	routes = ready_routes(root)
	if routes.is_empty(): return false
	_bag_box.size = Vector3(.59, .40, .20)
	for id: String in routes:
		var actor: AnimatedResident = routes[id].actor
		if actor.attention == null or actor.attention.pipeline == null or actor.attention.pipeline.work_hands != null:
			return false
		var pipeline: Node = actor.attention.pipeline
		if pipeline.sewing_seat != null or pipeline.seated_feet != null or pipeline.yard_kneel != null:
			return false
		var grip: RefCounted = CONTACT.new() if id == NADIA else LuggageGrip.new()
		if not grip.add_arm(actor.cast_body.skeleton, "Right", id == NADIA): return false
		if id != NADIA and not grip.bind_stance(actor.cast_body.skeleton): return false
		grip.arms[0].weight = 0.
		_grips[id] = grip
		_actors[id] = actor
		_orientation[id] = actor.global_rotation.y
		var toward: Vector3 = routes[GUEST if id == NADIA else NADIA].actor.global_position - actor.global_position
		_directions[id] = toward.slide(Vector3.UP).normalized()
	var stock := STOCK.new()
	if not stock.prepare_visual_variants([CASE_VARIANT]): return false
	for id: String in [GUEST, PARTNER]:
		var actor: AnimatedResident = _actors[id]
		var shoulder := _right_shoulder(actor)
		var toward: Vector3 = _directions[id]
		var outward := Vector3.UP.cross(toward) * signf(actor.to_local(shoulder).x)
		var first := actor.global_position + outward * .29 + toward * .28
		# The second planted performer has a shorter installed arm. Give
		# that case a shorter set-down path, especially near floor contact.
		var shift := .13 if id == PARTNER else .20
		var last := first + toward * shift + outward * (.02 if id == PARTNER else .045)
		var bag := Node3D.new()
		add_child(bag)
		if not stock.mount_variant_visuals_on(bag, CASE_VARIANT): return false
		var basis := Basis(Vector3.UP, atan2(toward.x, toward.z))
		bag.global_transform = Transform3D(basis, first)
		if not _case_clear(bag.global_position, basis) or not _case_clear(last, basis):
			refusal = "luggage marks have no clear floor for " + id
			return false
		_cases[id] = {"bag": bag, "first": first, "last": last, "basis": basis}
	stock.finish()
	for id: String in _actors:
		_actors[id].attention.pipeline.work_hands = _grips[id]
		if id != NADIA:
			_actors[id].attention.pipeline.sewing_seat = _grips[id]
	return true

func _right_shoulder(actor: AnimatedResident) -> Vector3:
	var body: Skeleton3D = actor.cast_body.skeleton
	return body.to_global(body.get_bone_global_pose(body.find_bone("RightArm")).origin)

func _case_clear(at: Vector3, basis: Basis, lift := 0.) -> bool:
	var space := get_world_3d().direct_space_state
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .18, at - Vector3.UP * .12, 1))
	if floor_hit.is_empty() or floor_hit.normal.y < .9 or absf(floor_hit.position.y - at.y) > .027: return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _bag_box
	query.collision_mask = 1
	query.transform = Transform3D(basis, at + Vector3.UP * (.23 + lift))
	return space.intersect_shape(query, 1).is_empty()

func point_done() -> bool: return _pointed
func first_done() -> bool: return _finished.get(GUEST, false)
func second_done() -> bool: return _finished.get(PARTNER, false)

func advance(delta: float, line: int, speaker: String) -> bool:
	for id: String in _actors:
		if not is_instance_valid(_actors[id]) or _actors[id].attention.pipeline.work_hands != _grips[id]:
			refusal = "checkout lost a hand contact"
			return false
		if id != NADIA and _actors[id].attention.pipeline.sewing_seat != _grips[id]:
			refusal = "checkout lost a standing pose lease"
			return false
	if _line != line:
		_line = line
		_clock = 0.
		_focus(speaker)
	_clock += delta
	for id: String in _actors:
		var toward: Vector3 = _directions[id]
		var actor: AnimatedResident = _actors[id]
		actor.global_rotation.y = lerp_angle(actor.global_rotation.y, atan2(toward.x, toward.z), minf(1., delta * 7.))
	match line:
		1:
			_pointed = _clock >= .65
			var actor: AnimatedResident = _actors[NADIA]
			var direction: Vector3 = _directions[NADIA]
			var hand := _right_shoulder(actor) + direction * .41 + Vector3.DOWN * .12
			_grips[NADIA].arms[0].target = Transform3D(Basis.looking_at(-direction), hand)
			_grips[NADIA].arms[0].weight = smoothstep(0., .36, _clock)
			_grips[NADIA].arms[0].curl = .0
		2, 3:
			_grips[NADIA].arms[0].weight = move_toward(_grips[NADIA].arms[0].weight, 0., delta * 3.)
			return _lift(GUEST if line == 2 else PARTNER)
	return true

func _lift(id: String) -> bool:
	if _finished.get(id, false): return true
	var grip: RefCounted = _grips[id]
	var row: Dictionary = _cases[id]
	var arm: Dictionary = grip.arms[0]
	if _clock >= .52 and arm.reachable and arm.get("tracking_m", INF) <= .012:
		row["grasped"] = true
	var grounded: bool = not row.get("grasped", false)
	var phase := minf(_clock, .55) if grounded else _clock
	var slide := smoothstep(.72, 1.45, phase)
	var lift := .27 * minf(smoothstep(.57, .95, phase), 1. - smoothstep(1.48, 1.85, phase))
	var at: Vector3 = row.first.lerp(row.last, slide)
	if not _case_clear(at, row.basis, lift):
		refusal = "luggage lost its clear support"
		return false
	row.bag.global_position = at + Vector3.UP * lift
	arm.target = Transform3D(row.basis, row.bag.global_position + Vector3.UP * HANDLE_HEIGHT)
	arm.weight = minf(smoothstep(.10, .52, _clock), 1. - smoothstep(1.86, LIFT_SECONDS, _clock))
	arm.curl = smoothstep(.32, .52, _clock)
	var crouch := minf(smoothstep(0., .5, _clock), 1. - smoothstep(1.85, LIFT_SECONDS, _clock))
	grip.bend = deg_to_rad(62.) * crouch - lift * .85
	grip.hip_drop = .34 * crouch - lift * .42
	if (_clock >= .73 and grounded) or (not grounded and _clock >= .68 and _clock <= 1.82 and not arm.reachable):
		refusal = "%s handle outside installed arm reach: %s" % [id, grip.reach_sample]
		return false
	if _clock >= LIFT_SECONDS:
		_finished[id] = true
		arm.weight = 0.
		grip.bend = 0.
		grip.hip_drop = 0.
	return true

func _focus(speaker: String) -> void:
	if not _actors.has(speaker): return
	var source: AnimatedResident = _actors[speaker]
	var point: Vector3 = source.attention.pipeline.eye_world()
	for id: String in _actors:
		var owner: Node = _actors[id].attention
		if owner.ensemble_target == _gaze.get(id) or owner.ensemble_target == null:
			owner.ensemble_target = null if id == speaker else point
			_gaze[id] = owner.ensemble_target

func _exit_tree() -> void:
	for id: String in _actors:
		var actor: AnimatedResident = _actors[id]
		if not is_instance_valid(actor) or not is_instance_valid(actor.attention): continue
		if actor.attention.pipeline.work_hands == _grips[id]:
			actor.attention.pipeline.work_hands = null
			actor.global_rotation.y = _orientation[id]
		if actor.attention.pipeline.sewing_seat == _grips[id]:
			actor.attention.pipeline.sewing_seat = null
		if actor.attention.ensemble_target == _gaze.get(id):
			actor.attention.ensemble_target = null
