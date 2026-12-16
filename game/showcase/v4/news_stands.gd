extends Node3D
## Two separately addressable editions. The issue, price paid and ownership
## belong to the reader. This node only dresses the actual occupied counters.

const SERIF = preload("res://assets/fonts/oldstandardtt/OldStandard-Bold.ttf")
const DISPLAY = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const PAPERS = ["record", "speaker"]
const WIDTH = .40
const HEIGHT = .44
const REACH = 2.7
const GAP = .225

# Global points for the hands and the route probe. The hosts unload with their rooms.
var outlets: Array[Dictionary] = []
var _demo
var _extra: Node3D
var _courts: Node3D
var _arcade: Node3D
var _dates = ["", ""]
var _pages: Array[QuadMesh] = []
var _back: BoxMesh
var _aim: Node3D
var _ticket: Label3D
var _press: Label3D


func setup(demo):
	_demo = demo
	_back = BoxMesh.new()
	_back.size = Vector3(.93, .47, .055)
	var brass = StandardMaterial3D.new()
	brass.albedo_color = Color("a77440")
	brass.metallic = .6
	brass.roughness = .42
	_back.material = brass
	for n in 2:
		_pages.append(_page(n))
	_ticket = _letter(self, "", SERIF, 0., .371, Color("ffebbc"))
	_ticket.hide()
	_ticket.outline_modulate = Color("171019")
	_ticket.outline_size = 16
	_press = _letter(self, "", SERIF, 0., .87, Color("ffebbc"))
	_press.outline_modulate = Color("171019")
	_press.outline_size = 16
	_press.hide()
	_install()


func tag(words, job = ""):
	_press.hide()
	if not words or not is_instance_valid(_aim):
		_ticket.hide()
		return
	if _ticket.text != words:
		_typeset(_ticket, words, .36)
	_ticket.global_transform = _aim.global_transform.translated_local(Vector3(0, -.30, .014))
	_ticket.show()
	if job:
		if job != _press.text:
			_typeset(_press, job, .91)
		_press.global_transform = _aim.global_transform.translated_local(Vector3(0, .30, .02))
		_press.show()


func _install():
	if not is_instance_valid(_demo) or not is_instance_valid(_demo.orchestra):
		return
	if not is_instance_valid(_extra) and is_instance_valid(_demo.orchestra.road):
		_extra = _demo.orchestra.road.get_node_or_null("News")
		if _extra:
			# Leave room above the tray for the airborne editions.
			_mount(_extra, "extra", Transform3D.IDENTITY, Vector3(0, .56, .355), 1.8)
	if not is_instance_valid(_courts) and is_instance_valid(_demo.street_scene):
		var house = _demo.street_scene.house
		var ward = house.exterior if is_instance_valid(house) else null
		if is_instance_valid(ward) and ward.has_node("WardCourts"):
			_courts = ward
			# Only kiosks that passed the ground/grade survey have a blade.
			# Use the customer side, facing in toward the centre of the ward.
			for blade in ward.get_children():
				if not blade is Label3D or blade.text != "EVENING STAR":
					continue
				if blade.position.z * blade.basis.z.z >= 0.:
					continue
				var base = blade.transform.translated_local(Vector3(0, -2.7, -.081))
				var key = "court_%d_%d" % [roundi(base.origin.x), roundi(base.origin.z)]
				# The kiosk collider reaches .53 m. Even the top of a tilted
				# .44 m sheet must stand off it. Seat the tray on the .585 m lip.
				_mount(ward, key, base, Vector3(0, 1.336, .584), 1.95)
	if not is_instance_valid(_arcade) and is_instance_valid(_demo.bar_scene):
		var post = _demo.bar_scene.post
		if post and is_instance_valid(post.encore):
			_arcade = post.encore
			# The projected News & Cigars top ends at x=6.82, z=55.53..56.25.
			# Fit the short end below the punchboard, facing the shop entrance.
			var end = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(6.82, 0, 55.9))
			_mount(_arcade, "arcade", end, Vector3(0, .795, .09), 1.38, .81)


func _mount(host: Node3D, key: String, base: Transform3D, at: Vector3, step: float, size = 1.):
	var rack = Node3D.new()
	rack.name = "Editions_" + key
	host.add_child(rack)
	rack.transform = base * Transform3D(Basis(Vector3.RIGHT, -.16).scaled(Vector3.ONE * size), at)
	var point = {
		"id": key,
		"zone": "arcade" if key == "arcade" else "street",
		"feet": host.to_global(base * Vector3(0, .055, step)),
		"rack": rack,
		"dates": [],
	}
	_draw(rack, _back, Vector3(0, 0, -.03))
	for n in 2:
		var p = Vector3((2 * n - 1) * GAP, 0, 0)
		point[PAPERS[n]] = rack.to_global(p)
		var page = _draw(rack, _pages[n], p)
		var ink = Color("182536" if n == 0 else "7a241d")
		_letter(page, ["THE BOROUGH", "THE LOUD"][n], SERIF, .17, .18, ink)
		_letter(page, ["RECORD", "SPEAKER"][n], DISPLAY, .11, .355, ink)
		_letter(page, ["2¢", "1¢"][n], SERIF, -.082, .114, Color("f7e5b5")).position.x = -.09
		point.dates.append(_letter(page, _stamp(n), SERIF, .036, .301, ink))
	outlets.append(point)
	rack.tree_exiting.connect(_retire.bind(point), CONNECT_ONE_SHOT)


func _retire(point):
	outlets.erase(point)


func update_stock(record_label: String, speaker_label: String):
	if _dates == [record_label, speaker_label]:
		return
	_dates = [record_label, speaker_label]
	for point in outlets:
		for n in 2:
			_typeset(point.dates[n], _stamp(n), .301)


func _stamp(n):
	return "NO ISSUE" if _dates[n] == "" else _dates[n]


func target(camera: Camera3D, zone: String) -> String:
	if zone not in ["street", "arcade"]:
		return ""
	_install()
	var eye = camera.global_position
	for point in outlets:
		if zone != point.zone or eye.distance_squared_to(point.rack.global_position) > 10.:
			continue
		var rack: Node3D = point.rack
		if not rack.is_visible_in_tree():
			continue
		var local = rack.global_transform.affine_inverse()
		var origin = local * eye
		var ray = local.basis * -camera.global_basis.z
		if origin.z <= 0. or ray.z >= -.12:
			continue
		var distance = -origin.z / ray.z
		var hit = origin + ray * distance
		if distance > REACH or absf(hit.y) > HEIGHT * .5 or absf(absf(hit.x) - GAP) > WIDTH * .5:
			continue
		var n = 0 if hit.x < 0. else 1
		if _dates[n] == "":
			return ""
		var query = PhysicsRayQueryParameters3D.create(eye, rack.to_global(hit), 1)
		query.exclude = [_demo.player.get_rid()]
		if camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			_aim = rack
			return PAPERS[n]
	return ""


func _draw(parent, mesh, at):
	var part = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.visibility_range_end = 18.
	parent.add_child(part)
	return part


func _letter(parent, words, font, y, width, color):
	var line = Label3D.new()
	line.position = Vector3(0, y, .003)
	line.font = font
	line.font_size = 64
	line.outline_size = 0
	line.modulate = color
	line.double_sided = false
	line.visibility_range_end = 12.
	_typeset(line, words, width)
	parent.add_child(line)
	return line


func _typeset(line, words, width):
	var measure = line.font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 64)
	line.pixel_size = minf(width / maxf(measure.x, 1.), .00055 if width == .301 else .002)
	line.text = words


# Two shared letterpress layouts. Keep the changing issue line and price in
# real type, with mipmaps on the miniature columns to avoid shimmering in motion.
func _page(n):
	var cover = Image.create(256, 280, false, Image.FORMAT_RGB8)
	var paper = Color("eee1bf" if n == 0 else "f6d9b4")
	var ink = Color("243445" if n == 0 else "872b23")
	cover.fill(paper)
	for y in [6, 10, 100, 132, 267, 271]:
		cover.fill_rect(Rect2i(8, y, 240, 2), ink)
	cover.fill_rect(Rect2i(17, 146, 104, 94), ink)
	for column in 4:
		for row in 15:
			if column < 2 and row < 13:
				continue
			var extent = 39 if (row + column + n) % 5 == 0 else 53
			cover.fill_rect(Rect2i(16 + column * 58, 146 + row * 8, extent, 3), ink)
	cover.generate_mipmaps()
	var stock = StandardMaterial3D.new()
	stock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stock.albedo_texture = ImageTexture.create_from_image(cover)
	var quad = QuadMesh.new()
	quad.size = Vector2(WIDTH, HEIGHT)
	quad.material = stock
	return quad
