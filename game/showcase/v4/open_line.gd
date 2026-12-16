extends RefCounted
## Open House only. The club sees a connected socket once both TCP and
## authenticated TLS are ready. No retry on a less secure transport.
const DOMAIN = "open-house-v1"
const SOCIAL_BYTES = 32
const DURATION = [0, 15, 18, 7]
const PROFILE = "user://v4_open.key"
var tcp = StreamPeerTCP.new()
var tls
var hostname = ""
var status = StreamPeerTCP.STATUS_NONE


class NoPhone:
	extends "res://showcase/v4/phone.gd"

	func nearby(_jam, _other):
		return false

	func press(_device, _watch = false):
		return


static func restricted(op):
	# Give, barter, flat invitation/visit, shared rolls or private microphone.
	return (op >= 60 and op < 66) or op == 4 or (op >= 7 and op <= 14) or op == 22 or op == NoPhone.ACTION


static func valid_board(data, capacity):
	# Four available cabinets, visible seats, then the street chorus.
	# A neighbour may join the chorus without advertising a position.
	if data.size() != SOCIAL_BYTES or data[4] < 1 or data[4] > capacity:
		return false
	for booth in 4:
		if not data[booth]:
			continue
		var seats = data[booth] >> 4
		var filled = data[booth] & 15
		if seats < 2 or seats > 4 or filled < 1 or filled >= seats:
			return false
	var phase = data[5]
	if phase >= DURATION.size() or data[6] > DURATION[phase]:
		return false
	var enrolled = data[7]
	var players = data[8]
	var score = data[9]
	var best = data[10]
	var goal = data[11]
	var leader = data.decode_u32(12)
	if (
		enrolled > 1 or enrolled > players or players > capacity
		or (not phase and players) or (not enrolled and score)
		or score > best or best > 16 or (not players and best)
		or (phase < 2 and best) or (leader and not best)
		or goal > 1 or (goal and best < 10)
	):
		return false
	for i in range(16, SOCIAL_BYTES):
		if (phase >= 2 and data[i] not in [1, 2]) or (phase < 2 and data[i]):
			return false
	return true


func connect_to_host(address, port):
	if address.is_empty() or address != address.strip_edges() or " " in address:
		return ERR_INVALID_PARAMETER
	hostname = address
	status = StreamPeerTCP.STATUS_CONNECTING
	return tcp.connect_to_host(hostname, port)


func poll():
	tcp.poll()
	status = tcp.get_status()
	if status != StreamPeerTCP.STATUS_CONNECTED:
		return
	if not tls:
		tls = StreamPeerTLS.new()
		if tls.connect_to_stream(tcp, hostname, TLSOptions.client()) != OK:
			status = StreamPeerTCP.STATUS_ERROR
			return
	tls.poll()
	match tls.get_status():
		StreamPeerTLS.STATUS_HANDSHAKING:
			status = StreamPeerTCP.STATUS_CONNECTING
		StreamPeerTLS.STATUS_CONNECTED:
			status = StreamPeerTCP.STATUS_CONNECTED
		_:
			status = StreamPeerTCP.STATUS_ERROR


func get_status():
	return status


func set_no_delay(enabled):
	tcp.set_no_delay(enabled)


func get_available_bytes():
	return tls.get_available_bytes()


func get_data(length):
	return tls.get_data(length)


func put_data(data):
	return tls.put_data(data)


func disconnect_from_host():
	if tls and tls.get_status() == StreamPeerTLS.STATUS_CONNECTED:
		tls.disconnect_from_stream()
	tls = null
	tcp.disconnect_from_host()
	status = StreamPeerTCP.STATUS_NONE
