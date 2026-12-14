extends Node
## Reserve a single furnished workroom below the city. Doors retain their
## own till and work order when the room is released.
const Room = preload("res://showcase/ward_room.gd")
var sites = []
var districts = {}
var paid = {}
var stamps = {}
var nearby
var room
var current
var home
var shop
var viewer
var last_place
var last_mask
var focus = -1
var progress = 0
var banner = ""
var life = 0.
var lock = 0.
var gesture = 0.
var trail = ""
var sound = AudioStreamPlayer.new()


func install(h):
	home = h
	shop = h.shop
	viewer = h.player
	add_child(sound)
	sound.stream = preload("res://assets/audio/freesound/processed/mechanical/elevator_bell.ogg")
	sound.volume_db = -13.


func offer(street, base, seed_id):
	var at = base.origin
	if Vector2(at.x, at.z).length() > 248.:
		return null
	var grid = Vector2i(floori(at.x / 18.), floori(at.z / 18.))
	if districts.has(grid):
		return null
	for s in sites:
		if s.base.origin.distance_squared_to(at) < 100.:
			return null
	# Keep the entire doorstep on solid ground. Never force the visitor out
	# onto a parapet, across a gap or through a neighbouring wall.
	for x in [-.54, .54]:
		var step = base * Vector3(x, 0, 1.45)
		var floor_hit = street.trace(step + Vector3.UP * .59, step - Vector3.UP * .6)
		if (
			floor_hit.is_empty()
			or floor_hit.normal.y < .95
			or absf(floor_hit.position.y - step.y) > .35
		):
			return null
		if not street.trace(step + Vector3.UP * .14, step + Vector3.UP * 2.04).is_empty():
			return null
	if not street.on_route(at, base.basis.z, true):
		return null
	var kind = posmod(grid.x + 5 * grid.y, 12)
	var address = (
		"%d%s"
		% [
			absi(grid.x) * 30 + absi(grid.y) + 10,
			("W" if grid.x < 0 else "E") + ("N" if grid.y < 0 else "S")
		]
	)
	var site = {
		"base": base,
		"kind": kind,
		"seed": seed_id,
		"key": grid,
		"address": address,
		"title": Room.CARDS[kind][0],
		"sign": null
	}
	sites.append(site)
	districts[grid] = site
	return site


func find_door():
	nearby = null
	var street = home.exterior
	var p = street.to_local(viewer.global_position)
	var gaze = street.global_basis.inverse() * -viewer.global_basis.z
	var best = 5.4
	var closest
	var range_sq = 42. * 42.
	trail = ""
	for site in sites:
		var d = p.distance_squared_to(site.base.origin)
		if (
			d < range_sq
			and not paid.has(site.key)
			and site.base.basis.z.dot(p - site.base.origin) > .1
		):
			range_sq = d
			closest = site
		if d > best:
			continue
		var local = site.base.affine_inverse() * p
		if absf(local.x) > 1.38 or absf(local.y) > .82 or local.z < .04 or local.z > 2.2:
			continue
		if gaze.dot(site.base.basis.z) > -.43:
			continue
		best = d
		nearby = site
	if closest and not nearby:
		var sign_point = closest.base * Vector3(0, 1.61, .38)
		if not street.trace(p + Vector3.UP * 1.52, sign_point).is_empty():
			return
		var delta = viewer.to_local(street.to_global(closest.base.origin))
		var direction = (
			"ahead"
			if -delta.z > absf(delta.x) * 1.65
			else (
				"behind"
				if delta.z > absf(delta.x) * 1.65
				else ("left" if delta.x < 0. else "right")
			)
		)
		trail = (
			"%s   •   %d m %s   /   Follow the turquoise lights"
			% [closest.title, roundi(sqrt(range_sq)), direction]
		)


func enter(site):
	current = site
	nearby = null
	last_place = viewer.global_position
	last_mask = viewer.camera.cull_mask
	shop.zoom = false
	shop.zoom_pad = -1
	room = Room.new()
	room.conductor = home.conductor
	add_child(room)
	room.global_position = Vector3(0, -127, 0)
	room.build(site)
	home.place(room.to_global(Vector3(0, .06, 3.25)), 0.)
	viewer.camera.set_cull_mask_value(19, false)
	shop.escort.through_door(true)
	home.edge._mist = 0.
	home.edge._apply_presentation()
	focus = -1
	progress = 0
	lock = .32
	life = 2.1
	banner = (
		"Clocked out   •   Play again for pleasure"
		if paid.has(site.key)
		else "Night shift   •   2¢   /   " + site.address
	)
	if site.kind == 10 and paid.has(site.key):
		room.invite_back()
		life = 3.4
		banner = "The keeper remembers you.   •   Echo the five bells."
	sound.pitch_scale = 1.2
	sound.play()


func leave():
	var old = room
	room = null
	# Return to the exact point where the visitor was standing.
	var normal = home.exterior.global_basis * current.base.basis.z
	home.place(last_place + Vector3.UP * .035, atan2(-normal.x, -normal.z))
	viewer.camera.cull_mask = last_mask
	shop.escort.through_door(false)
	old.hide()
	old.queue_free()
	current = null
	nearby = null
	focus = -1
	gesture = 0.
	sound.pitch_scale = .83
	sound.play()
	shop.hint.text = ""


func update(delta):
	lock -= delta
	life -= delta
	gesture = maxf(0., gesture - delta)
	if not room:
		find_door()
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		viewer.apply_look_rate(
			Input.get_vector("look_left", "look_right", "look_up", "look_down"),
			delta * preload("res://showcase/preferences.gd").gain()
		)
	var pos = room.to_local(viewer.global_position)
	if pos.y < -3.:
		leave()
		return
	var aim = -viewer.global_basis.z
	focus = -1
	var best = .43
	for i in room.marks.size():
		var v = room.marks[i] - pos
		v.y = 0.
		var dot = aim.dot(v.normalized())
		if v.length() < 2.48 and dot > best:
			focus = i
			best = dot
	if pos.z > 2.44 and absf(pos.x) < 1.65 and aim.z > .36:
		focus = 4
	var step = room.order[progress] if progress < room.order.size() else 3
	room.perform(delta, step, focus)
	var use = "A" if shop.pad_hints else "E / click"
	var line = current.title + "    •    " + room.task(step, progress)
	if focus == 4:
		line = use + "   Return to street     /     " + current.address
	elif focus == 3:
		var prompt = "Ask the keeper"
		if step == 3:
			prompt = "Take a bow" if room.encore else "Finish shift"
		elif room.encore:
			prompt = "Hear the remaining bells"
		line = use + "   " + prompt
	elif focus >= 0:
		line = use + "   " + room.items[focus] + "     /     " + room.task(step, progress)
	shop.hint.text = line + ("\n" + banner if life > 0. else "")


func handle(event):
	if not event.is_pressed() or event.is_echo() or lock > 0.:
		return false
	var key = event is InputEventKey and event.physical_keycode == KEY_E
	var click = (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	)
	if not (
		click
		or key
		or event.is_action_pressed("interact")
		or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A)
	):
		return false
	if not room:
		if not nearby or home.active or home.reel.visible or shop.get_parent().errands.bag.visible:
			return false
		find_door()
		if not nearby:
			return false
		enter(nearby)
		return true
	if focus < 0:
		return false
	if focus == 4:
		leave()
		return true
	gesture = .46
	life = 2.6
	var expected = room.order[progress] if progress < room.order.size() else 3
	if focus == 3 and expected == 3:
		room.celebrate()
		progress = 0
		if not paid.has(current.key):
			paid[current.key] = true
			stamps[current.kind] = true
			shop.get_parent().errands.pennies += 2
			current.sign.text = "DONE   •   " + current.address
			banner = "+2¢    /    %d of 12 trades    •    %s" % [stamps.size(), room.card[4]]
			if room.kind == 10:
				current.sign.text = "ENCORE   •   " + current.address
				banner = "+2¢   •   The keeper leaves a light on for your encore."
		elif room.encore:
			banner = "The keeper takes the solo. You get the bow."
		else:
			banner = room.card[4] + "    •    Already paid"
	elif focus == 3 and room.encore:
		room.bell_queue = room.order.slice(progress)
		room.beat_in = .12
		banner = room.task(expected, progress)
		return true
	elif focus == expected:
		progress += 1
		room.operate(focus)
		banner = room.card[3] if progress == room.order.size() else room.items[focus] + "   ✓"
	else:
		banner = room.task(expected, progress)
	if room.kind == 10 and focus == expected:
		return true
	sound.pitch_scale = 1.5 if focus == expected else .68
	sound.play()
	return true
