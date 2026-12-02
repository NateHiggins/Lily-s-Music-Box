extends Node3D
## Ordinary stationery handled by the mail-bank performers. These copies
## have no interaction, inventory or documentary authority.
const HandContact := preload("res://scripts/characters/price_prop_grip.gd")
const PAPER := preload("res://assets/props/price_folded_draft.glb")
const RULE_PARTS := [&"5A_fold_rule__brass", &"5A_fold_rule__timber"]

var _evelyn: AnimatedResident
var _peter: AnimatedResident
var _sheet_hand := HandContact.new()
var _rule_hand := HandContact.new()
var _sheet: Node3D
var _rule: Node3D
var _offer := 0.0
var _reverse := 0.0


func bind(evelyn: AnimatedResident, peter: AnimatedResident, source: Node3D) -> bool:
	if not _hand_available(evelyn) or not _hand_available(peter) or not is_instance_valid(source):
		return false
	if not _sheet_hand.add_arm(evelyn.cast_body.skeleton, "Left", true) \
			or not _rule_hand.add_arm(peter.cast_body.skeleton, "Right", true):
		return false
	_rule = _copy_rule(source)
	if _rule == null:
		return false
	_sheet = PAPER.instantiate() as Node3D
	_sheet.name = "OrdinaryCorrectionSlip"
	add_child(_sheet)
	var material := MatLib.get_mat("paper").duplicate() as StandardMaterial3D
	material.uv1_triplanar = false
	for node: Node in _sheet.find_children("*", "MeshInstance3D", true, false):
		var draw := node as MeshInstance3D
		draw.set_surface_override_material(0, material)
		draw.set_meta("v2_material_key", "paper")
	_evelyn = evelyn
	_peter = peter
	_evelyn.attention.pipeline.work_hands = _sheet_hand
	_peter.attention.pipeline.work_hands = _rule_hand
	return true


func _hand_available(actor: AnimatedResident) -> bool:
	return is_instance_valid(actor) and is_instance_valid(actor.cast_body) \
			and is_instance_valid(actor.cast_body.skeleton) and is_instance_valid(actor.attention) \
			and is_instance_valid(actor.attention.pipeline) and actor.attention.pipeline.work_hands == null


func _copy_rule(source: Node3D) -> Node3D:
	var copy := Node3D.new()
	copy.name = "PeterOrdinaryRule"
	for part: StringName in RULE_PARTS:
		var original := source.find_child(part, true, false) as MeshInstance3D
		if original == null or original.mesh == null or original.mesh.get_surface_count() != 1:
			copy.free()
			return null
		var draw := MeshInstance3D.new()
		draw.mesh = original.mesh
		draw.set_surface_override_material(0, original.get_active_material(0))
		draw.set_meta("v2_material_key", original.get_meta("v2_material_key", ""))
		draw.transform = source.global_transform.affine_inverse() * original.global_transform
		copy.add_child(draw)
	add_child(copy)
	return copy


func _owns(actor: AnimatedResident, contact: RefCounted) -> bool:
	return is_instance_valid(actor) and is_instance_valid(actor.attention) \
			and is_instance_valid(actor.attention.pipeline) and actor.attention.pipeline.work_hands == contact


func owns_hands() -> bool:
	return _owns(_evelyn, _sheet_hand) and _owns(_peter, _rule_hand)


func _exit_tree() -> void:
	if _owns(_evelyn, _sheet_hand):
		_evelyn.attention.pipeline.work_hands = null
	if _owns(_peter, _rule_hand):
		_peter.attention.pipeline.work_hands = null


func _grip(actor: AnimatedResident, side: String, toward: Vector3, height: float, reach: float) -> Transform3D:
	var body: Skeleton3D = actor.cast_body.skeleton
	var shoulder := body.to_global(body.get_bone_global_pose(body.find_bone(side + "Arm")).origin)
	var across := Vector3.UP.cross(toward)
	return Transform3D(Basis(across, Vector3.UP, toward),
			Vector3(shoulder.x, actor.global_position.y + height, shoulder.z) + toward * reach)


func advance(delta: float, measure: bool, show_back: bool) -> void:
	_offer = move_toward(_offer, 1.0 if measure else 0.0, delta / .40)
	_reverse = move_toward(_reverse, 1.0 if show_back else 0.0, delta / .56)
	var offering := smoothstep(0.0, 1.0, _offer)
	var halfway := smoothstep(0.0, 1.0, _reverse)
	var between := (_evelyn.global_position - _peter.global_position).slide(Vector3.UP).normalized()
	var forward := _evelyn.global_basis.z.slide(Vector3.UP).normalized()
	var page := _grip(_evelyn, "Left", forward, 1.16, .24)
	page.basis *= Basis(Vector3.RIGHT, deg_to_rad(18.0)) * Basis(Vector3.FORWARD, PI * halfway)
	_sheet.global_transform = page * Transform3D(Basis.IDENTITY, Vector3(0, 0, .040))
	_sheet_hand.arms[0].target = page
	forward = _peter.global_basis.z.slide(Vector3.UP).normalized().slerp(between, offering * .78)
	var rule := _grip(_peter, "Right", forward, lerpf(1.09, 1.16, offering), lerpf(.19, .27, offering))
	_rule.global_transform = rule * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, .034))
	_rule_hand.arms[0].target = rule


func focus_point(measure: bool) -> Vector3:
	return _rule.global_position if measure else _sheet.global_position
