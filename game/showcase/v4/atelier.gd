extends Control
## Flip through the whole casting book, including locked silhouettes.
const Device = preload("res://showcase/input_device.gd")
const PAD_ACTION = {
	JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
	JOY_BUTTON_LEFT_SHOULDER: KEY_Q, JOY_BUTTON_RIGHT_SHOULDER: KEY_E,
	JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE,
}
const Closet = preload("res://showcase/v4/closet.gd")
const Avatar = preload("res://showcase/v4/neighbour.gd")
const ROWS = ["Company", "Form", "Height", "Build", "Costume", "Detail", "Gender"]
var demo
var book
var view = SubViewport.new()
var camera = Camera3D.new()
var doll
var look = []
var identity = 0
var row = 1
var spin = 0.
var elapsed = 0.
var notice = ""
var factor = 1.
var last_mouse


func mount(world, profile):
	demo = world
	book = profile
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.size = Vector2i(512, 640)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.55
	camera.position = Vector3(0, 1.11, 4)
	camera.current = true
	var sun = DirectionalLight3D.new()
	view.add_child(sun)
	sun.rotation_degrees = Vector3(-35, -26, 0)
	hide()


func open():
	# Roof readiness clears permanently after landing.
	if visible or get_tree().paused or demo._closing:
		return
	if not demo.ready_for_input and not is_instance_valid(demo.street_scene):
		return
	if demo.street_scene and demo.street_scene.house.reel.visible:
		return
	last_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	look = book.outfit.duplicate()
	if look.is_empty():
		var role = demo.table.seat
		look = [role, 4, 2, role, 0]
	identity = book.gender
	row = 1
	spin = 0.
	notice = ""
	demo.table.held = false
	show()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	fit()


func close():
	hide()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if doll:
		doll.queue_free()
		doll = null
	Input.mouse_mode = last_mouse
	get_tree().paused = false


func fit():
	if doll:
		view.remove_child(doll)
		doll.queue_free()
	doll = Avatar.new()
	view.add_child(doll)
	doll.fit(demo.orchestra, 0, look)
	doll.visible = true
	camera.size = maxf(2.35, doll.troupe.scale.y * 1.64)
	camera.position.y = camera.size * .45


func change(dir):
	notice = ""
	if row == 0:
		var group = posmod(Closet.FORMS[look[0]][2] + dir, Closet.GROUP.size())
		for i in Closet.FORMS.size():
			if Closet.FORMS[i][2] == group:
				look[0] = i
				break
	elif row == 6:
		identity = posmod(identity + dir, Closet.GENDER.size())
		return
	else:
		var i = row - 1
		look[i] = posmod(look[i] + dir, Closet.OPTIONS[i].size())
	fit()


func wear():
	if not book.owns(look[0]):
		notice = "Preview only   •   " + Closet.NEED[Closet.FORMS[look[0]][3]]
	elif book.apply(look, identity):
		close()
	else:
		notice = "Could not save outfit"


func _input(e):
	if not visible:
		return
	get_viewport().set_input_as_handled()
	Device.observe(e)
	var k = 0
	if e is InputEventKey and e.pressed:
		k = e.keycode if e.keycode else e.physical_keycode
	elif e is InputEventJoypadButton and e.pressed:
		k = PAD_ACTION.get(e.button_index, 0)
	if k:
		match k:
			KEY_ESCAPE, KEY_F5:
				close()
			KEY_ENTER, KEY_KP_ENTER:
				wear()
			KEY_UP, KEY_W:
				row = posmod(row - 1, ROWS.size())
			KEY_DOWN, KEY_S:
				row = posmod(row + 1, ROWS.size())
			KEY_LEFT, KEY_A:
				change(-1)
			KEY_RIGHT, KEY_D:
				change(1)
			KEY_Q:
				spin -= .4
			KEY_E:
				spin += .4
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		spin += e.relative.x * .012
	if e is InputEventMouseButton and e.pressed:
		var at = (e.position - size * .5) / factor
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			change(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if Rect2(0, -170, 376, 308).has_point(at):
				row = int((at.y + 170) / 44.)
				change(-1 if at.x < 187 else 1)
			elif Rect2(12, 185, 345, 51).has_point(at):
				wear()
			elif Rect2(343, -272, 54, 56).has_point(at):
				close()


func _process(dt):
	if not visible or not doll:
		return
	elapsed += dt
	doll.follow(
		dt,
		["roof", Vector3.ZERO, PI + spin + .18 * sin(elapsed), fmod(elapsed, 5.) < 1., false, 0],
		false,
		-1.
	)
	queue_redraw()


func _draw():
	if not visible:
		return
	var c = demo.bill
	factor = minf(size.x / 855., size.y / 610.)
	draw_rect(Rect2(Vector2.ZERO, size), Color("0e081adf"))
	draw_set_transform(size * .5, 0., Vector2.ONE * factor)
	var form = Closet.FORMS[look[0]]
	var open_form = book.owns(look[0])
	draw_rect(Rect2(-401, -280, 802, 560), Color("171322"))
	draw_rect(Rect2(-394, -273, 788, 546), Color("af8754"), false, 2.)
	draw_rect(Rect2(-390, -269, 780, 538), Color("704c3a"), false, 1.)
	draw_string(
		c.FONT,
		Vector2(-340, -220),
		"THE  ORISON    /    CASTING  ROOM",
		HORIZONTAL_ALIGNMENT_CENTER,
		680,
		25,
		c.CREAM
	)
	label_at(367, -237, "×", 25, c.CREAM, 46)
	var at = Vector2(-190, -8)
	draw_circle(at, 175, Color("ad6b52"))
	for i in 32:
		var u = i * TAU / 32.
		draw_colored_polygon(
			PackedVector2Array(
				[
					at,
					at + Vector2.RIGHT.rotated(u) * 175,
					at + Vector2.RIGHT.rotated(u + .094) * 175
				]
			),
			Color("cd9067")
		)
	draw_arc(at, 176, 0, TAU, 128, Color("bc915c"), 2., true)
	draw_ellipse_shadow(at + Vector2(0, 171))
	draw_texture_rect(view.get_texture(), Rect2(-358, -213, 336, 420), false)
	label_at(-190, 206, form[1], 23, c.CREAM, 356)
	label_at(-190, 237, Device.pick("Turn   ·   Drag or Q / E", "Turn   ·   LB / RB"), 15, c.JADE, 356)
	var options = [
		Closet.GROUP[form[2]],
		form[1],
		Closet.HEIGHT[look[1]],
		Closet.BUILD[look[2]],
		Closet.CUT[look[3]],
		Closet.TRIM[look[4]],
		Closet.GENDER[identity]
	]
	var have = 0
	for i in Closet.FORMS.size():
		if book.owns(i):
			have += 1
	label_at(
		186, -180, "%02d / %02d   •   COLLECTED" % [have, Closet.FORMS.size()], 15, c.JADE, 370
	)
	for i in ROWS.size():
		var y = -148 + i * 44
		if i == row:
			draw_rect(Rect2(7, y - 19, 356, 38), Color("42304c"))
		label_at(70, y + 6, ROWS[i], 16, c.JADE if i == row else Color("d7baa3"), 122)
		label_at(
			242,
			y + 6,
			"‹    " + options[i] + "    ›",
			18,
			c.CREAM if i != 1 or open_form else c.CORAL,
			229
		)
	label_at(
		185,
		166,
		(
			notice
			if notice
			else ("Gender is private" if open_form else "Unlock   •   " + Closet.NEED[form[3]])
		),
		16,
		c.JADE if open_form else c.CORAL,
		362
	)
	draw_rect(Rect2(12, 185, 345, 46), c.JADE if open_form else Color("453340"))
	label_at(
		185,
		215,
		Device.pick("Enter   Wear this look", "A   Wear this look") if open_form else "Preview only",
		19,
		c.INK if open_form else c.CREAM,
		337
	)
	label_at(185, 254, Device.pick("↑ ↓   Row   •   ← →   Change   •   Esc   Cancel", "↑ ↓   Row   •   ← →   Change   •   B   Cancel"), 15, c.CREAM, 355)
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)


func label_at(x, y, words, px, colour, width):
	draw_string(
		ThemeDB.fallback_font,
		Vector2(x - width * .5, y),
		words,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		px,
		colour
	)


func draw_ellipse_shadow(at):
	var pts = PackedVector2Array()
	for i in 40:
		var t = i * TAU / 40.
		pts.append(at + Vector2(cos(t) * 91, sin(t) * 12))
	draw_colored_polygon(pts, Color("090515"))
