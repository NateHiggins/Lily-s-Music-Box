extends RefCounted
## An anonymous reservation on the club clock. Only the song and downbeat
## are shared. Camera, control of the floor and the score stay on this PC.
enum { EMPTY, BOARDING, STAGING, PLAYING }
enum Request { OBSERVE, JOIN, PRESENT, READY, LEAVE }
const Calendar = preload("res://showcase/programme.gd")
const BYTES = 16
var generation = 0
var song = 0
var phase = EMPTY
var participant = false
var count = 0
var start = 0.
var intent = Request.OBSERVE
var booked = 0
var choice = 0
var sent_join = false
var note = ""
var expires = 0.
var stage
var now = 0.
var intermission = false


func reserve(index, ticket):
	if intent != Request.OBSERVE or index < 0 or index >= Calendar.ORDER.size():
		return false
	intent = Request.JOIN
	booked = ticket
	choice = index
	note = ""
	return true


func ready():
	if participant and phase == STAGING and intent == Request.PRESENT:
		intent = Request.READY


func leave():
	if is_instance_valid(stage):
		stage.shared_curtain = Callable()
	stage = null
	intermission = false
	if intent != Request.OBSERVE:
		intent = Request.LEAVE
	participant = false
	sent_join = false


func wire():
	var data = PackedByteArray()
	data.resize(8)
	data[0] = intent
	if intent != Request.OBSERVE:
		data[1] = choice
		data.encode_u32(4, booked)
	sent_join = intent == Request.JOIN
	if intent == Request.LEAVE:
		intent = Request.OBSERVE
	return data


func read(data, capacity):
	generation = data.decode_u32(0)
	song = data[4]
	phase = data[5]
	count = data[7]
	start = data.decode_double(8)
	if (
		data[6] > 1
		or phase > PLAYING
		or song >= Calendar.ORDER.size()
		or not is_finite(start)
		or start < 0.
		or count > capacity
		or (phase == EMPTY) != (generation == 0)
		or (phase == EMPTY) != (count == 0)
		or (phase == PLAYING) != (start > 0.)
	):
		return false
	# There can still be one observer response in flight when H is pressed.
	# A stale acceptance must never re-enrol a guest who has since backed out.
	if sent_join:
		sent_join = false
		if data[6] and (not booked or booked == generation) and choice == song:
			intent = Request.PRESENT
			booked = generation
		else:
			intent = Request.OBSERVE
			report("Booking closed   ·   H   Try again")
	participant = (
		intent in [Request.PRESENT, Request.READY]
		and data[6]
		and generation == booked
		and phase != EMPTY
		and song == choice
	)
	if not participant and intent in [Request.PRESENT, Request.READY]:
		if not is_instance_valid(stage):
			report("No second listener   ·   F   Play solo")
		leave()
	return true


func report(text):
	note = text
	expires = now + 3.6


func open_floor(demo):
	var room = demo.bar_scene
	return (
		is_instance_valid(room)
		and room.act == room.Act.BEFORE_SHOW
		and room.post
		and room.post.can_start_song()
		and not room.post.encore
		and not demo.bill.tucked()
		and not demo.bill.menu
	)


func toggle(demo, jam):
	if intent == Request.JOIN or (participant and not is_instance_valid(stage)):
		leave()
		report("Seat released")
		return true
	if (
		jam.where != "bar"
		or not open_floor(demo)
		or jam.billiards.active
		or jam.billiards.view_only
	):
		return false
	jam.dial_off()
	jam.offer = false
	jam.playback = false
	if phase == BOARDING:
		return reserve(song, generation)
	return reserve(Calendar.ORDER.find(demo.bar_scene.show_id), 0)


func hint(demo, pinned, arrival):
	if not open_floor(demo):
		return ""
	if note and now < expires:
		return note
	if intent == Request.JOIN:
		return "Reserving a seat   ·   H   Cancel"
	if phase == BOARDING:
		var title = Calendar.arrangement(Calendar.ORDER[song]).title
		var action = "H   Join the audience"
		if participant:
			var status = "Waiting for company" if count == 1 else "%d seats taken" % count
			action = status + "   ·   H   Leave"
		return title + "   ·   " + action
	if pinned or arrival < 5.:
		return (
			"%s   ·   F   Solo   ·   H   Invite   ·   T   Next   ·   Q   Arcade"
			% demo.bar_scene.selection()
		)
	return ""


func curtain():
	ready()
	return not participant or (phase == PLAYING and start - now <= stage.curtain_lead())


func reserved():
	return intent == Request.JOIN or participant


func screening():
	return is_instance_valid(stage) and participant


func update(demo, jam, paused):
	now = jam.clock
	if not jam.seat or jam.message:
		leave()
		return
	if not participant and intent != Request.JOIN:
		return
	if not screening():
		# Moving on, opening a cabinet, pausing or choosing a private set
		# during booking all take precedence over a delayed invitation.
		if paused or not open_floor(demo):
			leave()
			return
		if not participant or phase < STAGING:
			return
		stage = demo.bar_scene
		demo.select_performance(Calendar.ORDER[choice])
		jam.dial_off()
		jam.offer = false
		jam.playback = false
		demo.bill.consult = 0.
		for channel in demo.stand.instruments + demo.stand.receiver:
			channel.stop()
		stage.shared_curtain = curtain
		stage._cue_band()
	if (
		stage != demo.bar_scene
		or stage.act in [stage.Act.BEFORE_SHOW, stage.Act.CREDITS, stage.Act.EXPLORE]
	):
		leave()
		return
	if paused:
		intermission = true
	elif phase == PLAYING:
		var elapsed = now - start
		if intermission and elapsed >= stage.director.duration:
			# The local pause outlasted the song. Never award a missed ending.
			var room = stage
			leave()
			room._back_to_bar()
			report("The set ended while you were away")
		else:
			stage.align_curtain(elapsed)
		intermission = false
