extends RefCounted
## The date book and the house referee draw from the same walking survey.
## Targets are feet in world metres, in the space used by the public pose.
const Daybook = preload("res://showcase/v4/daybook.gd")
const STOPS = "res://showcase/v4/outing_stops.json"
const ROUTE = [0, 3, 2, 1, 4, 5, 3, 1, 4, 0, 3, 2, 1, 4, 5, 1, 3]
# Each month is a short story in four instalments, with its own title.
const CHAPTERS = [
	[
		"The Frozen Note",
		"A low note froze to the sill. Nobody can budge it.",
		"A warm palm loosens one corner. Out comes a little hiss.",
		"Now it bends. A note can take a bow before it leaves.",
		"The sill is bare. Every kettle on the block sings low."
	],
	[
		"Two for a Penny",
		"A penny rolls between two shoes. Both tap to claim it.",
		"One heel calls heads, the other tails. The penny spins.",
		"Three taps from the left. Three from the right. A truce?",
		"The penny falls flat. The shoes go home together."
	],
	[
		"Paper Boats",
		"A wet headline slips its moorings at the curb.",
		"Two quick folds and the morning news has a prow.",
		"A little ink runs. A great scandal goes down the drain.",
		"The sports page makes it all the way across the puddle."
	],
	[
		"Rain Rehearsal",
		"Rain auditions for the band. The first drop comes in late.",
		"Tin takes the high part. Canvas asks for something soft.",
		"A leaky awning finds the beat and sticks to it all night.",
		"The clouds move on. The drainpipe gets an encore."
	],
	[
		"A Green Room",
		"A shoot noses up between two flags of pavement.",
		"It borrows a little shade from a passing umbrella.",
		"The bud stands on tiptoe to get a look at the band.",
		"A yellow flower opens. There is a bee in the front row."
	],
	[
		"Long Division",
		"At suppertime a shadow steps clean off its owner's shoe.",
		"It stretches to the corner and waits for the light.",
		"One slow turn and it wears the whole street like a coat.",
		"The lamps come on. Two short shadows split the fare."
	],
	[
		"Ice on Credit",
		"A glass of lemonade is keeping a very small orchestra.",
		"Three cubes clatter for a penny. Two will play for less.",
		"One cube left. It taps a farewell against the glass.",
		"A spoon takes up the tune. Somebody tips the straw."
	],
	[
		"Open Windows",
		"One open window hums the first half of a waltz.",
		"Across the way a second window knows the other half.",
		"A passing train cuts in. Both windows lose their place.",
		"They pick it up together, a little faster this time."
	],
	[
		"The Spare Chair",
		"A chair sits out the first dance. Its legs are shy.",
		"Under cover of a bass run, one foot slides an inch.",
		"By the third number all four feet are on the floor.",
		"Somebody sits down. The chair leads anyway."
	],
	[
		"The Understudy",
		"A coat on a peg learns the shape of a conductor.",
		"A draught takes one sleeve. The other sets the tempo.",
		"The hat above it rises for the final chord.",
		"The peg is bare. A tune goes walking down the stairs."
	],
	[
		"A Bar of Sky",
		"On the roof, a scrap of sky has caught in the lines.",
		"Pluck one thread and the whole block rings like a glass.",
		"Fold the tune into a pocket. Leave the last bar open.",
		"A year later the roof gives back the missing bar. Yours."
	],
	[
		"String of Lights",
		"A lamp starts blinking. The next one picks up the count.",
		"Half the block is playing now. One bulb sits in the dark.",
		"Leave a space where its note belongs. Wait for it.",
		"At midnight one small light plays the whole street out."
	]
]
static var _stops: Array = []


static func page(day: int) -> Dictionary:
	if _stops.is_empty():
		_stops = JSON.parse_string(FileAccess.get_file_as_string(STOPS))
	day = posmod(day, 365)
	var route_index := day % ROUTE.size()
	var place: int = ROUTE[route_index]
	# Advance each district's own carousel once per visit. This includes
	# earlier stops at the same venue within the incomplete circuit.
	var visit := floori(float(day) / ROUTE.size()) * ROUTE.count(place)
	for i in route_index:
		if ROUTE[i] == place:
			visit += 1
	var stops: Array = _stops[place]
	var stop: Dictionary = stops[visit % stops.size()]
	var target: Array = stop.target
	var ordinal := (day + Daybook.OPENING) % 365
	var month := 1
	while ordinal >= Daybook.MONTH_START[month]:
		month += 1
	var date: int = ordinal - Daybook.MONTH_START[month - 1] + 1
	var week := mini(3, floori((date - 1) / 7.0))
	# The first three instalments open the book on 10, 17 and 24 November.
	# The last one closes it the following year, on 1–9 November.
	if month == 11:
		week = 3 if date < 10 else floori((date - 10) / 7.0)
	var story: Array = CHAPTERS[month - 1]
	return {
		"place": place,
		"spot": stop.spot,
		"sign": stop.sign,
		"lead": stop.lead,
		"invitation": stop.invitation,
		"target": Vector3(target[0], target[1], target[2]),
		"radius": float(stop.radius),
		"chapter": story[0],
		"story": story[week + 1],
		"month": month,
		"date": date
	}
