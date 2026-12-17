extends "res://showcase/main.gd"
## Opt-in entry point. V3 owns all venue transitions and personal decisions.
const StationGuide = preload("res://showcase/v4/station_guide.gd")
const SessionTable = preload("res://showcase/v4/evening.gd")
const GardenLink = preload("res://showcase/v4/garden_link.gd")
const GardenArt = preload("res://showcase/v4/garden_blooms.gd")
# Keep regulars in the wings or behind balcony seats, clear of the stage.
const HOUSE_MARKS = {
	# Outside the last stool and the permit insert's camera path.
	2: Vector3(1.78, -2.8, 30.94),
	13: Vector3(-4.32, -2.8, 34.74),
	41: Vector3(-3.83, 0., 31.48),
	42: Vector3(-2.68, 0., 31.48)
}
# This is elapsed service time from the table, never a player's preview sky.
# Opening is 7pm. One neighbourhood hour takes 120 real seconds. Do not
# wrap at midnight: wheels, passenger itineraries and handovers span days.
const OPENING_BELL = 19. * 120.
var press = preload("res://showcase/v4/news_desk.gd").new()
var table = SessionTable.new()
var cinema = preload("res://showcase/v4/cinema.gd").new()
var matinee_board
var negative = preload("res://showcase/v4/negative.gd").new()
var bill = preload("res://showcase/v4/playbill.gd").new()
var neighbour
var flower_vase
var flower_code = 0
var house_sign
var enamel_path = "user://v4_enamel.cfg"
var personal_sign = -1
var stand = preload("res://showcase/v4/bandstand.gd").new()
var record = AudioStreamPlayer.new()
var sunday = AudioStreamPlayer.new()
var rain = AudioStreamPlayer.new()
var bells = []
var previous = ""
var memorial = preload("res://showcase/v4/afterglow.gd").new()
var book = preload("res://showcase/v4/closet.gd").new()
var atelier = preload("res://showcase/v4/atelier.gd").new()
var deck_count = -1
var found_song = false
var held_keys = {}
var turntable = preload("res://showcase/v4/record_player.gd").new()
var arranger = preload("res://showcase/v4/arrange_room.gd").new()
var skywatch = preload("res://showcase/v4/skywatch.gd").new()
var daybook = preload("res://showcase/v4/daybook.gd").new()


var midway_prizes = preload("res://showcase/v4/midway_prizes.gd").new()
var park_guide = preload("res://showcase/v4/park_guide.gd").new()
var avenue = preload("res://showcase/v4/shared_avenue.gd").new()


func add_park_book(card):
	park_guide.mount(card)
	midway_prizes.mount(self, card)


func show_park_guide():
	if is_instance_valid(pause_card) and not pause_card.visible:
		show_pause_menu()
		park_guide.browse(true)


func civil_minute():
	return daybook.civil(self)


func local_train_seconds():
	# Preserve real headways below the roof, even when the sky moves at 1:1.
	return daybook.local_minute() * 60.


func neighbourhood_seconds():
	var jam = stand.jam
	if jam.net and jam.seat and (jam.hosting or jam.latest >= 0) and not jam.message:
		if stand.dedicated and jam.traffic_at >= 0.:
			return OPENING_BELL + jam.traffic_now
		return OPENING_BELL + jam.clock
	if table.mode == SessionTable.HOST or (
		table.mode == SessionTable.GUEST and table.connected and table.newest >= 0
	):
		return OPENING_BELL + table.street_age
	return -1.


func neighbourhood_walkers(place = "street"):
	var walkers = []
	if neighbourhood_seconds() < 0.:
		return walkers
	if place == "bodega":
		place = "shop"
	var jam = stand.jam
	if jam.net:
		for number in jam.roster:
			if number == jam.seat or jam.muted.has(number):
				continue
			var row = jam.roster[number]
			if row[0] == place and not row[7]:
				walkers.append(row[1])
	elif table.connected and not table.away and not table.waiting_for_update():
		var partner = table.players[1 - table.seat]
		if not partner.is_empty() and partner[0] == place:
			walkers.append(partner[1])
	return walkers


# The public clock faces agree with station duty. Looking at a different
# season on one's own roof must never move the hands on a neighbour's clock.
func public_minute(station = false):
	var jam = stand.jam
	if jam.net and jam.seat and (jam.hosting or jam.latest >= 0) and not jam.message:
		return fposmod(jam.minute, 1440.)
	if table.connected and table.mode != SessionTable.SOLO and table.packet_count > 0:
		return fposmod(table.state.minute, 1440.)
	if not skywatch.personal:
		return fposmod(daybook.local_minute(), 1440.)
	var minute = preview_clock.minute_of_day()
	return fposmod(minute + errands.shifts.elapsed * .5, 1440.) if station else minute


func _request_travel(target: float, stop: int, press: bool) -> void:
	skywatch.take_back(self)
	super(target, stop, press)


func _return_to_roof() -> void:
	if _sky_speed != _menu_speed:
		skywatch.take_back(self)
	super()


# Calendar observations include seconds but the manager normally caches
# each civil minute. A reverse poster transition can first enter e.g.
# 07:12 at :31 and settle at :00. Re-sample on exact minute arrivals so a
# late guest and the host both display the authored weather for the show.
func refresh_weather() -> void:
	var at = preview_clock.position_minutes
	if at != _published_position and at == floorf(at) and manager.source == "campaign-calendar":
		manager._calendar_minute = ""
	super()


func _draw_sky_motion() -> void:
	# Skywatch presents its own fractional sample after the network tick.
	if not skywatch.session or skywatch.personal or not skywatch.free_view(self):
		super()


func book_show(id: String) -> void:
	skywatch.take_back(self, true)
	super(id)


func _marquee_status(subject: String) -> String:
	return subject


func _draw_arrival_tip(board: Control):
	# Keep the left side clear for the title and any startup error.
	var title: Label = board.get_parent().get_node("MarqueeTitle")
	var x = maxf(board.size.x - 490., title.offset_left + title.get_minimum_size().x + 24.)
	if startup_refused or x + 420. > board.size.x:
		return
	var stage = loading_progress.value
	var page = 1 if stage < 3 else 0
	var item = 1 if stage < 5 else (2 if stage < 9 else 3)
	var row = board.get_meta("pages")[page][item]
	var font = ThemeDB.fallback_font
	for line in [row[2], row[3]]:
		if x + 94. + font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1., 18).x > board.size.x - 12.:
			return
	preload("res://showcase/v4/park_signs.gd").new(board, Vector2(x + 38, 73), 35.).paint(row[0])
	board.draw_string(font, Vector2(x + 94, 52), row[1], HORIZONTAL_ALIGNMENT_LEFT, 360., 22, Color("ffc65d"))
	for i in 2:
		board.draw_string(font, Vector2(x + 94, 81 + i * 26), row[i + 2], HORIZONTAL_ALIGNMENT_LEFT, 360., 18, Color("fff0cc"))


func _ready():
	super()
	# The pause book mounts later. Share its actual first two pages.
	var tips = Control.new()
	tips.name = "ArrivalTips"
	tips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tips.set_meta("pages", JSON.parse_string(FileAccess.get_file_as_string(park_guide.MAP)))
	loading_caption.get_parent().add_child(tips)
	tips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tips.draw.connect(_draw_arrival_tip.bind(tips))
	loading_progress.value_changed.connect(tips.queue_redraw.unbind(1))
	loading_caption.minimum_size_changed.connect(tips.queue_redraw)
	process_physics_priority = 80
	get_tree().process_frame.connect(pause_heartbeat)
	var layer = CanvasLayer.new()
	layer.layer = 86
	add_child(layer)
	bill.table = table
	bill.demo = self
	bill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bill)
	bill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bill.hide()
	book.load_profile()
	var history = ConfigFile.new()
	if history.load(calls_path) == OK:
		personal = clampi(int(history.get_value("calls", "completed", 0)), 0, 6)
		if personal < 6 and history.get_value("calls", "pending", -1) == personal:
			pending_reply = personal
		for i in personal:
			book.award(8 + i, true)
	history = table.preview_home()
	if history != null:
		var reached = int(history.get_value("party", "chapter", 0))
		if int(history.get_value("party", "tour", 0)) > 0:
			reached = 8
		for milestone in [3, 4, 6, 8]:
			if reached >= milestone:
				book.award({3: 2, 4: 3, 6: 5, 8: 6}[milestone], true)
		if int(history.get_value("party", "stock", 0)) > 0:
			book.award(7, true)
	var mirror_layer = CanvasLayer.new()
	mirror_layer.layer = 205
	add_child(mirror_layer)
	mirror_layer.add_child(atelier)
	atelier.mount(self, book)
	add_child(memorial)
	add_child(stand)
	cinema.mount(self)
	add_child(sunday)
	add_child(rain)
	sunday.bus = "Music"
	add_child(record)
	record.volume_db = -7.
	record.bus = "Music"
	var chimes = Node3D.new()
	add_child(chimes)
	for note in [261.63, 329.63, 392., 523.25]:
		var chime = preload("res://showcase/ink_band.gd").make_bell(chimes, note)
		chime.volume_db = -12.
		bells.append(chime)


# Let the first billboard pipeline draw under the existing opaque marquee.
# Retire the sample before input, even if the first visit is solo.
func _reveal_roof(curtain: CanvasLayer) -> void:
	daybook.start(self)
	var tag = stand.player_tag()
	tag.text = "♪ 2  Bass B"
	tag.position = Vector3(0, 0, -1.)
	player.camera.add_child(tag)
	await super(curtain)
	if not _closing and is_instance_valid(player):
		var projector = CanvasLayer.new()
		projector.layer = 217
		add_child(projector)
		projector.add_child(negative)
		negative.mount(self)
		add_child(press)
		press.mount(self)
	if is_instance_valid(tag):
		tag.hide()
		tag.queue_free()


# PauseCard suspends gameplay. Keep the private connection alive and
# park both the train and the dance at their current cue until resume.
func pause_heartbeat():
	if not _closing and stand.jam.net and get_tree().paused and is_instance_valid(player):
		stand.update(self, get_process_delta_time(), true)
		if stand.offline():
			turntable.quiet()
			if keepsake:
				keepsake.roll_music(null)
	if get_tree().paused:
		bill.party.reset(table)
		turntable.cancel()
		arranger.cancel()
		held_keys.clear()
	if _closing or not table.net:
		return
	# A reader stays put, but the other player may still pick up the bottle
	# or catch the train. An actual pause and joint cues hold both clocks.
	var browsing = (
		get_tree().paused and not bill.menu and is_instance_valid(errands)
		and (press.active() or errands.bag.visible)
		and table.line.id < 0 and table.state.chapter != 7
		and district() in ["street", "shop", "arcade", "roof"]
	)
	table.resting = (get_tree().paused and not browsing) or (bill.menu and table.line.id >= 0)
	if get_tree().paused and not table.players[table.seat].is_empty():
		table.action = false
		var pose = table.players[table.seat]
		if browsing:
			pose[3] = false  # A wave ends even if the reader stays on this page.
		table.step(get_process_delta_time(), pose)


func _exit_tree():
	if calls_dirty:
		save_calls()
	get_tree().process_frame.disconnect(pause_heartbeat)
	stand.clear()
	table.stop()
	super()


func district():
	if is_instance_valid(bar_scene):
		if bar_scene.post and bar_scene.post.encore != null:
			return "arcade"
		return "bar" if bar_scene.post and bar_scene.post.active else "performance"
	if not is_instance_valid(street_scene):
		return "roof"
	var house = street_scene.house
	if house.active:
		return "orison"
	if house.exterior.calls.room:
		return "room"
	if street_scene.grocery.inside:
		return "shop"
	var rail = house.exterior.railway
	if rail.riding:
		return "car"
	if is_instance_valid(rail) and rail.on_overlook(player.global_position):
		return "overlook"
	return "street"


var received = -1


func phone_reply():
	var call = table.line
	if not table.connected or call.id < 0:
		received = -1
		return
	if not call.done or received == call.serial or table.room != "line" + str(call.id):
		return
	var house = street_scene.house
	if house.open_case == call.id:
		house.dream(false)
		if not house.reel.visible:
			return
		# Rejoin the existing personal reply, including reconsideration and
		# the normal return callback. Never advance a case via network data.
		house.reel.end_game(true)
		track_calls(house)
	received = call.serial
	table.held = false


func sample_player():
	var zone = district()
	bill.zone = zone
	table.room = str(street_scene.house.exterior.calls.current.address) if zone == "room" else ""
	if negative.visible and zone == "roof":
		table.room = negative.local_signal
	var done = personal
	if is_instance_valid(street_scene):
		var store = street_scene.grocery
		var house = street_scene.house
		done = house.open_case
		if memorial.seated >= 0:
			table.room = "rest" + str(memorial.seated)
		if (
			zone == "orison"
			and house.address in [0, 1, 2, 3, 4, 5]
			and not house.reel.visible
			and house.travel < 0.
			and not errands.bag.visible
		):
			if table.line.done and received == table.line.serial:
				table.room = "answered"
			else:
				table.room = "line" + str(house.address)
		table.anchors = {
			"box": house.to_global(ShadowBox.PLACE),
			"bottle": store.to_global(Vector3(1.6, 1.14, -4.796)),
			"till": store.till.global_position,
			"arcade": street_scene.bar.to_global(street_scene.gateway),
			"bar": street_scene.bar.to_global(Vector3(4.875, 1.6, 28.26))
		}
		var rail = house.exterior.railway
		if rail.cab:
			if rail.link != table.trains:
				table.trains.install(rail, table.seat)
			table.anchors.station = rail.to_global(Vector3(31., 0, -4.2))
		var piano = house.exterior.galleries.piano
		var lesson = zone == "overlook" and table.connected and table.state.chapter in [4, 5] and not stand.jam.net
		if piano.guide_deck != lesson:
			piano.pause_phrase()
			piano.guide_deck = lesson
		if lesson:
			if deck_count < 0:
				deck_count = piano.note_count[0]
			if piano.row_finished_at >= deck_count + 5:
				found_song = true
		else:
			deck_count = -1
			found_song = false
	return [
		zone,
		player.global_position,
		float(player.global_rotation.y),
		bill.signal_time > 0.,
		found_song,
		done
	]


func distance_label(target):
	var gap = target - player.global_position
	var local = player.global_basis.inverse() * gap
	return StationGuide.bearing(local)


func mix_call(active, club_line = null):
	var call = club_line if club_line else table.line
	if street_scene and is_instance_valid(street_scene.hint):
		street_scene.hint.self_modulate.a = 0. if active else 1.
	if not active or call.id != 3 or (not club_line and table.away):
		if sunday.playing or rain.playing:
			sunday.stop()
			rain.stop()
		return
	if not sunday.stream:
		sunday.stream = load("res://assets/audio/music/library/gravity_in_the_grain.ogg")
		rain.stream = load(
			"res://assets/audio/freesound/processed/events/distant_rain_people_train.ogg"
		)
	if not sunday.stream or not rain.stream:
		return
	var mix = call.progress * PI * .5
	sunday.volume_db = -12. + linear_to_db(maxf(.001, cos(mix)))
	rain.volume_db = -7. + linear_to_db(maxf(.001, sin(mix)))
	if not sunday.playing:
		sunday.play()
	if not rain.playing:
		rain.play()


# Private tables and player-hosted jams already exchange valid poses.
# Remember contacts even while muted so revealing a player, joining or
# unpausing over a held key cannot manufacture a new strike.
func court_music():
	if not is_instance_valid(street_scene) or district() != "street":
		held_keys.clear()
		return
	var w = street_scene.house.exterior
	var court = w.service.commons
	var here = w.to_local(player.global_position)
	if not court.installed or here.distance_squared_to(Vector3(100, 0, 42)) > 32. * 32.:
		held_keys.clear()
		return
	var jam = stand.jam
	if jam.net and stand.dedicated:
		if not jam.tuned and jam.seat:
			for id in jam.footfalls:
				var row = jam.roster.get(id, [])
				if id == jam.seat or jam.muted.has(id) or row.is_empty() or row[7]:
					continue
				var key = jam.footfalls[id]
				if court.within(here, key):
					court.strike(w, key)
		return
	var contacts = {}
	if jam.net and jam.seat and not jam.message:
		for id in jam.roster:
			var row = jam.roster[id]
			if id != jam.seat and row[0] == "street" and not row[7]:
				contacts[id] = court.key_at(w.to_local(row[1]))
	elif table.connected and table.mode != SessionTable.SOLO and not table.away:
		var partner = table.players[1 - table.seat]
		if not partner.is_empty() and partner[0] == "street":
			contacts[0] = court.key_at(w.to_local(partner[1]))
	for id in contacts:
		var key = contacts[id]
		if key >= 0 and held_keys.get(id, key) != key and not jam.muted.has(id):
			if court.within(here, key):
				court.strike(w, key)
	held_keys = contacts


func _refresh_matinee(w, delta):
	var jam = stand.jam
	if not stand.dedicated or not jam.seat or jam.latest < 0 or jam.message:
		if matinee_board:
			matinee_board.visible = false
		return
	if not matinee_board:
		matinee_board = preload("res://showcase/v4/matinee_board.gd").new()
		matinee_board.install(w)
	var bill_now = jam.concert.public_bill
	bill_now.follow(jam.clock)
	matinee_board.visible = true
	matinee_board.update(w, w.to_local(player.global_position), bill_now.title.to_upper(),
		bill_now.following.to_upper(), bill_now.status, bill_now.live, delta)


func _process(delta):
	if ready_for_input or is_instance_valid(street_scene) or is_instance_valid(bar_scene):
		daybook.advance(self, delta)
	super(delta)
	if (
		_closing
		or not is_instance_valid(player)
		or not (ready_for_input or is_instance_valid(street_scene) or is_instance_valid(bar_scene))
	):
		return
	if is_instance_valid(world.period_traffic):
		world.period_traffic.timetable = avenue
		avenue.publish(self)
	midway_prizes.tick(delta)
	bill.visible = not negative.visible
	if is_instance_valid(street_scene) and is_instance_valid(street_scene.house):
		track_calls(street_scene.house)
		var w = street_scene.house.exterior
		if not street_scene.songpost and w and is_instance_valid(w.blocks) and w.blocks.is_inside_tree():
			street_scene.songpost = preload("res://showcase/v4/songpost.gd").new()
			street_scene.songpost.install(self, w)
			preload("res://showcase/v4/photo_facade.gd").new().install(w)
		if street_scene.songpost:
			street_scene.songpost.advance(delta)
			_refresh_matinee(w, delta)
	if calls_dirty and Time.get_ticks_msec() >= retry_calls_at:
		save_calls()
	# Dialogue takes the entire subtitle lane. Preserve the remaining solo
	# unlock time until the player can actually read it.
	if book.timer > 0. and not call_reward_visible() and not (
		table.mode == table.SOLO and book.toast.begins_with("F5") and bill.cues.voice_active(self)
	):
		book.timer = maxf(0., book.timer - delta)
	bill.elapsed += delta
	bill.signal_time = maxf(0., bill.signal_time - delta)
	bill.queue_redraw()
	if is_instance_valid(bar_scene) and bar_scene.post:
		var post = bar_scene.post
		for index in HOUSE_MARKS:
			var regular = orchestra.neighbours.actors.get(index)
			if regular and regular.base != HOUSE_MARKS[index]:
				regular.base = HOUSE_MARKS[index]
				regular.yaw = PI * .5 if index == 13 else -.38 if index == 2 else .28
				if not regular.travelling and is_instance_valid(regular.node):
					regular.node.position = regular.base
					regular.node.rotation.y = regular.yaw
		var duet = table.connected and table.state.chapter == 7 and post.active
		# Keep prompts for targeted exhibits and exits, clear idle advertising.
		if is_instance_valid(post.song_hint):
			post.song_hint.self_modulate.a = 0. if duet else 1.
		if is_instance_valid(post.hint):
			post.hint.self_modulate.a = (
				0. if duet and post.hint.text.begins_with("Face Akane") else 1.
			)
	if stand.jam.net:
		stand.update(self, delta, false)
		court_music()
		if stand.dedicated and stand.jam.seat and stand.jam.archive:
			book.award(21)
			if stand.jam.archive == 15:
				book.award(22)
	elif not table.mode:
		held_keys.clear()
	turntable.advance(self, delta)
	lettering()
	skywatch.tick(self, delta)
	daybook.update_bill(self)
	# Resolve the final shot before awarding or accepting a return to practice.
	if is_instance_valid(bar_scene) and bar_scene.post and is_instance_valid(bar_scene.post.pool):
		var rack = bar_scene.post.pool
		if (
			not rack.versus
			and not rack.rolling
			and rack.count == 4
			and not (stand.dedicated and stand.jam.net and stand.jam.billiards.view_only)
		):
			book.award(20)
	if not table.mode:
		if is_instance_valid(street_scene) and is_instance_valid(street_scene.house):
			var destination = bill.marquee.route(self) if stand.dedicated else -1
			if destination >= 0:
				street_scene.house.partner_key = bill.pair_text("F7")
			street_scene.house.guide_partner(destination, destination >= 0)
		if stand.dedicated and stand.jam.net:
			var dreams = stand.jam.dreams
			dreams.finish(self)
			mix_call(dreams.line.ready == 3 and not dreams.line.done, dreams.line)
			stand.jam.walk.update(self, stand.jam)
		else:
			mix_call(false)
			memorial.update(self, [])
		if stand.dedicated and stand.jam.seat and street_scene and street_scene.house.active:
			var house = street_scene.house
			if not keepsake:
				keepsake = ShadowBox.new()
				keepsake.mount(house)
			keepsake.show()
			keepsake.wind(delta, stand.jam.household())
			arranger.advance(self, delta)
		else:
			arranger.cancel()
			if stand.dedicated:
				stand.jam.home = false
			if keepsake and keepsake.visible:
				keepsake.roll_music(null)
				keepsake.hide()
		if neighbour:
			neighbour.hide()
		record.stop()
		return
	if memorial.roots.is_empty() and table.state.cases > 0:
		memorial.mount(self)
	var p = sample_player()
	if (
		p[0] == "bar"
		and table.connected
		and table.mode != SessionTable.SOLO
		and table.state.chapter != 7
	):
		var pool = bar_scene.post.pool
		if is_instance_valid(pool):
			table.anchors.pool = pool._point(Vector2.ZERO)
			table.doubles.bind(pool, table.seat, gloves)
	elif table.doubles.pool != null:
		table.doubles.detach()
	table.minute = (
		skywatch.publish(self, table)
		if table.mode == SessionTable.HOST
		else preview_clock.position_minutes
	)
	table.appearance = book.outfit
	var previous_chapter = table.state.chapter
	var previous_stock = table.state.stock
	var following = table.connected and (table.mode == table.SOLO or table.packet_count > 0)
	table.step(delta, p)
	if is_instance_valid(street_scene) and is_instance_valid(street_scene.house):
		if table.next_call() >= 0:
			street_scene.house.partner_key = bill.pair_text("F7")
		street_scene.house.guide_partner(table.next_call(), table.joint_call() >= 0)
	court_music()
	if following and table.connected:
		if p[0] == "car":
			book.award(4)
		if previous_stock < table.state.stock and p[0] == "orison":
			book.award(7)
		if previous_chapter != table.state.chapter:
			match table.state.chapter:
				3:
					if p[0] == "shop":
						book.award(2)
				4:
					if p[0] == "arcade":
						book.award(3)
				6:
					if p[0] == "overlook":
						book.award(5)
				8:
					if p[0] == "bar":
						book.award(6)
	phone_reply()
	memorial.update(self, p)
	# A shared discovery still needs a personal visit to earn its costume.
	if following and table.connected and memorial.nearest >= 0:
		var stop = memorial.nearest
		if table.state.visits & (1 << stop):
			book.award(14 + stop)
	mix_call(table.line.ready == 3 and not table.line.done and table.joint_call() >= 0)
	var s = table.state
	var mark = {0: "bottle", 2: "till", 3: "arcade", 4: "station", 6: "bar"}.get(s.chapter, "")
	bill.bearing = (
		distance_label(table.anchors[mark])
		if table.anchors.has(mark) and p[0] in ["street", "shop"]
		else ""
	)
	if s.chapter == 8 and table.mode == SessionTable.SOLO and p[0] == "street":
		bill.bearing = distance_label(street_scene.house.gate)
	bill.station_cue = ""
	bill.station_mark = Vector3.INF
	if following and table.mode == SessionTable.SOLO and not stand.jam.net and p[0] == "street" and s.chapter in [4, 6] and table.anchors.has("station"):
		var station = street_scene.house.exterior.railway
		var route = StationGuide.lead(station.to_local(p[1]), s.chapter == 6)
		if route:
			bill.station_mark = route[0]
			bill.station_cue = route[1]
			bill.bearing = distance_label(station.to_global(route[0]))
	var other = table.players[1 - table.seat]
	if table.mode == SessionTable.SOLO and s.chapter == 7 and p[0] == "bar":
		other = cinema.solo_partner(p[1])
	bill.peer_hint = "A Nickel’s Worth of Trouble"
	if table.mode == SessionTable.HOST and not table.connected:
		bill.peer_hint = "Host   •   " + host_address() + "    /    Invite   " + table.invite
	if not other.is_empty() and p[0] == "car" and other[0] == "car":
		var car = street_scene.house.exterior.railway.cab
		other = other.duplicate()
		other[1] = car.to_global(Vector3(.66 if table.seat == 0 else -.66, .025, 0))
	if not other.is_empty():
		bill.peer_hint = (
			("Moon" if table.seat else "Sun")
			+ "   /   "
			+ other[0].capitalize()
			+ distance_label(other[1])
		)
		if s.chapter == 8:
			bill.peer_hint += "   •   Partner   %d / 6" % other[5]
	furnishing(delta, s)
	if table.connected and s.cases > 0 and p[0] in ["street", "arcade"]:
		bill.peer_hint += "   •   F8   Walk   %d / 6" % memorial.count
	elif s.chapter == 8 and not bill.box_near and table.line.id < 0 and s.purse >= 2 and s.stock < 6:
		bill.peer_hint += "   •   Furnish 4B for 2¢"
	if (
		not other.is_empty()
		and not table.doubles.active
		and p[0] == other[0]
		and (p[0] != "room" or (table.room != "" and table.room == table.partner_room))
		and p[1].distance_to(other[1]) < 58.
		# The bodega handoff puts both players at the same narrow counter.
		# Keep the other player in the simulation without filling the lens.
		and p[1].distance_to(other[1]) > (.95 if p[0] == "shop" else .39)
	):
		if (
			not neighbour
			or neighbour.seat != 1 - table.seat
			or neighbour.appearance != table.partner_look
		):
			if neighbour:
				neighbour.queue_free()
			neighbour = preload("res://showcase/v4/neighbour.gd").new()
			add_child(neighbour)
			neighbour.fit(orchestra, 1 - table.seat, table.partner_look)
		var sitting = false
		if (
			table.partner_room in ["rest3", "rest4"]
			and p[0] == "street"
			and not memorial.roots.is_empty()
		):
			var bench = int(table.partner_room.right(1))
			neighbour.bench_yaw = memorial.roots[bench].global_rotation.y
			sitting = (
				s.cases > bench
				and other[1].distance_to(memorial.sitting_at(bench, 1 - table.seat)) < .45
			)
		neighbour.follow(
			delta, other, s.owner == 1 - table.seat, table.dance_time() if s.chapter == 7 else -1., sitting
		)
	elif neighbour:
		neighbour.hide()
	var token = str(s.chapter) + "/" + str(s.beat)
	if table.line.id >= 0:
		token += "/%d/%d/%d" % [table.line.id, table.line.ready, table.line.count]
	if previous != token:
		previous = token
		var bell = bells[(s.chapter + s.beat + table.line.count) % 4]
		bell.global_position = player.camera.global_position
		bell.play()
	_sync_dance(s.chapter == 7 and p[0] == "bar" and table.connected)


func _sync_dance(active: bool):
	var beat := table.dance_time()
	if not active or beat >= 68.:
		if record.playing or record.stream_paused:
			record.stop()
			record.stream_paused = false
		return
	if table.trains.hold:
		if record.playing:
			record.stream_paused = true
		return
	if record.stream_paused:
		record.stream_paused = false
	if not record.stream:
		record.stream = AudioStreamOggVorbis.load_from_file("res://showcase/high_heels.ogg")
	if not record.stream:
		return
	# The mixer runs in real time even when rendering stalls. Leave room for
	# both listeners' error and a packet interval within the 400 ms pair limit.
	if not record.playing:
		record.play(beat)
	elif absf(record.get_playback_position() - beat) > .125:
		record.seek(beat)


func host_address():
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "Use your computer’s LAN address"


const ShadowBox = preload("res://showcase/v4/souvenir.gd")
var keepsake
var reserved = false
var held_here = false
const CALLS = "user://v4_calls.cfg"
var calls_path = CALLS
const SAVE_WARNING = "Could not save your calls"
var personal = 0
var pending_reply = -1
var calls_dirty = false
var retry_calls_at = 0


# Personal progress belongs to this player across all table and club modes.
# The unfinished checkpoint retains only a case index, never a chosen reply.
func track_calls(house):
	var reel = house.reel
	if house.open_case < personal and not reel.visible and house.travel < 0.:
		house.open_case = personal
		house.stops = house.FLATS[personal][0]
		house.rehearsal = mini(5, personal)
		house.refresh()
	var completed = house.open_case
	if reel.visible and not reel.practice and reel.id == house.open_case and reel.id == personal:
		if pending_reply == personal and reel.stage == "listen":
			reel.end_game(true)
		if reel.stage == "reply" and pending_reply != personal:
			pending_reply = personal
			calls_dirty = true
		elif reel.stage == "end" and reel.result:
			# The answer is final even if the game closes during its closing card.
			completed = personal + 1
	# DreamReel retains its choices, inputs, timing, sounds and return signal.
	var alpha = 0. if bill.private_card(reel) else 1.
	if reel.self_modulate.a != alpha:
		reel.self_modulate.a = alpha
	if completed > personal:
		for i in range(personal, completed):
			book.award(8 + i)
		personal = completed
		pending_reply = -1
		calls_dirty = true
	if calls_dirty and Time.get_ticks_msec() >= retry_calls_at:
		save_calls()


# The wardrobe unlock starts during the end card. Let the tenant's
# receipt play first and keep the wardrobe notice for the walk out.
func call_reward_visible():
	if not is_instance_valid(street_scene) or not book.toast.begins_with("F5"):
		return false
	var house = street_scene.house
	return house.active and (house.hold > 0. or (house.reel.visible and house.reel.stage == "end"))


func save_calls():
	var file = ConfigFile.new()
	file.set_value("calls", "completed", personal)
	if pending_reply >= 0:
		file.set_value("calls", "pending", pending_reply)
	var temp = calls_path + ".tmp"
	if file.save(temp) != OK or DirAccess.rename_absolute(temp, calls_path) != OK:
		table.message = SAVE_WARNING
		retry_calls_at = Time.get_ticks_msec() + 3000
		return
	calls_dirty = false
	if table.message == SAVE_WARNING:
		table.message = ""


func private_plate():
	# New designs and their penny share one wallet commit. Existing owners
	# retain the old enamel file until they choose a replacement.
	if is_instance_valid(errands) and errands.memory.plate:
		return errands.memory.plate
	if personal_sign < 0:
		var enamel = ConfigFile.new()
		personal_sign = 0
		if enamel.load(enamel_path) == OK:
			var design = enamel.get_value("shop", "plate", 0)
			if design is int and design >= 0 and design <= 512:
				personal_sign = design
	return personal_sign


func fit_private_plate(design):
	if stand.dedicated or design < 1 or design > 512 or errands.pennies < 1:
		return false
	if design == private_plate():
		return false
	if not errands.stamp_plate(design):
		return false
	personal_sign = design
	return true


func place_flowers(house, code):
	if not GardenLink.full(code):
		code = 0
	if flower_code == code and (not code or is_instance_valid(flower_vase)):
		return
	flower_code = code
	if is_instance_valid(flower_vase):
		flower_vase.hide()
		flower_vase.queue_free()
	if code:
		flower_vase = GardenArt.bouquet(house, GardenLink.stems(code))
		flower_vase.position = Vector3(3.84, 3 * house.H + .831, -6.18)


func lettering():
	var club = null
	if stand.dedicated and stand.jam.net and stand.jam.seat:
		club = stand.jam
		for link in club.cabinets:
			link.at_glass = false
			link.facing = false
	if is_instance_valid(bar_scene) and bar_scene.post and bar_scene.post.encore:
		var arcade = bar_scene.post.encore
		arcade.counter.bind_club(club, arcade.target)
		arcade.following_game = club != null and club.open_house and (bill.marquee.showing or bill.marquee.follow >= 0)
		var shops = bar_scene.post.encore.shops
		if not shops.press:
			shops.press = preload("res://showcase/v4/enamel_works.gd").new()
			shops.press.install(shops, self)
		if not shops.studio:
			shops.studio = preload("res://showcase/v4/worn_studio.gd").new()
			shops.studio.install(shops, self)
	if not is_instance_valid(street_scene) or not is_instance_valid(street_scene.house):
		return
	var house = street_scene.house
	if not house.active:
		if flower_code:
			place_flowers(house, 0)
		return
	# The club supplies the host's sign only inside a mutually visited room.
	# Local and private-table games each see their own personal plate.
	var code = 0
	var flowers = 0
	if stand.dedicated:
		var jam = stand.jam
		if jam.net and jam.seat and not jam.message and jam.home:
			code = jam.room_plate
			flowers = jam.room_bouquet
	else:
		code = private_plate()
		flowers = int(errands.finished.get("Gardens.vase", 0))
	place_flowers(house, flowers)
	if code and not is_instance_valid(house_sign):
		house_sign = preload("res://showcase/v4/enamel_plate.gd").new()
		house.add_child(house_sign)
		house_sign.position = Vector3(.197, 11.79, -4.97)
		house_sign.rotation.y = PI * .5
		house_sign.scale = Vector3.ONE * 1.27
	if is_instance_valid(house_sign):
		house_sign.fit(code)


func furnishing(delta, s):
	bill.box_near = false
	if table.mode == table.GUEST and not table.connected:
		if keepsake:
			keepsake.hide()
		return
	if not street_scene:
		return
	var house = street_scene.house
	if house.active:
		if not keepsake:
			keepsake = ShadowBox.new()
			keepsake.mount(house)
		keepsake.show()
		keepsake.wind(delta, s)
		bill.box_near = player.global_position.distance_to(table.anchors.box) <= 2.45
		if bill.box_near:
			bill.peer_hint = "4B   /   Shadow box   •   %d of 6 installed" % s.stock
	elif keepsake:
		keepsake.hide()


# The original bodega owns grip fitting and the first-person prop copy.
# Reserve the sealed quart only while this table is making its delivery.
func _physics_process(_delta):
	memorial.move(self)
	if not street_scene:
		return
	var shop = street_scene.grocery
	var need = table.mode != 0 and table.connected and table.state.chapter < 3 and shop.inside
	if not need and not reserved:
		return
	var hold = need and table.state.owner == table.seat
	if need and not reserved and shop.carrying:
		shop._drop()
	if need:
		shop.drop_time = -1.
		shop.milk.position = Vector3(1.6, 1.14, -4.796)
		shop.milk.rotation = Vector3.ZERO
		shop.milk.visible = table.state.owner < 0
		if shop.mode == shop.Mode.ROAM and shop.action in ["quart", "drop", "brush", "counter"]:
			shop.action = ""
			# The playbill owns the one instruction for this seat and stage.
			# A general F7 footer is misleading for the player awaiting a pass.
			street_scene.hint.text = ""
	elif reserved:
		shop.milk.show()
		if table.state.chapter == 3:
			shop.till.emote("hearts", 2.)
			shop.sounds.bell.play()
	if hold != held_here or (hold and not shop.carrying):
		shop.loose = shop.milk
		shop.carried = shop.copies[shop.milk]
		shop.carrying = hold
		shop.carried.visible = hold
		if hold:
			shop.sounds.glass.play()
	held_here = hold
	reserved = need
