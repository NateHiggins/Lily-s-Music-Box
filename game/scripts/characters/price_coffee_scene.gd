extends Node3D
## Transient props and hand targets for the admitted Sunday landing exchange.
const Grip := preload("res://scripts/characters/price_prop_grip.gd")
const PAPER := "res://assets/props/price_folded_draft.glb"
const MUG := "6B_k_kmug__porcelain"
const LANDING := Vector3(-.096, 0, -.037)
const PLACE_SECONDS := .82
const RELEASE_SECONDS := .28
# Handle-local target for the opposed thumb and index/middle fingers, fitted
# against the imported cast skin and the existing porcelain handle.
const CUP_GRIP := Vector3(.103, .053, .016)
const CUP_GRIP_YAW := deg_to_rad(35.0)

var _shelf: StaticBody3D
var _shelf_pose: Transform3D
var _noel: AnimatedResident
var _jonah: AnimatedResident
var _host_grip := Grip.new()
var _guest_grip := Grip.new()
var _host_cup: Node3D
var _guest_cup: Node3D
var _draft: Node3D
var _from: Transform3D
var _elapsed := 0.0
var _placing := false
var _withdrawing := false
var _attempted := false
var supported := false


func bind(host: AnimatedResident, guest: AnimatedResident, shelf: StaticBody3D, stock: Node3D) -> bool:
	if not is_instance_valid(shelf) or not is_instance_valid(stock) \
			or not _pipeline_free(host) or not _pipeline_free(guest):
		return false
	var source := stock.find_child(MUG, true, false) as MeshInstance3D
	if source == null or source.mesh == null or source.mesh.get_surface_count() != 1:
		return false
	var paper := load(PAPER) as PackedScene
	if paper == null:
		return false
	if not _host_grip.add_arm(host.cast_body.skeleton, "Right", false) \
			or not _guest_grip.add_arm(guest.cast_body.skeleton, "Right", false) \
			or not _guest_grip.add_arm(guest.cast_body.skeleton, "Left", true):
		return false
	_shelf = shelf
	_shelf_pose = shelf.global_transform
	_noel = host
	_jonah = guest
	_host_cup = _cup("NoelCoffee", stock, source)
	_guest_cup = _cup("JonahCoffee", stock, source)
	_draft = paper.instantiate() as Node3D
	_draft.name = "JonahFoldedDraft"
	add_child(_draft)
	var finish := MatLib.get_mat("paper").duplicate() as StandardMaterial3D
	finish.uv1_triplanar = false
	for node in _draft.find_children("*", "MeshInstance3D", true, false):
		var draw := node as MeshInstance3D
		draw.set_surface_override_material(0, finish)
		draw.set_meta("v2_material_key", "paper")
	host.attention.pipeline.work_hands = _host_grip
	guest.attention.pipeline.work_hands = _guest_grip
	return true


func _pipeline_free(actor: AnimatedResident) -> bool:
	return is_instance_valid(actor) and is_instance_valid(actor.cast_body) \
			and is_instance_valid(actor.cast_body.skeleton) and is_instance_valid(actor.attention) \
			and is_instance_valid(actor.attention.pipeline) and actor.attention.pipeline.work_hands == null


func _cup(identity: String, stock: Node3D, source: MeshInstance3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = identity
	var draw := MeshInstance3D.new()
	draw.mesh = source.mesh
	draw.set_surface_override_material(0, source.get_active_material(0))
	draw.transform = stock.global_transform.affine_inverse() * source.global_transform
	draw.set_meta("v2_material_key", "porcelain_fixture")
	holder.add_child(draw)
	add_child(holder)
	return holder


func owns_hands() -> bool:
	return is_instance_valid(_shelf) and _shelf.is_visible_in_tree() and _shelf.global_transform.is_equal_approx(_shelf_pose) \
			and _owns(_noel, _host_grip) and _owns(_jonah, _guest_grip)


func _owns(actor: AnimatedResident, grip: RefCounted) -> bool:
	return is_instance_valid(actor) and is_instance_valid(actor.attention) \
			and is_instance_valid(actor.attention.pipeline) and actor.attention.pipeline.work_hands == grip


func _exit_tree() -> void:
	if _owns(_noel, _host_grip):
		_noel.attention.pipeline.work_hands = null
	if _owns(_jonah, _guest_grip):
		_jonah.attention.pipeline.work_hands = null


func _cup_pose(origin: Vector3, shoulder: Vector3) -> Transform3D:
	var handle := (shoulder - origin).slide(Vector3.UP).normalized()
	return Transform3D(Basis(handle, Vector3.UP, handle.cross(Vector3.UP)), origin)


func _cast_point(actor: AnimatedResident, bone_name: String) -> Vector3:
	var body: Skeleton3D = actor.cast_body.skeleton
	return body.to_global(body.get_bone_global_pose(body.find_bone(bone_name)).origin)


func _held_cup(actor: AnimatedResident) -> Transform3D:
	var shoulder := _cast_point(actor, "RightArm")
	var forward := actor.global_basis.z.slide(Vector3.UP).normalized()
	var origin := Vector3(shoulder.x, actor.global_position.y + 1.09, shoulder.z) + forward * .24
	return _cup_pose(origin, shoulder)


func _aim(arm: Dictionary, point: Vector3, forward: Vector3, across: Vector3) -> void:
	arm.target = Transform3D(Basis(across, forward.cross(across), forward), point)


func _aim_cup(arm: Dictionary, cup: Node3D) -> void:
	var forward := (-cup.global_basis.x).rotated(Vector3.UP, CUP_GRIP_YAW)
	_aim(arm, cup.to_global(CUP_GRIP), forward, Vector3.UP)


func _landing_clear() -> bool:
	var point := _shelf.to_global(LANDING)
	var space := _shelf.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .015, point - Vector3.UP * .02, 1)
	var hit := space.intersect_ray(ray)
	if hit.get("collider") != _shelf or absf(float(hit.position.y) - point.y) > .003:
		return false
	var box := BoxShape3D.new()
	box.size = Vector3(.13, .096, .13)
	var volume := PhysicsShapeQueryParameters3D.new()
	volume.shape = box
	volume.transform.origin = point + Vector3.UP * .052
	volume.collision_mask = 1
	volume.exclude = [_shelf.get_rid()]
	return space.intersect_shape(volume, 1).is_empty()


func advance(delta: float, cue: bool) -> void:
	_host_cup.global_transform = _held_cup(_noel)
	_aim_cup(_host_grip.arms[0], _host_cup)
	var shoulder := _cast_point(_jonah, "LeftArm")
	var forward := _jonah.global_basis.z.slide(Vector3.UP).normalized()
	var across := Vector3.UP.cross(forward)
	var point := Vector3(shoulder.x, _jonah.global_position.y + 1.14, shoulder.z) + forward * .25
	var paper_basis := Basis(across, Vector3.UP, forward) * Basis(Vector3.RIGHT, deg_to_rad(16.0))
	_draft.global_transform = Transform3D(paper_basis, point + paper_basis.z * .039)
	_aim(_guest_grip.arms[1], point, paper_basis.z, across)

	var held := _held_cup(_jonah)
	var landing := _cup_pose(_shelf.to_global(LANDING), _cast_point(_jonah, "RightArm"))
	if cue and not _attempted:
		_attempted = true
		if _landing_clear():
			_from = held
			_placing = true
	if _placing:
		_elapsed += delta
		var progress := clampf(_elapsed / PLACE_SECONDS, 0.0, 1.0)
		var previous_pose := _guest_cup.global_transform
		_guest_cup.global_transform = _from.interpolate_with(landing, smoothstep(0.0, 1.0, progress))
		_guest_cup.global_position += Vector3.UP * sin(progress * PI) * .066
		if progress >= 1.0 and previous_pose.origin.distance_squared_to(landing.origin) < .00000025:
			# Give the existing post-gaze writer a frame at the bearing plane
			# before deciding whether the fitted fingers can release.
			supported = _landing_clear() and _guest_grip.arms[0].reachable
			_withdrawing = not supported
			_from = _guest_cup.global_transform
			_placing = false
			_elapsed = 0.0
	elif _withdrawing:
		_elapsed += delta
		var progress := clampf(_elapsed / PLACE_SECONDS, 0.0, 1.0)
		_guest_cup.global_transform = _from.interpolate_with(held, smoothstep(0.0, 1.0, progress))
		_guest_cup.global_position += Vector3.UP * sin(progress * PI) * .043
		_withdrawing = progress < 1.0
	elif supported:
		_elapsed += delta
		var release := smoothstep(0.0, RELEASE_SECONDS, _elapsed)
		_guest_grip.arms[0].curl = 1.0 - release
		_guest_grip.arms[0].weight = 1.0 - release
	else:
		_guest_cup.global_transform = held
	_aim_cup(_guest_grip.arms[0], _guest_cup)
