extends "res://showcase/v4/plaza.gd"
## One outstanding request bounds queued snapshots in both club modes.
const OpenLine = preload("res://showcase/v4/open_line.gd")
var open_house = false
var award_tickets = Callable()
var social = PackedByteArray()
var social_key = 0
var queued_chorus = false
var sets = preload("res://showcase/v4/sit_in.gd").new()
const Walk = preload("res://showcase/v4/walk_link.gd")
const BathLink = preload("res://showcase/v4/bath_link.gd")
const GardenLink = preload("res://showcase/v4/garden_link.gd")
const Tower = preload("res://showcase/v4/tower_link.gd")
const Billiards = preload("res://showcase/v4/club_pool.gd")
const MUSIC_END = 28 + 32
const RADIO_END = MUSIC_END + 44
const POOL_START = RADIO_END + 23
const Concert = preload("res://showcase/v4/concert.gd")
const CURTAIN = POOL_START + Billiards.BYTES
const HEADER = CURTAIN + Concert.BYTES
# A free dial value opts this street snapshot in. Older clients and
# listeners tuned to WORN continue to get plain public poses.
const BOWER = 1 << 28
var footfalls = {}
var host_ip = ""
var confirmed_id = PackedByteArray()
var expected_id = PackedByteArray()
const GARDEN = 1 << 27
const WORKSHOP = 1 << 26
const Songpost = preload("res://showcase/v4/songpost_link.gd")
var post = Songpost.new()
const Pressings = preload("res://showcase/v4/pressings.gd")
var pressings = Pressings.new()
var resting = false
const Station = preload("res://showcase/v4/worn_link.gd")
var wyrm = preload("res://showcase/v4/wyrm_link.gd").new()
var dreams = preload("res://showcase/v4/dream_link.gd").new()
var walk = Walk.new()
var paper = preload("res://showcase/v4/paper_link.gd").new()
var midway = preload("res://showcase/v4/midway_link.gd").new()
var relevo = preload("res://showcase/v4/relevo_link.gd").new()
var orbit = preload("res://showcase/v4/orbit_link.gd").new()
var memory = preload("res://showcase/v4/memory_link.gd").new()
var memory_enabled = false
var parlour_enabled = false
var memory_opening = 0
var post_sort = preload("res://showcase/v4/post_link.gd").new()
var post_enabled = false
var post_opening = 0
var lift = preload("res://showcase/v4/lift_link.gd").new()
var lift_enabled = false
var call_board = false
var lift_opening = 0
var cabinets = [wyrm, paper, midway, relevo, orbit, memory, post_sort, lift]
var orbit_enabled = false
var orbit_opening = 0
var _probe_orbit = false
var _probed = false
# Roads opt in per connection. A 73-era club can still supply the daily duet.
const ROAD_BYTES = 64
const AVENUE_BYTES = 292
var avenue_data = PackedByteArray()
var _avenue_service = false
var _sky_request = PackedByteArray()
var _sky_expiry = -1.
var _sky_start = -1.
var sky_prize = PackedByteArray()
var sky_received = -1.
var traffic = PackedByteArray()
var traffic_at = -1.
var traffic_now = -1.
var _road_offset = 0.
var _road_sent = 0.
var _road_service = false
var _road_pending = false
var _next_probe = 0x57
var _tried_calls = false
var _cards_enabled = false
var outing = PackedByteArray()
var daily_key = 0
const DAILY_BYTES = 12
var phone = preload("res://showcase/v4/phone.gd").new()
var desk = preload("res://showcase/v4/incident.gd").new()
var baths = BathLink.new()
var florist = GardenLink.new()
var room_bouquet = 0
var relay = Tower.new()
var studio = Station.new()
const ENAMEL = 27
const PIN = 28
var workshop = false
var waiting_for_shop = false
var plate_ready = false
var plate = 0
var room_plate = 0
var samples = {}
var pinned = false
var striking = 0
var result_no = 0
var press_status = ""

var flowers = 0
var tending = -1
const STATIONS = [
	"Orison Roof",
	"Street",
	"Half Baked",
	"Vantry Arcade",
	"Harukiya",
	"Overlook",
	"Observation Car"
]
const SLOT = 32
var tuned = false
var choice = -1
var slot = -1
var radio_bar = 0
var source = 255
var serial = 0
var audience = 0
var favourite = 255
var votes = 0
var broadcast = PackedByteArray()
var theme = []


# "The Last Local": 16 bars in G pentatonic. Bell pickup, brushed
# backbeat, answering clarinet, four bars of trading and a turnaround.
func house_theme():
	if not theme.is_empty():
		return
	var phrases = [
		[0, -1, 1, 2, -1, 3, 2, -1],
		[1, -1, -1, 0, 2, -1, -1, 3],
		[4, 3, -1, 2, 1, -1, 0, -1],
		[2, -1, 1, -1, 0, -1, -1, -1],
		[2, -1, 3, 4, 5, -1, 4, -1],
		[3, -1, -1, 2, 1, -1, 2, -1],
		[0, 1, 2, -1, 3, 2, 1, -1],
		[0, -1, -1, -1, -1, 1, 2, 3]
	]
	for bar in 16:
		var score = PackedByteArray()
		score.resize(32)
		var root_note = [0, 0, 1, 0, 2, 1, 0, 2][bar % 8]
		score[8 + root_note] = 17
		score[8 + root_note + 2] = 68
		score[24] = 17
		score[29] = 68
		score[26] = 170 if bar >= 4 else 34
		if bar % 4 == 3:
			score[31] = 160
		for step in 8:
			var note = phrases[bar % 8][step]
			if note < 0:
				continue
			var reed = bar >= 4 and (bar < 8 or (bar + int(step / 4)) % 2 == 0)
			score[(16 if reed else 0) + note] |= 1 << step
		theme.append(score)


# An Overlook call can replace the disc every four seconds, including
# mid-slot. Do not spend its first beat on the previous packet's score.
func radio_beat():
	var span = int(4. / STEP)
	return clampi(floori(clock / STEP), radio_bar * span, (radio_bar + 1) * span - 1)


func air_score(beat):
	if source == Station.JINGLE:
		return Station.score(serial, bool(beat & 8))
	if slot < 0 or source != 255:
		return broadcast
	return theme[(beat >> 3) % 16]


func dial_off():
	tuned = false
	choice = -1


func read_station(data):
	slot = data.decode_u32(60)
	serial = data.decode_u32(64)
	source = data[68]
	audience = data[69]
	favourite = data[70]
	votes = data[71]
	broadcast = data.slice(72, RADIO_END)
	if source == 255:
		house_theme()
	return (
		(
			source == 255 or source < 7
			or (source == Station.JINGLE and Songpost.valid(serial))
		)
		and (favourite == 255 or favourite < 7)
		and audience <= CAP
		and votes <= audience
	)


var concert = Concert.new()
var billiards = Billiards.new()
const BLOCK = 15
const RESTORE = 16
var undo_until = -1.
var undo_ticket = 0
const INVITE = 13
const VISIT = 14
const GATHER = 67
const PARTY = 0x80
const WAITING_GUEST = 8
const BELLS = 23
const RING = 24
const FREIGHT = 25
const DISPATCH = 26
const FLOWERS = ["Iris", "Marigold", "Moonflower"]
const PIERS = ["Pier 9", "Pier 2", "Pier 5"]
var withdrawing = false
var freight_pay = 0
var key_file = "user://v4_house.key"
var previous_part = []
const PITCH = 17
const PRESS = 18
const ALTERNATE = 19
const PRINT = 20
const ISSUES = [5, 6, 9, 10]
var archive = 0
var reading = 0
var edition = 0
var paper_until = -1.
var press_snapshot = -10.
var paid_until = -1.
var kind = 0
var shared = false
var decor = 0
var badges = 0
var request = -1

const ITEMS = preload("res://showcase/v4/souvenir.gd").STOCK
const ERRORS = [
	"",
	"",
	"Collection changed • Try again",
	"Finish your offer first",
	"Stand within four metres",
	"Already owned",
	"Record at a new venue for 2¢",
	"Only the host can furnish 4B",
	"Pack both toys. Swap for a new one.",
	"Blocked for future visits • Shift [ to undo",
	"Block removed",
	"Block changed • Try again",
	"Seat no longer available",
	"Wait 5 min to earn more from papers.",
	"One purse is full • Spend some pennies first",
	"Check your assignment and return to the street to print",
	"Already filed • Meet your partner on the street",
	"Both homes need a music box.",
	"Bells pay once every 5 min.",
	"Meet on the Orison roof",
	"Meet at Left Luggage or the Conservatory",
	"Wait 5 min to earn more.",
	"Check the sign. Try the right desk.",
	"Step closer to the enamel press",
	"Stamp a plate before you share it",
	"Step up to the correct Songpost counter",
	"Punch at least two notes",
	"Recall your current tune first",
	"This tune is no longer for sale",
	"This is your latest tune already"
]
var secret
var revision = 0
var coins = 0
var owned = 0
var placed = 0
var stamps = 0
var direction = 0
var gift_item = 0
var partner = 0
var ticket = 0
var command = PackedByteArray()
var processing_order = false
var slip_pending := false
const Album = preload("res://showcase/v4/card_album.gd")
const CARD_GIVE = 60
const CARD_SWAP = 61
const CARD_SHOW = 66
var cards_ready = false
var cards_open = false
var card_item = 0
var card_request = -1
var card_order = 0
var card_counts = PackedByteArray()
var card_display = 0
var card_view = 0
var shelf = false
var item = 0
var home = false
const ROOM = 1 << 29
const PUNCH = 21
const HARMONY = 22
var roll = PackedByteArray()
var voices = 0
var editing = false
var column = 0
var listening = true
var notice = ""
var until_time = 0.


# Furniture positions are household preferences. An invited visitor borrows
# the host's positions only while both profiles agree on the active room.
const ARRANGE = 45
const CENTRED = 0x777777
const FITTING_TAG = 0x4b
var furnishings = CENTRED
var room_owner = -1
var layout_at = -10.
var fitting_order = false


# Shelf order is PrizeDisplay.IDS. A mask describes the visible toys only.
const GALLERY_TAG = 0x4c
var displayed_toys = 0
var borrowed_toys = 0
var room_pins = 0
var gallery_at = -10.
var gallery_visit = 0
var gallery_turn = false
var gallery_pending = false
var requested_visit = 0
var ring_request = 0
var ring_number = 0
var last_ring = 0
var ring_event = 0


func visit_key():
	if not open_house and layout_identity() >= 0 and kind == VISIT and shared:
		return ticket
	return 0


func clear_gallery():
	borrowed_toys = 0
	room_pins = 0
	gallery_at = -10.
	gallery_visit = 0
	ring_request = 0
	last_ring = 0
	ring_event = 0


func admire(slot):
	if (
		layout_identity() <= 0 or not gallery_visit or gallery_visit != visit_key()
		or age - gallery_at >= 1.5 or slot < 0 or slot >= 12
		or not (borrowed_toys & (1 << slot)) or ring_request
	):
		return
	ring_number = ring_number % 65535 + 1
	ring_request = (ring_number << 16) | ((slot + 1) << 12)


func gallery_poll():
	# Alternate with the original fitting request for older clubs.
	gallery_turn = not gallery_turn
	if not gallery_turn and not ring_request:
		command[1] = FITTING_TAG
		return
	gallery_pending = true
	command[1] = GALLERY_TAG
	requested_visit = visit_key()
	if requested_visit:
		command.encode_u32(6, requested_visit)
		command.encode_u32(2, displayed_toys if direction == 1 else ring_request)
	ring_request = 0


func read_gallery(score):
	var card = 0
	for i in 16:
		card |= (score[i + 16] >> 6) << (2 * i)
		score[i + 16] &= 63
	if not card:
		return true
	var tag = card >> 24
	var note = (card >> 17) & 15
	var toys = card & 0xfff
	if tag < GALLERY_TAG or tag > GALLERY_TAG + 2 or note > 12:
		return false
	if (note and not (toys & (1 << (note - 1)))) or (not note and card & 0xe00000):
		return false
	if tag == GALLERY_TAG and (note or toys):
		return false
	# Discard the old answer if a pause or the visit ended while in flight.
	if layout_identity() < 0 or requested_visit != visit_key():
		return true
	var expected = GALLERY_TAG + ((3 - direction) if requested_visit else 0)
	if tag != expected:
		clear_gallery()
		return true
	gallery_visit = requested_visit
	gallery_at = age
	borrowed_toys = toys
	room_pins = (card >> 12) & 31
	if note and last_ring != ((card >> 17) & 127):
		ring_event = note
	last_ring = (card >> 17) & 127
	return true


func layout_identity():
	if not home or resting or not seat or message:
		return -1
	if kind == VISIT and shared and direction == 2:
		return partner
	return 0


func clear_rails():
	clear_gallery()
	room_owner = -1
	furnishings = CENTRED
	layout_at = -10.
	if not command.is_empty() and command[0] == ARRANGE:
		command.clear()


func save_stop(piece, stop, expected):
	if (
		room_owner != 0 or layout_identity() != 0 or age - layout_at >= 1.5
		or processing_order or not command.is_empty() or revision != expected
		or piece < 0 or piece >= 6 or stop < 0 or stop > 14
		or not (placed & (1 << piece)) or (direction and (kind != VISIT or direction != 1))
	):
		return false
	ask(ARRANGE, stop)
	command[1] = piece
	return true


func read_rails(score):
	var word = 0
	for i in 16:
		word |= (score[i] >> 6) << (2 * i)
		score[i] &= 63
	if not word:
		# Normal, older club roll or a separate non-furniture command.
		return true
	if word >> 24 != FITTING_TAG:
		return false
	for i in 6:
		if ((word >> (4 * i)) & 15) == 15:
			return false
	if gallery_pending and not read_gallery(score):
		return false
	if layout_identity() >= 0:
		room_owner = layout_identity()
		furnishings = word & 0xffffff
		layout_at = age
	return true


func proof(n, role):
	if open_house:
		var domain = OpenLine.DOMAIN.to_utf8_buffer()
		return Crypto.new().hmac_digest(
			HashingContext.HASH_SHA256, domain, n + domain + role.to_utf8_buffer()
		)
	return Crypto.new().hmac_digest(
		HashingContext.HASH_SHA256, code.to_utf8_buffer(), n + ("club25" + role).to_utf8_buffer()
	)


func household_key_path():
	return OpenLine.PROFILE if open_house and key_file == "user://v4_house.key" else key_file


func household():
	return {
		"stock": 0,
		"cases": 0,
		"instrument": self,
		"installed": decor if shared and kind == VISIT else placed,
		"stamps": badges if shared and kind == VISIT else stamps
	}


func identity():
	var path = household_key_path()
	var local
	if FileAccess.file_exists(path):
		local = FileAccess.get_file_as_bytes(path)
		if local.size() != 32:
			return false
	elif not expected_id.is_empty():
		# A redial can recover an existing home only. Never replace a missing key.
		return false
	else:
		local = Crypto.new().generate_random_bytes(32)
		var f = FileAccess.open(path, FileAccess.WRITE)
		if not f:
			return false
		f.store_buffer(local)
		f.close()
		if FileAccess.get_file_as_bytes(path) != local:
			return false
	var salt = challenge.slice(0, 16)
	if open_house:
		salt = OpenLine.DOMAIN.to_utf8_buffer() + salt
	secret = Crypto.new().hmac_digest(HashingContext.HASH_SHA256, local, salt)
	var hash = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(secret)
	confirmed_id = hash.finish()
	if not expected_id.is_empty() and confirmed_id != expected_id:
		return false
	return net.put_data(confirmed_id) == OK


func _reset_cards():
	if cards_open:
		shelf = false
	cards_open = false
	cards_ready = false
	card_counts.clear()
	card_display = 0
	card_view = 0
	card_item = 0
	card_request = -1
	card_order = 0


func card_offer():
	return kind >= CARD_GIVE and kind < CARD_SHOW


func _read_book(data):
	if data[5] > 5 or data[6] > 5 or (data[5] and not data[data[5] - 1]):
		return false
	for i in 5:
		if data[i] > 99:
			return false
		if cards_ready and data[i] > card_counts[i]:
			notice = "+1   %s   •   F8 then Tab for cards" % Album.Art.TITLES[i]
			until_time = age + 4.
	card_counts = data.slice(0, 5)
	card_display = data[5]
	card_view = data[6] if kind == VISIT and shared and direction == 2 else 0
	cards_ready = true
	return true


func ask(op, target = 0):
	if open_house and OpenLine.restricted(op):
		return
	if command.size() or processing_order or not seat:
		return
	command.resize(10)
	command[0] = op
	command[1] = gift_item if op in [5, 6] else item
	if op >= CARD_GIVE and op <= CARD_SHOW:
		card_order = op
		command[1] = 5 if op == CARD_SHOW and card_display == card_item + 1 else card_item
	elif op == GATHER:
		command[1] = 0
	elif op == PUNCH:
		command[1] = column
	elif op == HARMONY:
		command[1] = int(not (voices & direction))
	command.encode_u32(2, revision)
	command.encode_u32(6, target)
	notice = ""


func commission(op, design):
	if (
		not workshop or not plate_ready or message or not seat or striking
		or processing_order or not command.is_empty() or op not in [ENAMEL, PIN]
		or design < int(op == ENAMEL) or design > 512
	):
		return false
	ask(op, design)
	command[1] = 0
	striking = op
	return true


func read_press(data):
	var state = data.decode_u32(8)
	var code = state & 1023
	if code > 512 or state > 1536 or (state & 1024 and not code):
		return false
	var rail = {}
	for i in 4:
		var maker = data.decode_u32(28 + i * 8)
		var sample = data.decode_u32(32 + i * 8)
		if not maker and not sample:
			continue
		if not maker or maker == seat or rail.has(maker) or not sample or sample > 512:
			return false
		if not muted.has(maker):
			rail[maker] = sample
	if workshop:
		plate = code
		plate_ready = true
		pinned = bool(state & 1024)
		samples = rail
	return true


func privacy(k, selected):
	if processing_order or command.size():
		return
	if k == KEY_BRACKETRIGHT:
		undo_until = -1.
		if selected:
			ask(BLOCK, selected)
		else:
			notice = "Use [ to select a musician first"
			until_time = age + 2.
	elif direction or not ticket:
		notice = "End the offer or visit first" if direction else "No blocks to undo"
		until_time = age + 2.
	elif age < undo_until and ticket == undo_ticket:
		undo_until = -1.
		ask(RESTORE, ticket)
	else:
		undo_ticket = ticket
		undo_until = age + 4.
		notice = "Shift [ again to undo your last block"
		until_time = undo_until


func current_paper():
	return seat and not message and latest >= 0 and age - press_snapshot < 1.5


func press_street():
	return where == "street" and here.size() > 1 and absf(here[1].y) <= 4.


func leaf(dir):
	var index = ISSUES.find(reading)
	for j in ISSUES.size():
		index = posmod(index + dir, ISSUES.size())
		if archive & (1 << index):
			reading = ISSUES[index]
			break
	paper_until = age + 12.


func can_write():
	return home and voices and placed & 32 and (not direction or (kind == VISIT and direction == 1))


func music_key(k):
	if k == KEY_H and can_write():
		editing = not editing
		shelf = false
		notice = ""
		return true
	if home and voices and k == KEY_U and shared and not gathering():
		ask(HARMONY, ticket)
		return true
	if home and k == KEY_P and (
		pressings.active >= 0 or voices and (decor if shared and kind == VISIT else placed) & 32
	):
		listening = not listening
		return true
	if not editing:
		return false
	if k == KEY_ESCAPE:
		editing = false
	elif k in [KEY_COMMA, KEY_PERIOD]:
		column = posmod(column + (1 if k == KEY_PERIOD else -1), 16)
	elif k >= KEY_0 and k <= KEY_6:
		if processing_order or command.size():
			notice = "The punch is still moving"
			until_time = age + 1.
		else:
			ask(PUNCH, 0 if k == KEY_0 else roll[column] ^ (1 << (k - KEY_1)))
	elif k == KEY_F8:
		editing = false
		return false
	else:
		return k in [KEY_7, KEY_8, KEY_9]
	return true


# The inviter keeps the station they signed up in. The other player crosses
# the tracks. Only the server advances the order or changes either balance.
func working_porter():
	return (direction == 1) == (badges == 1)


func freight_hall():
	return "luggage" if working_porter() else "conservatory"


func freight_turn():
	return (
		kind == DISPATCH and seat and not message and shared
		and where == freight_hall() and working_porter() == bool(gift_item % 2)
	)


func dispatch(counter):
	if (
		not freight_turn() or counter != decor or withdrawing
		or processing_order or not command.is_empty()
	):
		return false
	ask(DISPATCH, ticket)
	command[1] = counter
	return true


func shipment():
	var place = "Left Luggage" if working_porter() else "Conservatory"
	if kind == FREIGHT:
		if direction == 2:
			return "Help at %s with %d?   •   Y Yes   N No" % [place, partner]
		return "Asked player %d   •   N Stop" % partner
	if withdrawing:
		return "Job ends now"
	if where != freight_hall():
		return ("Follow the notes to " if where == "street" else "Go to ") + place
	if not shared:
		return "Waiting for your partner at " + ("the Conservatory" if working_porter() else "Left Luggage")
	var flower = FLOWERS[decor]
	var pier = PIERS[decor]
	if freight_turn():
		return ("Pack the %s for %s" % [flower, pier]) if working_porter() else "Pick the " + flower
	return ("Waiting for " + flower) if working_porter() else "Sent to the porter   •   " + pier


func gathering():
	return kind in [INVITE, VISIT] and (gift_item & PARTY) != 0


func _invite_guest(selected):
	if not parlour_enabled:
		notice = "This club only has visits for two."
	elif direction and not (kind == VISIT and gathering() and direction == 1):
		notice = "Finish this visit or trade first."
	elif direction and (gift_item & WAITING_GUEST):
		notice = "Wait for your pal to answer."
	elif direction and (gift_item & 7) == 4:
		notice = "All four spots are full!"
	elif home:
		notice = "Meet outside 4B to ask friends over."
	elif not selected or muted.has(selected) or (direction and partner == selected):
		notice = "[   Pick another pal nearby."
	else:
		ask(GATHER, selected)
		return
	until_time = age + 3.


func _last_trade(code: int) -> String:
	if code == 100:
		return "No trades on file yet."
	if code < 101 or code > 184 or code == 149:
		return "No trade slip here. Check your collection."
	var cards := code > 149
	var width := 6 if cards else 7
	var pair := code - (149 if cards else 100)
	var gave := floori(float(pair) / width)
	var got := pair % width
	var parts := PackedStringArray()
	if gave:
		parts.append("Gave " + (Album.PINS[gave-1][0] if cards else ITEMS[gave-1]))
	if got:
		parts.append("Got " + (Album.PINS[got-1][0] if cards else ITEMS[got-1]))
	return ("Last cards" if cards else "Last trade") + "   •   " + "   •   ".join(parts)


func control(k, selected, shifted = false):
	if k == KEY_F8 and shifted and not open_house and not direction and not editing:
		if seat and not processing_order and command.is_empty() and not phone.target:
			command.resize(10)
			command.fill(0)
			command[1] = 0x59
			shelf = true
			cards_open = false
			notice = ""
		return true
	if open_house and sets.mine >= 0 and k in [KEY_B, KEY_F9, KEY_F10, KEY_J]:
		notice = "Finish the set or press Home then Backspace to leave"
		until_time = age + 3.
		return true
	if open_house and (k == KEY_V or shelf and k in [KEY_F2, KEY_F3]):
		notice = "Gifts, trades and visits are for private clubs"
		until_time = age + 3.
		return true
	if (workshop or post.booth or post.audience) and k in [KEY_B, KEY_F9, KEY_F10]:
		return true
	if kind in [FREIGHT, DISPATCH]:
		if k == KEY_N:
			# A delivery may replace our ticket while the cancel is in flight.
			withdrawing = true
			ask(6, ticket)
			return true
		if k == KEY_Y and kind == FREIGHT and direction == 2 and not muted.has(partner):
			ask(5, ticket)
			return true
		if k in [KEY_F8, KEY_J, KEY_K, KEY_Y, KEY_V]:
			return true
	if k == KEY_J and where in HALLS and not direction and not shelf:
		if selected and not muted.has(selected):
			ask(FREIGHT, selected)
		else:
			notice = "[   Pick a pal in this room"
			until_time = age + 3.
		return true
	if shelf and cards_ready and not card_offer() and Album.control(self, k, selected):
		return true
	if music_key(k):
		return true
	if kind == RING and k in [KEY_B, KEY_F8, KEY_F9, KEY_F10, KEY_9]:
		return true
	if k == KEY_J and not direction and not shelf and where == "roof":
		if selected and not muted.has(selected):
			ask(BELLS, selected)
		else:
			notice = "[   Choose a bell partner"
			until_time = age + 3.
	elif k == KEY_B and not shifted and where in PLACES and where not in HALLS:
		if tuned:
			dial_off()
		else:
			tuned = true
			playback = false
			offer = false
			notice = ""
	elif k == KEY_B and shifted and tuned:
		if record:
			choice = -1 if choice == slot else slot
		else:
			notice = "No local record yet • B to return to the jam"
			until_time = age + 2.
	elif k == KEY_F8:
		shelf = not shelf
		cards_open = false
		card_item = 0
		card_request = -1
		notice = ""
	elif k in [KEY_J, KEY_K] and kind == PRESS:
		if where == "street" and k == KEY_J:
			if press_street():
				ask(PRINT, ticket)
			else:
				notice = "Meet on the street above the station"
				until_time = age + 3.
		else:
			ask(PRESS if k == KEY_J else ALTERNATE, ticket)
	elif k == KEY_J and not direction and press_street():
		if selected and not muted.has(selected):
			ask(PITCH, selected)
		else:
			notice = "Use [ to choose a nearby reporter"
			until_time = age + 3.
	elif not shelf and not direction and paper_until > age and k in [KEY_COMMA, KEY_PERIOD]:
		leaf(-1 if k == KEY_COMMA else 1)
	elif k == KEY_K and not direction and edition:
		reading = edition
		paper_until = -1. if paper_until > age else age + 12.
	elif k == KEY_V and shifted:
		_invite_guest(selected)
	elif k == KEY_V and selected and not direction and not muted.has(selected):
		ask(INVITE, selected)
	elif (
		k == KEY_Y
		and direction == 2
		and kind not in [VISIT, PRESS, RING, FREIGHT, DISPATCH]
		and not muted.has(partner)
	):
		ask(5, ticket)
	elif k == KEY_N and direction:
		ask(6, ticket)
	elif shelf:
		match k:
			KEY_COMMA, KEY_PERIOD:
				item = posmod(item + (1 if k == KEY_PERIOD else -1), 6)
				request = -1
				notice = ""
			KEY_ENTER, KEY_KP_ENTER:
				if not (owned & (1 << item)):
					ask(1)
				elif home and not (kind == VISIT and direction == 2):
					ask(3 if placed & (1 << item) else 2)
			KEY_F2:
				if selected and not direction:
					request = (request + 2) % 7 - 1
					while request >= 0 and owned & (1 << request):
						request = (request + 2) % 7 - 1
					notice = ""
			KEY_F3:
				if (
					selected
					and not muted.has(selected)
					and owned & (1 << item)
					and not (placed & (1 << item))
				):
					ask(4 if request < 0 else 7 + request, selected)
			KEY_ESCAPE:
				shelf = false
			_:
				return false
	else:
		return false
	return true


func _party_caption():
	if kind == INVITE:
		if direction == 2:
			return "Seat %d invites you to 4B   •   Up to 4   •   Y Join   N Pass" % partner
		return "Asked seat %d to join a group in 4B   •   N Cancel" % partner
	var size = gift_item & 7
	if direction == 2:
		var status = "With" if shared else "Meet"
		return "%s seat %d in 4B   •   %d of 4   •   N Leave" % [status, partner, size]
	var action = "Meet in 4B"
	if shared:
		action = "P Sound" if voices and decor & 32 else "Show your toys"
	elif gift_item & WAITING_GUEST:
		action = "Waiting for a reply"
	elif size < 4 and not home:
		action = "[ Pick   Shift V Add   •   Go to 4B"
	return "4B   •   %d of 4   •   %s   •   N End" % [size, action]


func caption(selected):
	if card_offer():
		return Album.terms(self)
	if not editing and kind != VISIT and (processing_order or command.size()):
		return "Waiting for the club…"
	if notice != "" and age < until_time:
		return notice
	if kind in [FREIGHT, DISPATCH]:
		return shipment()
	if kind == BELLS:
		if direction == 2:
			return "Ring the roof bells with seat %d?   ·   Y Join   N Decline" % partner
		return "Asked seat %d to ring   ·   N Cancel" % partner
	if kind == RING:
		if badges:
			return "Together   ·   %d / 8 beats" % badges
		if pattern == decor:
			return "Your part is ready   ·   Waiting for seat %d" % partner
		var keys = ""
		for i in 8:
			if (pattern ^ decor) & (1 << i):
				keys += "  %d" % (i + 1)
		return "Press these keys" + keys
	if kind == PITCH:
		if direction == 2:
			return "Seat %d needs a bar critic • 2¢ each • Y Join   N Decline" % partner
		return "Asked seat %d to cover the bar • N Cancel" % partner
	if kind == PRESS:
		var lead = direction == 1
		var arcade = gift_item & 3
		var bar = gift_item >> 2
		if arcade and bar:
			return "Meet seat %d on the street within 4 m • J Print" % partner
		if arcade if lead else bar:
			return "Story filed • Meet seat %d on the street" % partner
		if lead:
			return (
				"J Clock strike   K Penny revolt"
				if where == "arcade"
				else "Go inside Vantry Arcade to file your story"
			)
		return (
			"J Encore   K Dancing tables"
			if where == "bar"
			else "Enter Harukiya and file the bar review"
		)
	if editing:
		return "1–6   Punch or lift   ·   0   Clear beat   ·   , .   Move   ·   H   Done"
	if gathering():
		return _party_caption()
	if kind == VISIT:
		if shared and voices and decor & 32:
			var state = (
				"Duet"
				if voices == 7
				else ("Waiting" if voices & direction else ("Invited" if voices > 4 else "Solo"))
			)
			return (
				"Seat %d   ·   %s   ·   U %s   ·   P Sound   ·   N Leave"
				% [partner, state, "Withdraw" if voices & direction else "Share roll"]
			)
		if shared:
			return (
				("Hosting seat %d in 4B" if direction == 1 else "Visiting seat %d in 4B") % partner
				+ "   •   N End visit"
			)
		return "Meet seat %d in Orison 4B   •   N Cancel visit" % partner
	if kind == INVITE:
		if direction == 2:
			return "Visit seat %d in 4B?   •   Y Accept   N Decline" % partner
		return "Invited seat %d to 4B   •   N Cancel" % partner
	if kind >= 7:
		var wanted = ITEMS[kind - 7]
		if direction == 2:
			return "Give %s for %s?   Y Trade   N Decline" % [wanted, ITEMS[gift_item]]
		return "Offered %s for %s   •   N Cancel" % [ITEMS[gift_item], wanted]
	if direction == 2:
		return "Seat %d offers %s   •   Y Accept   N Decline" % [partner, ITEMS[gift_item]]
	if direction == 1:
		return "Offering %s to seat %d   •   N Cancel" % [ITEMS[gift_item], partner]
	if home and voices and placed & 32 and not shelf:
		return "H   Write a roll   ·   P   " + ("Quiet" if listening else "Listen")
	if not shelf:
		return ""
	var bit = 1 << item
	if not owned & bit:
		return "Enter   Buy for 2¢   •   F8 Close"
	if placed & bit:
		return "Enter   Pack away" if home else "Installed at 4B"
	if home:
		return "Enter   Install in your room"
	if open_house:
		return "Visit 4B to install"
	if selected:
		var terms = "Gift" if request < 0 else "For " + ITEMS[request]
		return "%s   •   F2 Pick trade   F3 Ask player %d" % [terms, selected]
	return "Visit 4B to install   •   [ Select a neighbour for a gift"


var stage = 0
var challenge
var pending = false
var sent = 0.
var buffer = PackedByteArray()
var offer = false
var playback = false
var record = 0
var tracks = PackedByteArray()
var where = ""


func at_cabinet():
	for link in cabinets:
		if link.at_glass:
			return true
	return false


func watching_cabinet():
	for link in cabinets:
		if link.facing:
			return true
	return false


func connect_club(address, invite):
	host_ip = address
	code = "" if open_house else invite
	if open_house:
		phone.reset()
		phone = OpenLine.NoPhone.new()
	# Only an explicit loopback address qualifies for local cleartext testing.
	net = OpenLine.new() if open_house and address != "127.0.0.1" else StreamPeerTCP.new()
	var err = net.connect_to_host(address, 29442)
	if err != OK:
		fail()
	return err


func stop():
	clear_rails()
	fitting_order = false
	social.clear()
	social_key = 0
	queued_chorus = false
	sets.reset(self)
	orbit_enabled = false
	orbit_opening = 0
	_probe_orbit = false
	_probed = false
	_road_service = false
	_road_pending = false
	_avenue_service = false
	_sky_request.clear()
	sky_prize.clear()
	_next_probe = 0x57
	_tried_calls = false
	_cards_enabled = false
	memory_enabled = false
	parlour_enabled = false
	post_enabled = false
	lift_enabled = false
	call_board = false
	memory_opening = 0
	post_opening = 0
	lift_opening = 0
	_reset_cards()
	_clear_traffic()
	outing.clear()
	daily_key = 0
	phone.reset()
	for link in cabinets:
		link.reset()
	dreams.reset()
	walk = Walk.new()
	desk.disconnect()
	host_ip = ""
	secret = null
	challenge = null
	confirmed_id = PackedByteArray()
	expected_id = PackedByteArray()
	command.clear()
	slip_pending = false
	buffer.clear()
	post = Songpost.new()
	pressings = Pressings.new()
	studio = Station.new()
	baths = BathLink.new()
	florist = GardenLink.new()
	room_bouquet = 0
	relay = Tower.new()
	footfalls.clear()
	flowers = 0
	tending = -1
	concert.leave()
	dial_off()
	billiards.detach()
	if net:
		net.disconnect_from_host()
		net = null
	super()


func fail():
	clear_rails()
	fitting_order = false
	social.clear()
	social_key = 0
	queued_chorus = false
	sets.reset(self)
	orbit_enabled = false
	orbit_opening = 0
	_probe_orbit = false
	_probed = false
	_road_service = false
	_road_pending = false
	_avenue_service = false
	_sky_request.clear()
	sky_prize.clear()
	_next_probe = 0x57
	_tried_calls = false
	_cards_enabled = false
	memory_enabled = false
	parlour_enabled = false
	post_enabled = false
	lift_enabled = false
	call_board = false
	memory_opening = 0
	post_opening = 0
	lift_opening = 0
	_reset_cards()
	_clear_traffic()
	outing.clear()
	daily_key = 0
	phone.reset()
	for link in cabinets:
		link.reset()
	dreams.reset()
	walk = Walk.new()
	desk.disconnect()
	post = Songpost.new()
	pressings = Pressings.new()
	studio = Station.new()
	baths = BathLink.new()
	florist = GardenLink.new()
	room_bouquet = 0
	relay = Tower.new()
	footfalls.clear()
	flowers = 0
	tending = -1
	concert.leave()
	dial_off()
	billiards.detach()
	net.disconnect_from_host()
	message = "Club offline, full or invitation declined   •   F4"
	if open_house:
		message = "Open House unavailable   /   F4"
	roster.clear()
	seat = 0
	playback = false
	offer = false


func take(n):
	var data = buffer.slice(0, n)
	buffer = buffer.slice(n)
	return data


func offer_sky(request: PackedByteArray):
	if net and seat and _avenue_service and where in ["roof", "street"] and request.size() == 10:
		_sky_request = request
		_sky_start = age
		_sky_expiry = age + .44


func _clear_traffic():
	avenue_data.clear()
	traffic.clear()
	traffic_at = -1.
	traffic_now = -1.


func _read_traffic(frame, at, avenue):
	if _avenue_service:
		if frame[0] == 0:
			if avenue.count(0) != AVENUE_BYTES:
				return false
		elif avenue[0] != 1 or avenue[1] > 12 or avenue[2] > 12 or avenue[3]:
			return false
	if frame[0] == 0:
		if frame.count(0) != ROAD_BYTES:
			return false
		_clear_traffic()
		return true
	if frame[0] != 1:
		return false
	for i in 21:
		if frame.decode_u16(1 + 3 * i) > 41437 or (frame[3 + 3 * i] & 63) > 56:
			return false
	var stamp = Time.get_ticks_usec() * .000001
	var elapsed = stamp - _road_sent
	if where == "street" and not resting and elapsed >= 0. and elapsed < .55:
		# The engine caps simulation time on slow frames. A capped clock
		# used to lag, then jump ahead, independently on each street.
		# Fit the club stamp to this PC's steady timer instead. Filter
		# round-trip jitter without stretching the time between ticks.
		var offset = at + minf(.15, elapsed * .5) - stamp
		_road_offset = offset if traffic_at < 0. else lerpf(_road_offset, offset, .1)
		traffic_now = stamp + _road_offset
		traffic = frame
		avenue_data = avenue
		traffic_at = at
	return true


func snapshot(data):
	var zone = data[6]
	var packed = data.slice(HEADER)
	var strikes = {}
	# The server can mark a street pose with one fresh footfall for this
	# listener. Strip it here, before the common pose validator runs.
	for offset in range(0, packed.size(), 28):
		var place = packed[offset + 20]
		if place < 32 or place >= 254:
			continue
		var key = (place >> 5) - 1
		if (place & 31) != PLACES.find("street") or key >= 5:
			return false
		packed[offset + 20] = place & 31
		strikes[packed.decode_u32(offset)] = key
	var rows = expand_rows(packed, true)
	var seconds = data.decode_double(12)
	var calendar = data.decode_double(20)
	if (
		rows == null
		or data[4] > CAP
		or data[4] < 1
		or data[5] > data[4]
		or (zone < 254 and zone >= PLACES.size())
		or not is_finite(seconds)
		or seconds < 0
		or not is_finite(calendar)
		or calendar < 0
		or calendar > 530000
	):
		return false
	for id in rows:
		if not valid(rows[id], true):
			return false
	var number = data.decode_u32(0)
	if not number or (seat and number != seat):
		return false
	radio_bar = floori(seconds / 4.)
	if not read_station(data):
		return false
	var household = data.slice(RADIO_END, POOL_START)
	var prev_kind = kind
	var was_sharing = shared and kind == VISIT
	var previous_ticket = ticket
	revision = household.decode_u32(0)
	coins = household[4]
	owned = household[5]
	placed = household[6]
	stamps = household[7]
	var status = household[8]
	if slip_pending:
		slip_pending = false
		if shelf and not household[9]:
			notice = _last_trade(status)
			until_time = age + 6.
	desk.reply(status)
	var postal_order = processing_order and post.pending != 0
	if processing_order:
		processing_order = false
		if fitting_order:
			fitting_order = false
			if status == 1 and home and not resting:
				notice = "4B   ·   Fitted"
				until_time = age + 1.3
		post.receipt(self, status)
		if striking:
			result_no += 1
			press_status = "Check your plate at the press"
			if status == 1:
				if striking == ENAMEL:
					press_status = "Delivered to 4B   •   1¢ paid"
				else:
					press_status = "On the sample rail" if data.decode_u32(8) & 1024 else "Taken off the rail"
			elif status > 1 and status < ERRORS.size():
				press_status = ERRORS[status]
			striking = 0
	if status > 1 and status < ERRORS.size() and not postal_order:
		notice = ERRORS[status]
		until_time = age + 2.
	if card_order and command.is_empty():
		if status > 1:
			notice = Album.failure(status)
			until_time = age + 3.
		card_order = 0
	direction = household[9]
	gift_item = household[10]
	partner = household.decode_u32(11)
	ticket = household.decode_u32(15)
	kind = household[19]
	if open_house and (OpenLine.restricted(kind) or (direction and not kind)):
		return false
	shared = bool(household[20])
	if room_owner != layout_identity():
		clear_rails()
	elif gallery_visit != visit_key():
		clear_gallery()
	if was_sharing and (not shared or kind != VISIT or ticket != previous_ticket):
		# A turntable poll can report a departure before the next piano score.
		# Invalidate the borrowed roll and sign even on that intervening frame.
		_quiet_flat()
	decor = household[21]
	badges = household[22]
	if kind in [FREIGHT, DISPATCH]:
		if direction not in [1, 2] or not ticket or not partner or partner == number:
			return false
		if decor > 2 or badges > 1 or household[20] > 1:
			return false
		shelf = false
		if kind != prev_kind:
			notice = ""
		if withdrawing:
			ask(6, ticket)
	else:
		withdrawing = false
	if status == 1:
		request = -1
	if direction and muted.has(partner):
		ask(6, ticket)
	if card_offer():
		if (not _cards_enabled or gift_item >= 5 or kind == CARD_SWAP + gift_item or shared
				or direction not in [1, 2] or not ticket or not partner or partner == number):
			return false
	elif kind == PRESS:
		if (gift_item & 3) > 2 or gift_item >> 2 > 2:
			return false
	elif gathering():
		if (not parlour_enabled or open_house or direction not in [1, 2]
				or not ticket or not partner or partner == number):
			return false
		var size = gift_item & 7
		var waiting = gift_item & WAITING_GUEST
		if (gift_item != (PARTY | waiting | size) or size < 2 or size > 4
				or (waiting and (kind == INVITE or size == 4)) or (shared and kind == INVITE)):
			return false
	elif gift_item >= 6:
		return false
	if kind == RING and prev_kind != RING:
		previous_part = [instrument, pattern]
		dial_off()
		offer = false
		playback = false
		shelf = false
		paper_until = -1.
		instrument = 0
		pattern = 0
		notice = ""
	elif prev_kind == RING and kind != RING and previous_part.size() == 2:
		instrument = previous_part[0]
		pattern = previous_part[1]
		previous_part.clear()
		if status <= 1:
			notice = "Bell shift ended"
			until_time = age + 2.
	if not direction:
		edition = decor & 15
		archive = decor >> 4
		if edition:
			if not edition in ISSUES or not (archive & (1 << ISSUES.find(edition))):
				return false
		elif archive:
			return false
		if badges == 3:
			freight_pay += 1
			notice = "3 bags sent!   •   2¢ each"
			until_time = age + 4.
		elif prev_kind in [FREIGHT, DISPATCH] and status <= 1:
			notice = "Night Freight   •   Job done"
			until_time = age + 3.
		elif badges == 2:
			notice = "Roof bells   ·   Paid 2¢ each"
			until_time = age + 4.
		elif prev_kind == PRESS or badges:
			if edition and badges:
				notice = ""
				reading = edition
				paid_until = age + 7.
				paper_until = paid_until
			elif status <= 1:
				notice = "Night Edition closed • No pay this time"
				until_time = age + 3.
	else:
		paper_until = -1.
	if direction > 2 or (kind > VISIT and not card_offer() and kind not in [PITCH, PRESS, BELLS, RING, FREIGHT, DISPATCH]):
		return false
	if not billiards.read(data.slice(POOL_START, CURTAIN), number, muted):
		return false
	if not concert.read(data.slice(CURTAIN, HEADER), CAP):
		return false
	seat = number
	footfalls = strikes
	count = data[4]
	roster = rows
	desk.observe(rows, seat)
	minute = calendar
	var target = seconds + minf(.15, (age - sent) * .5)
	clock = target if latest < 0 or absf(clock - target) > .35 else lerpf(clock, target, .2)
	latest += 1
	press_snapshot = sent
	pressings.refresh(self, resting)
	if pressings.waiting:
		return pressings.receive(data, self, status)
	if post.waiting:
		if post.waiting != 3:
			voices = 0
			record = 0
			tracks.clear()
		return post.receive(data)
	voices = 0
	if baths.waiting:
		record = 0
		tracks.clear()
		return zone == PLACES.find("overlook") and baths.receive(data)
	if florist.waiting:
		record = 0
		tracks.clear()
		return zone == PLACES.find("overlook") and florist.receive(data)
	if relay.waiting:
		record = 0
		tracks.clear()
		return zone == PLACES.find("overlook") and relay.receive(data)
	if studio.waiting:
		record = 0
		tracks.clear()
		return zone == PLACES.find("arcade") and studio.receive(data.decode_u32(8))
	if waiting_for_shop and zone == PLACES.find("arcade"):
		return read_press(data)
	if home and zone in [254, 255]:
		var flags = data.decode_u32(8)
		var design = (flags >> 3) & 1023
		var flowers_at_home = flags >> 13
		flags &= 7
		if design > 512 or (flowers_at_home and not GardenLink.full(flowers_at_home)):
			return false
		room_bouquet = flowers_at_home if flags >= 4 and not resting else 0
		room_plate = design if flags >= 4 else 0
		if flags >= 4 and flags <= 7:
			voices = flags
			roll = data.slice(28, MUSIC_END)
			if not read_rails(roll):
				return false
			for chord in roll:
				if chord > 63:
					return false
	if not can_write():
		editing = false
	if where != "" and zone == PLACES.find(where):
		if where in HALLS:
			# The house board shows active planters instead of a record.
			flowers = data.decode_u32(8)
			return flowers <= 7 or flowers == 15
		record = data.decode_u32(8)
		tracks = data.slice(28, MUSIC_END)
		if data[7]:
			if offer and zone < STATIONS.size():
				notice = STATIONS[zone] + "   ·   Your copy is waiting on the gramophone in 4B"
				until_time = age + 5.
			offer = false
	return true


func _quiet_flat():
	clear_rails()
	room_bouquet = 0
	voices = 0
	room_plate = 0
	roll.clear()
	editing = false
	pressings.refresh(self, true)


func step(delta, pose, look, _time, paused = false):
	footfalls.clear()
	if message != "":
		return
	age += delta
	clock += delta
	resting = paused
	if room_owner != layout_identity() or age - layout_at >= 1.5:
		clear_rails()
	elif age - gallery_at >= 1.5 or gallery_visit != visit_key():
		clear_gallery()
	pressings.refresh(self, paused)
	if not home or paused:
		room_bouquet = 0
	if not home:
		room_plate = 0
		editing = false
		voices = 0
		roll.clear()
	if pose[0] != "conservatory" or paused:
		tending = -1
	var pos = pose[1]
	post.update(pose[0], pos, paused, home and kind != VISIT, tuned)
	workshop = (
		pose[0] == "arcade" and not paused
		and pos.x >= 10.25 and pos.x <= 18.10 and pos.z >= 51.12 and pos.z <= 55.20
		and pos.y >= -.35 and pos.y <= .65
	)
	if not workshop:
		plate_ready = false
		pinned = false
		samples.clear()
	var seated = at_cabinet()
	if seated and (phone.target or phone.reviewing):
		phone.hang_up()
	if pose[0] not in PLACES or pose[0] in HALLS or workshop or post.booth or seated:
		dial_off()
	studio.update(pose[0], pos, paused, tuned)
	relay.update(pose[0], pos, paused, tuned)
	florist.update(pose[0], pos, paused, tuned)
	baths.update(pose[0], pos, paused, tuned)
	if (
		workshop or post.booth or post.audience or studio.active
		or relay.active or florist.active or baths.active or seated
	):
		offer = false
		playback = false
	var public_place = pose[0] in PLACES or pose[0] == "flat"
	here = [
		pose[0] if public_place else "",
		pose[1] if public_place else Vector3.ZERO,
		pose[2] if public_place else 0.,
		pose[3] and not paused,
		look,
		0 if tuned or concert.reserved() or studio.active or seated else pattern,
		dancing and not paused,
		paused,
		instrument
	]
	if paused or where != here[0]:
		sky_prize.clear()
		_sky_request.clear()
	if where != here[0]:
		flowers = 0
		choice = -1
		where = here[0]
		playback = false
		offer = false
		record = 0
		tracks.clear()
	if traffic_at >= 0.:
		traffic_now = Time.get_ticks_usec() * .000001 + _road_offset
		if where != "street" or paused or traffic_now - traffic_at >= .55:
			_clear_traffic()
	if not open_house:
		phone.update(self, paused)
	# The previous request owns its exact reply length, including when the
	# player has already stepped away or turned toward another cabinet.
	var cabinet = null
	var looking = null
	for link in cabinets:
		link.update(self, pose[0], paused)
		if link.waiting:
			cabinet = link
		if link.at_glass or link.facing:
			looking = link
	if dreams.waiting:
		cabinet = dreams
	elif walk.waiting:
		cabinet = walk
	if paused or not pattern:
		offer = false
	net.poll()
	if (
		age - sent > 8.
		or net.get_status() in [StreamPeerTCP.STATUS_NONE, StreamPeerTCP.STATUS_ERROR]
	):
		fail()
		return
	if net.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var n = net.get_available_bytes()
	if n > 0:
		var extra = phone.LIMIT + phone.HEADER if phone.waiting else 0
		if cabinet:
			extra += cabinet.BYTES
		if open_house:
			extra += OpenLine.SOCIAL_BYTES + sets.BYTES
		if orbit_enabled:
			extra += DAILY_BYTES
		if _road_pending:
			extra += ROAD_BYTES + (AVENUE_BYTES if _avenue_service else 0)
		if _avenue_service:
			extra += 15
		if _cards_enabled:
			extra += 7 + int(open_house and memory_enabled) + int(open_house and post_enabled)
			extra += int(open_house and lift_enabled) + int(call_board)
		if buffer.size() + n > HEADER + 28 * CAP + extra:
			fail()
			return
		var read = net.get_data(n)
		if read[0] != OK:
			fail()
			return
		buffer.append_array(read[1])
	if stage == 0 and buffer.size() >= 40:
		net.set_no_delay(true)
		challenge = take(40)
		if net.put_data(proof(challenge, "visitor")) != OK:
			fail()
			return
		stage = 1
	if stage == 1 and buffer.size() >= 32:
		if not Crypto.new().constant_time_compare(take(32), proof(challenge, "band")):
			fail()
			return
		if not identity():
			fail()
			message = "Check your local 4B key and retry"
			return
		stage = 2
	if stage == 2 and buffer.size() >= 1:
		var fresh = take(1)[0]
		if fresh and not expected_id.is_empty():
			fail()
			message = "No matching 4B household   •   F4"
			return
		var reply = (
			secret
			if fresh
			else Crypto.new().hmac_digest(HashingContext.HASH_SHA256, secret, challenge)
		)
		if fresh > 1 or net.put_data(reply) != OK:
			fail()
			return
		stage = 3
	if stage != 3:
		return
	# At the same heartbeat limit as the server, stop presenting an old
	# visit. Let a late reply settle any committed payment, but wait for a
	# fresh one before showing a partner, their home or their score again.
	var stale = pending and age - sent >= 1.5
	if pending and buffer.size() >= HEADER:
		var size = HEADER + 28 * int(buffer[5])
		if size > HEADER + 28 * CAP:
			fail()
			return
		if not phone.measure(buffer, size):
			fail()
			return
		var tail = cabinet.BYTES if cabinet else phone.response_size
		var suffix = OpenLine.SOCIAL_BYTES + sets.BYTES if open_house else 0
		var live = orbit_enabled
		if live:
			suffix += DAILY_BYTES
		if _road_pending:
			suffix += ROAD_BYTES + (AVENUE_BYTES if _avenue_service else 0)
		var book = _cards_enabled
		var moth_bill = memory_enabled and open_house
		var post_bill = post_enabled and open_house
		var lift_bill = lift_enabled and open_house
		var read_calls = call_board
		if book:
			suffix += 7 + int(moth_bill) + int(post_bill) + int(lift_bill) + int(call_board)
		var spark = _avenue_service and bool(buffer[7] & 16)
		if spark:
			suffix += 15
		if buffer.size() >= size + tail + suffix:
			if open_house:
				var status_byte = size + tail + 7
				queued_chorus = bool(buffer[status_byte] & 128)
				buffer[status_byte] &= 127
				if live:
					var group = buffer[status_byte] >> 1
					if group not in [0, 1, 5, 6, 9, 10, 11]:
						fail()
						return
					orbit_opening = ((2 + (group >> 2)) << 4) | (group & 3) if group else 0
					buffer[status_byte] &= 1
				if not OpenLine.valid_board(
					buffer.slice(size + tail, size + tail + OpenLine.SOCIAL_BYTES), CAP
				):
					fail()
					return
			var response = take(size)
			if spark:
				response[7] &= 239
			if _probe_orbit:
				orbit_enabled = bool(response[7] & 128)
				_road_service = orbit_enabled and _next_probe >= 0x51 and bool(response[7] & 64)
				_avenue_service = _road_service and _next_probe >= 0x52 and bool(response[7] & 32)
				_cards_enabled = _avenue_service and _next_probe >= 0x53 and bool(response[7] & 8)
				memory_enabled = _cards_enabled and _next_probe >= 0x54 and bool(response[7] & 4)
				parlour_enabled = memory_enabled and _next_probe >= 0x55 and bool(response[7] & 2)
				post_enabled = parlour_enabled and _next_probe >= 0x56
				lift_enabled = post_enabled and _next_probe >= 0x57
				call_board = open_house and lift_enabled and _next_probe == 0x58
				dreams.directory = call_board
				if not orbit_enabled and _next_probe > 0x50:
					_next_probe -= 1
					_probed = false
				response[7] &= 1
				_probe_orbit = false
			if not snapshot(response):
				fail()
				return
			if cabinet and not cabinet.receive(take(tail)):
				fail()
				return
			if phone.waiting and not phone.receive(take(tail), self):
				fail()
				return
			if open_house:
				social = take(OpenLine.SOCIAL_BYTES)
				if not sets.receive(self, take(sets.BYTES)):
					fail()
					return
			if live:
				outing = take(DAILY_BYTES)
				if (outing[4] > 5 or outing[5] > 31 or outing[6] > CAP or outing[8] > 8
						or outing[9] > 2 or outing[10] > 3 or outing[11] > 3):
					fail()
					return
			if _road_pending:
				_road_pending = false
				var outer = take(ROAD_BYTES)
				var avenue = take(AVENUE_BYTES) if _avenue_service else PackedByteArray()
				if not _read_traffic(outer, response.decode_double(12), avenue):
					fail()
					return
			if spark:
				var event = take(15)
				var sender = event.decode_u32(0)
				var peer = roster.get(sender)
				if (not stale and not paused and age - sent < .45 and sender != seat
						and not muted.has(sender) and peer and peer[0] == where and not peer[7]
						and where in ["roof","street"] and event[4] in [0x61,0x62,0x63]
						and event.decode_u16(13) < 600):
					sky_prize = event
					sky_received = age - minf(.15, (age - sent) * .5)
			if book and not _read_book(take(7)):
				fail()
				return
			if moth_bill:
				memory_opening = take(1)[0]
				if memory_opening not in [0, 0x21, 0x31, 0x32, 0x41, 0x42, 0x43]:
					fail()
					return
			if post_bill:
				post_opening = take(1)[0]
				if post_opening not in [0, 0x21, 0x31, 0x32, 0x41, 0x42, 0x43]:
					fail()
					return
			if lift_bill:
				lift_opening = take(1)[0]
				if lift_opening not in [0, 0x21, 0x31, 0x32, 0x41, 0x42, 0x43]:
					fail()
					return
			if read_calls:
				dreams.openings = take(1)[0]
				if dreams.openings > 63:
					fail()
					return
			if not expected_id.is_empty():
				expected_id = PackedByteArray()
				notice = "Back in the club   •   %d¢   •   F8   Your collection" % coins
				until_time = age + 4.
			pending = false
			# Wait for the entire response to pass validation, including its public suffix.
			if not stale and cabinet in cabinets:
				cabinet.claim_tickets(award_tickets)
	if stale:
		_reset_cards()
		_sky_request.clear()
		sky_prize.clear()
		_clear_traffic()
		orbit_opening = 0
		memory_opening = 0
		post_opening = 0
		lift_opening = 0
		daily_key = 0
		outing.clear()
		social.clear()
		social_key = 0
		queued_chorus = false
		sets.reset(self)
		dreams.release()
		dreams.openings = 0
		walk.clear()
		for link in cabinets:
			if link.active():
				link.leave()
		relay.reset()
		florist.clear()
		baths.reset()
		roster.clear()
		# A cancellation must still reach the server on recovery.
		if not command.is_empty() and command[0] not in [6, desk.REPORT]:
			command.clear()
		if kind == VISIT:
			shared = false
			decor = 0
			badges = 0
		_quiet_flat()
	var interval = .04 if phone.target or wyrm.active() else .075
	if dreams.active():
		interval = .025
	if looking and looking != wyrm and (looking.active() or looking.facing):
		interval = .016
	if not pending and (latest < 0 or age - sent >= interval):
		var packet = pack_rows({1: here})
		var room_poll = false
		waiting_for_shop = workshop
		var postal_dial = post.request(self)
		if postal_dial:
			packet.encode_u32(0, postal_dial)
		elif baths.poll(self):
			packet.encode_u32(0, BathLink.DIAL)
		elif florist.poll(self):
			packet.encode_u32(0, GardenLink.DIAL)
		elif relay.poll(self):
			packet.encode_u32(0, Tower.DIAL)
		elif studio.active:
			packet.encode_u32(0, studio.request(slot))
		elif workshop:
			packet.encode_u32(0, WORKSHOP)
		elif home:
			if not pressings.route(self, pose, packet):
				packet.encode_u32(0, ROOM | GardenLink.DIAL)
				room_poll = not paused
		elif where == "conservatory" and tending in [0, 1, 2]:
			packet.encode_u32(0, GARDEN | (tending + 1))
			tending = -1
		elif tuned and not paused and slot >= 0:
			# ROOM alongside TUNED opts this receiver into Songpost introductions.
			var dial = (1 << 31) | ROOM | ((1 << 30) if choice == slot else 0)
			packet.encode_u32(0, dial | (slot & (ROOM - 1)))
		elif where == "street" and not paused and not tuned:
			packet.encode_u32(0, BOWER)
		if offer and where != "flat":
			packet[21] |= 8
		fitting_order = not command.is_empty() and command[0] == ARRANGE
		if fitting_order:
			if room_poll and layout_identity() == 0:
				# As with the record player, send the real position on use.
				# Passive updates in a solo apartment stay hidden.
				packet[20] = 254
				for axis in 3:
					packet.encode_float(4 + axis * 4, pose[1][axis])
			else:
				command.clear()
				fitting_order = false
		processing_order = not command.is_empty()
		if not processing_order:
			command.resize(10)
			command.fill(0)
		var audio = PackedByteArray()
		if phone.target and not open_house:
			if processing_order:
				phone.hang_up()
			else:
				audio = phone.request(command)
		elif not processing_order:
			if dreams.needs_update():
				dreams.request(packet, command)
			elif looking:
				looking.request(packet, command)
			elif (not _sky_request.is_empty() and not paused
					and age >= _sky_start + .16 and age <= _sky_expiry):
				# Let the first pose after the prize menu rejoin the crowd.
				# Report the elapsed part of the rise in sixteenths of a second.
				command = _sky_request.duplicate()
				command[1] += clampi(roundi((age - _sky_start) * 16.), 0, 7) << 2
				_sky_request.clear()
			elif _probed:
				# Even a returning resident with six finished calls needs
				# one free poll before the landmark walk claims this dial.
				walk.request(self, packet, command)
		if open_house and OpenLine.restricted(command[0]):
			command.fill(0)
			processing_order = false
		gallery_pending = false
		slip_pending = processing_order and not command[0] and command[1] == 0x59
		if room_poll and not command[0] and not slip_pending:
			gallery_poll()
		if not _probed and not processing_order and not command[0] and not command[1]:
			# Ask about shared calls on the first public poll only. Older clubs fall back to the lift.
			if open_house and _next_probe == 0x57 and not _tried_calls:
				_next_probe = 0x58
				_tried_calls = true
			# A legacy club answers unknown no-ops with its ordinary reply.
			command.fill(0)
			command[1] = _next_probe
			_probed = true
			_probe_orbit = true
		# Capture this request's zone. The player can move or pause before
		# the reply, which must still consume exactly its own tail.
		_road_pending = _road_service and packet[20] == PLACES.find("street")
		desk.in_flight = command[0] == desk.REPORT
		packet.append_array(command)
		packet.append_array(billiards.wire())
		packet.append_array(concert.wire())
		packet.append_array(audio)
		if open_house:
			packet.append(sets.request(social_key, paused) | (64 if orbit_enabled else 0))
			social_key = 0
		if orbit_enabled:
			packet.append(0 if paused else daily_key)
			daily_key = 0
		command.clear()
		if _road_pending:
			_road_sent = Time.get_ticks_usec() * .000001
		if net.put_data(packet) != OK:
			fail()
			return
		pending = true
		sent = age
