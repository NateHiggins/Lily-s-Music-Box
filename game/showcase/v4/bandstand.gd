extends Node3D
const Neighbour = preload("res://showcase/v4/neighbour.gd")
const Plaza = preload("res://showcase/v4/plaza.gd")
const Club = preload("res://showcase/v4/club.gd")
const Express = preload("res://showcase/v4/express.gd")
var express = Express.new()
var jam = Plaza.new()
var dedicated = false
var actors = {}
var bells = []
var last = -1
var selected = 0
var nearby = []
var played = 0


func clear():
	express.available = false
	express = Express.new()
	jam.stop()
	for actor in actors.values():
		actor.queue_free()
	actors.clear()
	for bell in bells:
		bell.stop()
	nearby = []
	selected = 0
	last = -1


func begin(demo, host, address = "", invite = "", port = 29441, bind_ip = "*", club = false):
	clear()
	demo.table.stop()
	demo.memorial.stand(demo)
	if bells.is_empty():
		for hz in [196., 246.94, 293.66, 329.63, 392., 493.88, 587.33, 659.26]:
			var sound = preload("res://showcase/ink_band.gd").make_bell(self, hz)
			sound.volume_db = -19.
			sound.bus = "Music"
			bells.append(sound)
	dedicated = club
	jam = Club.new() if club else Plaza.new()
	var err = (
		jam.connect_club(address, invite)
		if club
		else jam.start(host, address, invite, port, bind_ip)
	)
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


func update(demo, delta, paused):
	var p = [
		demo.district(),
		demo.player.global_position,
		float(demo.player.global_rotation.y),
		demo.bill.signal_time > 0.
	]
	if dedicated:
		if p[0] == "bar" and jam.seat and is_instance_valid(demo.bar_scene.post.pool):
			jam.billiards.bind(demo.bar_scene.post.pool, 1, demo.gloves)
			jam.billiards.update_selection(jam, selected)
		elif jam.billiards.pool != null:
			jam.billiards.detach()
		jam.home = false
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
	jam.step(delta, p, demo.book.outfit, demo.preview_clock.position_minutes, paused)
	if paused:
		return
	if (
		jam.latest >= 0
		and jam.seat
		and p[0] in ["roof", "street", "shop", "overlook"]
		and absf(jam.minute - demo.preview_clock.position_minutes) > .05
	):
		demo.preview_clock.seek(jam.minute)
	var rows = jam.nearby(jam.here)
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
	var beat = floori(jam.clock / jam.STEP)
	var pitches = {}
	for number in rows:
		if jam.muted.has(number):
			continue
		var row = rows[number]
		var gap = row[1].distance_to(p[1])
		if beat > last and not row[7] and gap < 14. and row[5] & (1 << (beat % 8)):
			var note = (number - 1) % 8
			if not pitches.has(note) or gap < pitches[note][0]:
				pitches[note] = [gap, row[1]]
		if number == jam.seat:
			continue
		if not actors.has(number):
			var actor = Neighbour.new()
			add_child(actor)
			actor.fit(demo.orchestra, (number - 1) % 2, row[4])
			actors[number] = actor
			var tag = Label3D.new()
			tag.text = "♪ " + str(number)
			tag.font_size = 38
			tag.position.y = 2.48
			tag.pixel_size = .003
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.visibility_range_end = 15.
			actor.add_child(tag)
		var puppet = actors[number]
		# Carry the actor with the cab before smoothing their relative motion.
		if cab:
			if puppet.has_meta("cab_pose"):
				puppet.global_transform = cab.global_transform * puppet.get_meta("cab_pose")
			row = row.duplicate()
			row[1] = cab.to_global(row[1])
			row[2] += cab.global_rotation.y
		elif puppet.has_meta("cab_pose"):
			puppet.remove_meta("cab_pose")
		if gap < .48 or (dedicated and jam.billiards.active and gap < 5.):
			puppet.hide()
		else:
			puppet.follow(delta, row, false, fmod(jam.clock, 16.) if row[6] else -1.)
		if cab:
			puppet.set_meta(
				"cab_pose", cab.global_transform.affine_inverse() * puppet.global_transform
			)
	if dedicated and jam.playback:
		pitches.clear()
		if beat > last:
			for i in jam.tracks.size():
				if jam.tracks[i] & (1 << (beat % 8)):
					pitches[i] = [0., p[1]]
	for pitch in pitches:
		var sound = bells[pitch]
		sound.max_distance = 15.
		sound.unit_size = 4.
		sound.global_position = (
			(cab.to_global(pitches[pitch][1]) if cab else pitches[pitch][1]) + Vector3.UP * 1.35
		)
		sound.play()
		played += 1
	last = maxi(last, beat)
