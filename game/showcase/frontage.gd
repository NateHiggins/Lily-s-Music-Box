extends Node3D
## The existing basement venue has street masonry above it. Mount the house bill
## on that elevation, clear of its only stair, in the detached showcase world.

const Calendar := preload("res://showcase/programme.gd")
var prints := {}
var posted := ""
var sheets: Array[Sprite3D] = []
var pasted: Sprite3D
const Cover := preload("res://assets/ui/title/pull_up_a_chair_cover_v1.png")
const MarqueeFont := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const BillFont := preload("res://assets/fonts/oldstandardtt/OldStandard-Regular.ttf")

func install(venue: OrisonV2BarRegion, programme: Dictionary) -> void:
	var storm: bool = programme.performance=="waiting_for_the_cloudburst"
	venue.add_child(self)
	if is_instance_valid(venue.hours):
		venue.hours.set_process(false)
		venue.hours._apply(HarukiyaStateDirector.BarState.OPEN)
	_finish_street_brick(venue)
	var lettering := _wall_position(Vector2(-2.2, 2.0))
	_paint("HARUKIYA", lettering, 4.9, MarqueeFont, Color("#f4bb96"))
	var title: String = preload("res://showcase/programme.gd").arrangement(programme.performance).title.to_upper()
	_paint(title, lettering+Vector3.DOWN*.75, clampf(title.length()*.18,2.9,4.6), BillFont,
		Color("#b4e9ee") if storm else Color("#f4d898")).name = "Tonight"
	var games := PackedStringArray()
	for machine in programme.machines: games.append(str(machine.title).to_upper())
	if not games.is_empty():
		_paint("VANTRY   •   "+"   /   ".join(games), lettering+Vector3.DOWN*1.20,
			4.5, BillFont, Color("#f4d898")).name = "ArcadeBill"
	# Same chromolithographs are pasted afresh at the entrance. The walk
	# downstairs is the preceding ten months in reverse chronological order.
	posted = programme.performance
	var month := Calendar.ORDER.find(posted)
	var current := _poster(month,0,_wall_position(Vector2(1.31,1.56)),PI,1.92)
	current.name = "StreetShowbill"
	_poster(month,1,_wall_position(Vector2(2.66,1.53)),PI,1.56)
	_dress_entry(venue,current.texture)
	_poster(month,0,Vector3(4.319,1.57,28.98),PI*.5,.86)
	_poster(month,1,Vector3(4.319,1.57,29.65),PI*.5,.86)
	for i in 10:
		var right := i%2 == 0
		var z := 30.34 + floorf(i*.5)*.76 + (0. if right else .21)
		var y := 1.72-(z-30.)*.645
		_poster(month,-1-i,Vector3(4.322 if right else 5.845,y,z),PI*.5 if right else -PI*.5,.79)

func reprint(id: String) -> void:
	if posted == id: return
	posted = id
	var month := Calendar.ORDER.find(id)
	var title: String = Calendar.arrangement(id).title.to_upper()
	var sign := get_node("Tonight") as Label3D
	sign.text = title
	sign.pixel_size = clampf(title.length()*.18,2.9,4.6)/BillFont.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,112).x
	sign.modulate = Color(Calendar.arrangement(id).tint)
	# Free the old names first, so cycling across December keeps stable paths.
	for i in sheets.size():
		if i>0: sheets[i].name = "PasteSlot_"+str(i)
	for i in sheets.size():
		var face := sheets[i]
		var offset := int(face.get_meta("offset"))
		var slot := posmod(month+offset,12)
		var key: String = Calendar.ORDER[slot]
		if i>0: face.name = "Playbill_"+key if i!=3 else "StairNext"
		var height := face.texture.get_height()*face.pixel_size
		face.set_meta("performance",key)
		face.texture = prints[key]
		face.pixel_size = height/face.texture.get_height()
		var ink := face.material_override as ShaderMaterial
		ink.set_shader_parameter("lithograph",face.texture)
		ink.set_shader_parameter("seed",float(slot+1))
		var heading: String = Calendar.MONTHS[slot].to_upper()
		if offset == 0: heading = "NOW SHOWING   /   "+heading
		if offset == 1: heading = "NEXT MONTH   /   "+heading
		for line: Label3D in face.get_children():
			line.text = heading if line.position.y>0 else Calendar.arrangement(key).title.to_upper()
			var pixels := line.font.get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,112).x
			line.pixel_size = minf(face.texture.get_width()*face.pixel_size*.85/pixels,height*.000405)
	if is_instance_valid(pasted):
		var size := pasted.texture.get_size()*pasted.pixel_size
		pasted.texture = prints[id]
		pasted.scale.x *= size.x*pasted.texture.get_height()/pasted.texture.get_width()
		pasted.pixel_size = 1./pasted.texture.get_height()

func _poster(month: int, offset: int, at: Vector3, yaw: float, height: float) -> Sprite3D:
	var slot := posmod(month+offset,12)
	var id: String = Calendar.ORDER[slot]
	var month_name: String = Calendar.MONTHS[slot].to_upper()
	var heading := month_name
	if offset == 0: heading = "NOW SHOWING   /   "+month_name
	if offset == 1: heading = "NEXT MONTH   /   "+month_name
	var age := clampf(-offset*.094,0.,1.)
	var face := Sprite3D.new()
	face.name = "Playbill_"+id
	face.set_meta("performance",id)
	face.set_meta("offset",offset)
	sheets.append(face)
	add_child(face)
	if not prints.has(id):
		var image := Image.new()
		var bytes := FileAccess.get_file_as_bytes("res://showcase/posters/"+id+".webp")
		if image.load_webp_from_buffer(bytes) == OK:
			image.generate_mipmaps()
			prints[id] = ImageTexture.create_from_image(image)
		else:
			push_error("Missing playbill "+id)
			prints[id] = Cover
	face.texture = prints[id]
	face.pixel_size = height/face.texture.get_height()
	face.position = at
	face.rotation.y = yaw
	face.rotate_object_local(Vector3.BACK,age*.069*sin(slot*11.))
	var material := ShaderMaterial.new()
	material.shader = preload("res://showcase/playbill.gdshader")
	material.set_shader_parameter("lithograph",face.texture)
	material.set_shader_parameter("age",age)
	material.set_shader_parameter("seed",float(slot+1))
	face.material_override = material
	var width := height*float(face.texture.get_width())/face.texture.get_height()
	for top in [true,false]:
		var words: String = heading if top else Calendar.arrangement(id).title.to_upper()
		var font := MarqueeFont if top else BillFont
		var span := minf(width*.85,font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,112).x*height*.000405)
		var ink := Color("#ffda92") if top else Color("#fff2cb")
		var label := _paint(words, Vector3.ZERO,span,font,ink.darkened(age*.29))
		label.reparent(face,false)
		label.rotation = Vector3.ZERO
		label.position = Vector3(0,height*(.451 if top else -.451),.003)
	return face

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
				var sheet := _sheet(texture, Vector2(size.z, size.y), Vector3(low.x-.002, centre.y, centre.z), Vector3(0,-PI*.5,0))
				if id.ends_with("2"): pasted = sheet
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

func _sheet(art: Texture2D, dimension: Vector2, at: Vector3, angles: Vector3) -> Sprite3D:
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
	return face

func _batten(at: Vector3, dimension: Vector3, finish: Material) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimension
	piece.mesh = box
	piece.material_override = finish
	piece.position = at
	add_child(piece)
