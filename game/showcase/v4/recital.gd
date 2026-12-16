extends RefCounted
## The audience hears a call and an answer from opposite wings. Only
## the first player who asks on the deck gets this turn at the stand.
const Link = preload("res://showcase/v4/songpost_link.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const Device = preload("res://showcase/input_device.gd")
const STEP = .24
const ANCHOR = Vector3(49., 1.25, -139.)
var shell = preload("res://showcase/v4/band_shell.gd").new()
var voices = {}
var local_clock = 0.
var local_start = -10.
var elapsed = 0.
var stage = false
var step = -1
var hint = ""
var tune = 0
var attacks = 0
var current = 0.
var artist = 0
var waiting = 0.


func sound(w, part, key):
	var id = part * 8 + key
	if not voices.has(id):
		var source = Pit.make(w, part, key)
		source.bus = "Music"
		source.max_distance = 16.
		source.unit_size = 5.
		source.volume_db = [-12., -16., -15., -22.][part]
		source.position = ANCHOR + Vector3(0, 0, [1.7, -.9, -1.7, .8][part])
		voices[id] = source
	voices[id].play()


func strike(w, i):
	var note = (tune >> (3 * (i % 8))) & 7
	shell.pulse(i % 8, note)
	if note:
		sound(w, 0 if i < 8 else 2, note - 1)
		attacks += 1
		if i >= 8 and i % 2 == 0:
			sound(w, 1, note - 1)
	if i % 2:
		sound(w, 3, 5)


func stop():
	if tune:
		for v in voices.values():
			v.stop()
	if step >= 0:
		shell.pulse(-1, 0)
	step = -1
	artist = 0
	tune = 0


func ask(desk):
	if not stage:
		return false
	if tune or waiting > 0.:
		return true
	if desk.link:
		if desk.link.audience:
			desk.link.next_song = true
			waiting = .8
	else:
		local_start = local_clock + .38
	return true


func advance(desk, p, enabled, delta):
	var w = desk.ward
	shell.advance(w, p, delta)
	hint = ""
	stage = false
	local_clock += delta
	waiting = maxf(0., waiting - delta)
	if not shell.installed or not enabled or not Link.in_court(p):
		local_start = -10.
		waiting = 0.
		stop()
		return
	var link = desk.link
	var id = -1
	var score = desk.private_album if desk.private_album else desk.PRESET
	var start = local_start
	var clock = local_clock
	var own = true
	stage = Link.on_stage(p)
	if link:
		local_start = -10.
		var jam = desk.town.stand.jam
		if not link.audience or not jam.seat or jam.message:
			stage = false
			stop()
			return
		id = link.artist
		score = link.recital
		start = link.downbeat
		clock = jam.clock
		own = id == jam.seat
		if not own and jam.muted.has(id):
			score = 0
	elapsed = clock - start
	if not score or elapsed >= 16. * STEP or elapsed < -.85:
		if elapsed >= 16. * STEP:
			local_start = -10.
		if tune and elapsed >= 16. * STEP:
			# Let the final note ring out.
			tune = 0
		stop()
		if stage:
			var title = "Play your postcard" if desk.fitted() else "Play the house tune"
			# On a fresh club login the private card is still unknown until
			# 4B or a cabinet is visited. The stage must explain both cases.
			if link:
				title = "Play last card for the court"
				if not desk.fitted():
					title += "   ·   House tune if none"
			hint = Device.pick("E / click", "A") + "   " + title
			if waiting > 0.:
				hint = "Waiting for the downbeat"
		return
	waiting = 0.
	if artist != id or current != start or tune != score:
		stop()
		current = start
		artist = id
		tune = score
	var i = floori(elapsed / STEP)
	if i > step and i < 16:
		# Late arrivals join on the current beat without replaying a backlog.
		step = i
		strike(w, i)
	if stage:
		hint = (
			("North Court   ·   " if not own else "Your turn   ·   ")
			+ ("Bells" if i < 8 else "Clarinet")
		)
