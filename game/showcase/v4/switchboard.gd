extends RefCounted
## The desk never announces who is trying to call. Each neighbour picks
## a visible partner independently, then confirms that seat by number.
const Sign = preload("res://showcase/v4/park_signs.gd")
var pad = false


func choices(jam):
	var seats = jam.roster.keys().filter(func(id): return jam.phone.nearby(jam, id))
	seats.sort()
	return seats


func review(jam, band):
	var seats = choices(jam)
	if not seats or (band.selected and not seats.has(band.selected)):
		jam.notice = "Find a free player within 12 m   ·   [   Next seat"
		jam.until_time = jam.age + 3.
		return
	jam.phone.reviewing = band.selected if band.selected else seats[0]


func handle(event, bill, band):
	var key = event is InputEventKey
	var gamepad = event is InputEventJoypadButton
	var jam = band.jam
	var phone = jam.phone
	if not key and not gamepad:
		return phone.reviewing and event is InputEventMouseButton
	var k = (event.keycode if event.keycode else event.physical_keycode) if key else -1
	var button = event.button_index if gamepad else -1
	var dial = (k == KEY_V and event.alt_pressed) or button == JOY_BUTTON_LEFT_STICK
	var press = k == KEY_BACKSLASH or button == JOY_BUTTON_LEFT_SHOULDER
	var source = event.device if gamepad else phone.KEYBOARD
	if not event.pressed:
		if press and phone.held_by == source:
			phone.release()
			return true
		return false
	if key and event.echo:
		return phone.reviewing or dial or (phone.target and press)
	if jam.desk.state or bill.menu or not jam.seat or bill.tucked():
		return false
	return action(bill, band, gamepad, dial, press, source, button, k)


func action(bill, band, gamepad, dial, press, source, button, k):
	var jam = band.jam
	var phone = jam.phone
	if dial:
		pad = gamepad
		if phone.target or phone.reviewing:
			phone.hang_up()
		elif not phone.waiting:
			review(jam, band)
		bill.consult = 3.
		return true
	if phone.reviewing:
		pad = gamepad
		if k == KEY_ESCAPE or button == JOY_BUTTON_B:
			phone.hang_up()
		elif k in [KEY_ENTER, KEY_KP_ENTER] or button == JOY_BUTTON_A:
			if phone.connect_to(jam, phone.reviewing):
				band.selected = phone.target
			else:
				phone.hang_up()
		elif k in [KEY_LEFT, KEY_RIGHT] or button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			var seats = choices(jam)
			if seats:
				var step = -1 if k == KEY_LEFT or button == JOY_BUTTON_DPAD_LEFT else 1
				phone.reviewing = seats[posmod(seats.find(phone.reviewing) + step, seats.size())]
		return true
	if phone.target and press:
		pad = gamepad
		phone.press(source, true)
		return true
	if phone.target and k in [KEY_F4, KEY_F5, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_ESCAPE]:
		phone.hang_up()
	return false


func paint(bill, jam):
	var phone = jam.phone
	var mid = bill.size * .5
	if phone.reviewing:
		bill.draw_rect(Rect2(Vector2.ZERO, bill.size), Color("08051985"))
		bill.plate(Rect2(mid - Vector2(299, 145), Vector2(598, 290)))
		for side in [-1, 1]:
			Sign.new(bill, mid + Vector2(250 * side, -96), 21.).paint("phone")
		bill.heading(mid + Vector2.UP * 94, "Vantry   /   Service Radiophone")
		bill.line(
			mid + Vector2.UP * 56,
			"Your seat   %02d      ·      ‹   Call seat   %02d   ›" % [jam.seat, phone.reviewing],
			bill.JADE, 20
		)
		bill.line(mid + Vector2.UP * 20, "Pick each other’s seats. Both agree. Stay within 12 m.")
		bill.line(mid + Vector2.DOWN * 6, "You’ll hear their voice. Your mic starts off.")
		var talk = "Hold LB to talk." if pad else "Hold \\ to talk."
		bill.line(mid + Vector2.DOWN * 30, talk + " Let go to mute.")
		bill.line(
			mid + Vector2.DOWN * 60, "The host relays unencrypted voice. Use a trusted network.",
			bill.CORAL, 15
		)
		bill.line(
			mid + Vector2.DOWN * 105,
			"D-pad   Seat     ·     A   Agree     ·     B   Cancel" if pad
			else "←  →   Seat     ·     Enter   Agree     ·     Esc   Cancel", bill.JADE
		)
		return
	var center = Vector2(mid.x, 39.)
	var tone = bill.JADE
	var state = "Waiting for seat %02d   ·   Mic off" % phone.target
	if phone.linked():
		var prompt = "Hold LB to talk" if pad else "Hold \\ to talk"
		state = "Seat %02d   ·   " % phone.target
		if phone.talking:
			state += "MIC ON   ·   Release to stop"
			tone = bill.CORAL
		else:
			state += "Listening   ·   " if phone.hearing else "Mic off   ·   "
			state += phone.caution if phone.caution else prompt
	bill.plate(Rect2(center - Vector2(242, 24), Vector2(484, 48)))
	bill.draw_circle(center + Vector2.LEFT * 216, 5., tone)
	bill.line(
		center + Vector2(7, 5), state + ("    /    L3   End" if pad else "    /    Alt V   End"),
		tone, 15, 419
	)
