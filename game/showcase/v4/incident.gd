extends RefCounted
## Carbon copy kept only by the local club host. The pending form is tied
## to this connection. A seat is never inferred from a position or a name.
enum { CLOSED, PICK, REVIEW, POSTING, RECEIPT }
const REPORT = 37
const WINDOW_MS = 90000
const SUBJECTS = ["Unwanted contact", "Disruptive play", "Unfair dealing", "Offensive conduct"]
const VENUES = {
	"roof": "Orison roof",
	"street": "Street",
	"shop": "Half Baked",
	"arcade": "Vantry Arcade",
	"bar": "Harukiya",
	"overlook": "Overlook",
	"car": "Observation car",
	"conservatory": "Conservatory",
	"luggage": "Left Luggage",
}
const INK = Color("252037")
const GREEN = Color("145354")
const RED = Color("943325")
const PAPER = Color("fff1cb")
var state = CLOSED
var prior_menu = false
var recent = {}
var options = []
var number = 0
var subject = 0
var result = 0
var delayed = false
var in_flight = false
var capture


# The street loads after the playbill. Its errand shortcut also uses D-pad
# down. A temporary last child takes the slip keys before venue shortcuts,
# without changing input order in the rest of the game.
class SlipInput:
	extends Node
	var bill

	func _input(event):
		if not is_instance_valid(bill) or not bill.visible or get_tree().paused:
			return
		var band = bill.demo.stand
		if not band.dedicated or not band.jam.desk.state:
			return
		if band.jam.desk.handle(event, bill, band) or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()


func release_keys():
	if is_instance_valid(capture):
		capture.set_process_input(false)
		capture.queue_free()
		capture = null


func observe(rows, seat):
	var now = Time.get_ticks_msec()
	for id in recent.keys():
		if now - recent[id][0] >= WINDOW_MS:
			recent.erase(id)
	for id in rows:
		if id == seat:
			continue
		recent.erase(id)
		recent[id] = [now, VENUES.get(rows[id][0], "Private")]
	while recent.size() > 64:
		recent.erase(recent.keys()[0])


func disconnect():
	release_keys()
	recent.clear()
	options.clear()
	in_flight = false
	if state == POSTING:
		state = RECEIPT
		result = -1
	elif state != RECEIPT:
		state = CLOSED


func fresh():
	return recent.has(number) and Time.get_ticks_msec() - recent[number][0] < WINDOW_MS


func begin(bill, band):
	prior_menu = bill.menu
	capture = SlipInput.new()
	capture.bill = bill
	bill.demo.add_child(capture)
	bill.menu = true
	options = recent.keys()
	options.reverse()
	number = 0
	if options:
		number = band.selected if band.selected in options else options[0]
	subject = 0
	result = 0
	delayed = false
	state = PICK


func close(bill):
	release_keys()
	bill.menu = prior_menu
	state = CLOSED
	options.clear()
	bill.consult = 4.


func send(jam):
	if not fresh():
		result = 33
		state = RECEIPT
		return
	if not jam.seat or jam.processing_order or not jam.command.is_empty():
		delayed = true
		return
	jam.ask(REPORT, number)
	if jam.command.size() != 10 or jam.command[0] != REPORT:
		delayed = true
		return
	jam.command[1] = subject + 1
	jam.command.encode_u32(2, 0)
	jam.offer = false
	state = POSTING


func reply(code):
	if in_flight:
		in_flight = false
		result = code if code >= 30 and code <= 34 else -1
		state = RECEIPT


func handle(event, bill, band):
	var key = event is InputEventKey
	var pad = event is InputEventJoypadButton
	if not key and not pad:
		return false
	if not event.pressed or (key and event.echo):
		return state != CLOSED and event.pressed
	var k = (event.keycode if event.keycode else event.physical_keycode) if key else -1
	var btn = event.button_index if pad else -1
	if state == CLOSED:
		var direct = k == KEY_BRACKETRIGHT and event.ctrl_pressed
		var desk = bill.menu and (k == KEY_R or btn == JOY_BUTTON_X)
		if bill.input_ip or not band.jam.seat or not (direct or desk):
			return false
		bill.Device.observe(event)
		bill.party.reset(bill.table)
		begin(bill, band)
		return true
	if key and event.alt_pressed and k == KEY_F4:
		return false
	bill.Device.observe(event)
	var back = k in [KEY_ESCAPE, KEY_F4] or btn == JOY_BUTTON_B
	var enter = k in [KEY_ENTER, KEY_KP_ENTER] or btn == JOY_BUTTON_A
	if state == POSTING:
		pass
	elif back or (state == RECEIPT and enter):
		if state == REVIEW:
			state = PICK
			delayed = false
		else:
			close(bill)
	elif state == REVIEW:
		if k == KEY_Y or btn == JOY_BUTTON_Y:
			send(band.jam)
	elif state == PICK and options:
		if k in [KEY_LEFT, KEY_RIGHT] or btn in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			var next = 1 if k == KEY_RIGHT or btn == JOY_BUTTON_DPAD_RIGHT else -1
			number = options[posmod(options.find(number) + next, options.size())]
		elif k in [KEY_UP, KEY_DOWN] or btn in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			var next = 1 if k == KEY_DOWN or btn == JOY_BUTTON_DPAD_DOWN else -1
			subject = posmod(subject + next, SUBJECTS.size())
		elif enter and fresh():
			state = REVIEW
	return true


func notice():
	match result:
		30:
			return ["Filed", "The host can review your report.", "You have blocked this household."]
		31:
			return [
				"Already filed", "One report per household in 24 hours.", "Your block is in place."
			]
		32:
			return [
				"Block only", "Report limit reached. Nothing was filed.", "Your block is in place."
			]
		33:
			return ["Expired", "That meeting is no longer recent.", "No report or new block."]
		34:
			return ["Returned", "The desk declined this slip.", "No report or new block."]
	return ["Unconfirmed", "No receipt from this club.", "Check your block before trying again."]


func ink(bill, y, words, tint = INK, points = 18, title = false):
	var font = bill.FONT if title else ThemeDB.fallback_font
	var scale = points
	while scale > 11 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, scale).x > 472:
		scale -= 1
	bill.draw_string(font, Vector2(-236, y), words, HORIZONTAL_ALIGNMENT_CENTER, 472, scale, tint)


func paint(bill):
	var scale = minf(1.12, minf(bill.size.x / 574., bill.size.y / 456.))
	bill.draw_rect(Rect2(Vector2.ZERO, bill.size), Color("100f25a0"))
	bill.draw_set_transform(bill.size * .5, 0., Vector2.ONE * scale)
	var paper = Rect2(-263, -205, 526, 410)
	bill.draw_rect(Rect2(paper.position + Vector2(7, 9), paper.size), Color("1d1221b0"))
	bill.draw_rect(Rect2(paper.position + Vector2(4, 5), paper.size), Color("78b5ac"))
	bill.draw_rect(paper, PAPER)
	bill.draw_rect(paper.grow(-10), GREEN, false, 2.)
	bill.draw_rect(paper.grow(-14), GREEN, false, 1.)
	for x in [-232, 232]:
		bill.draw_circle(Vector2(x, -156), 7., GREEN)
		bill.draw_circle(Vector2(x, -156), 4., PAPER)
	bill.draw_dashed_line(Vector2(-247, 128), Vector2(247, 128), GREEN, 1., 7.)
	ink(bill, -167, "O R I S O N   •   P R I V A T E    C L U B", GREEN, 13)
	ink(bill, -134, "The Steward’s Desk", INK, 27, true)
	var cancel = bill.Device.pick("Esc   Close", "B   Close")
	var guide = ""
	var action = cancel
	var seat_label = "Seat %d" % number
	if state == RECEIPT or state == POSTING:
		var note = ["Sending", "Waiting for a receipt…", ""] if state == POSTING else notice()
		var tone = GREEN if result in [30, 31] else RED
		bill.draw_rect(Rect2(-200, -66, 400, 58), tone, false, 3.)
		bill.draw_rect(Rect2(-196, -62, 392, 50), tone, false, 1.)
		ink(bill, -27, note[0].to_upper(), tone, 26, true)
		var category = "Earlier report unchanged" if result == 31 else SUBJECTS[subject]
		ink(bill, 29, seat_label + "   /   " + category, GREEN, 18)
		ink(bill, 69, note[1])
		ink(bill, 96, note[2])
		action = "" if state == POSTING else bill.Device.pick("Enter   Close", "A   Close")
		if result in [30, 31, 32]:
			guide = "Undoing a block leaves any report on file."
	elif not options:
		ink(bill, -35, "No recent neighbours", GREEN, 21, true)
		ink(bill, 9, "You can report someone for 90 seconds")
		ink(bill, 37, "after they leave your nearby group.")
	elif state == REVIEW:
		ink(bill, -79, "Report and block " + seat_label + "?", RED, 21, true)
		ink(bill, -46, SUBJECTS[subject], INK, 20)
		ink(bill, -2, "You’ll disappear from each other’s live play.")
		ink(bill, 29, "The host sees both seats, reason, time and venue.", INK, 17)
		ink(bill, 56, "No messages, recordings or exact positions.", INK, 17)
		ink(bill, 96, "Reports remain on the host’s PC for 30 days.", GREEN, 16)
		guide = (
			"A club action is pending. Try again shortly."
			if delayed
			else "The host decides what happens next."
		)
		action = bill.Device.pick(
			"Esc   Back        •        Y   Report and block",
			"B   Back        •        Y   Report and block"
		)
	else:
		var place = recent[number][1] if fresh() else "Expired"
		ink(bill, -89, "‹    " + seat_label + "     /     " + place + "    ›", GREEN, 22, true)
		var choices = "Recent neighbours   %d of %d" % [options.find(number) + 1, options.size()]
		ink(bill, -61, choices, INK, 15)
		for i in SUBJECTS.size():
			var y = -20 + i * 37
			if i == subject:
				bill.draw_rect(Rect2(-196, y - 24, 392, 33), GREEN)
				bill.draw_circle(Vector2(-177, y - 7), 4., PAPER)
			ink(bill, y, SUBJECTS[i], PAPER if i == subject else INK)
		guide = bill.Device.pick(
			"Left / Right   Seat      •      Up / Down   Reason",
			"D-pad   Left / Right   Seat      •      Up / Down   Reason"
		)
		if fresh():
			action += bill.Device.pick(
				"        •        Enter   Review", "        •        A   Review"
			)
		else:
			action = "Expired   •   " + cancel
	ink(bill, 151, guide, GREEN, 15)
	ink(bill, 179, action, INK, 17)
	bill.draw_set_transform(Vector2.ZERO)
