extends RefCounted
## The stand and the Open House bill both offer a byline. The club still
## issues the invitation, checks consent, and settles the two copies together.
const Device = preload("res://showcase/input_device.gd")


func _available(c):
	var band = c.demo.stand
	if not band.dedicated or c.menu or c.tucked() or c.demo.negative.visible:
		return false
	var jam = band.jam
	return (
		jam.net and jam.current_paper() and not jam.desk.state and not jam.shelf
		and not jam.at_cabinet() and not jam.phone.reviewing and not jam.billiards.active
		and not jam.concert.reserved() and not jam.dreams.active()
		and not jam.post.booth and not jam.post.audience and not jam.studio.active
		and not jam.workshop and not jam.editing and not jam.tuned
		and (not jam.open_house or jam.sets.mine < 0)
		and (not jam.direction or jam.kind in [jam.PITCH, jam.PRESS])
	)


func priority(c):
	var band = c.demo.stand
	if not band.dedicated or not band.jam.direction or not _available(c):
		return false
	var jam = band.jam
	return jam.press_street() or (jam.where == "bar" and jam.concert.open_floor(c.demo))


func reviewing(c):
	var jam = c.demo.stand.jam
	return (jam.kind == jam.PRESS and jam.direction == 2 and jam.where == "bar"
		and not _filed(jam) and priority(c))


func _near(jam, seat):
	var row = jam.roster.get(seat, [])
	return (
		seat != jam.seat and not jam.muted.has(seat) and row.size() >= 8
		and row[0] == "street" and not row[7] and absf(row[1].y) <= 4.
		and row[1].distance_squared_to(jam.here[1]) <= 16.
	)


func candidates(band):
	var jam = band.jam
	var seats = []
	if jam.press_street() and jam.current_paper():
		for n in jam.roster:
			if _near(jam, n):
				seats.append(n)
	seats.sort()
	return seats


func _target(band, seats):
	# A selected seat never silently turns into an offer to somebody else.
	if band.selected:
		return band.selected if band.selected in seats else 0
	return seats[0] if seats.size() == 1 else 0


func _select(band, seats):
	band.selected = seats[(seats.find(band.selected) + 1) % seats.size()] if seats else 0
	band.jam.request = -1


func _location(jam):
	return "arcade" if jam.direction == 1 else "bar"


func _filed(jam):
	return (jam.gift_item & 3) if jam.direction == 1 else (jam.gift_item >> 2)


func _finished(jam):
	return jam.gift_item in jam.ISSUES


func _notice(jam, words):
	jam.notice = words
	jam.until_time = jam.age + 3.


func _issue(c):
	var jam = c.demo.stand.jam
	if not jam.edition:
		return
	if jam.paper_until > jam.age:
		jam.paper_until = -1.
		return
	c.marquee.showing = false
	c.demo.press.open_club(jam)


func _job(c, key):
	var band = c.demo.stand
	var jam = band.jam
	if key == KEY_N or jam.kind == jam.PITCH:
		jam.control(key, band.selected)
		return
	if _finished(jam):
		if key != KEY_J:
			return
		if jam.press_street() and _near(jam, jam.partner):
			jam.control(KEY_J, band.selected)
		else:
			_notice(jam, "Meet on the street within 4 m of each other")
	elif not _filed(jam) and jam.where == _location(jam):
		jam.control(key, band.selected)


func _keys(event, bill):
	var key = 0
	var pad = -1
	if event is InputEventKey:
		key = event.keycode if event.keycode else event.physical_keycode
	elif event is InputEventJoypadButton:
		pad = event.button_index
	if pad == (JOY_BUTTON_Y if bill else JOY_BUTTON_DPAD_RIGHT):
		key = KEY_J
	elif pad == (JOY_BUTTON_X if bill else JOY_BUTTON_DPAD_LEFT):
		key = KEY_K
	elif pad == JOY_BUTTON_B and not bill:
		key = KEY_N
	elif pad == JOY_BUTTON_LEFT_SHOULDER:
		key = KEY_BRACKETLEFT
	return key


func _assignment(jam, key, pad, bill):
	if key == KEY_BRACKETLEFT:
		return 0
	if jam.kind == jam.PITCH:
		if pad:
			key = KEY_Y if key == KEY_J else KEY_N
		return key if key == KEY_N or (key == KEY_Y and jam.direction == 2) else 0
	if key == KEY_Y:
		return 0
	if pad and (_filed(jam) or jam.where != _location(jam)):
		if key == KEY_K:
			return KEY_N if bill else 0
		if key == KEY_J and not (_finished(jam) and jam.press_street()):
			return 0
	return key


func _filter(c, event, bill, pad):
	if not event.is_pressed() or event.is_echo() or not _available(c):
		return false
	if bill:
		return not c.marquee.gigs.page and c.marquee.ready(c)
	return (not pad and event.ctrl_pressed) or not c.demo.cinema.gameplay_binding(event)


func _invite(band, seats):
	var other = _target(band, seats)
	if other:
		band.jam.control(KEY_J, other)
	else:
		var words = "Select a nearby reporter first" if seats else "Meet a reporter within 4 m"
		_notice(band.jam, words)


func _action(c, key, pad, bill):
	var band = c.demo.stand
	var jam = band.jam
	var stall = jam.press_street() and not c.demo.press.focus.is_empty()
	if jam.direction:
		key = _assignment(jam, key, pad, bill)
		if not key:
			return false
		_job(c, key)
	elif key == KEY_K and jam.edition and (not pad or bill or stall or jam.paper_until > jam.age):
		_issue(c)
	elif key in [KEY_J, KEY_BRACKETLEFT] and jam.press_street() and (bill or stall):
		var seats = candidates(band)
		if key == KEY_BRACKETLEFT:
			_select(band, seats)
			return true
		_invite(band, seats)
	else:
		return false
	c.marquee.showing = false
	c.consult = 5.
	return true


func handle(c, event):
	var pad = event is InputEventJoypadButton
	if not (event is InputEventKey or pad):
		return false
	var bill = c.marquee.showing
	var key = _keys(event, bill)
	if key not in [KEY_BRACKETLEFT, KEY_J, KEY_Y, KEY_K, KEY_N]:
		return false
	if not pad and event.shift_pressed and key == KEY_BRACKETLEFT:
		return false
	if not _filter(c, event, bill, pad):
		return false
	return _action(c, key, pad, bill)


func _assignment_text(jam, first, other):
	if jam.kind == jam.PITCH:
		if jam.direction == 2:
			return "Seat %d asks you to review Harukiya   ·   %s Join   %s Decline" % [
				jam.partner, first, other
			]
		return "Asked seat %d to cover Harukiya   ·   %s Cancel" % [jam.partner, other]
	return _task(jam, first, other)


func _task(jam, first, other):
	if _finished(jam):
		if jam.press_street() and _near(jam, jam.partner):
			return "Both stories in   ·   %s Print together" % first
		return "Meet seat %d on the street within 4 m   ·   Try the EXTRA stand" % jam.partner
	if _filed(jam):
		return "Filed   ·   Meet seat %d back on the street" % jam.partner
	if jam.where != _location(jam):
		return "Enter Vantry Arcade for a story" if jam.direction == 1 else "Review Harukiya inside"
	return ("%s Clock strike   %s Penny revolt" if jam.direction == 1
		else "%s Encore   %s Dancing tables") % [first, other]


func progress(jam):
	if jam.notice and jam.age < jam.until_time:
		return jam.notice
	var accept = jam.kind == jam.PITCH
	return _assignment_text(jam, Device.pick("Y" if accept else "J", "D-pad →"),
		Device.pick("N" if accept else "K", "D-pad ←"))


func line(c, bill, pad):
	if not _available(c):
		return ""
	var band = c.demo.stand
	var jam = band.jam
	var primary = ("Y" if bill else "→") if pad else "J"
	var other = ("X" if bill else "←") if pad else "K"
	var choose = "LB" if pad else "["
	if jam.direction:
		if not bill:
			return ""
		if jam.kind == jam.PITCH:
			return _assignment_text(jam, "Y", "X" if pad else "N")
		if pad and (_filed(jam) or jam.where != _location(jam)):
			return _task(jam, primary, other) + "   ·   X Cancel"
		return _task(jam, primary, other)
	return _advert(band, bill, primary, other, choose)


func _advert(band, bill, primary, other, choose):
	var jam = band.jam
	var tail = ""
	if jam.edition:
		tail = "   ·   %s %s" % [other, "Fold" if jam.paper_until > jam.age else "Read"]
	if not jam.press_street():
		return "Night Edition   ·   Meet at the EXTRA stand on the street" + tail if bill else ""
	var seats = candidates(band)
	var pick = _target(band, seats)
	if pick:
		return "Night Edition   ·   %s Ask seat %d%s%s" % [
			primary, pick, "   %s Next" % choose if seats.size() > 1 else "", tail
		]
	if seats:
		return "Night Edition   ·   %s Pick a reporter" % choose + tail
	return "Night Edition   ·   Two reporters within 4 m" + tail
