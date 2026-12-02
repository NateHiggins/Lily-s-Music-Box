extends Node
## The residents' agenda, headless: every resident has a lived day in every
## season; hard blocks always hold; bad weather keeps the frail indoors; a
## resolved story beat retires the compulsion and brings the change; trusted
## residents come to find the player and wary ones keep away; friends visit
## and the people who avoid each other do. With AGENDA_REPORT set, the four
## sample days are written out as timetables.

const SCENARIOS := [
	{"name": "Winter Tuesday, sleet", "day": "tue", "doy": 15,
		"weather": {"temperature_c": -3.0, "rain_intensity": 1.2, "snow_intensity": 0.5, "wind_speed_kmh": 40.0}},
	{"name": "Spring Sunday, fair", "day": "sun", "doy": 112,
		"weather": {"temperature_c": 16.0, "rain_intensity": 0.0, "snow_intensity": 0.0, "wind_speed_kmh": 12.0}},
	{"name": "Summer Saturday, hot and clear", "day": "sat", "doy": 195,
		"weather": {"temperature_c": 31.0, "rain_intensity": 0.0, "snow_intensity": 0.0, "wind_speed_kmh": 8.0}},
	{"name": "Autumn Thursday, steady rain", "day": "thu", "doy": 297,
		"weather": {"temperature_c": 10.0, "rain_intensity": 1.5, "snow_intensity": 0.0, "wind_speed_kmh": 22.0}},
]
const PLACES := ["unit", "visit", "lobby", "mail_bank", "corridor", "stairs", "half_landing", "laundry",
		"roof", "light_court", "bodega", "harukiya_bar", "luncheonette", "hand_laundry", "news_cigars",
		"photo_supplies", "out"]

var _fails := 0
var schedule: ScheduleDirector
var agenda: ResidentAgenda
var weather: Dictionary = {}
var known: Dictionary = {}
var trust: Dictionary = {}
var player := ""


func _check(label: String, ok: bool) -> void:
	print("RESIDENT AGENDA: ", label, " = ", ok)
	if not ok:
		_fails += 1


func _ready() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	CampaignClock.new().configure_date(1928, 11, 10, 9 * 60)
	schedule = ScheduleDirector.new()
	add_child(schedule)
	schedule.setup(null, {})
	agenda = ResidentAgenda.new()
	add_child(agenda)
	_check("the agenda reads its motives and every resident is on the timetable",
			agenda.setup(schedule, func() -> Dictionary: return weather, func() -> String: return player,
			func(flag: String) -> bool: return known.has(flag),
			func(resident: String) -> int: return int(trust.get(resident, 0))))
	if agenda.enabled:
		if OS.get_environment("AGENDA_QUERY_ONLY") == "1":
			var larder := KitchenLarder.new()
			_check("query diagnostic loads the real household data", larder.load_data(agenda.homes()))
			if larder.errors.is_empty():
				larder.bind({})
				_shortage_queries(larder)
		else:
			_run()
	print("RESIDENT AGENDA TEST: %d failures" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _run() -> void:
	_check("all nineteen residents have motives (the eighteen and Lily)", agenda.order.size() == 19)
	var plans := {}
	var started := Time.get_ticks_msec()
	for scenario: Dictionary in SCENARIOS:
		weather = scenario.weather
		plans[scenario.name] = {}
		for slug in agenda.order:
			plans[scenario.name][slug] = agenda.day_plan(slug, scenario.day, scenario.doy, false)
	var per_day := float(Time.get_ticks_msec() - started) / float(SCENARIOS.size() * agenda.order.size())
	print("  full-day plan: %.1f ms per resident-day" % per_day)
	_coverage(plans)
	_hard_blocks(); _envelope_day(); _washer_repair(); _mail_appointment(); _price_coffees()
	_late_route_restriction()
	_weather(plans)
	_story()
	_player()
	_people(plans)
	_reconstruct()
	var kitchen := _kitchens()
	if OS.get_environment("AGENDA_REPORT") != "":
		_report(plans, OS.get_environment("AGENDA_REPORT"), kitchen)


func _late_route_restriction() -> void:
	var trial := ResidentAgenda.new()
	if not trial.setup(schedule):
		_check("route restriction fixture loads", false)
		trial.free()
		return
	const PETER := "peter_wren"
	const MONDAY := 161 # June 10, 1929
	trial.advance("mon", MONDAY, false, 1074)
	var block := schedule.resolve(PETER, "mon", 1074, MONDAY, false)
	# The installed 17:54 reconstruction cached this need while the graph
	# was still attaching. Peter's actual route has no luncheonette stop.
	var live: Dictionary = trial._live[PETER]
	var choice: Dictionary = live.choice.duplicate()
	choice.merge({"source":"need", "place":"luncheonette", "activity":"eating",
		"why":"a plate and company at the luncheonette", "motive":"food", "block":block}, true)
	live.choice = choice
	_check("unrestricted initial query keeps the cached shop choice",
		trial.decide(PETER, "mon", 1074, MONDAY, false).place == "luncheonette")
	var before := RealityState.data.duplicate(true)
	trial.restrict(PETER, ["unit", "mail_bank", "out"])
	var supported := trial.decide(PETER, "mon", 1074, MONDAY, false)
	_check("late route registration immediately projects the real mail timetable",
		supported.place == "mail_bank" and supported.source == "timetable")
	_check("projecting the route does not rewrite agenda history or household custody",
		live.choice.place == "luncheonette" and RealityState.data == before)
	trial.free()


## Saturday work already carries Omar to these machines; the return visit
## ends before his bodega errand. Sunday dinner and the observance stay intact.
func _washer_repair() -> void:
	var day := 166 # 1929-06-15, Saturday, authored 365-key calendar.
	var meet := {"omar_bell": "lena_ortiz", "lena_ortiz": "omar_bell"}
	for slug: String in meet:
		for m: int in [1020, 1049]:
			var block := schedule.resolve(slug, "sat", m, day, false)
			_check(slug + " Saturday washer appointment " + str(m), block.get("place") == "laundry"
					and ScheduleDirector.has_appointment(block) and meet[slug] in block.get("with", []))
		# Normal Agenda chooses this block even after six hours of reconstruction.
		var chosen := agenda.decide(slug, "sat", 1030, day, false)
		_check(slug + " actually chooses the Saturday appointment", chosen.get("place") == "laundry"
				and chosen.get("source") == "timetable")
	_check("Omar's bodega errand still begins at 17:30", schedule.resolve("omar_bell", "sat", 1050, day, false).get("place") == "bodega")
	_check("Lena's washing continues past the repair", schedule.resolve("lena_ortiz", "sat", 1050, day, false).get("place") == "laundry")
	_check("Lena sees Cam on Sunday", "cam_ortiz" in schedule.resolve("lena_ortiz", "sun", 1030, day + 1, false).get("with", []))
	_check("March 25 observance supersedes ordinary work", schedule.resolve("lena_ortiz", "mon", 1030, 84, false).get("activity") == "ritual")


## Real Friday shortage and held shopping compete with the authored encounter.
func _mail_appointment() -> void:
	var day := 165 # Friday, 1929-06-14, on the game's 365-key calendar.
	var kitchen := KitchenLarder.new()
	if not kitchen.load_data(agenda.homes()):
		_check("mail control loads the real kitchen", false)
		return
	kitchen.bind({})
	var pair := {"peter_wren": "evelyn_marsh", "evelyn_marsh": "peter_wren"}
	for slug: String in pair:
		var unit := kitchen.unit_of(slug)
		kitchen.state.units[unit].stock.clear()
		kitchen.state.units[unit].portions = 0
		_check(slug + " actually needs a shopping trip", not kitchen.shopping_stop_for(kitchen.missing(slug), 1080).is_empty())
		for m: int in [1080, 1085, 1094]:
			var block := schedule.resolve(slug, "fri", m, day, false)
			_check(slug + " weekday overlap " + str(m), block.get("place") == "mail_bank"
					and ScheduleDirector.has_appointment(block) and pair[slug] in block.get("with", []))
		for m: int in [465, 1079, 1095, 1099, 1100]:
			_check(slug + " outside overlap " + str(m), not ScheduleDirector.has_appointment(schedule.resolve(slug, "fri", m, day, false)))
		for weekend: String in ["sat", "sun"]:
			_check(slug + " weekend has no standing mail meeting", not ScheduleDirector.has_appointment(schedule.resolve(slug, weekend, 1085, day + (1 if weekend == "sat" else 2), false)))
	agenda.larder = kitchen
	var saved_pantry := kitchen.state.duplicate(true)
	for m: int in [1080, 1090]:
		for slug: String in pair:
			var chosen := agenda.decide(slug, "fri", m, day, false)
			_check(slug + " comes to mail with an empty pantry at " + str(m), chosen.get("place") == "mail_bank"
					and chosen.get("source") == "timetable" and pair[slug] in chosen.get("with", []))
	_check("reconstructing mail does not stock or spend the household pantry", kitchen.state == saved_pantry)
	agenda.larder = null
	_check("Peter takes his meal after the mail", schedule.resolve("peter_wren", "fri", 1095, day, false).get("place") == "unit:kitchen")
	_check("Evelyn finishes her own mail", schedule.resolve("evelyn_marsh", "fri", 1095, day, false).get("place") == "mail_bank")
	_check("Peter's passed filing deadline retains its envelope ritual", schedule.resolve("peter_wren", "tue", 1085, 120, false).get("activity") == "ritual")
	_check("Evelyn stays home at the start of term", schedule.resolve("evelyn_marsh", "mon", 1085, 244, false).get("place") == "unit")
	_check("Peter's term-day check is unaccompanied", not ScheduleDirector.has_appointment(schedule.resolve("peter_wren", "mon", 1085, 244, false)))


## The visitor waits outside from 11:30. Noel receives him only from noon.
func _price_coffees() -> void:
	var sunday := 167 # June 16, 1929
	var trial := ResidentAgenda.new()
	if not trial.setup(schedule):
		_check("Price agenda loaded", false)
		trial.free()
		return
	var kitchen := KitchenLarder.new()
	if not kitchen.load_data(trial.homes()):
		_check("Price kitchen loaded", false)
		trial.free()
		return
	kitchen.bind({})
	trial.larder = kitchen
	var places := {"noel_price": "unit:doorway", "jonah_price": "visit:4C_doorway"}
	for slug: String in places:
		var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
				"res://data/orison_v2/%s_routine.json" % slug))
		var destinations: Dictionary = route.places
		_check(slug + " has the actual doorway route", destinations.has(places[slug]))
		trial.restrict(slug, destinations.keys())
		var unit := kitchen.unit_of(slug)
		kitchen.state.units[unit].stock.clear()
		kitchen.state.units[unit].portions = 0
		_check(slug + " has an available shopping trip", not kitchen.shopping_stop_for(kitchen.missing(slug), 720).is_empty())
		var start := 720 if slug == "noel_price" else 690
		var other := "jonah_price" if slug == "noel_price" else "noel_price"
		for minute: int in [start - 1, start, 719, 720, 749, 750]:
			var block := schedule.resolve(slug, "sun", minute, sunday, false)
			var active := minute >= start and minute < 750
			_check("%s Sunday appointment boundary %d" % [slug, minute],
					ScheduleDirector.has_appointment(block) == active and (not active
					or (block.place == places[slug] and other in block.get("with", []))))
		for day: String in ["sat", "mon"]:
			var block := schedule.resolve(slug, day, 720, sunday + (-1 if day == "sat" else 1), false)
			_check(slug + " has no coffee appointment on " + day, not ScheduleDirector.has_appointment(block))
	var pantry := kitchen.state.duplicate(true)
	for minute: int in [690, 720, 740]:
		for slug: String in places:
			if slug == "noel_price" and minute < 720: continue
			var chosen := trial.decide(slug, "sun", minute, sunday, false)
			_check("%s goes to the correct side of 4C at %d on an empty pantry" % [slug, minute],
					chosen.get("place") == places[slug] and chosen.get("source") == "timetable")
	_check("predicting the coffee visit leaves pantry authority intact", kitchen.state == pantry)
	var sealed := schedule.resolve("noel_price", "sun", 720, 48, false)
	_check("his February 17 sealed-flat inventory still supersedes coffee",
			sealed.get("activity") == "ritual" and not ScheduleDirector.has_appointment(sealed))
	trial.free()


## Every resident's day is covered end to end with legal places and activities.
func _coverage(plans: Dictionary) -> void:
	var gaps := 0
	var illegal := 0
	for scenario: String in plans:
		for slug: String in plans[scenario]:
			var at := 0
			for segment: Dictionary in plans[scenario][slug]:
				if int(segment.start) != at:
					gaps += 1
				at = int(segment.end)
				var place := str(segment.place)
				var root := "unit" if place.begins_with("unit") else ("visit" if place.begins_with("visit:") else place)
				if root not in PLACES or str(segment.activity) not in agenda.motives.activities:
					illegal += 1
					print("  illegal: %s %s %s %s" % [scenario, slug, place, segment.activity])
			if at != 1440:
				gaps += 1
	_check("every resident's day runs midnight to midnight without a gap", gaps == 0)
	_check("every place and activity is in the timetable grammar", illegal == 0)


## Sleep, work, transit and ritual blocks are never bent.
func _hard_blocks() -> void:
	weather = SCENARIOS[0].weather
	var broken := 0
	for slug in agenda.order:
		for minute in range(0, 1440, 30):
			var block := schedule.resolve(slug, "tue", float(minute), 15, false)
			if str(block.get("activity", "")) not in agenda.motives.hard_activities:
				continue
			var lived := agenda.decide(slug, "tue", float(minute), 15, false)
			if str(lived.get("place", "")) != str(block.get("place", "unit")):
				broken += 1
				print("  hard block bent: %s %d %s -> %s" % [slug, minute, block.place, lived.get("place", "")])
	_check("hard blocks (sleep, work, transit, ritual) always hold", broken == 0)


## Friday 19 July (doy 200): the timetable keeps Cam in the lobby with Adela's
## envelope through ten past six, whatever his appetite (a special day: no other date).
func _envelope_day() -> void:
	var envelope := true
	for minute in [1075, 1085, 1090, 1095]:
		envelope = envelope and str(agenda.decide("cam_ortiz", "fri", float(minute), 200, false).get("place", "")) == "lobby"
	_check("the 19 July timetable holds Cam in the lobby through 18:15", envelope)

## Exposed choices made of their own will, summed over residents.
func _exposed_minutes(plan: Dictionary, sources: Array) -> int:
	var total := 0
	for slug: String in plan:
		for segment: Dictionary in plan[slug]:
			var place := str(segment.place).split(":")[0]
			if bool(agenda.motives.places.get(place, {}).get("exposed", false)) and str(segment.source) in sources:
				total += int(segment.end) - int(segment.start)
	return total


func _weather(plans: Dictionary) -> void:
	var sleet := _exposed_minutes(plans[SCENARIOS[0].name], ["need", "friend", "shadow", "growth"])
	var spring := _exposed_minutes(plans[SCENARIOS[1].name], ["need", "friend", "shadow", "growth"])
	print("  minutes out of doors by choice: sleet %d, spring %d" % [sleet, spring])
	_check("residents go out of doors by choice in fair weather", spring > 0)
	_check("sleet keeps them in: fewer chosen minutes out of doors", sleet < spring)
	var kept := 0
	for slug: String in plans[SCENARIOS[0].name]:
		for segment: Dictionary in plans[SCENARIOS[0].name][slug]:
			if str(segment.source) == "timetable":
				continue
			if str(segment.why).contains("cold") or str(segment.place) == "laundry":
				kept += int(segment.end) - int(segment.start)
	print("  sleet: %d minutes sought warmth by choice" % kept)
	var hot_air := 0
	for slug: String in plans[SCENARIOS[2].name]:
		for segment: Dictionary in plans[SCENARIOS[2].name][slug]:
			if str(segment.place) in ["roof", "light_court"] and str(segment.source) != "timetable":
				hot_air += int(segment.end) - int(segment.start)
	print("  hot Saturday: %d minutes on the roof or in the light court by choice" % hot_air)
	_check("a hot clear day draws residents up for air", hot_air > 0)


## The story beat: a resident's compulsion runs until their case is resolved,
## then the change appears instead.
func _story() -> void:
	weather = SCENARIOS[1].weather
	known.clear()
	var before := _sources("sun", 112)
	for slug in agenda._arcs:
		known[str(agenda._arcs[slug][0])] = true
		known[str(agenda._arcs[slug][1])] = true
	var after := _sources("sun", 112)
	known.clear()
	print("  compulsion minutes before %d, after %d; changed minutes after %d" % [
			before.get("shadow", 0), after.get("shadow", 0), after.get("growth", 0)])
	_check("unresolved residents act on their compulsions", int(before.get("shadow", 0)) > 0)
	_check("resolution retires every compulsion", int(after.get("shadow", 0)) == 0)
	_check("resolved residents do something new", int(after.get("growth", 0)) > 0)
	known[str(agenda._arcs["teresa_vale"][0])] = true
	known[str(agenda._arcs["teresa_vale"][1])] = true
	var rested := 0
	for segment: Dictionary in agenda.day_plan("teresa_vale", "sat", 195, false):
		if str(segment.source) == "growth":
			rested += 1
	known.clear()
	_check("Teresa, her beat resolved, lets an hour go undefended", rested > 0)


func _sources(day: String, doy: int) -> Dictionary:
	var totals := {}
	for slug in agenda.order:
		for segment: Dictionary in agenda.day_plan(slug, day, doy, false):
			totals[segment.source] = int(totals.get(segment.source, 0)) + int(segment.end) - int(segment.start)
	return totals


## The player: trusted residents come to find them in a shared room; a
## resident who distrusts them keeps out of the room they are in.
func _player() -> void:
	weather = SCENARIOS[1].weather
	trust = {"lena_ortiz": 3}
	player = "lobby"
	agenda.advance("wed", 100, false, 600)
	var found := false
	for minute in range(610, 1200, 10):
		agenda.advance("wed", 100, false, minute)
		if str(agenda._live.lena_ortiz.choice.place) == "lobby":
			found = true
			break
	_check("Lena, who trusts the night man, comes down to the lobby where he is", found)
	trust = {"evelyn_marsh": -2}
	player = "mail_bank"
	agenda.live_day = ""
	agenda.advance("wed", 100, false, 1060)
	var avoided := true
	for minute in range(1070, 1110, 10):
		agenda.advance("wed", 100, false, minute)
		if str(agenda._live.evelyn_marsh.choice.place) == "mail_bank":
			avoided = false
	var timetable := str(schedule.resolve("evelyn_marsh", "wed", 1090.0, 100, false).get("place", ""))
	print("  Evelyn's timetable at 18:10 says %s" % timetable)
	_check("Evelyn, who distrusts the night man, skips the mail bank while he is at it", avoided)
	player = "roof"
	agenda.live_day = ""
	agenda.advance("wed", 100, false, 1080)
	_check("wary Evelyn keeps her appointment when the night man is elsewhere",
			agenda._live.evelyn_marsh.choice.place == "mail_bank")
	trust = {}
	player = ""
	agenda.live_day = ""


## Friends call on each other; people who avoid each other are not found in
## the same room by choice.
func _people(plans: Dictionary) -> void:
	var visits := 0
	var meetings := 0
	for scenario: String in plans:
		for slug: String in plans[scenario]:
			for segment: Dictionary in plans[scenario][slug]:
				if str(segment.source) == "friend":
					visits += 1
		for slug: String in plans[scenario]:
			for other: String in agenda.motives.residents[slug].avoid_people:
				var met := _shared_minutes(plans[scenario][slug], plans[scenario].get(other, []))
				if met > 0:
					print("  %s met %s by choice for %d minutes (%s)" % [slug, other, met, scenario])
				meetings += met
	print("  friendly visits across the four days: %d" % visits)
	_check("friends call on each other", visits > 0)
	_check("residents who avoid each other never choose the same shared room", meetings == 0)


func _shared_minutes(mine: Array, theirs: Array) -> int:
	var total := 0
	for a: Dictionary in mine:
		if str(a.source) == "timetable" or str(a.place).begins_with("unit") or str(a.place) in ["corridor", "out"]:
			continue
		for b: Dictionary in theirs:
			if str(b.place) == str(a.place):
				total += maxi(0, mini(int(a.end), int(b.end)) - maxi(int(a.start), int(b.start)))
	return total


## The same minute always answers the same way, and a load is quick.
func _reconstruct() -> void:
	weather = SCENARIOS[3].weather
	agenda._cache_key = ""
	var first := agenda.decide("jonah_price", "thu", 900.0, 297, false)
	agenda._cache_key = ""
	var started := Time.get_ticks_msec()
	var second := agenda.decide("jonah_price", "thu", 900.0, 297, false)
	var took := Time.get_ticks_msec() - started
	print("  reconstructing six hours for the building: %d ms" % took)
	_check("the same campaign minute gives the same answer", first == second)
	_check("every answer says why", str(first.get("why", "")) != "" and first.has("source") and first.has("motive"))
	_check("a load reconstructs the building in under a second", took < 1000)


## Four days of the house's kitchens, lived step by step: every household
## shops for its dish at the shops that sell it, cooks it, eats it and washes
## up; nothing goes below nothing; the icebox shows what is in it.
func _kitchens() -> Array:
	var larder := KitchenLarder.new()
	var loaded := larder.load_data(agenda.homes())
	for line in larder.errors.slice(0, 12):
		print("  kitchen error: ", line)
	_check("the cookbook and groceries load, a dish for every resident, every ingredient sold", loaded)
	if not loaded:
		return []
	_check("nineteen dishes in the house cookbook (the eighteen and Lily)", larder.cookbook.dishes.size() == 19)
	var store := {}
	larder.event_limit = 100000
	larder.bind(store)
	_check("every household is seeded (with Lily's 3C, eighteen)", larder.state.units.size() == 18)
	_shortage_queries(larder)
	agenda.larder = larder
	agenda.clock_stamps = false
	agenda.live_day = ""
	weather = SCENARIOS[1].weather
	var days := [["wed", 100], ["thu", 101], ["fri", 102], ["sat", 103]]
	var negative := 0
	for pair: Array in days:
		for minute in range(0, 1440, 10):
			agenda.advance(str(pair[0]), int(pair[1]), false, minute)
			for unit: String in larder.state.units:
				for item: String in larder.state.units[unit].stock:
					if float(larder.state.units[unit].stock[item].qty) < 0.0:
						negative += 1
	var events: Array = larder.state.events.duplicate()
	agenda.larder = null
	agenda.clock_stamps = true
	agenda.live_day = ""
	var cooked := {}
	var shops := {}
	var counts := {}
	for event: Dictionary in events:
		counts[event.what] = int(counts.get(event.what, 0)) + 1
		if str(event.what) == "cooked" and not str(event.detail).begins_with("a plain"):
			cooked[event.resident] = true
		if str(event.what) == "shopped":
			for shop: String in larder.groceries.shops:
				if str(event.detail).contains(str(larder.groceries.shops[shop].name)):
					shops[shop] = true
	print("  kitchen events over four days (%d): %s" % [events.size(), counts])
	print("  dishes cooked by: %s" % [cooked.keys()])
	for slug in agenda.order:
		if not cooked.has(slug):
			print("  %s never cooked; still short of %s" % [slug, larder.missing(slug).keys()])
	print("  shops visited: %s" % [shops.keys()])
	_check("nothing in any larder goes below nothing", negative == 0)
	_check("what is bought is carried home and unpacked", int(counts.get("unpacked", 0)) > 0)
	var bags := 0
	for slug in agenda.order:
		for id: String in PersonInventory.items(slug):
			if id.begins_with("grocery:"):
				bags += 1
	print("  still carried home at the end: %d bags" % bags)
	_check("every resident still carries their own key", PersonInventory.valid(PersonInventory.book()))
	_check("residents shop, cook, eat and wash up", int(counts.get("shopped", 0)) > 0 and int(counts.get("cooked", 0)) > 0
			and int(counts.get("ate", 0)) > 0 and int(counts.get("washed up", 0)) > 0)
	_check("at least twelve residents cook their own dish in four days", cooked.size() >= 12)
	_check("the bodega and at least two Arcade shops are shopped at", shops.has("bodega") and shops.size() >= 3)
	var shown := 0
	for unit: String in larder.state.units:
		var rows := larder.icebox_rows(unit)
		shown += rows.size()
		for row: Array in rows:
			if int(row[4]) < 0 or int(row[4]) > 2:
				shown = -1000
	_check("iceboxes show what is in them, on real shelves", shown > 0)
	_check("the larder state survives a save", KitchenLarder.valid(store[KitchenLarder.STATE_KEY]))
	return events


## Shortage queries must see changes between calls, validate the whole inventory,
## and never consume carried groceries or let bags count as a cooked meal.
func _shortage_queries(larder: KitchenLarder) -> void:
	var inventory := PersonInventory.book().duplicate(true)
	var resident := agenda.order[0]
	var initial := larder.missing(resident)
	_check("shortage control has an actual missing ingredient", not initial.is_empty())
	if initial.is_empty(): return
	var item: String = initial.keys()[0]
	var needed := float(initial[item])
	PersonInventory.carry(resident, item, needed * .5)
	_check("carried groceries reduce the next shortage query", is_equal_approx(float(larder.missing(resident).get(item, 0.0)), needed * .5))
	var held := PersonInventory.items(resident)
	held["grocery:" + item].qty = needed
	_check("in-place bag changes are visible on the next query", not larder.missing(resident).has(item))
	var before_query := RealityState.data.duplicate(true)
	var before_larder := larder.state.duplicate(true)
	larder.missing(resident)
	_check("shortage queries leave bags, campaign state and larder untouched", RealityState.data == before_query and larder.state == before_larder)
	_check("carried groceries cannot substitute for stock when cooking", larder._short(resident, false).has(item) and not larder.can_cook(resident))
	var other: String = agenda.order[1]
	var other_items := PersonInventory.items(other)
	var key: String = other_items.keys()[0]
	var old_cut: String = other_items[key].cut
	other_items[key].cut = "invalid"
	_check("a corrupt unrelated holder invalidates carried quantities", is_equal_approx(float(larder.missing(resident).get(item, 0.0)), needed))
	other_items[key].cut = old_cut
	_check("repairing the unrelated holder restores current carried quantities", not larder.missing(resident).has(item))
	RealityState.data[PersonInventory.KEY] = inventory.duplicate(true)
	_check("replacing the inventory domain cannot retain old carried quantities", larder.missing(resident) == initial)
	_check("unknown residents return no shortage", larder.missing("not_a_resident").is_empty())
	RealityState.data.erase(PersonInventory.KEY)
	larder._short(resident, false)
	_check("stock-only cooking checks do not seed the inventory", not RealityState.data.has(PersonInventory.KEY))
	RealityState.data[PersonInventory.KEY] = inventory.duplicate(true)
	if OS.get_environment("AGENDA_QUERY_PROFILE") != "":
		var samples: Array = []
		var answers := {}
		for sample_index in 25:
			var started := Time.get_ticks_usec()
			for slug in agenda.order: answers[slug] = larder.missing(slug)
			samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
		var output := {
			"evidence_class": "INERT", "scope": "25 batches of 18 synchronous shortage queries; component timing, not playable FPS or disk reload qualification",
			"samples_ms": samples, "answers": answers, "inventory": RealityState.data[PersonInventory.KEY], "larder": larder.state,
			"source_lf_sha256": FileAccess.get_file_as_string("res://scripts/game/kitchen_larder.gd").replace("\r\n", "\n").sha256_text()}
		var file := FileAccess.open(OS.get_environment("AGENDA_QUERY_PROFILE"), FileAccess.WRITE)
		if file: file.store_string(JSON.stringify(output, "\t"))
		_check("shortage timing diagnostic was written", file != null)
	RealityState.data[PersonInventory.KEY] = inventory


func _report(plans: Dictionary, path: String, kitchen: Array) -> void:
	var lines: Array[String] = []
	for scenario: Dictionary in SCENARIOS:
		lines.append("## %s" % scenario.name)
		lines.append("")
		for slug in agenda.order:
			lines.append("### %s" % slug)
			for segment: Dictionary in plans[scenario.name][slug]:
				lines.append("- %s-%s %s, %s (%s): %s" % [_clock(int(segment.start)), _clock(int(segment.end)),
						segment.place, segment.activity, segment.source, segment.why])
			lines.append("")
	lines.append("## The kitchens, four days")
	lines.append("")
	for event: Dictionary in kitchen:
		lines.append("- day %d %s, %s %s: %s %s" % [int(event.at) / 1440, _clock(int(event.at) % 1440), event.unit,
				event.resident, event.what, event.detail])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string("\n".join(lines))
		print("  timetables written to %s" % path)


static func _clock(minute: int) -> String:
	return "%02d:%02d" % [minute / 60, minute % 60]
