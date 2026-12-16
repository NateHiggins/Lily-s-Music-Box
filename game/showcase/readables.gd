extends Node3D
## Post-show house copies. Opening a copy borrows input without touching the
## campaign's purchases, pocket or current newspaper publication date.
const ART := "res://showcase/exhibits/"
const STRIP := "res://assets/ui/comics/strips/1929-11-09.webp"
const TITLES := ["The Loud Speaker", "Left the Light On", "Lilith, the Silk Widow", "No Charge"]
const DETAILS := ["Evening edition · April 1, 1929", "Lily’s daily strip · November 9, 1929", "No. 1 · The Alderman’s Soup", "An ashcan by Lily, drums, Harukiya · February 1929"]
const COUNTER_X := [-2.75, -1.50, -.25]
const PAPER_SIZE := [Vector2(0.42, 0.58), Vector2(0.64, 0.25), Vector2(0.33, 0.51), Vector2(0.14, 0.21)]
## Ashcan No. 1, a dropped copy: not on the counter, and nothing points at it.
## Its pages are a numbered run, page_01 (the cover) upward, so the issue
## grows from the cover alone to the drawn book without a code change.
const ASHCAN := 3
const ASHCAN_DIR := "no_charge/"
const ASHCAN_FACE := "no_charge/face.webp"
const ASHCAN_MAX_PAGES := 99
## Bar source metres (x, y, z): on the floor at the west (far) end stool,
## counter_01 (seat centre x -3.8, y -30.85), half under its seat and the
## brass foot rail (retail_bar_footrail, y -30.55, 0.38 m up). Measured from
## the composed bar.
const ASHCAN_AT := [-3.90, -30.60, -2.80]
const ASHCAN_YAW := 17.0
const ASHCAN_OPEN := 9.0
const FACE := preload("res://assets/fonts/eb_garamond/EBGaramond[wght].ttf")

var player: PlayerController
var room: Node3D
var anchors: Array[Node3D] = []
var placard: Node3D
var dropped: Node3D
var ashcan_pages := 0
var current := -1
var page_index := 0
var zoom := 1.0
var page_art: TextureRect
var _layer: CanvasLayer
var _region: Control
var _title: Label
var _folio: Label
var _tip: Label
var _previous: Button
var _next: Button
var _toolbar: HBoxContainer
var _palms := Node2D.new()
var _thumbs := Node2D.new()
var _lift := 0.
var _turn := 0.
var _turn_side := 1.
var _drag := false
var _prior_physics := false
var _prior_cursor: Input.MouseMode
var _pan := Vector2.ZERO

func setup(world: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	player = viewer
	room = world.bar_region
	for index in COUNTER_X.size():
		_place_copy(index)
	_place_placard()
	_place_ashcan()
	_build_reader()

func _place_copy(index: int) -> void:
	var cover := _texture(index, 0, true)
	var stock := Node3D.new()
	stock.name = ["EveningEdition", "DailyStrip", "HouseComic"][index]
	add_child(stock)
	stock.global_transform = room.global_transform * Transform3D(Basis.IDENTITY, GameBoot.b2g([COUNTER_X[index], -30.10, -1.71]))
	var dim: Vector2 = PAPER_SIZE[index]
	var size_y := sin(deg_to_rad(38.0)) * dim.y
	var holder := MeshInstance3D.new()
	var base := BoxMesh.new()
	base.size = Vector3(dim.x + .025, .025, dim.y * .78)
	holder.mesh = base
	holder.position.y = .0125
	holder.material_override = MatLib.get_mat("brass_dull")
	stock.add_child(holder)
	var page := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = dim
	page.mesh = sheet
	page.rotation.x = deg_to_rad(-52.0)
	page.position.y = .027 + size_y * .5
	page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = cover
	mat.metallic_specular = .08
	mat.roughness = .93
	page.material_override = mat
	stock.add_child(page)
	# Each angled rack has its own narrow reading light. Restrict the beam
	# to the paper and brass support so it never recolours the nearby bench.
	const PAPER_LAYER := 1 << 12
	page.layers |= PAPER_LAYER
	holder.layers |= PAPER_LAYER
	var booklight := SpotLight3D.new()
	booklight.light_cull_mask = PAPER_LAYER
	booklight.light_color = Color("#ffe6c8")
	booklight.light_energy = 1.2
	booklight.light_specular = .08
	booklight.spot_range = 1.6
	booklight.spot_angle = 30.0
	booklight.position = page.position + Vector3(0, .72, .50)
	stock.add_child(booklight)
	booklight.look_at(page.global_position, Vector3.UP)
	anchors.append(page)

## Counter card illustrated with the actual ink drawing from the house issue.
func _place_placard() -> void:
	placard = Node3D.new()
	placard.name = "ComicsCounterCard"
	add_child(placard)
	placard.global_transform = room.global_transform * Transform3D(Basis.IDENTITY, Vector3(.27, -1.71, 29.82))

	var board := BoxMesh.new()
	board.size = Vector3(1.12, .58, .032)
	var card := MeshInstance3D.new()
	card.mesh = board
	card.position.y = .29
	card.material_override = MatLib.get_mat("paper", Color("#f4dfaa"))
	placard.add_child(card)

	var illustration := QuadMesh.new()
	illustration.size = Vector2(.32, .43)
	var ink := StandardMaterial3D.new()
	var cover := anchors[2].get("material_override") as StandardMaterial3D
	ink.albedo_texture = cover.albedo_texture
	ink.uv1_offset = Vector3(.09, .265, 0)
	ink.uv1_scale = Vector3(.68, .53, 1)
	ink.roughness = 1.0
	var panel := MeshInstance3D.new()
	panel.mesh = illustration
	panel.material_override = ink
	panel.position = Vector3(-.36, .33, .023)
	placard.add_child(panel)

	var title := Label3D.new()
	title.text = "Comics"
	title.font = preload("res://assets/fonts/abrilfatface/AbrilFatface-Regular.ttf")
	title.font_size = 96
	title.pixel_size = .00215
	title.outline_size = 0
	title.modulate = Color("#291c2c")
	title.position = Vector3(.17, .33, .025)
	placard.add_child(title)

	# The card's reading light leaves the surrounding red wash intact.
	const SIGN_LAYER := 1 << 13
	card.layers |= SIGN_LAYER
	panel.layers |= SIGN_LAYER
	var light := SpotLight3D.new()
	light.light_cull_mask = SIGN_LAYER
	light.light_color = Color("#ffe7c8")
	light.light_energy = 1.3
	light.light_specular = 0.0
	light.spot_range = 1.5
	light.spot_angle = 45.0
	light.position = Vector3(0, .64, .80)
	placard.add_child(light)
	light.look_at(card.global_position, Vector3.UP)

## A thin folded-and-stapled manila booklet dropped under the far-end stool.
## No light, card or prompt marks it; it is found by looking down.
func _place_ashcan() -> void:
	ashcan_pages = count_ashcan_pages()
	var art: Texture2D = null
	if FileAccess.file_exists(ART + ASHCAN_FACE):
		art = _decode(ART + ASHCAN_FACE, true)
	if ashcan_pages == 0 or art == null:
		push_warning("SHOWCASE READABLES: the dropped ashcan is absent from the exhibits")
		return
	var size: Vector2 = PAPER_SIZE[ASHCAN]
	var booklet := Node3D.new()
	booklet.name = "DroppedAshcan"
	add_child(booklet)
	booklet.global_transform = room.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(ASHCAN_YAW)), GameBoot.b2g(ASHCAN_AT))
	var manila := MatLib.get_mat("paper", Color("#d8b77a"))
	# The back leaf and its inner sheets lie flat on the boards.
	var block := MeshInstance3D.new()
	var stock := BoxMesh.new()
	stock.size = Vector3(size.x, .0024, size.y)
	block.mesh = stock
	block.position = Vector3(size.x * .5, .0012, 0)
	block.material_override = manila
	booklet.add_child(block)
	# The cover leaf hinges at the stapled spine and rests a little open.
	var hinge := Node3D.new()
	hinge.position.y = .0026
	hinge.rotation.z = deg_to_rad(ASHCAN_OPEN)
	booklet.add_child(hinge)
	var leaf := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(size.x, .0007, size.y)
	leaf.mesh = board
	leaf.position = Vector3(size.x * .5, .00035, 0)
	leaf.material_override = manila
	hinge.add_child(leaf)
	var face := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = size
	face.mesh = sheet
	face.rotation.x = -PI * .5
	face.position = Vector3(size.x * .5, .00075, 0)
	var printed := StandardMaterial3D.new()
	printed.albedo_texture = art
	printed.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	printed.roughness = .93
	printed.metallic_specular = .08
	face.material_override = printed
	hinge.add_child(face)
	var masthead := Label3D.new()
	masthead.name = "Masthead"
	masthead.text = "NO CHARGE"
	var heavy := FontVariation.new()
	heavy.base_font = preload("res://assets/fonts/jost/Jost[wght].ttf")
	heavy.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	masthead.font = heavy
	masthead.font_size = 64
	masthead.pixel_size = .0003
	masthead.outline_size = 0
	masthead.modulate = Color("#16120f")
	masthead.shaded = true
	masthead.double_sided = false
	masthead.position = Vector3(0, .065, .0004)
	face.add_child(masthead)
	var wire_finish := StandardMaterial3D.new()
	wire_finish.albedo_color = Color("#8d8a84")
	wire_finish.metallic = .8
	wire_finish.roughness = .45
	for along: float in [-.05, .05]:
		var staple := MeshInstance3D.new()
		var wire := BoxMesh.new()
		wire.size = Vector3(.003, .0009, .018)
		staple.mesh = wire
		staple.position = Vector3(.004, .0012, along)
		staple.material_override = wire_finish
		hinge.add_child(staple)
	dropped = face

func _aim_index() -> int:
	if not is_instance_valid(player) or not is_instance_valid(player.camera):
		return -1
	var eye := player.camera.global_position
	var ray := -player.camera.global_basis.z
	var nearest := 2.4
	var picked := -1
	var targets: Array[Node3D] = []
	targets.assign(anchors)
	if is_instance_valid(dropped):
		targets.append(dropped)
	for i in targets.size():
		var page := targets[i]
		var local_eye := page.to_local(eye)
		var heading := page.global_basis.inverse() * ray
		if heading.z >= -0.001 or local_eye.z <= 0.0:
			continue
		var distance := -local_eye.z / heading.z
		var hit := local_eye + heading * distance
		# The dropped copy is small and low: a tighter margin, and only when
		# the stool or the rail is not in the way of the look.
		var margin := Vector2(0.05, 0.05) if i == ASHCAN else Vector2(0.10, 0.10)
		var half_extent: Vector2 = PAPER_SIZE[i] * 0.5 + margin
		if distance < nearest and absf(hit.x) <= half_extent.x and absf(hit.y) <= half_extent.y:
			if i == ASHCAN and not _clear_sight(eye, page.global_transform * hit):
				continue
			picked = i
			nearest = distance
	return picked

func _clear_sight(eye: Vector3, target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(eye, target)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit.position as Vector3).distance_to(target) < .04

func aim_target() -> String:
	var index := _aim_index()
	if index == ASHCAN:
		return "Pick up " + str(TITLES[index])
	return "Read " + str(TITLES[index]) if index >= 0 else ""

func interact() -> void:
	var index := _aim_index()
	if index < 0 or is_open():
		return
	current = index
	_prior_physics = player.is_physics_processing()
	_prior_cursor = Input.mouse_mode
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_lift = 0.
	_turn = 0.
	_layer.show()
	set_process(true)
	_title.text = "%s   /   %s" % [TITLES[index], DETAILS[index]]
	refresh_input_hint(get_parent().get("pad_mode") == true)
	zoom = 1.0
	_show_page(0)

func refresh_input_hint(pad: bool) -> void:
	var pages := "D-pad   Turn page   ·   " if pad else "← →   Turn page   ·   "
	if page_count() == 1:
		pages = ""
	_tip.text = (
		pages
		+ (
			"LB / RB   Zoom   ·   Left stick   Move page   ·   B   Close"
			if pad
			else "Wheel   Zoom   ·   Drag   Move page   ·   Esc   Close"
		)
	)

func is_open() -> bool:
	return current >= 0

func page_count() -> int:
	return [2, 1, 9, ashcan_pages][current] if is_open() else 0

func _texture(index: int, number: int, small := false) -> Texture2D:
	if index == 1:
		return load(STRIP) as Texture2D
	var path := ART + ("speaker/%s.webp" % ["front" if number == 0 else "back"] if index == 0 else "lilith_01/page_%02d.jpg" % (number + 1))
	if index == ASHCAN:
		path = _ashcan_page(number)
	return _decode(path, small)

static func _ashcan_page(number: int) -> String:
	return ART + ASHCAN_DIR + "page_%02d.webp" % (number + 1)

## Pages present in the ashcan's folder, counted from page_01 until the first gap.
static func count_ashcan_pages() -> int:
	var pages := 0
	while pages < ASHCAN_MAX_PAGES and FileAccess.file_exists(_ashcan_page(pages)):
		pages += 1
	return pages

func _decode(path: String, small: bool) -> Texture2D:
	if not FileAccess.file_exists(path):
		push_error("Missing showcase publication page: " + path)
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	var im := Image.new()
	var err := im.load_webp_from_buffer(bytes) if path.ends_with(".webp") else im.load_jpg_from_buffer(bytes)
	if err != OK:
		push_error("Publication page decode failed: " + path)
		return null
	if small:
		im.resize(768, roundi(768.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
		im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _build_reader() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 180
	add_child(_layer)
	var ground := ColorRect.new()
	ground.color = Color("#18161a")
	_layer.add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.add_child(_palms)
	var margin := MarginContainer.new()
	ground.add_child(margin)
	ground.add_child(_thumbs)
	_palms.draw.connect(_draw_grip.bind(_palms, false))
	_thumbs.draw.connect(_draw_grip.bind(_thumbs, true))
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_override("font", FACE)
	_title.add_theme_font_size_override("font_size", 23)
	header.add_child(_title)
	_folio = Label.new()
	header.add_child(_folio)
	_region = Control.new()
	_region.clip_contents = true
	_region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rail := MarginContainer.new()
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(rail)
	rail.add_child(_region)
	var fit_grip := func():
		var room := roundi(ground.size.y * .092)
		for edge in ["margin_left", "margin_right"]:
			rail.add_theme_constant_override(edge, room)
	ground.resized.connect(fit_grip)
	fit_grip.call()
	page_art = TextureRect.new()
	page_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page_art.stretch_mode = TextureRect.STRETCH_SCALE
	page_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region.add_child(page_art)
	_region.resized.connect(_layout_page)
	_toolbar = HBoxContainer.new()
	_toolbar.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_toolbar)
	_previous = _button("‹  Previous", func(): _show_page(page_index - 1))
	_next = _button("Next  ›", func(): _show_page(page_index + 1))
	_button("−", func(): _set_zoom(zoom / 1.45, _region.size / 2))
	_button("+", func(): _set_zoom(zoom * 1.45, _region.size / 2))
	_button("Fit", func(): _set_zoom(1.0, _region.size / 2))
	_button("Close", _close)
	_tip = Label.new()
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.text = "← →   Turn page   ·   Wheel   Zoom   ·   Drag   Move page   ·   Esc   Close"
	_tip.add_theme_font_size_override("font_size", 13)
	column.add_child(_tip)
	_layer.hide()
	set_process(false)


func _process(delta: float) -> void:
	if not is_open():
		return
	if _lift < 1. or _turn > 0.:
		_lift = minf(1., _lift + delta * 3.8)
		_turn = maxf(0., _turn - delta * 3.3)
		_refresh_grip()
	if zoom <= 1.0:
		return
	var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if axis.length_squared() > .01:
		_pan -= axis * delta * 440.0
		_layout_page()

func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(40, 33)
	_toolbar.add_child(button)
	button.pressed.connect(action)
	return button

func _show_page(number: int) -> void:
	if number < 0 or number >= page_count():
		return
	if page_art.texture and number != page_index:
		_turn_side = signf(number - page_index)
		_turn = 1.
	page_index = number
	page_art.texture = _texture(current, page_index)
	_previous.disabled = page_index == 0
	_next.disabled = page_index + 1 == page_count()
	var side := "%d / %d" % [page_index + 1, page_count()]
	if current == 0:
		side = "Front" if page_index == 0 else "Reverse"
	elif current == ASHCAN and page_index == 0:
		side = "Cover"
	_folio.text = side if page_art.texture != null else "Page unavailable"
	_pan = Vector2.ZERO
	_layout_page()
	if zoom > 1.0:
		_pan.y = maxf(0.0, (page_art.size.y - _region.size.y) / 2)
		_layout_page()

func _layout_page() -> void:
	if not is_instance_valid(page_art) or page_art.texture == null or not is_open():
		return
	var source := page_art.texture.get_size()
	var fit := minf(_region.size.x / source.x, _region.size.y / source.y)
	page_art.size = source * fit * zoom
	var limit := ((_region.size - page_art.size) * -0.5).max(Vector2.ZERO)
	_pan = _pan.clamp(-limit, limit)
	page_art.position = (_region.size - page_art.size) * 0.5 + _pan
	_refresh_grip()

func _set_zoom(wanted: float, focus: Vector2) -> void:
	if page_art.texture == null:
		return
	var before := zoom
	zoom = clampf(wanted, 1.0, 10.0)
	var offset := focus - _region.size * .5
	_pan = offset + (_pan - offset) * (zoom / before)
	_layout_page()

func handle_overlay_input(event: InputEvent) -> bool:
	if not is_open():
		return false
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_B, JOY_BUTTON_X: _close()
			JOY_BUTTON_DPAD_LEFT: _show_page(page_index - 1)
			JOY_BUTTON_DPAD_RIGHT: _show_page(page_index + 1)
			JOY_BUTTON_LEFT_SHOULDER: _set_zoom(zoom / 1.45, _region.size / 2)
			JOY_BUTTON_RIGHT_SHOULDER: _set_zoom(zoom * 1.45, _region.size / 2)
			JOY_BUTTON_Y: _set_zoom(1.0, _region.size / 2)
			_: return false
		return true
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_E: _close()
			KEY_RIGHT, KEY_PAGEDOWN: _show_page(page_index + 1)
			KEY_LEFT, KEY_PAGEUP: _show_page(page_index - 1)
			KEY_HOME: _show_page(0)
			KEY_END: _show_page(page_count() - 1)
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: _set_zoom(zoom * 1.45, _region.size / 2)
			KEY_MINUS, KEY_KP_SUBTRACT: _set_zoom(zoom / 1.45, _region.size / 2)
			KEY_UP: _pan.y += 82; _layout_page()
			KEY_DOWN: _pan.y -= 82; _layout_page()
			_: return false
		return true
	if event is InputEventMouseButton:
		var local: Vector2 = _region.get_global_transform_with_canvas().affine_inverse() * event.position
		if not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _drag:
			_drag = false
			return true
		if not Rect2(Vector2.ZERO, _region.size).has_point(local):
			return false
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_set_zoom(zoom * 1.25, local)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_set_zoom(zoom / 1.25, local)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
		return true
	if event is InputEventMouseMotion and _drag:
		_pan += event.relative
		_layout_page()
		return true
	return false

func _close() -> void:
	set_process(false)
	if not is_open():
		return
	current = -1
	_drag = false
	_layer.hide()
	page_art.texture = null
	if is_instance_valid(player):
		player.set_physics_process(_prior_physics)
	Input.mouse_mode = _prior_cursor

func _exit_tree() -> void:
	if is_open() and is_instance_valid(_layer):
		_close()


# Put the paper between two ink passes. The fingers sit behind the leaf,
# leaving only the tips of the thumbs inside the printed margin.
const GLOVE_IVORY := Color("#f4efe6")
const GLOVE_INK := Color("#0b0b0e")


func _refresh_grip() -> void:
	_palms.queue_redraw()
	_thumbs.queue_redraw()


func _draw_grip(ink: Node2D, front: bool) -> void:
	if not is_open() or not page_art.texture: return
	var paper := page_art.get_global_rect().intersection(_region.get_global_rect())
	if not paper.has_area(): return
	var screen := _region.get_viewport_rect().size
	var unit := screen.y / 720.
	for side: float in [-1., 1.]:
		var edge := paper.position.x if side < 0. else paper.end.x
		var turn := sin(_turn * PI) if side == _turn_side else 0.
		var lift := 1. - smoothstep(0., 1., _lift)
		var hold := Vector2(edge, paper.position.y + paper.size.y * (.71 + .024 * side))
		hold.y += unit * (52. * lift - 38. * turn)
		hold.x += side * unit * (14. * lift + 5. * turn)
		ink.draw_set_transform(hold, 0., Vector2(-side, 1.) * unit)
		if front:
			var thumb := Vector2(-3. - 9. * turn - 12. * lift, -16. - 7. * turn)
			_stroke(ink, Vector2(-21, 9), thumb, 12., GLOVE_INK)
			_stroke(ink, Vector2(-21, 9), thumb, 9., GLOVE_IVORY)
			ink.draw_arc(Vector2(-14, 3), 6., 3.6, 5.1, 12, GLOVE_INK, 1.6, true)
			continue
		var sleeve := Curve2D.new()
		sleeve.add_point(Vector2(-29, 32), Vector2.ZERO, Vector2(-35, 90))
		sleeve.add_point(Vector2(-125, 420), Vector2(65, -225))
		ink.draw_polyline(sleeve.get_baked_points(), GLOVE_INK, 30., true)
		for outline: bool in [true, false]:
			var tone := GLOVE_INK if outline else GLOVE_IVORY
			var extra := 3. if outline else 0.
			for finger in 3:
				var y := -21. + finger * 15.
				_stroke(ink, Vector2(-22, y + 6.), Vector2(17, y - 5.), 9. + extra, tone)
			_stroke(ink, Vector2(-18, -8), Vector2(-22, 13), 20. + extra, tone)
		_stroke(ink, Vector2(-46, 22), Vector2(-9, 36), 11., GLOVE_INK)
		_stroke(ink, Vector2(-46, 22), Vector2(-9, 36), 8., GLOVE_IVORY)
		for n in 2:
			ink.draw_arc(Vector2(-29, -11 + 15 * n), 9., 3.9, 5.4, 12, GLOVE_INK, 2., true)


func _stroke(ink: Node2D, start: Vector2, end: Vector2, radius: float, color: Color) -> void:
	ink.draw_line(start, end, color, radius * 2., true)
	ink.draw_circle(start, radius, color, true, -1., true)
	ink.draw_circle(end, radius, color, true, -1., true)
