extends RefCounted
## Each home reply has room for ONE 32-byte score. Alternate the player
## with the pianola and decode the request we sent, even across a doorway.
const DIAL = 1 << 22
const PRESENT = 1 << 30
const PLAY_SIDE = 32
const LIFT_NEEDLE = 33
var waiting = false
var due = false
var mask = 0
var active = -1
var serial = 0
var score = PackedByteArray()
var updated = -10.
var owner = -1
var sent_owner = -1


func clear():
	mask = 0
	active = -1
	serial = 0
	score.clear()
	updated = -10.


func refresh(jam, paused):
	var next = -1
	if jam.home and not paused:
		next = jam.partner if jam.kind == jam.VISIT and jam.direction == 2 and jam.shared else 0
	if next != owner or jam.age - updated > 1.5 and updated > -1.:
		clear()
		owner = next
		# A pending visitor must not accept an old private reply on return.
		sent_owner = -1
	if owner < 0:
		due = false
		if not jam.command.is_empty() and jam.command[0] in [PLAY_SIDE, LIFT_NEEDLE]:
			jam.command.clear()


func can_choose(jam):
	return (
		owner == 0
		and jam.home
		and jam.seat
		and jam.age - updated < 1.5
		and (not jam.direction or jam.kind == jam.VISIT and jam.direction == 1)
	)


func choose(jam, index):
	if not can_choose(jam) or jam.processing_order or not jam.command.is_empty():
		return false
	if index == 7:
		if active < 0:
			return false
		jam.ask(LIFT_NEEDLE)
		jam.command[1] = 0
	elif index >= 0 and index < 7 and mask & (1 << index) and index != active:
		jam.ask(PLAY_SIDE)
		jam.command[1] = index
	else:
		return false
	return true


func route(jam, pose, packet):
	var action = not jam.command.is_empty() and jam.command[0] in [PLAY_SIDE, LIFT_NEEDLE]
	if action and not can_choose(jam):
		jam.command.clear()
		action = false
	if owner < 0:
		return false
	if not action and (not due or not jam.command.is_empty()):
		due = true
		return false
	due = false
	waiting = true
	sent_owner = owner
	packet.encode_u32(0, jam.ROOM | DIAL)
	# A private flat's normal room updates hide the transform. Only send
	# coordinates for the position-checked, invitation-only flat channel.
	packet[20] = 254
	for axis in 3:
		packet.encode_float(4 + axis * 4, pose[1][axis])
	return true


func receive(data, jam, status):
	waiting = false
	if owner == -1 or owner != sent_owner or not jam.home or status > 1:
		clear()
		return true
	var flags = data.decode_u32(8)
	if not flags:
		clear()
		return true
	if data[6] != 254 or (flags & ~0x03ffffff) != PRESENT:
		return false
	mask = flags & 127
	active = ((flags >> 7) & 7) - 1
	serial = (flags >> 10) & 65535
	score = data.slice(28, 60)
	var silent = score.count(0) == 32
	if active < 0:
		if serial or not silent:
			return false
	elif (mask & (1 << active)) == 0 or silent:
		return false
	updated = jam.age
	return true
