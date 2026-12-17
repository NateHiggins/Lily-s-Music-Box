extends Control
## The park book belongs to PauseCard. Its pages are also printed into the
## Windows guide, so a control change has a single short explanation.
const Art = preload("res://showcase/v4/park_signs.gd")
const FACE = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const MAP = "res://showcase/v4/park_rides.json"
const PAPER = Color("fff0cc")
const INK = Color("211c37")
const JADE = Color("076456")
const RED = Color("9b352e")
const GOLD = Color("ffc65d")
const TABS = ["Start", "Games", "Town", "Club", "Home", "Prizes"]
const SIZE = Vector2(744, 556)
const PER_TAB = 6
var pages = []
var page = 0
var button
var direct = false
var panel
var pad = false
var bookmark = ""


func mount(card):
	panel = card
	button = card._button(card.stack, "How to play", browse)
	card.stack.move_child(button, card.settings_button.get_index())
	button.visible = card.settings_button.visible
	card.settings_button.visibility_changed.connect(_follow_settings)
	hide()
	card.veil.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pages = JSON.parse_string(FileAccess.get_file_as_string(MAP))
	resized.connect(queue_redraw)


func _follow_settings():
	button.visible = panel.settings_button.visible


func browse(shortcut = false):
	# Follow the solo route once per stage. Keep the reader's own page
	# between visits until the next stage starts.
	var world = get_tree().current_scene
	var title = "Welcome"
	if world and world.get("table") and world.table.mode == world.table.SOLO and not world.roof_active:
		title = "Story walk" if world.table.state.chapter < 8 else "When you get back"
	if bookmark != title:
		bookmark = title
		for i in pages.size():
			if pages[i][0] == title:
				page = i
				break
	direct = shortcut
	pad = preload("res://showcase/input_device.gd").pick("k","p") == "p"
	panel.stack.hide()
	show()
	queue_redraw()


func close():
	hide()
	panel.stack.show()
	if direct:
		panel.dismiss()
	else:
		button.grab_focus()


func _zoom():
	return minf(1.75, minf(size.x / SIZE.x, size.y / SIZE.y))


func _input(event):
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	var jump = 0
	if event is InputEventMouseButton:
		pad = false
		var pos = (event.position - size * .5) / _zoom() + SIZE * .5
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			jump = -1
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			jump = 1
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if Rect2(32,75,680,40).has_point(pos):
				page = floori((pos.x-32.)/(680. / TABS.size())) * PER_TAB
			elif Rect2(32,491,680,52).has_point(pos):
				if pos.x < 243.:
					jump = -1
				elif pos.x > 501.:
					jump = 1
				else:
					close()
	elif event is InputEventKey or event is InputEventJoypadButton:
		pad = event is InputEventJoypadButton
		var key = 0 if pad else (event.keycode if event.keycode else event.physical_keycode)
		var joy = event.button_index if pad else -1
		if key == KEY_F11:
			return
		if key in [KEY_ESCAPE, KEY_SLASH] or joy in [JOY_BUTTON_B, JOY_BUTTON_START]:
			close()
		elif key in [KEY_LEFT, KEY_PAGEUP] or joy == JOY_BUTTON_DPAD_LEFT:
			jump = -1
		elif key in [KEY_RIGHT, KEY_PAGEDOWN, KEY_ENTER] or joy in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]:
			jump = 1
		elif key == KEY_UP or joy in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_LEFT_SHOULDER]:
			jump = -PER_TAB
		elif key == KEY_DOWN or joy in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_RIGHT_SHOULDER]:
			jump = PER_TAB
		elif key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]:
			page = (key - KEY_1) * PER_TAB
	else:
		return
	page = posmod(page + jump, pages.size())
	get_viewport().set_input_as_handled()
	queue_redraw()


func _label(x, y, words, color, px, span, centered = false, display = false):
	var font = FACE if display else ThemeDB.fallback_font
	var w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var fit = mini(px, floori(px * span / maxf(1., w)))
	var align = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(x,y), words, align, span + 1., fit, color)


func _draw():
	var zoom = _zoom()
	draw_set_transform((size - SIZE * zoom) * .5, 0., Vector2.ONE * zoom)
	draw_rect(Rect2(13,13,724,538),Color("0d0a1e"))
	draw_rect(Rect2(9,7,726,540),PAPER)
	draw_rect(Rect2(16,14,712,526),INK,false,2.)
	draw_rect(Rect2(21,19,702,516),INK,false,1.)
	var leaf = pages[page]
	draw_rect(Rect2(32,29,680,44),INK)
	_label(42,58,"ORISON",GOLD,17,90,true,true)
	_label(135,59,leaf[0],PAPER,25,474,true,true)
	_label(612,58,"%d / %d" % [page+1, pages.size()],GOLD,18,91,true)
	for i in TABS.size():
		var x = 32 + i*(680. / TABS.size())
		var active = floori(float(page) / PER_TAB) == i
		draw_rect(Rect2(x,78,680. / TABS.size(),34),JADE if active else Color("f5d691"))
		var prefix = "" if pad else str(i+1) + "   "
		_label(x+2,101,prefix + TABS[i],PAPER if active else INK,17,680. / TABS.size() - 5.,true)
	for i in 4:
		var row = leaf[i+1]
		var y = 120 + i * 92
		if i:
			draw_dashed_line(Vector2(44,y),Vector2(698,y),Color("b98953"),1.,5.)
		Art.new(self,Vector2(87,y+46),35.).paint(row[0])
		_label(146,y+27,row[1],RED,21,543,false,true)
		_label(146,y+52,row[2],INK,20,543)
		_label(146,y+76,row[3],INK,20,543)
	draw_rect(Rect2(32,493,680,34),INK)
	_label(33,517,"←   Back",GOLD,18,204,true)
	_label(231,517,"B   Close" if pad else "Esc   Close",PAPER,18,280,true)
	_label(510,517,"Next   →",GOLD,18,197,true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
