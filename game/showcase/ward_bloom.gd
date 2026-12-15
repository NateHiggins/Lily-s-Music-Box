extends RefCounted
## Each planter is a puppet. When two gardeners work the three beds,
## all three turn outwards and sing a round with the keeper.
var request = -1
var shared = 0
var receiving = 0.
var encore = false
var open = [0., 0., 0.]
var local = [0., 0., 0.]
var blooms = []
var moths = []
var notes = []
var beat = -1
var age = 0.
const ROUND = [0, 1, 2, 1, 0, 2, 1, 2]


# A gardener growing out of a little seed bulb. The flexible stem
# keeps nodding briefly after the keeper stamps a job.
func sprout(r, pivot):
	r.ball(pivot, 0, -.072, 0, .38, .081, .38, "Black")
	var stem = Node3D.new()
	pivot.add_child(stem)
	stem.position.y = -.066
	r.bar(stem, Vector3.ZERO, Vector3(0, .147, 0), .033)
	for s in [-1, 1]:
		var leaf = r.ball(stem, .148 * s, .17, 0, .387, .156, .136, "Black")
		leaf.rotation.z = s * .61
		r.ball(leaf, 0, 0, .406, .694, .109, .211, "Pearl")
	r.cues.append(
		func():
			var wave = sin(r.flourish * 12.) * minf(1., r.flourish * 3.)
			stem.rotation.z = .21 * sin(r.age * 2.) + .35 * wave
	)


func plant(r, holder, i):
	r.ball(holder, 0, -.1, 0, .454, .286, .439, "Black")
	r.ball(holder, 0, .008, 0, .523, .09, .511, "Gold")
	r.ball(holder, 0, .04, 0, .421, .062, .418, "Black")
	r.bar(holder, Vector3(0, 0, 0), Vector3(0, .418, 0), .053, "Gold")
	for side in [-1, 1]:
		r.ball(holder, side * .13, .176, .02, .319, .104, .131, "Gold").rotation.z = side * .6
	var head = Node3D.new()
	holder.add_child(head)
	head.position.y = .469
	var petals = []
	for j in 6 + i * 2:
		var pivot = Node3D.new()
		head.add_child(pivot)
		pivot.rotation.z = TAU * j / (6 + i * 2)
		var lip = Node3D.new()
		pivot.add_child(lip)
		r.ball(lip, 0, .208, -.016, .17 - .023 * i, .314, .112, "Pearl" if i != 1 else "Gold")
		petals.append(lip)
	r.ball(head, 0, 0, 0, .359, .359, .174, "Black")
	r.ball(head, 0, 0, .026, .33, .33, .162, "Pearl")
	r.face(head, 0, .043, .112, 1.08)
	var mouth = r.ball(head, 0, -.061, .101, .094, .032, .053, "Black")
	blooms.append([head, petals, mouth])
	var voice = r.chime(holder, [329.628, 415.305, 493.883][i])
	voice.unit_size = 3.
	voice.volume_db = -16.
	notes.append(voice)


func mount(r):
	for i in 10:
		var m = Node3D.new()
		r.add_child(m)
		r.ball(m, 0, 0, 0, .042, .104, .044, "Black")
		for s in [-1, 1]:
			r.ball(m, s * .067, .023, 0, .104, .155, .046, "Pearl").rotation.z = -s * .51
		m.hide()
		moths.append(m)


func tend(i):
	request = i
	local[i] = 18.


func listen(mask, clock):
	# Drop into the same note as everyone else, even on a late arrival.
	age = clock
	receiving = .6
	shared = mask


func hint():
	if encore:
		return "Moonflower chorus   •   Three beds in bloom"
	if receiving > 0.:
		return "Club duet   •   Tend all three beds with a friend in 18 seconds"
	return ""


func advance(r, delta):
	receiving = maxf(0., receiving - delta)
	var live = receiving > 0. and shared == 15
	if live and not encore:
		r.celebrate()
		beat = -1
	encore = live
	if receiving <= 0.:
		age += delta
	var now = floori(age * 2.)
	if live and now != beat:
		beat = now
		var voice = notes[ROUND[beat % ROUND.size()]]
		voice.pitch_scale = 2. if beat % 8 == 7 else 1.
		if not r.busy:
			voice.play()
	for i in 3:
		local[i] = maxf(0., local[i] - delta)
		var active = (shared & (1 << i)) != 0 if receiving > 0. else local[i] > 0.
		open[i] = move_toward(open[i], 1. if active else 0., delta * 2.82)
		var plant = blooms[i]
		var lead = live and i == ROUND[now % ROUND.size()]
		var pulse = sin(fposmod(age * 2., 1.) * PI) if lead else 0.
		plant[0].position.y = .447 + .092 * open[i] + .118 * pulse
		plant[0].rotation.z = (.066 + .17 * open[i]) * sin(3. * r.age + i)
		plant[0].rotation.y = sin(2.05 * r.age + i) * .26 if live else 0.
		for petal in plant[1]:
			petal.rotation.x = lerpf(-1.14, -.093 + .243 * pulse, open[i])
		plant[2].scale.y = .028 + .083 * pulse
	for i in moths.size():
		var m = moths[i]
		m.visible = live
		if not live:
			continue
		var t = TAU * i / moths.size() + age * .74
		m.position = Vector3(2.264 * sin(t), 2.57 + .34 * sin(4. * t + age), 2.347 * cos(t) - .59)
		m.rotation = Vector3(.14 * sin(t), t + PI * .5, .41 * sin(t * 3.))
		m.scale.x = .66 + .34 * cos(age * 28. + i)
