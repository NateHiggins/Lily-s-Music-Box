extends SkeletonModifier3D
## Walking foot placement (order w3473eaaf58a9; Lily's ruling npc_generic_stairs_20261124: foot placement first,
## everyone keeps their own walk, feet land on each tread, no new animation).
##
## A walking clip is authored on a flat floor at the body's root. On the house's stairs the route carries the body
## up a ramp that only touches each tread's back edge, so the clip's feet sink into the steps. This stage reads the
## real floor under each foot (a ray onto the tread's own collider), keeps every foot at the height above it that
## the clip gave it above its flat floor, lowers or raises the pelvis by the smaller of the two corrections so a
## leg can reach, and solves each leg as two bones in the clip's own knee plane. The foot keeps the clip's
## orientation. On a level floor both corrections are zero and the clip passes through unchanged.
##
## It is its own modifier, placed directly after the PosePipeline, so the pipeline's bytes (which the Harukiya
## staff standing profile pins) stay untouched. It writes the pelvis, thighs, shins and feet; the pipeline writes
## none of those while a body walks (its contact slot serves seated feet only, and a seated body is never walked).

## The furthest a foot is moved off the clip, up or down. A long stride puts the leading foot two treads above the
## ramp point under the body (about 0.4 m on the house's stairs); more than this is a missed ray.
const REACH := 0.5
## How fast the pelvis and the stage's weight follow, as the time to cover most of the way.
const EASE_SECONDS := 0.12
## Ray reach above and below the body's floor.
const PROBE := 0.6
## How far ahead of a swinging toe the floor is read, so the toe clears the next riser instead of passing through
## it. Only the swinging foot looks ahead; a planted foot stays on the tread under it.
const LOOK_AHEAD := 0.12
## A foot is swinging when its toe is this much higher in the clip than the other one's.
const SWING_LIFT := 0.015
## The floor the route walks on: its rays use layer 1 and accept a face pointing at least this far up.
const FLOOR_MASK := 1
const FLOOR_NORMAL_Y := 0.45
## How many moving bodies one floor ray may pass through before it gives up on that foot this frame.
const PASS_THROUGH := 3
## How fast one foot's correction follows the floor under it.
const FOOT_SECONDS := 0.06
## On a stair each step is pulled in to about one tread (Lily's ruling npc_stair_step_length_20261130): every
## foot's distance ahead of or behind the hips is scaled by `stride`, so the back leg stays under the body and the
## leading foot lands on the next tread. The actor sets `stride` and plays its walk quicker to match; 1 is the
## clip's own step.
## On a stair the foot bearing weight keeps the spot it landed on until it lifts: the shortened step leaves the
## clip's stance a little faster or slower than the ground, and the hold takes up the difference. It is never
## more than this far from where the step put the foot, and lets go over LOCK_RELEASE_SECONDS once the foot swings.
const LOCK_REACH := 0.12
const LOCK_RELEASE_SECONDS := 0.08
## A root that moves further than this in one frame was placed, not walked: the holds are forgotten.
const LOCK_JUMP := 0.3

var actor: Node3D
var legs: Array[Dictionary] = []
var pelvis := -1
## True while the route walks the body; the stage's weight eases toward it. (`active`, the engine's own switch,
## turns the whole modifier off.)
var walking := false
## The step length the actor asks for, as a share of the clip's own; and the share shown, eased toward it.
var stride := 1.0
var stride_shown := 1.0
## Whether a planted foot holds its spot on a stair (the film and the feet test switch it off to compare).
var lock_planted := true
var weight := 0.0
var _hip := 0.0
## Each foot's correction, eased: a swinging foot that passes over a nosing rises onto the next tread over a few
## frames instead of in one.
var _feet := [0.0, 0.0]
## Last frame's measurement, for tests and the capture: per side the correction asked for and the reach left over.
var last_offsets := [0.0, 0.0]
var last_reach_error := [0.0, 0.0]
var last_hip := 0.0
## Per side, how far the stage pulled the foot toward the hips (m), and the knee's bend (radians), last frame.
var last_pull := [0.0, 0.0]
var last_knee_bend := [0.0, 0.0]
## Per side, how far the hold kept the planted foot from where the step put it (m), last frame.
var last_lock := [0.0, 0.0]
## Per side, where the planted foot landed (world; INF while it swings) and the hold now applied.
var _anchor: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _lock: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _last_root := Vector3.INF
## Per side, a hold that let go this stance (past its reach, or past the leg's): it stays let go until the foot swings.
var _released: Array[bool] = [false, false]
var rays := 0
## The stage's own cost: frames it worked (walking, weight above zero) and the microseconds they took.
var worked_frames := 0
var cost_usec := 0
## Where the stage put the feet last frame, in the world: left toe, right toe, left heel, right heel. The engine
## restores the clip's pose after skinning, so this is the only readable record of the placed feet. Empty while the
## stage is at rest (the clip's own pose is then the true one).
var last_feet_world: Array[Vector3] = []
var errors: Array[String] = []


var _last_usec := 0
var _sewing_pipeline: Node
var _sewing_carry: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _sewing_carry_weight := 0.0

## One bounded handoff from Lena's occupied seat lease. No default gait,
## floor law or other actor changes; only this owner's actual final offsets
## ease into the existing gait over its ordinary EASE_SECONDS.
func accept_sewing_seat_handoff(owner_actor: Node3D, pose_lease: RefCounted, planted: Array[Transform3D]) -> bool:
	if actor==null or not is_instance_valid(actor):return false
	if owner_actor!=actor or str(actor.get("resident_id"))!="lena_ortiz" or planted.size()!=2:return false
	if not is_instance_valid(_sewing_pipeline) or _sewing_pipeline.sewing_seat!=pose_lease or pose_lease==null:return false
	var body:=get_skeleton()
	if body==null:return false
	var offsets: Array[Vector3]=[]
	for side in 2:
		var current:=body.to_global(body.get_bone_global_pose(legs[side].bones[2]).origin)
		var offset:=planted[side].origin-current
		if not offset.is_finite() or offset.length()>.06:return false
		offsets.append(offset)
	_sewing_carry=offsets;_sewing_carry_weight=1.0
	return true


## Installs the stage on `pipeline`'s skeleton, directly after it. Null when the rig lacks a leg chain.
static func install(body_actor: Node3D, pipeline: Node) -> Node:
	var skeleton := pipeline.get_parent() as Skeleton3D
	if skeleton == null or pipeline.get("profile") == null:
		return null
	var feet: Node = (load("res://scripts/characters/walking_feet.gd") as GDScript).new()
	feet._sewing_pipeline=pipeline
	feet.name = "WalkingFeet"
	if not feet.bind(body_actor, pipeline.profile):
		feet.free()
		return null
	skeleton.add_child(feet)
	skeleton.move_child(feet, pipeline.get_index() + 1)
	return feet


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var now := Time.get_ticks_usec()
	var delta := clampf(float(now - _last_usec) / 1000000.0, 0.0, 0.1) if _last_usec > 0 else 0.016
	_last_usec = now
	apply(skeleton, _write, delta)
	if weight >= 0.001:
		worked_frames += 1
		cost_usec += Time.get_ticks_usec() - now


func _write(bone: int, pose: Transform3D, _layer: String) -> bool:
	get_skeleton().set_bone_global_pose(bone, pose)
	return true


func bind(body_actor: Node3D, profile: RefCounted) -> bool:
	actor = body_actor
	pelvis = int(profile.bones.get("pelvis", -1))
	for side: String in ["left", "right"]:
		var ids: Array[int] = []
		for joint: String in ["thigh", "shin", "foot", "toe"]:
			ids.append(int(profile.bones.get(side + "_" + joint, -1)))
		if ids.has(-1):
			errors.append("no %s leg chain" % side)
			return false
		legs.append({"bones": ids})
	if pelvis < 0:
		errors.append("no pelvis")
		return false
	return true


## The walking floor under `at`, read the way the resident route reads its own support: collision layer 1, an
## up-facing face (normal.y of at least 0.45). The player and loose props share layer 1, so anything that moves (a
## CharacterBody3D or a RigidBody3D) is passed through and the ray goes on to the floor beneath it.
func _floor_under(world: World3D, at: Vector3, floor_y: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, floor_y + PROBE, at.z), Vector3(at.x, floor_y - PROBE, at.z), FLOOR_MASK)
	query.collide_with_areas = false
	var passed: Array[RID] = []
	for _attempt in PASS_THROUGH + 1:
		query.exclude = passed
		rays += 1
		var hit := world.direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return NAN
		if hit.collider is CharacterBody3D or hit.collider is RigidBody3D or (hit.normal as Vector3).y < FLOOR_NORMAL_Y:
			passed.append(hit.rid)
			continue
		return float(hit.position.y)
	return NAN


func apply(skeleton: Skeleton3D, write: Callable, delta: float) -> void:
	var carry:=_sewing_carry_weight
	_sewing_carry_weight=move_toward(_sewing_carry_weight,0.0,delta/EASE_SECONDS)
	var ease := 1.0 - exp(-delta * 3.0 / EASE_SECONDS)
	weight = lerpf(weight, 1.0 if walking else 0.0, ease)
	stride_shown = lerpf(stride_shown, clampf(stride, 0.2, 1.0) if walking else 1.0, ease)
	if (weight < 0.001 and carry < 0.001) or actor == null or not is_instance_valid(actor) or not actor.is_inside_tree():
		_hip = 0.0
		_feet = [0.0, 0.0]
		stride_shown = 1.0
		_last_root = Vector3.INF
		_anchor = [Vector3.INF, Vector3.INF]
		_lock = [Vector3.ZERO, Vector3.ZERO]
		last_feet_world.clear()
		return
	var world := skeleton.get_world_3d()
	if world == null:
		return
	var world_from_skeleton := skeleton.global_transform
	var skeleton_from_world := world_from_skeleton.affine_inverse()
	var floor_y := actor.global_position.y
	# 1. What each foot needs: the floor under its sole against the clip's flat floor.
	var offsets: Array[float] = []
	var clip_toes: Array[Vector3] = []
	for leg: Dictionary in legs:
		clip_toes.append(world_from_skeleton * skeleton.get_bone_global_pose(leg.bones[3]).origin)
	var ahead := actor.global_basis.z.normalized()
	# 0. On a stair, the shorter step: each foot moved toward the hips along the walk, heel and toe together.
	var level_ahead := Vector3(ahead.x, 0.0, ahead.z).normalized()
	# Centred on the body's root, which the route moves evenly; the clip's pelvis sways fore and aft over it.
	var hips_world := actor.global_position
	var pulls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	if stride_shown < 0.999:
		for side: int in legs.size():
			var clip_ankle := world_from_skeleton * skeleton.get_bone_global_pose(legs[side].bones[2]).origin
			pulls[side] = -level_ahead * (clip_ankle - hips_world).dot(level_ahead) * (1.0 - stride_shown) * weight
			clip_toes[side] += pulls[side]
	last_pull = [pulls[0].length(), pulls[1].length()]
	# 0b. On a stair the foot bearing weight holds where it landed, heel and toe together; the swinging foot (its
	# toe higher in the clip than the other's) lets go. Faded in with the shorter step, so the level walk is the clip.
	var hold := clampf((1.0 - stride_shown) * 10.0, 0.0, 1.0) * weight if lock_planted else 0.0
	if _last_root.is_finite() and _last_root.distance_to(hips_world) > LOCK_JUMP:
		_anchor = [Vector3.INF, Vector3.INF]
		_lock = [Vector3.ZERO, Vector3.ZERO]
		_released = [false, false]
	_last_root = hips_world
	for side: int in legs.size():
		if hold <= 0.0:
			_anchor[side] = Vector3.INF
			_lock[side] = Vector3.ZERO
			continue
		var stepped := world_from_skeleton * skeleton.get_bone_global_pose(legs[side].bones[2]).origin + pulls[side]
		var release := 1.0 - exp(-delta * 3.0 / LOCK_RELEASE_SECONDS)
		if clip_toes[side].y <= clip_toes[1 - side].y + SWING_LIFT and _released[side]:
			_anchor[side] = Vector3.INF
			_lock[side] = _lock[side].lerp(Vector3.ZERO, release)
		elif clip_toes[side].y <= clip_toes[1 - side].y + SWING_LIFT:
			if not _anchor[side].is_finite():
				_anchor[side] = stepped + _lock[side]
			var held := _anchor[side] - stepped
			held.y = 0.0
			if held.length() > LOCK_REACH:
				# Further than the hold reaches: it lets go, and the foot eases back to where the step puts it.
				_anchor[side] = Vector3.INF
				_released[side] = true
				_lock[side] = held.limit_length(LOCK_REACH).lerp(Vector3.ZERO, release)
			else:
				_lock[side] = held
		else:
			_anchor[side] = Vector3.INF
			_released[side] = false
			_lock[side] = _lock[side].lerp(Vector3.ZERO, release)
		pulls[side] += _lock[side] * hold
		clip_toes[side] += _lock[side] * hold
	last_lock = [_lock[0].length() * hold, _lock[1].length() * hold]
	for side: int in legs.size():
		var ids: Array = legs[side].bones
		var ankle := world_from_skeleton * skeleton.get_bone_global_pose(ids[2]).origin + pulls[side]
		var toe := clip_toes[side]
		# Heel and ball: the higher floor under either is the one the foot stands on.
		var floors: Array[float] = [_floor_under(world, ankle, floor_y), _floor_under(world, toe, floor_y)]
		if toe.y > clip_toes[1 - side].y + SWING_LIFT:
			floors.append(_floor_under(world, toe + ahead * LOOK_AHEAD, floor_y))
		var under := NAN
		for found: float in floors:
			if is_finite(found):
				under = found if not is_finite(under) else maxf(under, found)
		var offset := under - floor_y if is_finite(under) else 0.0
		var wanted := offset if absf(offset) <= REACH else 0.0
		var i := offsets.size()
		_feet[i] = lerpf(_feet[i], wanted, 1.0 - exp(-delta * 3.0 / FOOT_SECONDS))
		offsets.append(_feet[i])
	last_offsets = offsets.duplicate()
	# 2. The pelvis carries the smaller correction, so the leg with further to go bends rather than overreaching.
	_hip = lerpf(_hip, minf(offsets[0], offsets[1]), ease)
	last_hip = _hip
	var hip_lift := skeleton_from_world.basis * (Vector3.UP * _hip * weight)
	var hips := skeleton.get_bone_global_pose(pelvis)
	write.call(pelvis, Transform3D(hips.basis, hips.origin + hip_lift), "contact")
	# 3. Each leg: the ankle goes where the clip had it, moved by its own correction (the pelvis already moved it by
	# the hip's), solved as thigh and shin in the clip's knee plane; the foot keeps the clip's turn.
	for side: int in legs.size():
		var ids: Array = legs[side].bones
		var clip_foot := skeleton.get_bone_global_pose(ids[2])
		# The pelvis write already carried this ankle up by the hip's share; add only the rest of its own.
		var target := clip_foot.origin + skeleton_from_world.basis * (Vector3.UP * (offsets[side] - _hip) * weight + pulls[side])
		if carry>0.0:target+=skeleton_from_world.basis*(_sewing_carry[side]*carry)
		var thigh := skeleton.get_bone_global_pose(ids[0])
		var knee := skeleton.get_bone_global_pose(ids[1]).origin
		var hip_at := thigh.origin
		var upper := hip_at.distance_to(knee)
		var lower := knee.distance_to(clip_foot.origin)
		var reach := target - hip_at
		var distance := clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
		# A held foot the leg cannot reach would lift off its tread: the hold lets go for the rest of this stance.
		if _anchor[side].is_finite() and reach.length() > upper + lower - 0.005:
			_anchor[side] = Vector3.INF
			_released[side] = true
		var along := reach.normalized()
		# The bend direction is the clip's own: the knee's offset from the hip-to-ankle line.
		var clip_line := (clip_foot.origin - hip_at).normalized()
		var bend := (knee - hip_at) - clip_line * (knee - hip_at).dot(clip_line)
		if bend.length() < 0.0001:
			bend = skeleton_from_world.basis * actor.global_basis.z
		bend = (bend - along * bend.dot(along)).normalized()
		var cos_hip := clampf((upper * upper + distance * distance - lower * lower) / (2.0 * upper * distance), -1.0, 1.0)
		var new_knee := hip_at + along * upper * cos_hip + bend * upper * sqrt(1.0 - cos_hip * cos_hip)
		var new_ankle := hip_at + along * distance
		last_knee_bend[side] = (new_knee - hip_at).angle_to(new_ankle - new_knee)
		if not write.call(ids[0], Transform3D(Basis(Quaternion((knee - hip_at).normalized(), (new_knee - hip_at).normalized())) * thigh.basis, hip_at), "contact"):
			continue
		var shin := skeleton.get_bone_global_pose(ids[1])
		var shin_to := (skeleton.get_bone_global_pose(ids[2]).origin - shin.origin).normalized()
		if not write.call(ids[1], Transform3D(Basis(Quaternion(shin_to, (new_ankle - shin.origin).normalized())) * shin.basis, shin.origin), "contact"):
			continue
		var placed := skeleton.get_bone_global_pose(ids[2]).origin
		write.call(ids[2], Transform3D(clip_foot.basis, placed), "contact")
		last_reach_error[side] = (world_from_skeleton * placed).distance_to(world_from_skeleton * target)
	var toes: Array[Vector3] = []
	var heels: Array[Vector3] = []
	for leg: Dictionary in legs:
		toes.append(world_from_skeleton * skeleton.get_bone_global_pose(leg.bones[3]).origin)
		heels.append(world_from_skeleton * skeleton.get_bone_global_pose(leg.bones[2]).origin)
	last_feet_world = [toes[0], toes[1], heels[0], heels[1]]
