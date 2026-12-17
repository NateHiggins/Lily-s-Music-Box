extends Node
## Reserve a single furnished workroom below the city. Doors retain their
## own till and work order when the room is released.
const Annex = preload("res://showcase/ward_annex.gd")
var roost = preload("res://showcase/ward_roost.gd").new()
var new_record = false
var pressing = preload("res://showcase/ward_record.gd").new()
var wing
var chorus = {}
var troupe = {}
var guide = preload("res://showcase/ward_guide.gd").new()
const Salon = preload("res://showcase/ward_salon.gd")
const Room = preload("res://showcase/ward_room.gd")
var sites = []
var districts = {}
var paid = {}
var returns = {}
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
var held_shifts = {}
var banner = ""
var life = 0.
var lock = 0.
var gesture = 0.
var trail = ""
var sound = AudioStreamPlayer.new()

# A hand-to-hand post between streamed addresses. No inventory slot or
# quest lock. The original shift, encore and street exit remain available.
var letter_from
var letter_to
var offered
var outbox = {}
var recent = []
var delivered = 0
var reply_room
var reply_from = ""
var receipts = {}
var discoveries = {}
const POST = [
	["A violet fingerprint", "A blue thumbprint joins it. They shake hands."],
	["A snowflake in wax paper", "The keeper gives it a window seat in the icebox."],
	["A loose last page", "It fits the book the keeper has had open for years."],
	["A coffee ring on a napkin", "A cup lands in the circle. A perfect landing."],
	["A homing feather", "It folds itself into a pigeon and roosts on the till."],
	["A spare button", "The keeper sews it on. The coat stops whistling."],
	["A minute on loan", "The clocks hold their breath. The keeper takes a break."],
	["A folded apology", "A puff of steam takes the crease out of a friendship."],
	["An unsent postcard", "A drawer opens by itself. The matching half is inside."],
	["A lowercase g", "The headline finally reads Good Morning."],
	["A rest for two beats", "The keys go quiet. Somebody upstairs taps twice."],
	["A miniature brass latch", "The smallest suitcase yawns and goes back to sleep."]
]


func next_address(site):
	var other_hall = ""
	if site.has("hall") and not paid.has(site.key):
		other_hall = "luggage" if site.hall == "conservatory" else "conservatory"
	var best_score = INF
	var best
	for other in sites:
		if other.kind == site.kind or other.venue >= 0:
			continue
		var d = site.base.origin.distance_to(other.base.origin)
		if d > 105.:
			continue
		# Introduce the other side of the tracks on a first shift. Keep
		# regular jobs and the existing anti-backtracking rule afterwards.
		if other_hall != "" and other.get("hall") == other_hall and other.key not in recent:
			return other
		# Prefer fresh streets. A sparse first tile can still send a reply.
		var score = d + (125. if other.key in recent else 0.)
		if score < best_score:
			best_score = score
			best = other
	return best


func next_playhouse():
	if troupe.size()==3:
		# H84 can be across town, beyond the currently streamed doors.
		return {"title":"Lindy Hop","address":"H84","base":Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(12.4,-.02,199.72))}
	var best
	var cost = INF
	for site in sites:
		if site.lot>=0 or site.kind%3 in troupe:continue
		var d = site.base.origin.distance_squared_to(current.base.origin)
		if d < cost:
			best = site
			cost = d
	return best


func post_hint():
	return (
		(
			"Take note to %s  %s   •   %s"
			% [letter_to.title, letter_to.address, guide.direction()]
		)
		+ "   /   "
		+ music_key()
		+ "  Find music"
	)


func music_key():
	return "D-pad ↑" if shop.pad_hints else "M"


# Keep a single musical invitation. Each new delivery moves the guest spot.
func write_reply():
	var last = reply_room
	if last: last.erase("reply")
	reply_room = null
	var best = INF
	for site in sites:
		if site.venue < 0 or site.address == "H84": continue
		var cost = site.base.origin.distance_to(current.base.origin)
		if site == last: cost += 30.
		if cost < best:
			best = cost
			reply_room = site
	if not reply_room: return
	reply_from = current.address
	var scale = [0, 2, 4, 7, 9, 12]
	var call = posmod(letter_from.kind + delivered, 4)
	var answer = posmod(current.kind + delivered, 4)
	reply_room.reply = {"from": reply_from, "notes": [scale[call], scale[call+2], scale[answer+1], scale[answer], 0]}


func can_follow_reply():
	return reply_room and current.address == reply_from and not letter_to and guide.band < 0 and not shop.get_parent().errands.next_request()


func guide_offer():
	if letter_to:
		return music_key()+("  Back to note for "+letter_to.address if guide.band>=0 else "  Find music")
	if guide.band>=0:
		return music_key()+"  Stop music trail"
	var request = shop.get_parent().errands.next_request()
	if request:
		return music_key()+"  Play for "+request.who
	if can_follow_reply():return music_key()+"  Hear the reply at "+reply_room.title+" "+reply_room.address
	return music_key()+"  Find 4 bands"


func guide_hint():
	return "♫   "+guide.title_text()+"   /   "+guide.direction()+"   /   "+(guide_offer() if letter_to else music_key()+"  Stop")


# A keeper holds one unsent note across visits. Incoming post has the counter first.
func reveal_offer():
	if letter_to or not outbox.has(current.key):
		return
	offered = outbox[current.key]
	room.show_letter(offered.address)


func post_text(site):
	if site.get("hall") == "conservatory":
		return ["A seed in a ticket fold", "A fourth little voice hums inside the envelope."]
	return POST[site.kind]


func pass_letter():
	if current == letter_to:
		if not shop.get_parent().errands.settle(1):
			banner = "Couldn’t save. Keep the letter and try again."
			life = 3.
			return true
		delivered += 1
		write_reply()
		receipts[current.key] = letter_from.address
		banner = "+1¢   •   " + post_text(current)[1]
		current.sign.text = ("ENCORE" if current.kind == 10 and paid.has(current.key)
			else ("DONE" if paid.has(current.key) else "OPEN")) + "   •   " + current.address
		guide.finish_post(current.address)
		letter_to = null
		letter_from = null
		room.flourish = 2.3
		room.stamp_letter(receipts[current.key])
		reveal_offer()
		sound.pitch_scale = 1.7
	elif offered and not letter_to:
		guide.begin_post()
		letter_from = current
		letter_to = offered
		outbox.erase(current.key)
		offered = null
		recent.append(current.key)
		if recent.size() > 6:
			recent.pop_front()
		letter_to.sign.text = "POST   •   " + letter_to.address
		banner = "%s   →   %s  %s" % [post_text(letter_to)[0], letter_to.title, letter_to.address]
		room.envelope.hide()
		sound.pitch_scale = 1.28
	else:
		return false
	life = 4.8
	lock = .38
	sound.play()
	return true


func install(h):
	home = h
	shop = h.shop
	viewer = h.player
	guide.install(self)
	home.exterior.add_child(roost)
	roost.hide()
	add_child(sound)
	sound.stream = preload("res://assets/audio/freesound/processed/mechanical/elevator_bell.ogg")
	sound.volume_db = -13.


func offer(street, base, seed_id, lot = -1, venue = -1):
	var at = base.origin
	if Vector2(at.x, at.z).length() > 248.:
		return null
	var grid = Vector2i(floori(at.x / 18.), floori(at.z / 18.))
	var key = grid if lot < 0 else Vector2i(1000 + lot, 0)
	if districts.has(key):
		return null
	for s in sites:
		if s.base.origin.distance_squared_to(at) < (100. if lot < 0 else 12.25):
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
	if lot >= 0:
		address = "B" + str(lot + 1)
		kind = posmod(grid.x + grid.y * 5 + lot, 12)
	if venue >= 0:
		address = "H" + str(lot - 999)
		kind = 12 + venue
	if lot >= 2000:
		address = "N" + str(lot - 1999)
		# Adjacent houses once shared a grid address. Give their tenants
		# complementary trades, independent of the chosen wall.
		if venue < 0:
			kind = {2001:8, 2011:7}.get(lot, kind)
	var site = {
		"venue": venue,
		"voices": 0,
		"base": base,
		"kind": kind,
		"seed": seed_id,
		"key": key,
		"lot": lot,
		"address": address,
		"title": Salon.NAMES[venue] if venue >= 0 else Room.CARDS[kind][0],
		"sign": null
	}
	street.tend_sill(site)
	sites.append(site)
	districts[key] = site
	return site


func find_door():
	nearby = null
	var street = home.exterior
	var p = street.to_local(viewer.global_position)
	var gaze = street.global_basis.inverse() * -viewer.global_basis.z
	var best = 5.4
	var closest
	var delivered_here = {}
	var range_sq = 42. * 42.
	trail = ""
	for site in sites:
		var d = p.distance_squared_to(site.base.origin)
		if d<256. and receipts.has(site.key):
			delivered_here[site.key]=site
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
	if not receipts.is_empty():
		street.row.refresh(delivered_here,receipts)
	if closest and not nearby:
		var sign_point = closest.base * Vector3(0, 1.61, closest.get("sign_depth", .38))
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
	new_record = false
	home.exterior.blocks.visited[site.key] = true
	home.exterior.blocks.edition += 1
	current = site
	roost.rest()
	guide.hide()
	nearby = null
	last_place = viewer.global_position
	last_mask = viewer.camera.cull_mask
	shop.zoom = false
	shop.zoom_pad = -1
	room = Salon.new() if site.venue >= 0 else Room.new()
	room.conductor = home.conductor
	add_child(room)
	room.global_position = Vector3(0, -127, 0)
	if Annex.HOUSES.has(site.address):
		wing = Annex.new()
		wing.conductor = home.conductor
		room.add_child(wing)
		wing.install(site, chorus, shop.get_parent().errands)
	if site.venue < 0:room.troupe = troupe
	var piano = home.exterior.galleries.piano
	piano.pause_phrase()
	if site.venue >= 0:
		room.pocket = piano.phrase.duplicate()
	room.build(site)
	if site.venue >= 0:
		room.turn = roost.phase(site)
	if guide.band==guide.COMPANY and guide.playhouse.address==site.address:guide.band=-1
	offered = null
	if receipts.has(site.key):
		room.stamp_letter(receipts[site.key])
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
		"Already paid   •   Play again"
		if paid.has(site.key)
		else "Finish this job for 2¢   •   " + site.address
	)
	if site.venue >= 0:
		banner = room.welcome()
		life = 4.
	if site.venue < 0 and site.kind != 10 and paid.has(site.key):
		room.ticket = preload("res://showcase/ward_ticket.gd").new()
		room.ticket.install(room,returns.get(site.key,0))
		banner = room.ticket.job[0]+"   •   Make a record for the bar"
		life = 4.
	if site.kind == 10 and paid.has(site.key):
		room.invite_back()
		life = 3.4
		banner = "Listen to the bells. Play the same 5 notes."
	if site.venue < 0 and site.lot < 0:
		banner += "   /   Left for "+room.ROOMS[room.lodging]
		life = 3.8
	if room.get("garden") and not room.ticket:
		banner = "Help 3 flowers grow for 2¢   •   Try the iris first"
		life = 4.
	reveal_offer()
	if site == letter_to:
		room.show_letter(letter_from.address)
		banner = post_text(site)[0] + "   •   Give the note to the keeper"
		life = 4.
	if site.get("hall") and held_shifts.has(site.key):
		var partial = held_shifts[site.key]
		held_shifts.erase(site.key)
		# A paid return installs a different tune. Resume only the same job.
		if (room.ticket and partial.order == room.order) or (not room.ticket and not partial.request):
			room.order = partial.order
			progress = partial.count
			if room.ticket:
				room.ticket.count = progress
				for i in progress:
					room.ticket.holes[i].show()
			if site != letter_to:
				banner = "Back to work   •   %d/%d done" % [progress, room.order.size()]
	sound.pitch_scale = 1.2
	sound.play()


func leave():
	# A freight partner must leave to reach the other counter. Hold just
	# the personal work order, never its scene, timers or public garden.
	if current.get("hall") and progress > 0 and shipment():
		if (room.ticket and not room.ticket.completed) or not paid.has(current.key):
			held_shifts[current.key] = {
				"order": room.order.duplicate(), "count": progress, "request": room.ticket != null
			}
	if current.venue >= 0:
		roost.remember(current,room)
	if wing and guide.band==wing.house and (letter_to or (chorus.has(wing.house) and (not wing.request or wing.request.played))):
		guide.band = -1
		if not letter_to and (chorus.size()<4 or shop.get_parent().errands.next_request()):
			guide.choose(current.address)
	guide.cooldown = 0.
	var old = room
	wing = null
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


func _exit_tree():
	pressing.finish()


func shipment():
	var stand = shop.get_parent().get("stand")
	if stand and stand.dedicated:
		var jam = stand.jam
		if jam.net and jam.seat and jam.message == "" and jam.kind == jam.DISPATCH:
			return jam
	return null


func route_freight(job):
	if not job:
		guide.freight_to(null)
	elif not guide.freight_stop or guide.freight_stop.hall != job.freight_hall():
		for site in sites:
			if site.get("hall") == job.freight_hall():
				guide.freight_to(site)
				break


func update(delta):
	if pressing.worker:pressing.poll()
	lock -= delta
	life -= delta
	gesture = maxf(0., gesture - delta)
	if not room:
		find_door()
		route_freight(shipment())
		guide.update(delta)
		home.exterior.row.advance(delta,home.exterior.to_local(viewer.global_position))
		roost.advance(home.exterior.row,delta)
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
	if wing:
		wing.animate(delta)
		if pos.x > wing.threshold:
			if current.venue >= 0:
				room.advance(delta)
			focus = wing.point(viewer.camera)
			shop.hint.text = wing.hint(focus,shop.pad_hints)
			return
	if current.venue >= 0:
		focus = room.nearest(pos, -viewer.global_basis.z)
		room.advance(delta)
		shop.hint.text = room.prompt(focus, shop.pad_hints) + ("   /   "+guide_offer() if focus==4 else "") + ("\n" + banner if life > 0. else "")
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
	if room.lodging >= 0 and pos.x < -3.8:
		focus = -1
		var towards = room.keepsake_at - room.to_local(viewer.camera.global_position)
		if towards.length() < 2.32 and -viewer.camera.global_basis.z.dot(towards.normalized()) > .81:
			focus = 5
	if pos.z > 2.44 and absf(pos.x) < 1.65 and aim.z > .36:
		focus = 4
	var use = "A" if shop.pad_hints else "E / click"
	var job = shipment() if room.public_hall else null
	if job:
		var ready = job.freight_turn() and current.hall == job.freight_hall()
		room.perform(delta, job.decor if ready else 3, focus, job)
		if focus == 4:
			shop.hint.text = use + "   Go outside"
		elif current.hall != job.freight_hall():
			shop.hint.text = "Go back to the street doors"
		elif ready and focus == job.decor:
			shop.hint.text = use + ("   Pack " if room.kind == 11 else "   Pick up ") + room.items[focus]
		elif ready:
			shop.hint.text = "Look for the sign with wings"
		else:
			shop.hint.text = ""
		return
	var step = room.order[progress] if progress < room.order.size() else 3
	room.perform(delta, step, focus)
	var line = current.title + "    •    " + room.task(step, progress)
	if focus == 5:
		line = use + "   " + room.FINDS[room.lodging][0]
		if room.company and room.company.next_stop and not letter_to:
			var stop = room.company.next_stop
			line += "   /   "+music_key()+("  Stop" if guide.band>=0 else "  Follow to "+stop.title+" "+stop.address)
	elif room.lodging >= 0 and pos.x < -3.8:
		line = room.ROOMS[room.lodging] + "   •   " + current.address
	elif focus == 4:
		line = use + "   Go outside   •   " + current.address + "   •   "+guide_offer()
	elif focus == 3:
		var prompt = "Ask the keeper"
		if step == 3:
			prompt = "Take a bow" if room.encore else "Finish job"
			if room.ticket:prompt = "Hand in "+room.ticket.job[0]
		elif current == letter_to:
			prompt = "Give note from " + letter_from.address + "   •   1¢"
		elif progress == 0 and offered:
			prompt = "Carry a note to " + offered.title + "   •   1¢"
		elif room.encore:
			prompt = "Hear the next notes"
		line = use + "   " + prompt
	elif focus >= 0:
		line = use + "   " + room.items[focus] + "   •   " + room.task(step, progress)
	if focus==4 and new_record and not letter_to and guide.band<0:
		line = use+"   Go outside   •   "+music_key()+"   Find "+pressing.cutting+" at the bar jukebox"
	var detail = banner if life > 0. else ""
	if room.garden and focus != 4 and (not detail or (room.garden.encore and focus != 3)):
		detail = room.garden.hint()
	shop.hint.text = line + ("\n" + detail if detail else "")


func handle(event):
	if not event.is_pressed() or event.is_echo() or lock > 0.:
		return false
	var bill = shop.get_parent().get("bill")
	if bill and (bill.menu or bill.tucked()):
		return false
	var music = (event is InputEventKey and event.physical_keycode == KEY_M) or (
		event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_UP)
	if music and shipment():
		return true
	# A V4 poster shares Up with the street guide. Route it before
	# choosing a band, even when the street receives input first.
	if music and bill and event is InputEventJoypadButton and bill.try_sky_pad(event):
		return true
	if music and not shop.get_parent().errands.bag.visible and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if room and focus==4 and new_record and not letter_to and guide.band<0:
			guide.lead_to_bar()
		elif room and focus==4 and can_follow_reply():
			guide.playhouse = reply_room
			guide.band = guide.COMPANY
			guide.cooldown = 0.
		elif room and focus!=4:
			if focus!=5 or current.venue>=0 or not room.company or not room.company.next_stop:return false
			if guide.band>=0:
				guide.choose(current.address)
			else:
				guide.playhouse = room.company.next_stop
				guide.band = guide.COMPANY
				guide.cooldown = 0.
		else:
			guide.choose(current.address if room else "")
		sound.pitch_scale = 1.41 if guide.band>=0 else .72
		sound.play()
		return true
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
		if home.active or home.reel.visible or shop.get_parent().errands.bag.visible:
			return false
		if not nearby:
			return Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and home.exterior.blocks.accept_tip(self)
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
	# Freight and a personal ticket use the same counters. Never stamp a
	# request, hand off mail or tend the public garden with a freight action.
	if current.get("hall"):
		var job = shipment()
		if job:
			if current.hall == job.freight_hall() and job.dispatch(focus):
				gesture = .46
				lock = .33
				room.clicked = focus
				room.action = .53
				sound.pitch_scale = 1.06 + focus * .16
				sound.play()
			return true
	gesture = .46
	if wing and focus >= 6:
		wing.play_note(focus - 6)
		lock = .23
		return true
	life = 2.6
	if current.venue >= 0:
		banner = room.switch(focus)
		if focus==1 and current.has("tune"):
			home.exterior.galleries.piano.seeking = false
		lock = .22
		return true
	if focus == 5:
		var seen = discoveries.has(current.key)
		discoveries[current.key] = true
		if room.company:
			banner = room.company.start()
			room.company.next_stop = next_playhouse()
			lock = .52
			life = 3.6
			return true
		banner = room.FINDS[room.lodging][2 if seen else 1]
		lock = .6
		life = 4.
		var prop = room.keepsake
		var turn = room.create_tween().set_trans(Tween.TRANS_SINE)
		turn.tween_property(prop, "position:y", room.keepsake_at.y+.24, .18)
		turn.tween_property(prop, "rotation:y", prop.rotation.y + (PI if room.lodging == 1 else TAU), .22)
		turn.tween_property(prop, "position:y", room.keepsake_at.y, .16)
		sound.pitch_scale = .91 if seen else 1.21
		sound.play()
		return true
	# The cooperative beds are free to tend in any order. They never
	# advance a second player's private work ticket or pay their wage.
	if room.garden and focus in [0, 1, 2]:
		room.garden.tend(focus)
		if not room.ticket and progress < room.order.size():
			var slot = room.order.find(focus, progress)
			if slot >= 0:
				room.order[slot] = room.order[progress]
				room.order[progress] = focus
	var expected = room.order[progress] if progress < room.order.size() else 3
	if focus == 3 and expected != 3 and (current == letter_to or progress == 0) and pass_letter():
		return true
	if focus == 3 and expected == 3:
		if not paid.has(current.key) and not shop.get_parent().errands.settle(2):
			banner = "Couldn’t save. Try again."
			life = 3.
			return true
		room.celebrate()
		progress = 0
		if not outbox.has(current.key):
			var destination = next_address(current)
			if destination:
				outbox[current.key] = destination
		reveal_offer()
		if offered or current == letter_to:
			lock = .38
		if not paid.has(current.key):
			paid[current.key] = true
			stamps[current.kind] = true
			current.sign.text = "DONE   •   " + current.address
			banner = "+2¢    /    %d of 12 trades    •    %s" % [stamps.size(), room.card[4]]
			if room.kind == 10:
				current.sign.text = "ENCORE   •   " + current.address
				banner = "+2¢   •   The keeper leaves a light on for your encore."
			if current == letter_to:
				current.sign.text = "POST   •   " + current.address
		elif room.ticket:
			if not room.ticket.completed:
				new_record = true
				pressing.press(room.ticket.job[0],room.kind,room.order,home.exterior.galleries.piano.phrase)
				returns[current.key] = returns.get(current.key,0)+1
			room.ticket.finish(room.order)
			banner = room.ticket.job[2]
			life = 4.
		elif room.encore:
			new_record = true
			pressing.press("Five Bells",room.kind,room.order,home.exterior.galleries.piano.phrase)
			banner = "Five Bells   •   On the Harukiya jukebox."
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
