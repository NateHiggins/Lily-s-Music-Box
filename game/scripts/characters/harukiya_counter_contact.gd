extends RefCounted
## Presentation contact for the five fitted evening outfits at their own stools.
## Ankle targets use the retained seat marker frame. The route owns the body root.

const FITS := {
	"juno_kells": ["counter_01", .019, Vector3(-.2091, -.2365, -.2198), Vector3(.0342, -.2517, -.2459)],
	"cal_dwyer": ["counter_02", .100, Vector3(-.2453, -.2162, -.2032), Vector3(.0219, -.2461, -.2304)],
	"omar_bell": ["counter_03", .061, Vector3(-.2548, -.2186, -.1861), Vector3(.0398, -.2352, -.2349)],
	"noel_price": ["counter_04", .079, Vector3(-.2730, -.2136, -.1572), Vector3(.0508, -.2407, -.2439)],
	"teresa_vale": ["counter_05", 0.0, Vector3(-.2069, -.2343, -.2241), Vector3(.0412, -.2518, -.2430)],
}

var _marker: Marker3D
var _visual: Node3D
var _origin: Vector3
var _drop := 0.0
var _weight := 0.0
var _legs: Array[Dictionary] = []


func bind(identity: String, marker: Marker3D, visual: Node3D, body: Skeleton3D) -> bool:
	if not FITS.has(identity) or marker == null or visual == null or body == null:
		return false
	var fit: Array = FITS[identity]
	if marker.get_meta("destination_seat_id", "") != fit[0] or not has_fitted_shoes(visual):
		return false
	var legs: Array[Dictionary] = []
	for index in 2:
		var side := "Left" if index == 0 else "Right"
		var thigh := body.find_bone(side + "UpLeg")
		var shin := body.find_bone(side + "Leg")
		var foot := body.find_bone(side + "Foot")
		if mini(thigh, mini(shin, foot)) < 0:
			return false
		legs.append({"thigh": thigh, "shin": shin, "foot": foot, "target": fit[2 + index]})
	_marker = marker
	_visual = visual
	_origin = visual.position
	_drop = fit[1]
	_legs = legs
	return true


static func has_fitted_shoes(visual: Node3D) -> bool:
	return is_instance_valid(visual) and "c_feet" in visual.worn_parts()


func valid_for(visual: Node3D) -> bool:
	return is_instance_valid(_marker) and _visual == visual and has_fitted_shoes(visual)


func set_amount(amount: float) -> void:
	_weight = smoothstep(.73, 1.0, amount)
	if is_instance_valid(_visual):
		_visual.position = _origin - Vector3.UP * (_drop * _weight)


func release() -> void:
	set_amount(0.0)
	_marker = null
	_visual = null
	_legs.clear()


func apply(body: Skeleton3D, write: Callable) -> void:
	if _weight <= 0.0 or not is_instance_valid(_marker):
		return
	var seat_basis := body.global_basis.inverse() * _marker.global_basis
	for leg: Dictionary in _legs:
		_place_leg(body, write, leg, seat_basis)


func _place_leg(body: Skeleton3D, write: Callable, leg: Dictionary, seat_basis: Basis) -> void:
	var thigh := body.get_bone_global_pose(leg.thigh)
	var shin := body.get_bone_global_pose(leg.shin)
	var foot := body.get_bone_global_pose(leg.foot)
	if _weight >= .995 and not leg.has("planted_basis"):
		leg["planted_basis"] = seat_basis.inverse() * foot.basis
	var target := body.to_local(_marker.to_global(leg.target))
	var ankle := foot.origin.lerp(target, _weight)
	var span := ankle - thigh.origin
	var distance := span.length()
	var upper := thigh.origin.distance_to(shin.origin)
	var lower := shin.origin.distance_to(foot.origin)
	if distance <= absf(upper - lower) + .002 or distance >= upper + lower - .002:
		return
	var direction := span / distance
	var pole := (shin.origin - thigh.origin).slide(direction)
	if pole.length_squared() < .000001:
		return
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var knee := thigh.origin + direction * along + pole.normalized() * sqrt(maxf(upper * upper - along * along, 0.0))
	var thigh_turn := Quaternion((shin.origin - thigh.origin).normalized(), (knee - thigh.origin).normalized())
	var shin_turn := Quaternion((foot.origin - shin.origin).normalized(), (ankle - knee).normalized())
	if not write.call(leg.thigh, Transform3D(Basis(thigh_turn) * thigh.basis, thigh.origin), "contact"):
		return
	if not write.call(leg.shin, Transform3D(Basis(shin_turn) * shin.basis, knee), "contact"):
		return
	var sole := foot.basis
	if leg.has("planted_basis"):
		var planted: Basis = seat_basis * leg.planted_basis
		var rotation := foot.basis.orthonormalized().slerp(planted.orthonormalized(), _weight)
		sole = rotation.scaled_local(foot.basis.get_scale())
	write.call(leg.foot, Transform3D(sole, ankle), "contact")
