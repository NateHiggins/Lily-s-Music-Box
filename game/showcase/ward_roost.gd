extends Node3D
## One travelling trio shares the nearest live session. The only retained
## sound is the little instrument sample, never the room or its players.
const Salon = preload("res://showcase/ward_salon.gd")
var sessions = {}
var birds = []
var active
var step = -1
var poll = 0.


func remember(site, room):
	if site.voices == 0:
		sessions.erase(site.key)
	else:
		var samples = []
		for bell in room.bells:
			samples.append(bell.stream)
		sessions[site.key] = {"site":site, "samples":samples, "phase":room.turn, "at":Time.get_ticks_msec()}
	poll = 0.


func phase(site):
	var music = sessions.get(site.key)
	if not music:
		return 0.
	return music.phase + (Time.get_ticks_msec()-music.at)*.00184


func build(row):
	for i in 3:
		var pivot = Node3D.new()
		add_child(pivot)
		pivot.name = "Blackbird"+str(i+1)
		row.box(pivot,0,-.013,-.087,.236,.026,.319,"Black")
		row.box(pivot,0,-.009,.07,.229,.023,.02,"Gold")
		var body = Node3D.new()
		pivot.add_child(body)
		row.ball(body,0,.113,0,.188,.205,.153,"Black")
		row.ball(body,0,.099,.053,.133,.132,.073)
		row.ball(body,0,.222,0,.194,.176,.173,"Black")
		var wings = []
		for side in [-1,1]:
			row.ball(body,.032*side,.237,.073,.067,.088,.033)
			row.ball(body,.029*side,.234,.092,.023,.045,.012,"Black")
			row.ball(body,.041*side,.014,.02,.068,.03,.078,"Gold")
			var wing = row.ball(body,.098*side,.139,0,.079,.132,.068,"Black")
			wings.append(wing)
		row.ball(body,0,.202,.108,.076,.028,.082,"Gold")
		var bill = row.ball(body,0,.181,.109,.062,.018,.069,"Gold")
		# A curled forelock, twin quills and a three-feather fan.
		for j in i+1:
			var fan = float(j)-.5*i
			row.ball(body,fan*.04,.318-.014*absf(fan),0,.029,.085,.025,"Black").rotation.z = -.45*fan-.25
		for j in 3:
			var plume = row.ball(body,(j-1)*.045,.11,-.091,.052,.15,.046,"Black")
			plume.rotation = Vector3(-.86,0,-.45*(j-1))
		var voice = AudioStreamPlayer3D.new()
		pivot.add_child(voice)
		if AudioServer.get_bus_index("Music")>=0:
			voice.bus = "Music"
		voice.unit_size = 2.35
		voice.max_distance = 12.
		voice.volume_db = -21.
		birds.append({"pivot":pivot,"body":body,"bill":bill,"wings":wings,"voice":voice,"hit":0.})


func rest():
	for bird in birds:
		bird.voice.stop()
	hide()
	active = null
	poll = 0.


func perch(site, i):
	var small = site.sign.pixel_size < .003
	return Vector3((i-1)*(.291 if small else .39), -.57 if small else -.73, .169)


func heard(row, site):
	# A telephone pole may hide the middle of the sign. Test each singer.
	for i in [1,0,2]:
		if site.voices & (1<<i):
			var at = site.sign.transform * (perch(site,i)+Vector3.UP*.21)
			if row.street.trace(row.eye,at).is_empty():
				return true
	return false


func listen(row):
	var closest
	var best = 12.
	for song in sessions.values():
		var site = song.site
		var at = site.sign.transform * Vector3(0,-.4,.19)
		var d = row.eye.distance_to(at)
		if site == active:
			d -= .6
		if d >= best or site.base.basis.z.dot(row.eye-site.base.origin)<.05:
			continue
		if not heard(row,site):
			continue
		closest = site
		best = d
	if active == closest:
		return
	rest()
	if not closest:
		return
	if birds.is_empty():
		build(row)
	active = closest
	step = -1
	transform = active.sign.transform
	for i in 3:
		var bird = birds[i]
		# Allow for the player's low sight line and the full hop below the lettering.
		bird.pivot.position = perch(active,i)
		bird.pivot.visible = bool(active.voices & (1<<i))
		bird.voice.stream = sessions[active.key].samples[i]
		bird.hit = 0.
	show()


func advance(row,delta):
	if sessions.is_empty():
		return
	poll -= delta
	if poll <= 0.:
		listen(row)
		poll = .18
	if not active:
		return
	var beat = row.b if row.busy else phase(active)
	var next = floori(beat*2.)
	var look = to_local(row.to_global(row.eye))
	for i in 3:
		var bird = birds[i]
		if not bird.pivot.visible:
			continue
		if step != next and Salon.plays(active, i, next):
			bird.hit = 1.
			bird.voice.pitch_scale = Salon.pitch(active,i,next)
			bird.voice.play()
		var hit = bird.hit
		var swell = 1. + .19*hit
		bird.body.position.y = .083*sin(hit*PI)
		bird.body.scale = Vector3(1./sqrt(swell),swell,1./sqrt(swell))
		bird.body.rotation.y = clampf(atan2(look.x-bird.pivot.position.x,look.z),-.66,.66)
		bird.body.rotation.z = .1*sin(beat*PI+i)
		bird.bill.position.y = .181-.031*hit
		for j in 2:
			bird.wings[j].rotation.z = (1.-2.*j)*(.32+1.13*hit)
		bird.hit = maxf(0., hit-3.6*delta)
	step = next
