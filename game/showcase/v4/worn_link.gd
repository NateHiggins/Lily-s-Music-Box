extends RefCounted
## Radio Service asks to play the owner's filed card. Only slot and verb
## travel from the player. The club supplies the score and the air time.
enum State { NONE, OPEN, QUEUED, BUSY, LIVE, REST }
const Card = preload("res://showcase/v4/songpost_link.gd")
const STUDIO = 1 << 23
const JINGLE = 254
const MASK = 0x1fffff
const READ = 0
const CUE = 1
const CANCEL = 2
var engaged = false
var active = false
var waiting = false
var ready = false
var tune = 0
var state = State.NONE
var generation = 0
var sent = 0
var action = READ
var for_slot = -1
var for_card = 0


# First eight steps on the bells, a reply in the clarinet. Mirror
# the original rests. Low bass and a brushed pickup hold the metre.
static func score(card, answer):
	var bank = PackedByteArray()
	bank.resize(32)
	bank[8] = 17
	bank[10] = 68
	bank[29] = 68
	bank[31] = 128 if answer else 32
	for i in 8:
		var note = (card >> (3 * i)) & 7
		if note > 0:
			bank[(16 if answer else 0) + note - 1] |= 1 << i
	return bank


# Discard a reply if the operator left while a snapshot was in flight.
# The socket still owes that packet, even if a new visit has started.
func update(place, pos, paused, tuned):
	var inside = (
		engaged
		and not paused
		and not tuned
		and place == "arcade"
		and pos.x >= 17.4
		and pos.x <= 22.65
		and pos.y >= -.35
		and pos.y <= .65
		and pos.z >= 40.42
		and pos.z <= 43.82
	)
	if active != inside:
		generation += 1
		active = inside
		state = State.NONE
		ready = false
		tune = 0
		action = READ


func instruct(op, slot):
	if not ready or not active or action != READ or slot < 0:
		return false
	if op == CUE and state != State.OPEN:
		return false
	if op == CANCEL and state != State.QUEUED:
		return false
	if op not in [CUE, CANCEL]:
		return false
	action = op
	for_slot = slot
	for_card = tune
	return true


func request(slot):
	waiting = active and slot >= 0
	if not waiting:
		return 0
	sent = generation
	var verb = action if slot == for_slot and tune == for_card else READ
	action = READ
	return STUDIO | ((slot & MASK) << 2) | verb


func receive(word):
	waiting = false
	if not active or generation != sent:
		return true
	var card = word & 0xffffff
	var flag = word >> 24
	if flag > State.REST or (card and not Card.valid(card)):
		return false
	if not card and flag in [State.OPEN, State.QUEUED]:
		return false
	tune = card
	state = flag
	ready = true
	return true
