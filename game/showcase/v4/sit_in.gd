extends RefCounted
## Six public bandstands, sent after the regular bill. No free text,
## household ID or travel command. Players walk to the announced position.
const VENUES = ["Orison roof", "Street", "Half Baked", "Vantry Arcade", "Harukiya", "Overlook"]
const WIDTH = 24
const BYTES = 144
const RADIUS = 6.
const START = 1
const JOIN = 2
const LEAVE = 3
var data = PackedByteArray()
var action = 0
var mine = -1
var refusal = false
var _saved = []
var _sent = 0


func reset(jam):
	_restore(jam)
	data.clear()
	mine = -1
	action = 0
	_sent = 0
	refusal = false


func request(chorus, paused):
	_sent = action if not paused else 0
	action = 0
	# Clear a pending request when paused. Never act on a stale playbill.
	if _sent in [START, JOIN, LEAVE]:
		return 128 | (_sent << 3)
	return 128 | (chorus if not paused and chorus in [1, 2, 3, 4] else 0)


static func centre(frame, index):
	return Vector3(frame.decode_float(index+8), frame.decode_float(index+12),
		frame.decode_float(index+16))


static func valid(frame, capacity):
	if frame.size() != BYTES:
		return false
	var members = 0
	for i in range(0, BYTES, WIDTH):
		var state = frame[i]
		if state == 0:
			if frame.slice(i, i+WIDTH).count(0) != WIDTH:
				return false
			continue
		var count = frame[i+1]
		var voice = frame[i+20]
		var round_number = frame[i+3]
		var location = centre(frame, i)
		if (state > 3 or count < 1 or count > capacity or frame[i+2] > 120
				or round_number > 3 or (state == 1) != (round_number == 0)
				or not frame.decode_u32(i+4) or not location.is_finite()
				or location.length() >= 4096. or frame[i+22] > count or frame[i+23] > 16):
			return false
		if voice != 255:
			members += 1
		if (voice > 3 and voice != 255) or (frame[i+21] and (state == 1 or voice == 255)):
			return false
	return members <= 1


func receive(jam, frame):
	if not valid(frame, jam.CAP):
		return false
	data = frame
	mine = -1
	for i in range(0, BYTES, WIDTH):
		if data[i] and data[i+20] != 255:
			mine = i
			break
	if _sent in [START, JOIN] and mine < 0:
		refusal = true
	_sent = 0
	if mine >= 0 and _saved.is_empty():
		# Preserve whatever the musician was improvising before taking a part.
		_saved = [jam.instrument, jam.pattern]
		jam.dial_off()
		jam.playback = false
		jam.offer = false
		jam.pattern = 0
	elif mine < 0:
		_restore(jam)
	return true


func _restore(jam):
	if _saved.is_empty():
		return
	if jam.kind == jam.RING:
		jam.previous_part = _saved.duplicate()
	else:
		jam.instrument = _saved[0]
		jam.pattern = _saved[1]
	_saved.clear()


func local_index(jam):
	var zone = jam.PLACES.find(jam.where)
	return zone * WIDTH if zone >= 0 and zone < VENUES.size() and data.size() == BYTES else -1


func distance(jam, index):
	return jam.here[1].distance_to(centre(data, index))


static func needs_partner(frame, i):
	# A live part with only one musician is reserved until the short timer ends.
	return i >= 0 and frame.size() == BYTES and frame[i] == 2 and frame[i+1] == 1


func available(jam):
	if mine >= 0:
		return LEAVE
	var i = local_index(jam)
	if (i < 0 or jam.direction or jam.tuned or jam.playback or jam.offer
			or jam.social[7] and jam.social[5] in [1, 2]):
		return 0
	if not data[i]:
		return START
	if (data[i] == 1 or needs_partner(data, i)) and distance(jam, i) <= RADIUS:
		return JOIN
	return 0
