extends RefCounted
## Poses and fixtures for the ordinary bar break. The cast owns presence and travel.
const ChairStock := preload("res://assets/props/domestic_seating.glb")
const SurfaceStock := preload("res://scripts/building/orison_v2_surface_stock.gd")
const Grip := preload("res://scripts/characters/price_prop_grip.gd")
const SeatPose := preload("res://scripts/characters/sewing_seat_pose.gd")
const CHAIR_MARK := Vector3(-1.71, -2.8, -33.695)
const PULL := Vector3(0, 0, -.14)
const SAUCER_MARK := Vector3(-1.2, -1.72, -32.01)

var chair: AnimatableBody3D
var saucer: Node3D
var _frame: Node3D
var _host: Node3D
var _grips := {}
var _seat: RefCounted
var _seated_actor: Node3D
var _stand_pose: Transform3D
var _seated_pose: Transform3D


func mount(host: Node3D, frame: Node3D) -> bool:
	_host = host
	_frame = frame
	var donor := ChairStock.instantiate()
	var source := donor.find_child("ChairDark__wood_dark", true, false) as MeshInstance3D
	if source == null:
		donor.free()
		return false
	var draw := MeshInstance3D.new()
	draw.mesh = source.mesh
	donor.free()
	var wood := MatLib.get_mat("oak_work_surface").duplicate() as StandardMaterial3D
	wood.uv1_triplanar = false
	wood.uv1_scale = Vector3.ONE / .9
	wood.albedo_color = Color(.27, .14, .065, 1).linear_to_srgb()
	wood.normal_scale = .04
	wood.roughness = .48
	draw.material_override = wood
	chair = AnimatableBody3D.new()
	chair.name = "RehearsalChair"
	chair.sync_to_physics = false
	var collision := CollisionShape3D.new()
	collision.shape = draw.mesh.create_trimesh_shape()
	chair.add_child(draw)
	chair.add_child(collision)
	_host.add_child(chair)
	chair.global_transform = Transform3D(frame.global_basis * Basis(Vector3.UP, PI), frame.to_global(CHAIR_MARK))
	saucer = Node3D.new()
	saucer.name = "RehearsalSaucer"
	_host.add_child(saucer)
	saucer.hide()
	var stock := SurfaceStock.new()
	var mounted := stock.prepare() and stock.mount_on(saucer, "1D_ear_plugs", "1D_ear_plugs__porcelain")
	stock.finish()
	return mounted


func turn(actor: Node3D, focus: Vector3) -> void:
	var facing := (focus - actor.global_position).slide(Vector3.UP)
	actor.global_rotation.y = atan2(facing.x, facing.z)


func _arm(actor: Node3D, side: String, target: Vector3, facing: Vector3, weight: float) -> void:
	var pipeline: Node = actor.attention.pipeline
	if not _grips.has(actor):
		if pipeline.work_hands != null:
			return
		var grip := Grip.new()
		if not grip.add_arm(actor.skeleton, side, false):
			return
		_grips[actor] = grip
		pipeline.work_hands = grip
	var driver: RefCounted = _grips[actor]
	var forward := (facing - actor.global_position).slide(Vector3.UP).normalized()
	driver.arms[0].target = Transform3D(Basis(Vector3.UP.cross(forward), Vector3.UP, forward), target)
	driver.arms[0].weight = weight
	driver.arms[0].curl = .24


func place_saucer(stacy: Node3D, fraction: float) -> void:
	var mark := _frame.to_global(SAUCER_MARK)
	var from := mark + Vector3.UP * .065 - (mark - stacy.global_position).slide(Vector3.UP).normalized() * .086
	saucer.global_position = from.lerp(mark, smoothstep(0., .82, fraction))
	saucer.show()
	_arm(stacy, "Right", saucer.global_position + Vector3.UP * .032, mark,
		1. - smoothstep(.82, 1., fraction))


func move_chair(lily: Node3D, fraction: float, weight: float = 1.) -> void:
	chair.global_position = _frame.to_global(CHAIR_MARK + PULL * fraction)
	var hand := chair.global_transform * Vector3(-.09, .946, .228) + Vector3.UP * .022
	_arm(lily, "Left", hand, chair.global_position, weight)


func prepare_seat(adela: Node3D) -> bool:
	var pipeline: Node = adela.attention.pipeline
	if pipeline.sewing_seat != null or not ResidentMovesLibrary.apply(adela.model):
		return false
	var graft := adela.model.get_node_or_null("GraftedMoves") as AnimationPlayer
	if graft == null:
		return false
	var clip := graft.get_animation("clip_06") if graft.has_animation("clip_06") else null
	graft.free()
	if clip == null:
		return false
	var pose := SeatPose.new()
	pose.clock = .35
	pose.hold_phase = true
	if not pose.bind(adela.skeleton, clip, func(): return is_instance_valid(_seated_actor)):
		return false
	_seated_actor = adela
	_seat = pose
	_stand_pose = adela.global_transform
	var forward := -chair.global_basis.z.normalized()
	var on_cushion := chair.global_transform * Vector3(0, .469684, -.04)
	var basis := Basis(Vector3.UP, atan2(forward.x, forward.z))
	_seated_pose = Transform3D(basis, on_cushion - Vector3.UP * .488)
	pipeline.sewing_seat = pose
	return true


func sit(fraction: float) -> void:
	if not is_instance_valid(_seated_actor):
		return
	var blend := smoothstep(0., 1., fraction)
	_seated_actor.global_transform = _stand_pose.interpolate_with(_seated_pose, blend)
	_seat.amount = blend


func release_seat() -> void:
	if is_instance_valid(_seated_actor) and _seated_actor.attention.pipeline.sewing_seat == _seat:
		_seated_actor.attention.pipeline.sewing_seat = null
	_seated_actor = null
	_seat = null


func release() -> void:
	release_seat()
	for actor: Node3D in _grips:
		if is_instance_valid(actor) and actor.attention.pipeline.work_hands == _grips[actor]:
			actor.attention.pipeline.work_hands = null
	_grips.clear()
	if is_instance_valid(chair):
		chair.queue_free()
	if is_instance_valid(saucer):
		saucer.queue_free()
