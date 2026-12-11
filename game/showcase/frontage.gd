extends Node3D
## The existing basement venue has street masonry above it. Mount the house bill
## on that elevation, clear of its only stair, in the detached showcase world.

const Cover := preload("res://assets/ui/title/pull_up_a_chair_cover_v1.png")
const MarqueeFont := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const BillFont := preload("res://assets/fonts/oldstandardtt/OldStandard-Regular.ttf")

func install(venue: OrisonV2BarRegion) -> void:
	venue.add_child(self)
	if is_instance_valid(venue.hours):
		venue.hours.set_process(false)
		venue.hours._apply(HarukiyaStateDirector.BarState.OPEN)
	var lettering := _wall_position(Vector2(-2.2, 2.0))
	_paint("HARUKIYA", lettering, 4.9, MarqueeFont, Color("#f4bb96"))
	_paint("PULL UP A CHAIR", lettering + Vector3.DOWN * .75, 2.9, BillFont, Color("#f4d898"))
	var bill := Sprite3D.new()
	bill.name = "StreetShowbill"
	bill.texture = Cover
	bill.pixel_size = 1.62 / Cover.get_height()
	bill.rotation.y = PI
	bill.position = _wall_position(Vector2(1.62, 1.65))
	bill.modulate = Color("#f0d8ae")
	bill.shaded = false
	add_child(bill)

func _wall_position(at: Vector2) -> Vector3:
	var from := to_global(Vector3(at.x, at.y, 27.1))
	var to := to_global(Vector3(at.x, at.y, 35.0))
	var contact := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	var face := Vector3(at.x, at.y, 28.32)
	if not contact.is_empty() and Vector3(contact.normal).dot(-global_basis.z) > .85:
		face = to_local(contact.position)
	print("SHOWCASE FRONTAGE mounted ", at, " at ", face)
	return face + Vector3.FORWARD * .035

func _paint(words: String, at: Vector3, width: float, face: Font, ink: Color) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.font = face
	sign.font_size = 112
	sign.pixel_size = width / face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 112).x
	sign.outline_size = 0
	sign.modulate = ink
	sign.shaded = false
	sign.rotation.y = PI
	sign.position = at
	add_child(sign)
