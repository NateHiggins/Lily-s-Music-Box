extends Node3D
## The prologue's mirror wipe. Lily ruled the reveal open for re-imagining
## (prologue_mirror_haunt_20261204) and chose the wipe on 2026-12-05 (order
## w9524f26d5299): "yes i like the wipe with the hand animated and user controlled".
##
## The condensation stays on the 4B mirror until the player wipes it. A primary click
## on the glass grabs it, mouse or stick motion drags the hand across the glass, and the
## next click lets go (RUL-013). Each stroke clears a palm-wide streak in both optical
## passes, the borrowed reflection and the moisture film, through the shared withdrawal
## function (prologue_mirror_film.gdshaderinc). The grabbed point is the hand: the
## first-person hose arm draws its glove wherever the active grab's contact is, so the
## animated glove leads every streak.
##
## Presentation only. The director decides which beat offers the wipe and what the
## cleared glass completes. The grip hangs from the mirror pane, so it rides the
## mirrored leaf; the beat can move to after the cabinet without rework.

## Mask resolution over the glass; the shader filters it linearly.
const MASK := Vector2i(64, 88)
## Radius of the cleared streak, in metres of glass: a palm's width.
const PALM := 0.045
## The share of the glass that must be cleared before the reveal may follow.
const COMPLETE := 0.5
## The grip plane sits this far in front of the glass, so the ray meets it before the
## leaf's own cabinet target.
const PROUD := 0.006

## Hit by the player's ray; hands back the wipe's descriptor.
class GlassGrip extends Area3D:
	var wipe: Node

	func manipulation_target(hit: Dictionary) -> Dictionary:
		return wipe.grip_at(hit) if is_instance_valid(wipe) else {}

var pane: MeshInstance3D
var glass := Vector2.ONE
var image: Image
var texture: ImageTexture
var grip: GlassGrip
## The held point: the grab writes it and the glove is drawn on it.
var hand: Node3D
var strokes := 0
var travel := 0.0
var _plane := 0.0
## Where the grip's ray target stands, in front of the leaf's own target.
var grip_plane := 0.0
var _held := false
var _offered := false
var _last := Vector2.INF
var _cleared := 0
var _dirty := false


## Builds the grip and mask on the cabinet's mirror pane. Nothing is offered yet.
func configure(mirror: Node3D) -> bool:
	pane = mirror.call("mirror_surface") as MeshInstance3D
	if pane == null or pane.mesh == null or not pane.has_meta("mirror_size"):
		return false
	glass = pane.get_meta("mirror_size")
	name = "PrologueMirrorWipe"
	pane.add_child(self)
	transform = Transform3D.IDENTITY
	# The glass front, in the pane's own frame (glass_uv is VERTEX.xy / glass_size).
	var front: Vector3 = pane.global_basis.inverse() * (mirror.call("mirror_normal") as Vector3)
	var bounds := pane.mesh.get_aabb()
	_plane = bounds.get_center().z + signf(front.z) * (bounds.size.z * 0.5 + PROUD)
	image = Image.create(MASK.x, MASK.y, false, Image.FORMAT_R8)
	texture = ImageTexture.create_from_image(image)
	hand = Node3D.new()
	hand.name = "WipeHand"
	add_child(hand)
	hand.position = Vector3(0.0, 0.0, _plane)
	grip = GlassGrip.new()
	grip.name = "GlassGrip"
	grip.wipe = self
	grip.collision_layer = 0
	grip.collision_mask = 0
	grip.monitoring = false
	grip.add_to_group("functional_interaction_areas")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(glass.x, glass.y, 0.004)
	shape.shape = box
	grip_plane = _front_of_leaf_targets(mirror, signf(front.z))
	shape.position = Vector3(0.0, 0.0, grip_plane)
	grip.add_child(shape)
	add_child(grip)
	return true


## The cabinet's own leaf target is boxed from its merged meshes, frame and all, so it
## stands proud of the glass. The grip must sit in front of it over the glass, or the
## player's ray meets the leaf first. The hand still wipes on the glass itself; the
## grabbed contact keeps the small gap, so the glove rests on the near face of the pane.
func _front_of_leaf_targets(mirror: Node3D, facing: float) -> float:
	# Distances are measured along the glass's outward normal.
	var best := _plane * facing
	var half := glass * 0.5
	for area: Node in mirror.find_children("ManipulationTarget", "Area3D", true, false):
		if area == grip or (area as Area3D).collision_layer == 0:
			continue
		for collision: Node in area.find_children("*", "CollisionShape3D", true, false):
			var box := (collision as CollisionShape3D).shape as BoxShape3D
			if box == null:
				continue
			var to_pane: Transform3D = global_transform.affine_inverse() * (collision as Node3D).global_transform
			var corners: Array[Vector3] = []
			for corner in 8:
				var unit := Vector3(corner & 1, (corner >> 1) & 1, (corner >> 2) & 1) - Vector3.ONE * 0.5
				corners.append(to_pane * (unit * box.size))
			var low := corners[0]
			var high := corners[0]
			for point: Vector3 in corners:
				low = low.min(point)
				high = high.max(point)
			# Only targets that cover the glass compete for the same ray.
			if high.x < -half.x or low.x > half.x or high.y < -half.y or low.y > half.y:
				continue
			best = maxf(best, high.z if facing > 0.0 else -low.z)
	return (best + 0.003) * facing


## Opens or closes the glass to the hand. Closing lets go of a held stroke.
func offer(on: bool) -> void:
	_offered = on
	if is_instance_valid(grip):
		grip.collision_layer = 1 if on else 0
	if not on and _held:
		var player := get_tree().get_first_node_in_group("player_controller") if is_inside_tree() else null
		if player != null and player.has_method("cancel_manipulation"):
			player.cancel_manipulation()
		_held = false


func offered() -> bool:
	return _offered


## Fogs the whole glass again (a fresh or restored beat).
func reset() -> void:
	image.fill(Color.BLACK)
	texture.update(image)
	_cleared = 0
	strokes = 0
	travel = 0.0
	_last = Vector2.INF
	_dirty = false


func coverage() -> float:
	return float(_cleared) / float(MASK.x * MASK.y)


func complete() -> bool:
	return coverage() >= COMPLETE


func holding() -> bool:
	return _held


func grip_at(hit: Dictionary) -> Dictionary:
	if not _offered:
		return {}
	if not _held and hit.get("position") is Vector3:
		# The hand lands where the ray met the glass.
		hand.position = _on_glass(to_local(hit.position))
	return {"owner": self, "part": hand, "frame": self, "kind": "free", "pickup": false,
		"unobstructed_hold": true,
		"read": func(): return hand.position,
		"write": func(value: Vector3):
			if _held:
				hand.position = _on_glass(value)
				_paint_to(hand.position),
		"owns": func(): return _held,
		"begin": func():
			if _held or not _offered:
				return false
			_held = true
			strokes += 1
			_last = Vector2.INF
			_paint_to(hand.position)
			return true,
		"end": func():
			_held = false
			_last = Vector2.INF}


func _on_glass(point: Vector3) -> Vector3:
	return Vector3(clampf(point.x, -glass.x * 0.5, glass.x * 0.5),
		clampf(point.y, -glass.y * 0.5, glass.y * 0.5), _plane)


## Clears a palm-wide streak from the last hand point to this one.
func _paint_to(point: Vector3) -> void:
	var at := Vector2((point.x / glass.x + 0.5) * MASK.x, (point.y / glass.y + 0.5) * MASK.y)
	var from := at if _last == Vector2.INF else _last
	var radius := Vector2(PALM / glass.x * MASK.x, PALM / glass.y * MASK.y)
	var span := from.distance_to(at)
	travel += span / float(MASK.x) * glass.x
	var steps := maxi(1, ceili(span / maxf(radius.x * 0.35, 0.5)))
	for index in steps + 1:
		_stamp(from.lerp(at, float(index) / float(steps)), radius)
	_last = at
	_dirty = true


func _stamp(center: Vector2, radius: Vector2) -> void:
	for y in range(maxi(0, floori(center.y - radius.y)), mini(MASK.y, ceili(center.y + radius.y) + 1)):
		for x in range(maxi(0, floori(center.x - radius.x)), mini(MASK.x, ceili(center.x + radius.x) + 1)):
			var offset := Vector2((x + 0.5 - center.x) / radius.x, (y + 0.5 - center.y) / radius.y)
			# A soft-edged palm: fully clear in the middle, feathered at the rim.
			var amount := clampf((1.0 - offset.length()) * 3.0, 0.0, 1.0)
			if amount <= 0.0:
				continue
			var before := image.get_pixel(x, y).r
			if amount <= before:
				continue
			image.set_pixel(x, y, Color(amount, 0.0, 0.0))
			if before < 0.5 and amount >= 0.5:
				_cleared += 1


func _process(_delta: float) -> void:
	if _dirty:
		texture.update(image)
		_dirty = false


## Closes the grip and leaves the glass to ordinary moisture.
func retire() -> void:
	offer(false)
	queue_free()
