extends Node3D
## The existing basement venue has street masonry above it. Mount the house bill
## on that elevation, clear of its only stair, in the detached showcase world.

const StormCover := preload("res://assets/audio/music/covers/waiting_for_the_cloudburst.webp")
const Cover := preload("res://assets/ui/title/pull_up_a_chair_cover_v1.png")
const MarqueeFont := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const BillFont := preload("res://assets/fonts/oldstandardtt/OldStandard-Regular.ttf")

func install(venue: OrisonV2BarRegion, programme: Dictionary) -> void:
	var storm: bool = programme.performance=="waiting_for_the_cloudburst"
	var cover: Texture2D = StormCover if storm else Cover
	venue.add_child(self)
	if is_instance_valid(venue.hours):
		venue.hours.set_process(false)
		venue.hours._apply(HarukiyaStateDirector.BarState.OPEN)
	_finish_street_brick(venue)
	var lettering := _wall_position(Vector2(-2.2, 2.0))
	_paint("HARUKIYA", lettering, 4.9, MarqueeFont, Color("#f4bb96"))
	var title := "WAITING FOR THE CLOUDBURST" if storm else "PULL UP A CHAIR"
	_paint(title, lettering+Vector3.DOWN*.75, 4.6 if storm else 2.9, BillFont,
		Color("#b4e9ee") if storm else Color("#f4d898")).name = "Tonight"
	var games := PackedStringArray()
	for machine in programme.machines: games.append(str(machine.title).to_upper())
	if not games.is_empty():
		_paint("VANTRY   •   "+"   /   ".join(games), lettering+Vector3.DOWN*1.20,
			4.5, BillFont, Color("#f4d898")).name = "ArcadeBill"
	var bill := Sprite3D.new()
	bill.name = "StreetShowbill"
	bill.texture = cover
	bill.pixel_size = 1.62 / cover.get_height()
	bill.rotation.y = PI
	bill.position = _wall_position(Vector2(1.62, 1.65))
	bill.modulate = Color("#f0d8ae")
	bill.shaded = false
	add_child(bill)
	_dress_entry(venue,cover)

func _finish_street_brick(venue: OrisonV2BarRegion) -> void:
	var brick := venue.get_node("RetainedBarGeometry/F01_OWN_SHOP_BAR_retail_bar_common_brick") as MeshInstance3D
	# This fill has long and short boxes in one draw. Project the catalogue
	# maps at their physical scale to keep the courses continuous on its face.
	brick.material_override = MatLib.get_mat("arcade_brick_bond")

func _wall_position(at: Vector2) -> Vector3:
	var from := to_global(Vector3(at.x, at.y, 27.1))
	var to := to_global(Vector3(at.x, at.y, 35.0))
	var contact := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	var face := Vector3(at.x, at.y, 28.32)
	if not contact.is_empty() and Vector3(contact.normal).dot(-global_basis.z) > .85:
		face = to_local(contact.position)
	print("SHOWCASE FRONTAGE mounted ", at, " at ", face)
	return face + Vector3.FORWARD * .035

func _paint(words: String, at: Vector3, width: float, face: Font, ink: Color) -> Label3D:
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
	return sign

# The original entry stock includes three blank overlapping bills, a flat
# newspaper bundle and delivery crates. Dress their actual measured faces.
func _dress_entry(venue: OrisonV2BarRegion, cover: Texture2D) -> void:
	var ink := Image.new()
	if ink.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://showcase/exhibits/speaker/front.webp")) != OK:
		return
	ink.resize(500, roundi(500.0 * ink.get_height() / ink.get_width()), Image.INTERPOLATE_LANCZOS)
	ink.generate_mipmaps()
	var paper := ImageTexture.create_from_image(ink)
	var oak := MatLib.get_mat("oak_quartered", Color(.42, .30, .20), .8)
	for storey: Dictionary in venue.source_layout.floors:
		if storey.id != "F01":
			continue
		for item: Dictionary in storey.furniture:
			var id := str(item.id)
			if not (id.begins_with("retail_bar_acc_bill") or id.begins_with("retail_bar_acc_crate") or id == "retail_bar_acc_news1"):
				continue
			var r: Array = item.rect
			var low := Vector3(float(r[0]), float(item.z0), -float(r[3]))
			var size := Vector3(float(r[2])-float(r[0]), float(item.h), float(r[3])-float(r[1]))
			var centre := low + size * .5
			if id.begins_with("retail_bar_acc_bill"):
				# The existing stepped silhouette is pasted news and a house bill.
				var texture: Texture2D = cover if id.ends_with("2") else paper
				_sheet(texture, Vector2(size.z, size.y), Vector3(low.x-.002, centre.y, centre.z), Vector3(0,-PI*.5,0))
			elif id == "retail_bar_acc_news1":
				_sheet(paper, Vector2(size.z, size.x), Vector3(centre.x,low.y+size.y+.001,centre.z),Vector3(-PI*.5,PI*.5,0))
			else:
				# Dark-grained slats and an open joint show each separate crate
				# even when the stair lantern washes over the end of the stack.
				for row in 3:
					var y := low.y + size.y * (row + .5) / 3.0
					_batten(Vector3(centre.x,y,low.z-.007),Vector3(size.x,.085,.018),oak)
					_batten(Vector3(low.x-.006,y,centre.z),Vector3(.016,.085,size.z),oak)
		break

func _sheet(art: Texture2D, dimension: Vector2, at: Vector3, angles: Vector3) -> void:
	var face := Sprite3D.new()
	face.texture = art
	face.shaded = true
	face.double_sided = false
	face.modulate = Color("#c6b493")
	face.pixel_size = 1.0 / art.get_height()
	face.scale = Vector3(dimension.x * art.get_height() / art.get_width(), dimension.y, 1.0)
	face.position = at
	face.rotation = angles
	add_child(face)

func _batten(at: Vector3, dimension: Vector3, finish: Material) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimension
	piece.mesh = box
	piece.material_override = finish
	piece.position = at
	add_child(piece)
