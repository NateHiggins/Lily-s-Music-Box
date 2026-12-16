extends RefCounted
## An anonymous reservation on the club clock. Only the song and downbeat
## are shared. Camera, control of the floor and the score stay on this PC.
enum { EMPTY, BOARDING, STAGING, PLAYING }
enum Request { OBSERVE, JOIN, PRESENT, READY, LEAVE }
const Calendar = preload("res://showcase/programme.gd")
const BYTES = 16
const Bill = preload("res://showcase/v4/matinee.gd")
var public_bill = Bill.new()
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
		var cancel_live = (
			stage.shared_time.is_valid()
			and (
				stage.act
				in [stage.Act.HOUSE, stage.Act.APPROACH, stage.Act.DOWNBEAT, stage.Act.LIVE]
			)
		)
		stage.shared_curtain = Callable()
		stage.shared_time = Callable()
		if cancel_live and stage.is_inside_tree() and not stage.is_queued_for_deletion():
			stage.call_deferred("_back_to_bar")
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
	if Bill.public_number(generation):
		# A public ticket includes the immutable slot. Never play the wrong
		# season or move a running set in response to a delayed packet.
		if not (generation & (Bill.FLAG - 1)) or song != Bill.index(generation):
			return false
		if phase == PLAYING and absf(start - Bill.opening(generation)) > .001:
			return false
		if phase not in [BOARDING, PLAYING] or not data[6]:
			return false
	if sent_join:
		sent_join = false
		if data[6] and (not booked or booked == generation) and choice == song:
			intent = Request.PRESENT
			booked = generation
		else:
			intent = Request.OBSERVE
			if Bill.public_number(booked):
				report("Seats closed   ·   Watch for the next bill")
			else:
				report("Booking closed   ·   " + Bill.button("H", "D-pad up") + "   Try again")
	participant = (
		intent in [Request.PRESENT, Request.READY]
		and data[6]
		and generation == booked
		and phase != EMPTY
		and song == choice
	)
	if not participant and intent in [Request.PRESENT, Request.READY]:
		if not is_instance_valid(stage):
			if Bill.public_number(booked):
				report("Seat released")
			else:
				report("No second listener   ·   " + Bill.button("F", "Y") + "   Play solo")
		leave()
	return true


func report(text):
	note = text
	expires = now + 3.6


func open_floor(demo, allow_encore = true):
	var room = demo.bar_scene
	return (
		is_instance_valid(room)
		and room.post
		and (
			(room.act == room.Act.BEFORE_SHOW and room.post.can_start_song())
			or (
				allow_encore
				and room.act == room.Act.EXPLORE
				and room.whole_song_heard
				and room.post.active
				and not room.post.on_stage
				and room.post._open_exhibit() == null
			)
		)
		and not room.post.encore
		and not demo.bill.tucked()
		and not demo.bill.menu
	)


func toggle(demo, jam, scheduled = false):
	if intent == Request.JOIN or (participant and not is_instance_valid(stage)):
		if scheduled != Bill.public_number(booked):
			report("Release the current seat first")
			return true
		leave()
		report("Seat released")
		return true
	if (
		intent != Request.OBSERVE
		or jam.where != "bar"
		or not open_floor(demo, scheduled)
		or jam.shelf
		or jam.direction
		or jam.latest < 0
		or jam.billiards.active
		or jam.billiards.view_only
	):
		return false
	if scheduled:
		public_bill.follow(jam.clock)
		if not public_bill.open:
			report(public_bill.line(jam.clock))
			return true
	jam.dial_off()
	jam.offer = false
	jam.playback = false
	if scheduled:
		return reserve(public_bill.song, public_bill.ticket)
	if phase == BOARDING and not Bill.public_number(generation):
		return reserve(song, generation)
	return reserve(Calendar.ORDER.find(demo.bar_scene.show_id), 0)


func hint(demo, pinned, arrival):
	if not open_floor(demo):
		return ""
	if note and now < expires:
		return note
	var key = Bill.button("H", "D-pad up")
	if intent == Request.JOIN:
		var cancel = Bill.button("M", "RB") if Bill.public_number(booked) else key
		return "Reserving a seat   ·   " + cancel + "   Cancel"
	if participant and Bill.public_number(booked):
		return public_bill.line(now, true)
	if demo.bar_scene.act == demo.bar_scene.Act.EXPLORE:
		return public_bill.line(now)
	if phase == BOARDING and not Bill.public_number(generation):
		var title = Calendar.arrangement(Calendar.ORDER[song]).title
		var action = key + "   Join the audience"
		if participant:
			var status = "Waiting for company" if count == 1 else "%d seats taken" % count
			action = status + "   ·   " + key + "   Leave"
		return title + "   ·   " + action
	if pinned or arrival < 5.:
		var choices = Bill.button(
			"F   Solo   ·   H   Invite   ·   T   Next   ·   Q   Arcade",
			"Y   Solo   ·   D-pad up   Invite   ·   Left / right   Next   ·   LB   Arcade"
		)
		return public_bill.line(now) + "\n" + demo.bar_scene.selection() + "   ·   " + choices
	return ""


func song_clock():
	return now - start


func curtain():
	ready()
	return not participant or (phase == PLAYING and start - now <= stage.curtain_lead())


func reserved():
	return intent == Request.JOIN or participant


func screening():
	return is_instance_valid(stage) and participant


func update(demo, jam, paused):
	now = jam.clock
	public_bill.follow(now)
	if not jam.seat or jam.message:
		leave()
		return
	if not participant and intent != Request.JOIN:
		return
	if not screening():
		# Moving on, opening a cabinet, pausing or choosing a private set
		# during booking all take precedence over a delayed invitation.
		if paused and participant and Bill.public_number(booked):
			return
		if paused or not open_floor(demo, Bill.public_number(booked)):
			leave()
			return
		if not participant or phase < STAGING:
			return
		var scheduled = Bill.public_number(booked)
		if scheduled and (phase != PLAYING or song_clock() >= Bill.DURATION[choice] - Bill.CLOSING):
			leave()
			report("Seats closed   ·   Watch for the next bill")
			return
		stage = demo.bar_scene
		# Keep the previous evening intact while deciding whether to come
		# back. Only prepare a fresh band after confirmed admission.
		if scheduled and stage.act == stage.Act.EXPLORE and not stage._reset_band():
			leave()
			report("The band needs a moment")
			return
		demo.select_performance(Calendar.ORDER[choice])
		jam.dial_off()
		jam.offer = false
		jam.playback = false
		demo.bill.consult = 0.
		for channel in demo.stand.instruments + demo.stand.receiver:
			channel.stop()
		stage.shared_curtain = curtain
		if scheduled:
			stage.shared_time = song_clock
		if scheduled and song_clock() > -18.:
			if not stage.join_live_set(song_clock()):
				leave()
				return
		else:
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
			var scheduled = Bill.public_number(booked)
			leave()
			if not scheduled:
				room._back_to_bar()
			report("The set ended while you were away")
		else:
			stage.align_curtain(elapsed)
		intermission = false
