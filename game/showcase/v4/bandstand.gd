extends Node3D
const Neighbour = preload("res://showcase/v4/musician.gd")
const Pit = preload("res://showcase/v4/pit.gd")
const Plaza = preload("res://showcase/v4/plaza.gd")
const Club = preload("res://showcase/v4/club.gd")
const Express = preload("res://showcase/v4/express.gd")
var express = Express.new()
var jam = Plaza.new()
var dedicated = false
var actors = {}
var instruments = []
var receiver = []
var last = -1
var selected = 0
var nearby = []
var played = 0
# Volatile, scoped to one successfully joined private club. No retry on launch.
var redial = {}


func player_tag():
	var tag = Label3D.new()
	tag.name = "PlayerTag"
	tag.font_size = 38
	tag.position.y = 2.48
	tag.pixel_size = .003
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visibility_range_end = 15.
	return tag


func clear():
	redial = {}
	dedicated = false
	express.available = false
	express = Express.new()
	jam.stop()
	jam = Plaza.new()
	for actor in actors.values():
		actor.queue_free()
	actors.clear()
	for bell in instruments:
		bell.stop()
	for channel in receiver:
		channel.stop()
	nearby = []
	selected = 0
	last = -1


func offline():
	return dedicated and not jam.net and not jam.message.is_empty()


func can_redial():
	return offline() and not redial.is_empty()


func rejoin(demo):
	if not can_redial():
		return ERR_UNAVAILABLE
	return begin(
		demo, false, redial.host, redial.invite, 29442, "*", true, redial, redial.get("open", false)
	)


func hang_up(was_live):
	var retry = redial
	var public_line = jam.open_house
	var reason = jam.message
	if was_live and not jam.confirmed_id.is_empty():
		retry = {
			"host": jam.host_ip,
			"open": public_line,
			"invite": jam.code,
			"profile": jam.household_key_path(),
			"identity": jam.confirmed_id
		}
		reason = "Club line dropped   •   F4   Rejoin"
		if jam.desk.result == -1 or jam.desk.state == jam.desk.POSTING:
			reason = "Report unconfirmed   •   Check your block on rejoining"
	elif not retry.is_empty() and reason.begins_with("Club offline"):
		reason = "No answer   •   F4   Retry or use a new invitation"
	# Retire even on a paused heartbeat. Never carry a visitor's belongings,
	# queued purchases, approvals, active booth, cab ticket or score forward.
	clear()
	dedicated = true
	jam = Club.new()
	jam.open_house = public_line
	jam.message = reason
	redial = retry


func begin(
	demo, host, address = "", invite = "", port = 29441, bind_ip = "*",
	club = false, retry = {}, open_house = false
):
	if not retry.is_empty() and retry.get("open", false) != open_house:
		return ERR_INVALID_PARAMETER
	if open_house:
		club = true
	clear()
	demo.table.stop()
	if not demo.gloves.jam_part:
		var part = preload("res://showcase/v4/my_part.gd").new()
		part.mount(demo.gloves, demo.orchestra)
	demo.memorial.stand(demo)
	if instruments.is_empty():
		for voice in 4:
			for note in 8:
				var sound = Pit.make(self, voice, note)
				sound.volume_db = -19.
				sound.max_polyphony = 2
				sound.bus = "Music"
				instruments.append(sound)
	# A radio shares the jam samples but has no distance gain or camera pan.
	if club and receiver.is_empty():
		for source in instruments:
			var channel = AudioStreamPlayer.new()
			channel.stream = source.stream
			channel.bus = "Music"
			channel.max_polyphony = 2
			add_child(channel)
			receiver.append(channel)
	dedicated = club
	if club:
		jam = Club.new()
		jam.open_house = open_house
		if not retry.is_empty():
			redial = retry
			jam.key_file = retry.profile
			jam.expected_id = retry.identity
	var err = (
		jam.connect_club(address, invite)
		if club
		else jam.start(host, address, invite, port, bind_ip)
	)
	if club and err != OK:
		hang_up(false)
	demo.table.message = jam.message
	return err


func select_next():
	if dedicated:
		jam.request = -1
	var ids = jam.roster.keys()
	ids.erase(jam.seat)
	ids.sort()
	selected = ids[(ids.find(selected) + 1) % ids.size()] if ids.size() else 0


func toggle_mute():
	if selected:
		if jam.muted.has(selected):
			jam.muted.erase(selected)
		else:
			jam.muted[selected] = true
			if dedicated and selected == jam.phone.target:
				jam.phone.hang_up()


func update(demo, delta, paused):
	if dedicated:
		jam.concert.update(demo, jam, paused)
		jam.phone.mount = self
		if (jam.phone.target or jam.phone.reviewing) and demo.bill is Control:
			if demo.bill.menu or not demo.bill.visible or demo.bill.tucked():
				jam.phone.hang_up()
	var quiet = dedicated and jam.concert.screening()
	# A personal set keeps its audience private on floor cuts as well.
	var room = demo.bar_scene
	var personal = is_instance_valid(room) and room.post and room.post.on_stage and not quiet
	var p = [
		"performance" if personal else demo.district(),
		demo.player.global_position,
		float(demo.player.global_rotation.y),
		demo.bill.signal_time > 0.
	]
	var garden
	if p[0] == "room":
		var calls = demo.street_scene.house.exterior.calls
		p[0] = calls.current.get("hall", "")
		if p[0] == "conservatory":
			garden = calls.room.garden
			if dedicated and garden.request >= 0 and not paused:
				jam.tending = garden.request
			garden.request = -1
	if dedicated:
		if not quiet and p[0] == "bar" and jam.seat and is_instance_valid(demo.bar_scene.post.pool):
			jam.billiards.bind(demo.bar_scene.post.pool, 1, demo.gloves)
			jam.billiards.update_selection(jam, selected)
		elif jam.billiards.pool != null:
			jam.billiards.detach()
		jam.home = false
		jam.dreams.locate(demo, p[0], paused)
		jam.walk.locate(demo, p[0], paused)
		if p[0] == "orison":
			var house = demo.street_scene.house
			var pos = house.to_local(p[1])
			jam.home = (
				pos.x > .15
				and pos.x < 5.9
				and pos.z < -1.9
				and pos.z > -7.55
				and absf(pos.y - 3 * house.H) < 1.5
			)
			if jam.home and jam.kind == jam.VISIT:
				p[0] = "flat"
	var cab
	if is_instance_valid(demo.street_scene):
		var rail = demo.street_scene.house.exterior.railway
		express.available = jam.seat > 0 and (jam.hosting or jam.latest >= 0) and jam.message == ""
		express.time = jam.clock
		if rail.cab and express.available:
			if rail.link != express:
				express.install(rail, (jam.seat - 1) % Plaza.CAP)
			if (
				p[0] == "car"
				and express.riding_run >= 0
				and express.riding_run == floori(jam.clock / Express.LEG)
			):
				cab = rail.cab
				p[1] = cab.to_local(p[1])
				p[2] -= cab.global_rotation.y
				demo.book.award(4)
	if p[0] == "car" and not cab:
		p[0] = ""
	var paid = jam.freight_pay if dedicated else 0
	var minute = demo.preview_clock.position_minutes
	if jam.hosting and not dedicated:
		minute = demo.skywatch.publish(demo, jam)
	var was_live = dedicated and jam.seat > 0 and jam.latest >= 0
	jam.step(delta, p, demo.book.outfit, minute, paused)
	if dedicated and not jam.message.is_empty():
		hang_up(was_live)
		return
	if dedicated and jam.seat and not redial.is_empty():
		redial = {}
	if dedicated and jam.freight_pay > paid and p[0] in jam.HALLS:
		var station = demo.street_scene.house.exterior.calls
		station.room.celebrate()
		station.sound.pitch_scale = 1.84
		station.sound.play()
	if garden and dedicated and jam.seat:
		garden.listen(jam.flowers, jam.clock)
	# Keep the pause marker in the roster, but never project a partner
	# over a private room while the two clients are showing different flats.
	var private_room = dedicated and jam.home and (paused or not jam.shared)
	if paused and not private_room:
		return
	var rows = {} if private_room else jam.nearby(jam.here)
	nearby = rows.keys()
	if not jam.roster.has(selected):
		selected = 0
	for number in actors.keys():
		if (
			not rows.has(number)
			or jam.muted.has(number)
			or rows[number][4] != actors[number].appearance
		):
			actors[number].queue_free()
			actors.erase(number)
	if paused:
		return
	var beat = floori(jam.clock / jam.STEP)
	if dedicated and jam.tuned and jam.slot >= 0:
		beat = jam.radio_beat()
	var pitches = {}
	var arrivals = 0
	# One sync group for this view and frame only. Do not carry over
	# any transforms after a cut, disconnect, new outfit or clock step.
	var lead_step = null
	var dance_clock = fmod(jam.clock, 16.)
	var greetings = []
	var guide = []
	for number in rows:
		if jam.muted.has(number):
			continue
		var row = rows[number]
		var gap = row[1].distance_to(p[1])
		if not quiet and beat > last and not row[7] and gap < 14. and row[5] & (1 << (beat % 8)):
			var note = row[8] * 8 + (number - 1) % 8
			if not pitches.has(note) or gap < pitches[note][0]:
				pitches[note] = [gap, row[1]]
		if number == jam.seat:
			continue
		if not actors.has(number):
			# Sound and membership are immediate. Spread the casting cost across frames.
			if arrivals >= 2:
				continue
			arrivals += 1
			var actor = Neighbour.new()
			add_child(actor)
			actor.fit(demo.orchestra, (number - 1) % 2, row[4])
			actors[number] = actor
			actor.add_child(player_tag())
		var puppet = actors[number]
		var badge = puppet.get_node("PlayerTag")
		# Keep faces clear while wandering. A wave briefly identifies its sender.
		var focus = selected == number
		var crowded = rows.size() > 8
		var eligible = true
		if (
			quiet
			or (
				dedicated
				and jam.kind == jam.RING
				and number == jam.partner
				and not demo.bill.cues.pinned
			)
		):
			eligible = false
			badge.hide()
		elif focus:
			greetings.push_front(badge)
		elif row[3] and gap < 14.:
			greetings.append(badge)
		elif demo.bill.cues.pinned and (not crowded or gap < 5.):
			guide.append(badge)
		else:
			eligible = false
			badge.hide()
		# A seat keeps its number for this puppet's life. Only selection or
		# voice changes alter its text. Hidden names still identify partners.
		var badge_key = (8 if focus else 0) + (row[8] + 1 if row[5] and not row[7] else 0)
		if puppet.badge_key != badge_key:
			var part = ("► %d" if focus else "♪ %d") % number
			if row[5] and not row[7]:
				part += "  " + Pit.label(row[8], number)
			badge.text = part
			puppet.badge_key = badge_key
		if eligible:
			var sounding = not row[7] and row[5] & (1 << (beat % 8))
			badge.modulate = Color("ffd083") if sounding else Color.WHITE
			var rise = .09 * (1. - fposmod(jam.clock / jam.STEP, 1.)) if sounding else 0.
			badge.position = Vector3(0, 2.48 + rise, 0)
		# Carry the actor with the cab before smoothing their relative motion.
		if cab:
			if puppet.has_meta("cab_pose"):
				puppet.global_transform = cab.global_transform * puppet.get_meta("cab_pose")
			row = row.duplicate()
			row[1] = cab.to_global(row[1])
			row[2] += cab.global_rotation.y
		elif puppet.has_meta("cab_pose"):
			puppet.remove_meta("cab_pose")
		var near_game = dedicated and (jam.billiards.active or jam.at_cabinet())
		if gap < .48 or (near_game and gap < 5.):
			puppet.hide()
		else:
			var bench = -1
			if dedicated and p[0] == "street":
				bench = jam.walk.bench_of(number, demo.memorial, row[1])
			if bench >= 0:
				puppet.bench_yaw = demo.memorial.roots[bench].global_rotation.y
			puppet.play(row, jam.clock)
			var dancing = row[6] and bench < 0
			puppet.follow(delta, row, false, dance_clock if dancing else -1., bench >= 0, -1., lead_step)
			if dancing and not lead_step:
				lead_step = puppet
		if cab:
			puppet.set_meta(
				"cab_pose", cab.global_transform.affine_inverse() * puppet.global_transform
			)
	if not greetings.is_empty() or not guide.is_empty():
		arrange_tags(greetings + guide)
	if dedicated and not quiet and (jam.playback or jam.tuned):
		pitches.clear()
		if beat > last:
			var score = jam.air_score(beat) if jam.tuned else jam.tracks
			for i in score.size():
				if score[i] & (1 << (beat % 8)):
					pitches[i] = [0., p[1]]
	for pitch in pitches:
		if dedicated and jam.tuned:
			var channel = receiver[pitch]
			channel.volume_db = -15. - 10. * log(maxf(1., pitches.size() / 3.)) / log(10.)
			channel.play()
			played += 1
			continue
		var sound = instruments[pitch]
		sound.volume_db = -19. - 10. * log(maxf(1., pitches.size() / 3.)) / log(10.)
		sound.max_distance = 15.
		sound.unit_size = 4.
		sound.global_position = (
			(cab.to_global(pitches[pitch][1]) if cab else pitches[pitch][1]) + Vector3.UP * 1.35
		)
		sound.play()
		played += 1
	last = maxi(last, beat)


# A close wave can put the name above the top of the picture while the
# musician is still visible. Bring it inside the lens beside the head.
# Do not introduce an edge marker for musicians entirely out of shot.
func frame_tag(camera, badge):
	var point = badge.global_position
	if camera.is_position_behind(point):
		return false
	var lens = camera.get_viewport().get_visible_rect()
	var center = camera.unproject_position(point)
	var right = camera.global_basis.x
	var scale_px = center.distance_to(camera.unproject_position(point + right))
	var width = badge.font_size * badge.pixel_size * (.62 * badge.text.length() + 1.5)
	var margin = Vector2(width, .31) * (.5 * scale_px) + Vector2.ONE * 6.
	var safe = Rect2(lens.position + margin, lens.size - 2. * margin)
	if not safe.has_area():
		return false
	if not safe.has_point(center):
		var head = badge.get_parent().actor.head.global_position
		if not camera.is_position_in_frustum(head):
			return false
		var face = camera.unproject_position(head)
		center = center.clamp(safe.position, safe.end)
		var space = scale_px * .43
		if absf(center.y - face.y) < space + margin.y:
			var nudge = 1. if face.x < safe.get_center().x else -1.
			center.x = face.x + nudge * (space + margin.x)
			if center.x < safe.position.x or center.x > safe.end.x:
				return false
		badge.global_position = camera.project_position(center, -camera.to_local(point).z)
	return Rect2(center - margin, margin * 2.)


# Selection takes priority over greetings, then the optional walking guide.
# Keep the order stable across frames as players move and instruments bounce.
func arrange_tags(labels):
	var camera = get_viewport().get_camera_3d()
	var occupied = []
	for badge in labels:
		if not camera or not badge.get_parent().is_visible_in_tree() or occupied.size() >= 3:
			badge.hide()
			continue
		var box = frame_tag(camera, badge)
		if not box is Rect2:
			badge.hide()
			continue
		var clear_space = true
		for other in occupied:
			if box.intersects(other):
				clear_space = false
				break
		badge.visible = clear_space
		if clear_space:
			occupied.append(box)
