extends "res://showcase/v4/cabinet_link.gd"
## Replay every confirmed button change in seat order. The club never
## accepts a score. Late packets overlap, so decode each frame once.
const BYTES = 272
var frames = []
var players = 0
var sent = -1
var closing = false


func _init():
	action_code = 44


func _clear_board():
	frames.clear()
	players = 0
	sent = -1
	closing = false


func buttons(bits):
	if phase != 3 or role == 3 or closing or sent == bits:
		return
	sent = bits
	if _queue.size() >= 2:
		_queue.pop_back()
	_queue.append(128 | bits)


func finish():
	if phase == 3 and role != 3 and not closing:
		closing = true
		_queue.clear()
		_queue.append(13)


func _aisle(data):
	if active() or not _looking:
		return true
	if data.decode_u32(0) or data[5] or data[8] or data[10] or data[11] or data[4] > 6:
		return false
	display = ["", "Partner wanted", "Starting", "In the ring", "Final bell",
		"Final bell", "Show over"][data[4]]
	return true


func _read_round(data):
	var end = data.decode_u32(12)
	var count = data[11]
	if (
		data[4] not in range(1, 7) or data[9] > 15 or data[10] > 15
		or end < tick or end > 18000 or count > 64 or count > end
		or (data[4] in [2, 3, 4, 5] and data[9] != (1 << team) - 1)
	):
		return false
	if tick < end - count:
		leave()
		report("Signal lost   ·   Rejoin next round")
		return true
	generation = data.decode_u32(0)
	role = data[5]
	phase = data[4]
	seconds = data.decode_u16(6)
	audience = data[8]
	players = data[9]
	for row in range(tick - end + count, count):
		var pos = 16 + row * 4
		var controls = []
		for i in 4:
			if data[pos + i] > 127:
				return false
			controls.append(data[pos + i])
		frames.append(controls)
	tick = end
	return true
