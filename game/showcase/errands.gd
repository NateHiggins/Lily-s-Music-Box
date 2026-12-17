extends Node3D
## The neighbourhood has its own purse. No campaign writes.
var memory = preload("res://showcase/neighbourhood.gd").new()
var focus_time = 0.
var neighbour
const Bag = preload("res://showcase/carpetbag.gd")
const Device = preload("res://showcase/input_device.gd")
const Trades = preload("res://showcase/shop_row.gd")
const PLACES = ["the street", "Half Baked", "Vantry Arcade", "Harukiya", "Orison roof"]
const PEOPLE = ["Peter Wren", "Evelyn Marsh", "Juno Kells", "Cam Ortiz", "Lena Ortiz", "Mina Vale"]
const LINES = [
	"Could you collect my milk? My train won't wait.",
	"One brass key. My landlord insists the door came with one.",
	"My left shoe has walked out on me.",
	"Fetch the evening edition. I made page three!",
	"I need a camera before the light goes.",
	"One tonic, please. My voice is all gravel tonight.",
	"Can you collect the radio? I miss the ball scores.",
	"My watch is ready. At least I think it's time.",
	"Pick up my good shirt? Tonight's the night.",
	"A tin of yellow for the shop sign, please.",
	"The cherry pie under the glass is mine. Would you?",
	"Bring me a lily for the empty chair."
]
const JOBS = [11, 2, 1, 3, 4, 5, 6, 7, 8, 9, 10, 0]
var demo
var bag = Bag.new()
var change = preload("res://showcase/loose_change.gd").new()
var news
var pennies := 3
var owned := {}
var selected := -1
var client := ""
var address := -1
var order := -1
var fetched := false
var finished := {}
# One outstanding dedication per neighbour. This is the live night's set list.
# The existing finished counts and the goods in saves are independent.
var requests = []
var focus_age := 0.
const DEDICATIONS = [
	[3,"A Seat by the Stars","I left a place for the last note."],
	[0,"Two Left Feet","That shoe finally found a partner."],
	[2,"The Spare Key","The lock clicked right on the beat."],
	[2,"Page Three Rag","They got my name right this time."],
	[3,"Hold That Light","I caught the last bar on film."],
	[1,"Velvet Throat","I made the high note. Just."],
	[1,"Extra Innings","Even the umpire was humming."],
	[3,"Borrowed Minute","My watch runs four beats fast now."],
	[0,"Best Bib and Tucker","I danced a crease right back into it."],
	[2,"Wet Paint","I painted the refrain under the sign."],
	[1,"Cherry Red Blues","Saved you the corner with the most crust."],
	[0,"Milk Train","The bottles rattled all the way home."]
]


func next_request(house=-1):
	for request in requests:
		if not request.played and (house<0 or request.house==house):
			return request
	return null


func dedicate(who,item):
	for request in requests:
		if request.who != who:continue
		if not request.played:return request
		requests.erase(request)
		break
	var tune=DEDICATIONS[item]
	var request={"who":who,"item":item,"house":tune[0],"title":tune[1],"played":false}
	requests.append(request)
	return request


func hear_back():
	if focus_age < .24 or nearby=="" or remaining>0. or client!="" or change.target>=0:return
	for request in requests:
		if request.who!=nearby:continue
		if request.played:
			tell(nearby+"   “"+DEDICATIONS[request.item][2]+"”   ♫   "+request.title,4.2)
			requests.erase(request)
		return

var nearby := ""
var nearby_actor: Node3D
var location := -1
var merchant := -1
var route_clock := 0.
var toast := ""
var remaining := 0.
var layer = CanvasLayer.new()
var strip = Label.new()
var caption = Label.new()
var old_mouse: int
var glove_mode: int
var obscured=[]
var hall
var passers = []
var world_route := false
var held
var last_item := -1
var mina
const Shifts = preload("res://showcase/neighbour_shifts.gd")
var shifts = Shifts.new()
var bar_age := 0.


func hold(action, eye):
	if selected != last_item:
		if is_instance_valid(held):
			held.queue_free()
		last_item = selected
		if selected >= 0:
			held = bag.models[selected].duplicate()
			eye.add_child(held)
			held.scale = Vector3.ONE * .085
			held.rotation = Vector3(1.13, -.26, .18)
	if is_instance_valid(held) and selected >= 0:
		held.visible = action == "keepsake" and location >= 0
		if held.visible:
			var rig = demo.gloves.arms[1]
			held.global_position = rig._target + Vector3(-.068, .114, .043)


func install(main):
	demo = main
	memory.restore(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bag)
	bag.sew(self)
	add_child(change)
	change.install(self)
	layer.layer = 185
	add_child(layer)
	for text in [strip, caption]:
		layer.add_child(text)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_theme_font_size_override("font_size", 19)
		text.add_theme_constant_override("outline_size", 5)
		text.add_theme_color_override("font_color", Color("ffe4a0"))
		var panel = StyleBoxFlat.new()
		panel.bg_color = Color("161120de")
		panel.content_margin_left = 14
		panel.content_margin_right = 14
		panel.content_margin_top = 6
		panel.content_margin_bottom = 6
		panel.set_corner_radius_all(7)
		text.add_theme_stylebox_override("normal", panel)
		text.hide()
	strip.position = Vector2(24, 22)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.offset_bottom = -20
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hall = demo.parked_bar.post.resident_hall if is_instance_valid(demo.parked_bar) else null
	if is_instance_valid(hall):
		passers = hall.walkers.duplicate()


func has_good(id):
	return owned.has(id) or (fetched and id == order)


func shop(id):
	return "Half Baked Grocery" if id == 11 else Trades.TRADES[id][1]


func tell(words, seconds := 3.4):
	toast = words
	remaining = seconds


# Save the balance and related goods or errand in a single generation.
# The caller restores any related fields before returning on failure.
func settle(delta_coins):
	if pennies + delta_coins < 0:
		tell("No pennies left. Ask someone for a job.")
		return false
	pennies += delta_coins
	if memory.checkpoint(self):
		return true
	pennies -= delta_coins
	tell("Couldn’t save. Try again.")
	return false


func pay(which):
	return which == 1 or settle(-1)


func stamp_plate(design: int) -> bool:
	var current = memory.plate
	if design < 1 or design > 512 or current == design:
		return false
	memory.plate = design
	if settle(-1):
		return true
	memory.plate = current
	return false


func collect_order():
	var hand = selected
	fetched = true
	selected = -1
	if settle(0):
		return true
	fetched = false
	selected = hand
	return false


func visit():
	if nearby != "":
		if client == "":
			client = nearby
			address = location
			var n = Shifts.favour(client, int(finished.get(client, 0)), JOBS.size())
			order = JOBS[n]
			fetched = false
			if not settle(0):
				client = ""
				order = -1
				address = -1
				return
			tell(client + "   “" + LINES[n] + "”", 4.5)
		elif client != nearby or address != location:
			tell("First help " + client + " in " + PLACES[address] + ".")
		elif not fetched:
			tell("Get " + Bag.NAMES[order] + " at " + shop(order) + ". I paid for it.")
		elif selected != order:
			tell("Open the carpetbag. Take " + Bag.NAMES[order] + ".")
		else:
			var who = client
			var item = order
			var prior = finished.get(who)
			finished[who] = int(finished.get(who, 0)) + 1
			client = ""
			order = -1
			address = -1
			selected = -1
			fetched = false
			if not settle(3):
				client = who
				order = item
				address = location
				selected = item
				fetched = true
				if prior == null:
					finished.erase(who)
				else:
					finished[who] = prior
				return
			var tune = dedicate(who,item)
			var host = ["Sunday Best B161","Rent Party H91","Night Press H94","Night Press H114"][tune.house]
			tell(who+"   +3¢   •   “Play "+tune.title+" for me?”\n♫   "+host+"   /   "+Device.pick("M","D-pad ↑")+" on the street",5.4)
	elif merchant >= 0:
		if news and merchant == 3:
			news.buy("speaker")
		elif order == merchant and not fetched:
			if not collect_order():
				return
			tell("Paid by " + client + "   ·   " + Bag.NAMES[order] + " packed")
		elif has_good(merchant):
			tell("Already in your carpetbag.")
		elif pennies < 1:
			tell("Ask a neighbour for a job. Earn 3¢.")
		else:
			owned[merchant] = true
			if not settle(-1):
				owned.erase(merchant)
				return
			tell(Bag.NAMES[merchant] + " packed    −1¢")


func objective():
	if client == "":
		return ""
	if not fetched:
		return shop(order) + "   ·   Get " + Bag.NAMES[order] + " for " + client
	if selected != order:
		return "Carpetbag   ·   Take " + Bag.NAMES[order] + " for " + client
	return "Take it to " + client + "   ·   " + PLACES[address]


func area():
	if not is_instance_valid(demo.player) or not Device.player_view(demo.player.camera):
		return -1
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return -1
	if demo.roof_active:
		if (
			not demo.ready_for_input
			or demo._scoping
			or demo._touring
			or demo._roof_panel.visible
			or demo._travel_waiting
			or demo._travel_age >= 0.
		):
			return -1
		return 4
	if is_instance_valid(demo.bar_scene):
		var b = demo.bar_scene
		if b.act not in [b.Act.BEFORE_SHOW, b.Act.EXPLORE] or not b.post:
			return -1
		var post = b.post
		if post.encore:
			if (
				post.encore.counter.mode >= 0
				or post.creatures.is_open()
				or post.encore.shops.kneel
				or post.encore.shops.reading >= 0
			):
				return -1
			return 2
		if post.active and not post._open_exhibit():
			return 3
	elif is_instance_valid(demo.street_scene):
		var road = demo.street_scene
		if road.subway.inside or road.house.active or road.house.exterior.calls.room or road.house.reel.visible:return -1
		if (
			road.phase == road.Phase.WALK
			and road.grocery.mode == road.grocery.Mode.ROAM
			and not road.zoom
		):
			return 1 if road.grocery.inside else 0
	return -1


func _aisle(delta):
	var bar = demo.bar_scene
	var visiting = (
		is_instance_valid(bar)
		and not bar.post.encore
		and bar.act in [bar.Act.BEFORE_SHOW, bar.Act.EXPLORE]
	)
	if not visiting:
		if is_instance_valid(mina):
			mina.hide()
		return
	var entering = not is_instance_valid(mina) or not mina.visible
	if mina == null:
		mina = preload("res://scripts/characters/orison_v2_resident_presentation.gd").new()
		mina.owns_resident_interaction = false
		mina.externally_driven = true
		mina.setup("Mina Vale", "mina_vale", "", CastBodies.model_for("mina_vale"))
		add_child(mina)
		mina.process_mode = Node.PROCESS_MODE_PAUSABLE
		if (
			mina.cast_body == null
			or not mina.cast_body.wear(preload("res://showcase/supper_club.gd").OUTFITS.mina_vale)
		):
			mina.hide()
			return
		preload("res://showcase/supper_club.gd").dress(mina.cast_body)
		mina.set_meta("ready_for_aisle", true)
	if not mina.has_meta("ready_for_aisle"):
		return
	# Walk the public aisle between the banquettes and the apron.
	var at = bar.room.to_local(demo.player.global_position)
	var stop = nearby == mina.display_name and remaining > 0.
	if shifts.shared_seconds >= 0.:
		if entering:
			bar_age = shifts.shared_seconds
		elif not stop:
			bar_age = Shifts.rejoin(bar_age, shifts.shared_seconds, 16., delta)
	elif not stop:
		bar_age += delta
	var cycle = fposmod(bar_age, 16.)
	var leg = fposmod(cycle, 8.)
	var t = clampf(leg / 6., 0., 1.)
	var x = lerpf(-4., .93, t if cycle < 8. else 1. - t)
	if shifts.shared_seconds >= 0.:
		var centre = bar.room.to_global(Vector3(x, -2.8, 33.9))
		var nearest = Shifts.closest(
			centre, demo.player.global_position, demo.neighbourhood_walkers("bar")
		)
		at = bar.room.to_local(nearest)
	var side = 1. if at.z < 33.9 else -1.
	var avoid = (
		(1. - smoothstep(.48, 1.48, absf(x - at.x)))
		* (1. - smoothstep(.52, 1.22, absf(at.z - 33.9)))
	)
	var point = Vector3(x, -2.8, 33.9 + side * .44 * avoid)
	mina.global_position = bar.room.to_global(point)
	mina.visible = true
	var previous_yaw = mina.global_rotation.y
	mina.global_rotation.y = (
		bar.room.global_rotation.y
		+ (1. if cycle < 8. else -1.) * PI * (.5 - smoothstep(6.3, 7.85, leg))
	)
	if stop:
		mina.global_rotation.y = previous_yaw
	mina.set_route_motion(leg < 6. and not stop, 0., .82)
	Shifts.gesture(mina,leg < 6. and not stop,stop,"club",demo.player.global_position,delta)


func pace(person):
	match person.resident_id:
		"peter_wren","lena_ortiz","cam_ortiz","nadia_quell": return .87
		"evelyn_marsh","mae_kessler","cal_dwyer","transient_guests_b": return 1.19
	return 1.


func _walkers(delta):
	# The two promenade actors take the outdoor shift while their hall is parked.
	if passers.is_empty():
		return
	var outside = not is_instance_valid(demo.bar_scene) and is_instance_valid(demo.street_scene)
	var entering = outside != world_route
	if entering:
		world_route = outside
		for person in passers:
			person.reparent(self if outside else hall, false)
			person.process_mode = (
				Node.PROCESS_MODE_PAUSABLE if outside else Node.PROCESS_MODE_INHERIT
			)
		if not outside:
			if hall.visible:
				hall._passers(0.)
			return
	if not outside:
		return
	route_clock += delta
	for i in mini(passers.size(), 2):
		var person = passers[i]
		var shopkeeper = i == 1
		var node = demo.street_scene.grocery if shopkeeper else demo.street_scene.bar
		var leg = (5. if shopkeeper else 12.) * pace(person)
		var dwell = Shifts.Routine.temper_of(person.resident_id).dwell
		var span = leg + 1.4 + clampf(float(dwell[1]) / 125., .25, 2.)
		var elapsed = float(person.get_meta("walk_time",i*4.))
		var speaking = nearby == person.display_name and remaining > 0.
		var guests = []
		if shifts.shared_seconds >= 0.:
			var goal = shifts.shared_seconds + i * 4.
			if entering or not person.has_meta("walk_time"):
				elapsed = goal
			elif not speaking:
				elapsed = Shifts.rejoin(elapsed, goal, 2. * span, delta)
			guests = demo.neighbourhood_walkers("shop" if shopkeeper else "street")
		elif not speaking:
			elapsed += delta
		person.set_meta("walk_time",elapsed)
		var u = fposmod(elapsed,2.*span)
		var phase = fposmod(u,span)
		var t = minf(phase/leg,1.)
		if u>=span:t=1.-t
		var point = (
			Vector3(.39, .015, -1.53 - 3.25 * t)
			if shopkeeper
			else Vector3(-6. + 9. * t, .02, 23.92)
		)
		var closest = Shifts.closest(node.to_global(point), demo.player.global_position, guests)
		var viewer = node.to_local(closest)
		var dist = Vector2(point.x - viewer.x, point.z - viewer.z).length()
		var shift = (.63 if shopkeeper else .82) * (1. - smoothstep(.45, 1.85, dist))
		var lane = move_toward(float(person.get_meta("yield_lane",0.)),shift,delta*1.2)
		person.set_meta("yield_lane",lane)
		if shopkeeper:point.x-=lane
		else:point.z-=lane
		person.global_position = node.to_global(point)
		var previous_yaw = person.global_rotation.y
		person.global_rotation.y = (
			node.global_rotation.y + (PI if shopkeeper else PI*.5) + (PI if u >= span else 0.) + PI*smoothstep(leg+.22,span-.18,phase)
		)
		if speaking:
			person.global_rotation.y = previous_yaw
		person.visible = true
		person.set_route_motion(phase < leg and not speaking, 0., (3.25 if shopkeeper else 9.) / leg)
		Shifts.gesture(person,phase < leg and not speaking,speaking,"market" if shopkeeper else "street",demo.player.global_position,delta)


func find_target():
	var best = .89
	nearby = ""
	merchant = -1
	var cam = demo.player.camera
	var actors = {}
	if location == 3:
		if is_instance_valid(mina):
			actors[mina.display_name] = mina
		for id in demo.bar_scene.audience_motion.rows:
			actors[id.capitalize()] = demo.bar_scene.audience_motion.rows[id].actor
	else:
		for i in mini(passers.size(), 2):
			if location == 2 or location == i:
				actors[passers[i].display_name] = passers[i]
	for id in actors:
		var who = actors[id]
		if not is_instance_valid(who) or not who.is_visible_in_tree():
			continue
		var to = cam.to_local(
			who.global_position + Vector3.UP * (1.06 if location == 3 and who != mina else 1.32)
		)
		if to.length() > 3.1 or to.z >= 0.:
			continue
		var score = -to.normalized().z
		if score > best:
			best = score
			nearby = id
	if location == 1:
		var grocer = demo.street_scene.grocery
		if (
			grocer.to_local(cam.global_position).distance_to(grocer.till.position) < 2.9
			and grocer.action == "counter"
		):
			merchant = 11
	if location == 2:
		var stalls = hall.shops
		var room = stalls.room(stalls.to_local(demo.player.global_position))
		if room >= 0 and stalls._focus(room):
			merchant = room
	if merchant >= 0:
		# A counter behind a person should not interrupt a face-to-face exchange.
		if best > .966 and nearby != "" and actors[nearby].global_position.distance_to(demo.player.global_position) < 2.4:
			merchant = -1
		else:
			nearby = ""
	nearby_actor = actors.get(nearby)


func _exit_tree():
	shifts.collect_outfits(true)
	if demo != null:
		memory.checkpoint(self)


func _process(delta):
	if demo._closing:
		return
	shifts.collect_outfits()
	memory.tick(self, delta)
	if news and news.active():
		return
	if bag.visible:
		bag.pose(delta)
		if bag.visible:
			display_bag()
		return
	if get_tree().paused:
		strip.hide()
		return
	shifts.shared_seconds = Shifts.shared_time(demo)
	_aisle(delta)
	_walkers(delta)
	location = area()
	for person in passers:
		person.set_meta("shift_chat", location == 2 and nearby == person.display_name and remaining > 0.)
	shifts.advance(self, delta)
	change.tick(delta, location)
	remaining -= delta
	strip.visible = location >= 0
	if location < 0:
		return
	var previous_target = nearby
	find_target()
	focus_age = focus_age + delta if nearby == previous_target else 0.
	hear_back()
	var todo = objective()
	var prompt = ""
	var key = Device.pick("G", "D-pad ↓")
	if change.target >= 0:
		prompt = key + "   Pick up a penny"
	elif nearby != "":
		prompt = (
			key
			+ "   "
			+ nearby
			+ "   ·   "
			+ (
				"Ask for a job   +3¢"
				if client == ""
				else ("Deliver" if fetched and nearby == client and location == address else "Talk")
			)
		)
	elif merchant >= 0:
		prompt = (
			key
			+ "   "
			+ Bag.NAMES[merchant]
			+ (
				"   ·   Take for free"
				if merchant == order and not fetched
				else ("   ·   In bag" if has_good(merchant) else "   ·   Buy for 1¢")
			)
		)
	elif selected >= 0:
		prompt = "In hand   ·   " + Bag.NAMES[selected]
	focus_time -= delta
	if focus_time <= 0.:
		focus_time = .13
		neighbour = demo.gloves.aimed_neighbour()
	if is_instance_valid(neighbour) and neighbour.is_visible_in_tree():
		var seat = neighbour.get_meta("seat")
		var part = demo.orchestra.neighbours.sound.rows[seat]
		var action = "Greet "
		if selected >= 0:
			action = "Show " + Bag.NAMES[selected] + " to "
		elif memory.greetings.has(part.name):
			action = "Talk to "
			if not memory.helped.has(part.name) and int(memory.greetings[part.name]) % 2 == 1:
				action = "Ask for a hint   ·   "
		prompt = Device.pick("E", "A") + "   " + action + part.name
		todo = ""
	if news and news.focus:
		prompt = Device.pick("E", "A") + "   " + news.hint(news.focus)
		todo = ""
	elif (
		news and merchant == 3 and nearby == "" and change.target < 0
		and not is_instance_valid(neighbour) and news._free()
	):
		prompt = key + "   " + news.hint("speaker")
	var line = "%d¢    %s   Carpetbag" % [pennies, Device.pick("I", "R3")]
	if remaining > 0.:
		line += "\n" + toast
	elif prompt != "":
		line += "\n" + prompt
	if todo != "":
		line += "\n" + todo
	strip.text = line
	strip.reset_size()


func display_bag():
	var nameplate = Bag.NAMES[bag.focus]
	if not has_good(bag.focus):
		nameplate += "   ·   " + shop(bag.focus)
	var how = Device.pick(
		"Arrows / mouse   Pick   ·   Enter   Take   ·   R   Put back   ·   I   Close",
		"D-pad   Pick   ·   A   Take   ·   Y   Put back   ·   B   Close"
	)
	if news and not news.archives.is_empty():
		if bag.grab < 0.:
			bag.models[3].show()
		if bag.focus == 3:
			nameplate = "Newspapers   ·   " + str(news.archives.size()) + " kept"
			how = Device.pick("F   Read   ·   I   Close", "X   Read   ·   B   Close")
			if has_good(3):
				how += Device.pick("   ·   Enter   Take evening paper", "   ·   A   Take evening paper")
	var requests = PackedStringArray()
	for part in demo.orchestra.neighbours.sound.rows:
		if (int(part.item) == bag.focus and memory.greetings.has(part.name)
			and not memory.helped.has(part.name)):
			requests.append(part.name)
	if not requests.is_empty():
		nameplate += "   ·   Show to " + ", ".join(requests.slice(0, 2))
	caption.text = nameplate + "\n" + how
	caption.reset_size()
	var extent=get_viewport().get_visible_rect().size
	caption.position=Vector2((extent.x-caption.size.x)*.5,extent.y-caption.size.y-24.)
	strip.text = "%d¢   ·   %d / 12 keepsakes" % [pennies, owned.size()]
	strip.text += "   ·   %d / 45 favours" % memory.helped.size()
	var goal = objective()
	strip.text += (
		"\n"
		+ (
			goal
			if goal != ""
			else Device.pick("G", "D-pad ↓") + "   Ask a neighbour for a job   +3¢"
		)
	)
	strip.reset_size()
	caption.show()
	strip.show()


func unpack():
	var hud=demo.overlay if location==4 else (demo.street_scene.hud if location<2 else demo.bar_scene.post.hud)
	if hud.visible:
		obscured.append(hud)
		hud.hide()
	old_mouse = Input.mouse_mode
	glove_mode = demo.gloves.process_mode
	demo.gloves.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	bag.open()
	display_bag()


func resume():
	for hud in obscured:
		if is_instance_valid(hud):hud.show()
	obscured.clear()
	demo.gloves.process_mode = glove_mode
	get_tree().paused = false
	Input.mouse_mode = old_mouse
	caption.hide()
	if selected >= 0:
		tell("In hand   ·   " + Bag.NAMES[selected], 1.5)


func _input(event):
	var key = event.physical_keycode if event is InputEventKey else -1
	var pad = event.button_index if event is InputEventJoypadButton else -1
	var toggle = key in [KEY_I, KEY_TAB] or pad == JOY_BUTTON_RIGHT_STICK
	if bag.visible:
		get_viewport().set_input_as_handled()
		if bag.closing or bag.grab >= 0.:
			return
		if event is InputEventMouseMotion:
			if bag.elapsed >= 1.35:
				bag.hover(event.position / get_viewport().get_visible_rect().size)
			return
		if not event.is_pressed() or event.is_echo():
			return
		if toggle or key == KEY_ESCAPE or pad == JOY_BUTTON_B:
			bag.closing = true
		elif bag.elapsed >= 1.35:
			if key == KEY_R or pad == JOY_BUTTON_Y:
				selected = -1
				bag.closing = true
			elif key == KEY_LEFT or pad == JOY_BUTTON_DPAD_LEFT:
				bag.focus = posmod(bag.focus - 1, 12)
			elif key == KEY_RIGHT or pad == JOY_BUTTON_DPAD_RIGHT:
				bag.focus = (bag.focus + 1) % 12
			elif key == KEY_UP or pad == JOY_BUTTON_DPAD_UP:
				bag.focus = posmod(bag.focus - 4, 12)
			elif key == KEY_DOWN or pad == JOY_BUTTON_DPAD_DOWN:
				bag.focus = (bag.focus + 4) % 12
			elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
				if bag.hover(event.position / get_viewport().get_visible_rect().size):
					bag.take()
			elif key in [KEY_ENTER, KEY_SPACE, KEY_E] or pad == JOY_BUTTON_A:
				bag.take()
		return
	if not event.is_pressed() or event.is_echo() or get_tree().paused:
		return
	if (key == KEY_E or pad == JOY_BUTTON_A or event.is_action_pressed("interact")) and area() >= 0:
		if demo.gloves.touch_neighbour():
			get_viewport().set_input_as_handled()
			return
	if not toggle and key != KEY_G and pad != JOY_BUTTON_DPAD_DOWN:
		return
	location = area()
	if location < 0:
		return
	find_target()
	get_viewport().set_input_as_handled()
	if toggle:
		if change.reach >= .78:
			unpack()
	else:
		change.nearest()
		if change.area == location and change.target >= 0:
			change.collect()
		else:
			visit()
