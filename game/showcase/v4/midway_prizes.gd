extends Control
## The booth sells toys. The same card in your pocket can only use prizes.
const Bank = preload("res://showcase/v4/ticket_book.gd")
const Booth = preload("res://showcase/v4/prize_booth.gd")
const Shelf = preload("res://showcase/v4/prize_display.gd")
const Fireworks = preload("res://showcase/v4/prize_fireworks.gd")
const Device = preload("res://showcase/input_device.gd")
const Sign = preload("res://showcase/v4/park_signs.gd")
const Face = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const CREAM = Color("fff1cd")
const INK = Color("21162f")
const SEA = Color("086456")
const RED = Color("97332a")
const GOLD = Color("ffca62")
const BOOK_SIZE = Vector2(702, 484)
const PINS = preload("res://showcase/v4/card_album.gd").PINS
var local_mask = 0
var wall_state = -1
var bank = Bank.new()
var city
var card
var button
var shelf
var card_frame
var booth
var notice
var left = 0.
var tab = 0
var picked = 0
var buying = false
var direct = false
var note = ""
var pad = false
var recipient = ""
var aimed
var observed = -1
var open_air = false


func mount(demo, pause_card):
	city = demo
	card = pause_card
	bank.restore(city.book.file.get_basename() + "_tickets.cfg")
	button = card._button(card.stack, "My prizes", browse)
	card.stack.move_child(button, card.settings_button.get_index())
	card.settings_button.visibility_changed.connect(sync_button)
	hide()
	card.veil.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	var hud = CanvasLayer.new()
	hud.layer = 217
	city.add_child(hud)
	notice = Label.new()
	notice.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	notice.offset_top = 18
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_color", CREAM)
	notice.add_theme_font_size_override("font_size", 19)
	var style = StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20.
	style.content_margin_right = 20.
	style.content_margin_top = 9.
	style.content_margin_bottom = 9.
	notice.add_theme_stylebox_override("normal", style)
	notice.hide()


func sync_button():
	button.visible = card.settings_button.visible


func _notify(words, lower = false):
	notice.text = words
	notice.reset_size()
	var space = get_viewport_rect().size - notice.size
	# The bill yields to the live glass. Use that space so a receipt
	# doesn't fall across the cabinet's score or the revealed print.
	var top = 18.
	if city.stand.dedicated:
		top = 70. if not city.stand.jam.watching_cabinet() else 6.
	notice.position = Vector2(space.x * .5, space.y - 18. if lower else top)
	notice.show()
	left = 4.


func _ticket_balance() -> int:
	return bank.balance


func earn(machine: String, amount: int):
	var before = bank.balance
	if bank.win(machine, amount):
		var count = bank.balance - before
		var reward = "+1 ticket" if count == 1 else "+%d tickets" % count
		_notify("%s    •    %s    •    %d in all" % [machine, reward, bank.balance],
			machine == "Hushbreakers")
		_chime(mini(count - 1, 3))
	elif before >= Bank.LIMIT:
		_notify("Ticket book full. Pick a prize!")
	else:
		_notify("Could not save tickets.")


func _chime(pitch):
	var bell = city.bells[pitch]
	bell.global_position = city.player.camera.global_position
	bell.play()


func tick(delta):
	if not is_inside_tree():
		return
	if left > 0.:
		left -= delta
		if left <= 0.:
			notice.hide()
	var jam = city.stand.jam
	if city.stand.dedicated and not jam.sky_prize.is_empty():
		var event = jam.sky_prize
		jam.sky_prize = PackedByteArray()
		if outdoor() and not jam.muted.has(event.decode_u32(0)):
			Fireworks.new().watch(city, event, jam.age - jam.sky_received)
	if city.stand.dedicated and not jam.award_tickets.is_valid():
		jam.award_tickets = earn
	var venue = city.skywatch._venue_for(city)
	if is_instance_valid(venue) and is_instance_valid(venue.post):
		var hall = venue.post.resident_hall
		if is_instance_valid(hall) and not is_instance_valid(hall.prize_booth):
			booth = Booth.new()
			booth.setup(hall, self)
			hall.prize_booth = booth
			hall.counter.ticket_balance = _ticket_balance
			hall.counter.bonus = preload("res://showcase/v4/ticket_sides.gd").new()
			hall.counter.add_child(hall.counter.bonus)
			hall.counter.bonus.started.connect(notice.hide)
			if not hall.counter.tickets_won.is_connected(earn):
				hall.counter.tickets_won.connect(earn)
	if is_instance_valid(city.street_scene) and is_instance_valid(city.street_scene.house):
		if not is_instance_valid(shelf) or shelf.get_parent() != city.street_scene.house:
			if is_instance_valid(shelf):
				shelf.queue_free()
			shelf = Shelf.new()
			shelf.setup(city)
			wall_state = -1
			observed = -1
		_update_wall(jam)
		var identity = jam.layout_identity() if city.stand.dedicated and jam.cards_ready else -1
		var shown = 0
		if identity >= 0:
			shown = jam.card_view if identity else jam.card_display
		if shown and not is_instance_valid(card_frame):
			card_frame = preload("res://showcase/v4/card_frame.gd").new()
			city.street_scene.house.add_child(card_frame)
		if is_instance_valid(card_frame):
			card_frame.hang(shown)


func _update_wall(jam):
	if observed != bank.revision:
		local_mask = 0
		for id in bank.room():
			local_mask |= 1 << Shelf.IDS.find(id)
		observed = bank.revision
	var mask = local_mask
	var pins = 0
	shelf.visiting = false
	if city.stand.dedicated:
		jam.displayed_toys = local_mask
		if jam.layout_identity() >= 0:
			shelf.visiting = jam.layout_identity() > 0
			var live = jam.gallery_visit == jam.visit_key() and jam.age - jam.gallery_at < 1.5
			if live:
				pins = jam.room_pins
			if shelf.visiting:
				mask = jam.borrowed_toys if live else 0
	var state = mask | (pins << 12)
	if state != wall_state:
		wall_state = state
		var toys = []
		for slot in Shelf.IDS.size():
			if mask & (1 << slot):
				toys.append(Shelf.IDS[slot])
		shelf.set_owned(toys, pins)
	if city.stand.dedicated and jam.ring_event:
		var slot = jam.ring_event - 1
		jam.ring_event = 0
		if jam.visit_key() and jam.visit_key() == jam.gallery_visit and mask & (1 << slot):
			var id = Shelf.IDS[slot]
			shelf.pulse(id)
			_chime(slot % 4)
			_notify("♪   " + Bank.LIST[id][0] + "   ♪")


func admire(id):
	if shelf.visiting and city.stand.dedicated:
		city.stand.jam.admire(Shelf.IDS.find(id))


func show_pin(index):
	if index >= 0 and index < PINS.size() and shelf.honors & (1 << index):
		shelf.pulse("pin" + str(index))
		_chime(index % 4)
		_notify(PINS[index][0] + "   •   " + PINS[index][1])


func find_friend():
	recipient = ""
	aimed = null
	var errands = city.errands
	if not is_instance_valid(errands) or errands.location not in [0,1,2,3,4]:
		return
	var toon = city.gloves.aimed_neighbour()
	if is_instance_valid(toon) and toon.is_visible_in_tree():
		aimed = toon
		var seat = toon.get_meta("seat")
		recipient = city.orchestra.neighbours.sound.rows[seat].name
	elif (errands.location != 4 and not errands.nearby.is_empty()
			and is_instance_valid(errands.nearby_actor)
			and errands.nearby_actor.is_visible_in_tree()):
		recipient = errands.nearby
		aimed = errands.nearby_actor


func outdoor():
	if city.district() == "roof":
		return not city._scoping and not city._touring and not city._roof_panel.visible
	return (city.district() == "street" and not city.street_scene.subway.inside
		and city.street_scene.phase == city.street_scene.Phase.WALK)


func browse(at_desk = false, shortcut = false):
	if city.bill.menu or city.negative.visible:
		return
	if at_desk and (not is_instance_valid(booth) or city.district() != "arcade"
			or not booth.focused(city.player)):
		return
	pad = Device.is_pad()
	buying = at_desk
	direct = shortcut or at_desk
	if direct:
		if card.visible:
			return
		city.show_pause_menu()
	open_air = outdoor()
	find_friend()
	note = ""
	card.stack.hide()
	notice.hide()
	show()
	queue_redraw()


func close(resume = false):
	hide()
	card.stack.show()
	if direct or resume:
		card.dismiss()
	else:
		button.grab_focus()


func item():
	return Bank.STALLS[tab][picked]


func _can_trade():
	return (buying and is_instance_valid(booth) and city.district() == "arcade"
		and booth.focused(city.player))


func _hint(id):
	if buying:
		if bank.is_toy(id):
			return "You own this." if bank.stock.has(id) else "Put it on your shelf in 4B."
		return "Give one to a friend in town." if tab == 2 else "Try it outside after dark."
	if not bank.stock.has(id):
		return "Get it at the arcade by the photos."
	if bank.is_toy(id):
		return "Put it back on the shelf." if id in bank.hidden else "On your shelf in 4B."
	if tab == 2:
		return "Give to " + recipient if recipient else "Look at a friend first."
	return "Light up the sky!" if open_air else "Go out on the roof or street."


func _action(id):
	if buying:
		return _offer(id)
	if not bank.stock.has(id):
		return "Find PRIZES"
	if bank.is_toy(id):
		return "Show" if id in bank.hidden else "Pack"
	if tab == 2:
		return "Give" if recipient else "Find a pal"
	return "Light" if open_air else "Go outside"


func _offer(id):
	if Bank.LIST.has(id):
		if bank.is_toy(id) and bank.stock.has(id):
			return "Yours"
		if bank.balance < Bank.LIST[id][1]:
			return "Need %d more" % (Bank.LIST[id][1] - bank.balance)
		if bank.stock.get(id, 0) >= Bank.MAX_COUNT:
			return "Bag full"
		return "Buy"
	return ""


func activate():
	var id = item()
	var action = _action(id)
	var title = Bank.LIST[id][0]
	if action == "Buy" and _can_trade():
		if not bank.buy(id):
			note = "Could not save. Try again."
		elif bank.is_toy(id):
			note = "Now in 4B!"
		else:
			note = "Got one! Open My prizes to use it."
	elif action in ["Pack","Show"]:
		if bank.use(id):
			note = "Back in 4B!" if action == "Show" else "Packed up."
		else:
			note = "Could not save."
	elif action == "Light" and outdoor():
		if bank.use(id):
			close(true)
			Fireworks.new().launch(city, id)
		else:
			note = "Could not save."
	elif action == "Give":
		var original = aimed
		find_friend()
		if is_instance_valid(aimed) and aimed == original and bank.use(id, recipient):
			close(true)
			_give(id)
			var prize = bank.last_thanks
			if prize:
				var where = " in 4B!" if bank.is_toy(prize) else " in My prizes!"
				_notify(recipient + "   ♥   Your friends left a " + Bank.LIST[prize][0] + where)
			else:
				_notify(title + "   →   " + recipient + "   ♥")
		else:
			note = "Try again by your friend."
	else:
		note = _hint(id)
	queue_redraw()


func _give(id):
	var camera = city.player.camera
	var start = camera.to_global(Vector3(.28,-.37,-.6))
	# Cartoon marks are already at face height. Human roots are at their feet.
	var end = aimed.global_position
	if aimed == city.errands.nearby_actor:
		end += Vector3.UP * (.94 if city.errands.location == 3 else 1.17)
		if city.errands.remaining <= 0.:
			city.errands.tell(recipient + "   ♥", 1.4)
	end = end.move_toward(camera.global_position, .27)
	_chime(2)
	var gift = Node3D.new()
	city.add_child(gift)
	gift.global_position = start
	gift.look_at(camera.global_position)
	var box = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = Vector3(.16,.14,.14)
	var material = StandardMaterial3D.new()
	var shades = [GOLD,Color("f95977"),Color("67bfaa"),Color("f2afed")]
	material.albedo_color = shades[Bank.STALLS[2].find(id)]
	box.material_override = material
	gift.add_child(box)
	for i in 2:
		var ribbon = MeshInstance3D.new()
		ribbon.mesh = BoxMesh.new()
		ribbon.mesh.size = Vector3(.163,.023,.144) if i else Vector3(.03,.143,.145)
		var white = StandardMaterial3D.new()
		white.albedo_color = CREAM
		ribbon.material_override = white
		gift.add_child(ribbon)
	var heart = Label3D.new()
	heart.text = "♥"
	heart.font_size = 64
	heart.modulate = Color("ff5c64")
	heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	heart.position.y = .13
	gift.add_child(heart)
	var tween = gift.create_tween()
	tween.tween_property(gift,"global_position",end,.54).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(gift,"rotation:z",TAU,.54)
	tween.tween_property(gift,"position:y",.34,.55).as_relative()
	tween.parallel().tween_property(gift,"scale",Vector3.ONE*.001,.46)
	tween.tween_callback(gift.queue_free)


func _zoom():
	return minf(1.7, minf(size.x / BOOK_SIZE.x, size.y / BOOK_SIZE.y))


func _tab(to):
	tab = posmod(to, Bank.GROUPS.size())
	picked = 0
	note = ""


func _mouse(pos):
	if Rect2(24,84,654,42).has_point(pos):
		_tab(floori((pos.x - 24.) / 163.5))
	elif Rect2(24,136,366,270).has_point(pos):
		var row = floori((pos.y-136.)/45.)
		if row < Bank.STALLS[tab].size():
			picked = row
			note = ""
	elif Rect2(407,349,263,57).has_point(pos):
		activate()
	elif Rect2(506,421,170,41).has_point(pos):
		close()


func _input(event):
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	var step = 0
	if event is InputEventMouseButton:
		pad = false
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse((event.position-size*.5)/_zoom()+BOOK_SIZE*.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step = 1
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			step = -1
	elif event is InputEventKey or event is InputEventJoypadButton:
		pad = event is InputEventJoypadButton
		var k = 0 if pad else (event.keycode if event.keycode else event.physical_keycode)
		var j = event.button_index if pad else -1
		if k == KEY_F11:
			return
		if k in [KEY_ESCAPE,KEY_INSERT] or j in [JOY_BUTTON_B,JOY_BUTTON_START]:
			close()
		elif k == KEY_LEFT or j in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER]:
			_tab(tab-1)
		elif k == KEY_RIGHT or j in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER]:
			_tab(tab+1)
		elif k == KEY_UP or j == JOY_BUTTON_DPAD_UP:
			step = -1
		elif k == KEY_DOWN or j == JOY_BUTTON_DPAD_DOWN:
			step = 1
		elif k in [KEY_ENTER,KEY_KP_ENTER] or j == JOY_BUTTON_A:
			activate()
	else:
		return
	if step:
		picked = posmod(picked+step, Bank.STALLS[tab].size())
		note = ""
	get_viewport().set_input_as_handled()
	queue_redraw()


func text(x, y, label, px, color, width, headline = false):
	var font = Face if headline else ThemeDB.fallback_font
	var span = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var fit = mini(px, floori(px * width / maxf(1., span)))
	draw_string(font,Vector2(x,y),label,HORIZONTAL_ALIGNMENT_CENTER,width+1.,fit,color)


func _friend_card():
	var total = bank.friend_count()
	var step = bank.thanked
	var prize = bank.next_present(bank.stock, step)
	draw_rect(Rect2(24,323,366,80),Color("f1d18d"))
	if prize:
		Sign.new(self,Vector2(61,362),27.).paint(Bank.LIST[prize][2])
		var goal = 3 * (step + 1)
		text(98,346,"%d of %d friends" % [total,goal],17,INK,280,true)
		if total >= goal:
			text(98,370,"Make room for a prize.",16,RED,280)
		elif not buying and recipient and bank.given.has(recipient.sha256_text()):
			text(98,370,"Try a new friend for a stamp.",16,RED,280)
		else:
			text(98,370,"Win a " + Bank.LIST[prize][0],16,RED,280)
		for i in goal:
			var point = Vector2(238 + (i - (goal - 1) * .5) * 22,387)
			draw_circle(point,7,SEA if i < total else CREAM)
			draw_arc(point,7,0,TAU,16,INK,1.5,true)
	else:
		Sign.new(self,Vector2(61,362),27.).paint("gift")
		text(98,355,"%d friends" % total,19,INK,280,true)
		text(98,384,"Thank you!" if step == Bank.THANKS.size() else "Use a firework to make room.",16,RED,280)


func _draw():
	var zoom = _zoom()
	draw_set_transform((size - BOOK_SIZE*zoom)*.5,0.,Vector2.ONE*zoom)
	draw_rect(Rect2(10,8,682,468),CREAM)
	draw_rect(Rect2(16,14,670,456),INK,false,2.)
	for i in 24:
		draw_rect(Rect2(24+i*27.25,20,27.25,8),RED if i%2 else GOLD)
	draw_rect(Rect2(24,28,654,51),INK)
	text(26,63,"Prize counter" if buying else "My prizes",27,CREAM,356,true)
	Sign.new(self,Vector2(454,53),19.).paint("ticket")
	var total = "%d ticket" % bank.balance if bank.balance == 1 else "%d tickets" % bank.balance
	text(476,62,total,23,GOLD,179)
	for i in Bank.GROUPS.size():
		var x = 24 + i*163.5
		draw_rect(Rect2(x,84,163.5,42),SEA if tab == i else Color("f1d18d"))
		text(x+2,112,Bank.GROUPS[i],19,CREAM if tab == i else INK,159,true)
	for i in Bank.STALLS[tab].size():
		var id = Bank.STALLS[tab][i]
		var y = 136 + i*45
		if picked == i:
			draw_rect(Rect2(24,y,366,44),INK)
		var row = Bank.LIST[id]
		Sign.new(self,Vector2(52,y+22),18.).paint(row[2])
		text(77,y+29,row[0],17,CREAM if i == picked else INK,211)
		var have = bank.stock.get(id,0)
		var tag = "×%d" % have if have else "—"
		if buying:
			tag = str(row[1])
		if have and bank.is_toy(id):
			tag = "Packed" if id in bank.hidden else "In 4B"
		text(296,y+29,tag,17,GOLD if i == picked else RED,86)
	if tab == 2:
		_friend_card()
	var id = item()
	var row = Bank.LIST[id]
	Sign.new(self,Vector2(539,211),70.).paint(row[2])
	text(403,310,row[0],22,RED,272,true)
	text(399,338,_hint(id) if not note else note,17,INK,281)
	var verb = _action(id)
	var ready = verb in ["Give","Light","Pack","Show","Buy"]
	var prefix = ("A" if pad else "Enter") + "   " if ready else ""
	if ready and buying:
		verb += "   •   " + str(row[1]) + (" ticket" if row[1] == 1 else " tickets")
	draw_rect(Rect2(407,354,263,48),SEA if ready else INK)
	text(411,385,prefix+verb,18,CREAM,254)
	draw_dashed_line(Vector2(30,416),Vector2(673,416),RED,1.5,5.)
	text(24,449,"← →   Page       ↑ ↓   Pick",18,INK,390)
	text(511,449,"B   Back" if pad else "Esc   Back",18,RED,162)
	draw_set_transform_matrix(Transform2D.IDENTITY)
