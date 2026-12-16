extends RefCounted
## One snapshot outstanding. Never decode an incoming record or a home roll
## as a postal sheet just because the player crossed a boundary in transit.
const DIAL = 1 << 25
const SHELL = 1 << 24
var audience = false
var next_song = false
var artist = 0
var recital = 0
var downbeat = 0.


static func in_court(p):
	return absf(p.y) < 1.1 and Vector2(p.x - 49., p.z + 139.).length_squared() < 225.


static func on_stage(p):
	return p.x >= 47.65 and p.x <= 50.98 and absf(p.z + 139.) < 3.25 and absf(p.y) < 1.1


const FILE = 29
const RECALL = 30
const BUY = 31
const YARD = Vector3(-33., -.18, 43.)
const HALL = Vector3(-161., -2., 175.)
var booth = 0
var waiting = 0
var sent_page = 0
var page = 0
var pages = 1
var ready = false
var own_id = 0
var own_tune = 0
var last = 0
var offers = [0, 0, 0, 0]
var pending = 0
var result_no = 0
var result = ""
var read_home = false


static func location(p):
	for c in [YARD, HALL]:
		if absf(c.y - p.y) < .86 and Vector2(c.x - p.x, c.z - p.z).length() < 3.28:
			return 1 if c.x == YARD.x else 2
	return 0


static func valid(code):
	if code < 1 or code > 0xffffff:
		return false
	var notes = 0
	for i in 8:
		if (code >> (3 * i)) & 7:
			notes += 1
	return notes >= 2


func update(place, pos, paused, private_home, radio):
	audience = not paused and not radio and place == "street" and in_court(pos)
	if not audience:
		artist = 0
		recital = 0
	if not audience or not on_stage(pos):
		next_song = false
	var here = location(pos) if not paused and place == "street" else 0
	if here != booth:
		booth = here
		page = 0
		pages = 1
		ready = false
		offers.fill(0)
	if not private_home:
		read_home = false


func submit(jam, op, target):
	if (
		not booth
		or not ready
		or pending
		or not jam.seat
		or jam.message
		or jam.processing_order
		or not jam.command.is_empty()
		or jam.direction
	):
		return false
	jam.ask(op, target)
	jam.command[1] = 0
	pending = op
	return true


func request(jam):
	if audience:
		waiting = 4
		var request_song = next_song
		next_song = false
		return SHELL | int(request_song)
	waiting = booth
	if booth:
		sent_page = page
		return DIAL | page
	if jam.home and not read_home and jam.kind != jam.VISIT and jam.command.is_empty():
		waiting = 3
		# Even a server without Songpost must resume normal music box updates.
		read_home = true
		return DIAL | jam.ROOM
	return 0


func receipt(jam, status):
	if not pending:
		return
	result_no += 1
	if status == 1:
		result = {
			FILE: "Filed for sale   ·   1¢",
			RECALL: "Withdrawn from sale",
			BUY: "1¢ paid   ·   Play it at home in 4B"
		}[pending]
	elif status == 6:
		result = "You need one club penny"
	elif status > 1 and status < jam.ERRORS.size():
		result = jam.ERRORS[status]
	else:
		result = "Check the counter again"
	pending = 0


func receive(data):
	var station = waiting
	waiting = 0
	var serial = data.decode_u32(8)
	if station == 4:
		artist = 0
		recital = 0
		if not audience or not serial:
			return true
		var score = data.decode_u32(28)
		var first = data.decode_double(32)
		if not valid(score) or not is_finite(first) or first < 0.:
			return false
		artist = serial
		recital = score
		downbeat = first
		return true
	if not serial:
		if station == booth:
			ready = false
		return true
	if (serial & 255) != station:
		ready = false
		return false
	var tune = data.decode_u32(36)
	if tune and not valid(tune):
		return false
	if station == 3:
		last = tune
		read_home = true
		return true
	if station != booth:
		return true
	var count = serial >> 8
	var sheet = data.decode_u32(40)
	if not count or count > 65536 or sheet >= count:
		return false
	for i in [28, 44, 52]:
		var key = data.decode_u32(i)
		var code = data.decode_u32(i + 4)
		if (key and not valid(code)) or (not key and code):
			return false
	own_id = data.decode_u32(28)
	own_tune = data.decode_u32(32)
	last = tune
	if sent_page != page:
		return true
	if sheet != (sent_page if sent_page < count else 0):
		return false
	pages = count
	page = sheet
	for i in 4:
		offers[i] = data.decode_u32(44 + 4 * i)
	ready = true
	return true
