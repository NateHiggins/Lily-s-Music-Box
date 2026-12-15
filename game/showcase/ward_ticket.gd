extends Node3D
## Each keeper plays back the stamped sequence. Only the first shift pays.
const JOBS = [
	[
		["Violet dusk", [0, 1, 0], "A scrap of sunset. Mind the wet edge."],
		["Marigold", [2, 1, 2, 1], "The apron blooms in the dark."]
	],
	[
		["Night wagon", [0, 1, 2, 2], "Two blocks for the all-night counter."],
		["Cold snap", [0, 0, 1, 2], "The wagon sneezes a snowflake."]
	],
	[
		["Twin volumes", [0, 0, 1, 2], "The sisters share a spine."],
		["Gold edges", [0, 1, 2, 2], "Even the footnotes glitter."]
	],
	[
		["Double shot", [1, 1, 0], "The cup keeps its own time."],
		["Three sugars", [1, 2, 2, 2], "The spoon stands up and takes a bow."]
	],
	[
		["Red eye", [2, 0, 1], "Three roofs before breakfast."],
		["Round trip", [0, 2, 1, 0], "The pigeon brings back your footprints."]
	],
	[
		["Silk lining", [0, 1, 0, 2], "A spare pocket for a rainy day."],
		["Double seam", [0, 1, 2, 2], "The last stitch ties its own bow."]
	],
	[
		["Short hour", [2, 1, 0], "A little extra time for tea."],
		["Leap second", [0, 2, 1, 1], "The second hand jumps the queue."]
	],
	[
		["Fine linen", [0, 1, 0, 2], "The napkin folds itself into a swan."],
		["Sharp cuffs", [1, 1, 0, 2], "Two creases sharp enough to whistle."]
	],
	[
		["Back issues", [0, 2, 1], "The youngest letter goes to bed first."],
		["Year turn", [2, 0, 1, 2], "The date stamp chases its tail."]
	],
	[
		["Late extra", [2, 1, 0, 0], "One copy for the streetlamp."],
		["Heavy type", [2, 1, 1, 0], "The headlines leave tracks."]
	],
	[],  # Blue Note has its own live encore.
	[
		["Ferry run", [1, 0, 2], "The hatbox catches the last ferry."],
		["Lost claim", [2, 1, 0, 2], "A suitcase comes home with a tan."]
	]
]

var holes = []
var tones = []
var melody = []
var due = 0.
var elapsed = 0.
var job
var punch = 0.
var count = 0
var completed = false


func install(room, visits):
	room.add_child(self)
	job = JOBS[room.kind][visits % 2]
	room.order = job[1].duplicate()
	position = room.marks[3] + Vector3(-.98, -.013, .29)
	rotation.y = .18
	room.box(self, 0, -.185, -.041, .064, .37, .068, "Gold")
	room.box(self, 0, -.354, -.031, .39, .061, .24, "Black")
	room.box(self, 0, 0, 0, .60, .42, .038, "Black")
	room.box(self, 0, 0, .024, .565, .387, .018, "Pearl")
	room.box(self, 0, .195, .044, .18, .061, .025, "Gold")
	var heading = room.title(self, job[0].to_upper(), Vector3(0, .088, .038), .51)
	heading.modulate = Color("322429")
	heading.outline_size = 0
	for i in room.order.size():
		var x = (i - (room.order.size() - 1) * .5) * .126
		room.ball(self, x, -.071, .04, .10, .10, .014, "Gold")
		var dot = room.ball(self, x, -.071, .056, .075, .075, .017, "Black")
		dot.hide()
		holes.append(dot)
	for note in [293.66, 369.99, 440.]:
		var bell = room.chime(self, note * pow(2., (room.kind % 5) / 12.))
		bell.volume_db = -19.
		tones.append(bell)


func stamp(index):
	if count == 0:
		for dot in holes:
			dot.hide()
		melody.clear()
	holes[count].show()
	count += 1
	punch = .23
	tones[index].play()


func finish(order):
	completed = true
	count = 0
	melody = order.duplicate()
	melody.reverse()
	due = .18


func advance(delta):
	elapsed += delta
	punch = maxf(0., punch - delta)
	rotation.z = .052 * sin(elapsed * 2.) + .14 * sin(punch * PI / .23)
	if melody.is_empty():
		return
	due -= delta
	if due <= 0.:
		tones[melody.pop_front()].play()
		due = .19 if melody.size() % 2 else .3
