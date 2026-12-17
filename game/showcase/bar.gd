extends Node
## The detached showcase world ends here. It never advances the campaign finale.
signal replay_requested

const InputDevice := preload("res://showcase/input_device.gd")
const Session := preload("res://scripts/characters/harukiya_show_session.gd")
const Walk := preload("res://scripts/characters/harukiya_show_walk.gd")
const PostBar := preload("res://showcase/post_bar.gd")
const Audience := preload("res://scripts/characters/harukiya_show_audience.gd")
const FilmTitle := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const BodyFont := preload("res://assets/fonts/oldstandardtt/OldStandard-Regular.ttf")
const LiveSet := preload("res://showcase/live_set.gd")
const SKYLINE := "res://showcase/exhibits/presentation/skyline.jpg"
const NightBed := preload("res://assets/audio/freesound/processed/beds/ambient_city_night.ogg")
const CONTACT_FILE := "employment-contact.txt"
const GUESTS := ["juno_kells", "lena_ortiz", "evelyn_marsh", "cam_ortiz", "peter_wren"]
const ORDER := ["adela_voss", "stacy", "lily"]
const PLACES := {"adela_voss": 6, "stacy": 5, "lily": 12}

enum Act { WAITING, HOUSE, APPROACH, DOWNBEAT, LIVE, CREDITS, EXPLORE, BEFORE_SHOW }
var act := Act.WAITING
var world: OrisonV2RuntimeRoot
var player: PlayerController
var room: OrisonV2BarRegion
var cast: Node3D
var session: Session
var instruments: RefCounted
var whole_song_heard := false
var actors := {}
var legs := {}
var house_walks := {}
var entrances := {}
var answered_cue := false
var house_gains := {}
var dimmers: Array[Tween] = []
var preparing_backstage := false
var walking: Walk
var performer := 0
# Optional club cue. Solo performances go straight from the aisle to the stage.
var shared_curtain := Callable()
# Set only for a scheduled club set. An ordinary private invitation still
# waits for its partner, then plays from the top with the usual entrance.
var shared_time := Callable()
var _scheduled_set := false
var _partial_set := false
var director: LiveSet
var ink_band := preload("res://showcase/ink_band.gd").new()
var visitor_layer := -1
var elapsed := 0.0
var credits_bed: AudioStreamPlayer
var screen: CanvasLayer
var background: ColorRect
var street_air: Environment
var club_air: Environment
var credit_song: Label
var credit_rhythm: Label
var card: CenterContainer
var prior_disable_3d := false
var saved_buses := {}
const Calendar := preload("res://showcase/programme.gd")
var trim = preload("res://showcase/season_dress.gd").new()
var show_id := "pull_up_a_chair"
var storm_set: bool:
	get: return show_id == "waiting_for_the_cloudburst"
var song_title: Label
var intermission_hint := Label.new()
var walk_on_title: Control
var walk_on_details: Label
var walk_on_time := 0.0
var has_screen := false
var saved_world_mode: ProcessMode
var post: PostBar
const Guest := preload("res://showcase/oni_guest.gd")
var guest: Guest
var audience_motion: Node
var explore_button: Button
var encore_button: Button
var _curtain_latency := -1.0
var _next_alignment := 0.0


func start(runtime: OrisonV2RuntimeRoot, viewer: PlayerController, backstage := false) -> void:
	if act != Act.WAITING:
		return
	preparing_backstage=backstage
	world = runtime
	show_id = world.programme.performance
	player = viewer
	room = world.bar_region
	act = Act.BEFORE_SHOW
	print("SHOWCASE BAR START")
	_build_screen()
	if not is_instance_valid(room) or not is_instance_valid(world.harukiya_counter):
		_stage_fault("venue unavailable")
		return
	var aisle := room.destination.get_node_or_null("Navigation/main_aisle_c") as Node3D if is_instance_valid(room.destination) else null
	if aisle == null:
		_stage_fault("venue aisle unavailable")
		return
	var stand := room.find_child("MusicStand", true, false) as Node3D
	if stand != null:
		stand.queue_free()
	var mic := room.find_child("CondenserMic", true, false) as Node3D
	if mic != null:
		# Keep the upright upstage with the boom over the piano rim.
		mic.global_position = room.to_global(Vector3(-3.55, -2.58, 37.49))
		mic.global_rotation.y = room.global_rotation.y + PI
		# Leave the vocal sightline clear and park the interval horn by the amplifier.
		var horn := mic.get_parent().get_node_or_null("Gramophone") as Node3D
		if horn != null:
			horn.global_position = room.to_global(Vector3(-3.98, -2.58, 35.51))
			horn.global_rotation.y = room.global_rotation.y + 2.28
	director = LiveSet.new()
	add_child(director)
	director.setup(room, world, player.camera, screen)
	director.floor_changed.connect(_floor_changed)
	# The finale lights also install an indoor camera environment. The
	# venue is prebuilt while the visitor is still outside under the sky.
	street_air = player.camera.environment
	club_air = street_air
	if is_instance_valid(world.finale):
		world.finale._light(room)
		club_air = player.camera.environment
		player.camera.environment = street_air
	_seat_guests()
	var bounce := OmniLight3D.new()
	add_child(bounce)
	bounce.global_position=room.to_global(Vector3(2.21,-.71,31.82))
	bounce.light_color=Color("ffdab4")
	bounce.light_energy=1.23
	bounce.omni_range=3.12
	# Soft return from the balcony rail. The wall lamp is behind Lena.
	var gallery := OmniLight3D.new()
	gallery.name="GalleryBounce"
	add_child(gallery)
	gallery.global_position=room.to_global(Vector3(-3.81,1.46,33.18))
	gallery.light_color=Color("ffdbbb")
	gallery.light_energy=.48
	gallery.omni_range=1.55
	gallery.shadow_enabled=false
	cast = world.harukiya_counter.get("cast") as Node3D
	if not _prepare_cast():
		_stage_fault("venue cast or wardrobe unavailable")
		return
	guest = Guest.new()
	guest.setup(self)
	audience_motion = preload("res://showcase/audience18.gd").new()
	add_child(audience_motion)
	audience_motion.setup(self)
	_open_floor()
	# The east aisle faces the stage wing at the first free-camera handoff.
	post.entry = aisle.global_position + Vector3.UP * .05
	add_child(ink_band)
	ink_band.setup(self)
	room.add_child(trim)
	trim.install(self)
	post.before_show = true
	preparing_backstage=false
	if not backstage: admit()

# Building the room must leave the rooftop camera and controls alone.
func admit() -> void:
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(world.player_avatar):
		world.player_avatar.hide()
	player.camera.cull_mask |= (1 << 14) | (1 << 15) | (1 << 17)
	post.place_visitor()
	post.show_floor()


func _open_floor() -> void:
	post = PostBar.new()
	post.stage_performer = actors.get("adela_voss")
	add_child(post)
	post.setup(world, player)
	post.pause_requested.connect(pause_show)
	post.pad_mode = InputDevice.is_pad()


# The street poster can recall the trio after credits. Ordinary visits
# leave Stacy behind the counter until the visitor explicitly rebooks.
func _reset_band() -> bool:
	_clear_curtain()
	if whole_song_heard:
		var outfit: Array = cast._rules.parts_for("stacy", "occasion", {}, "1929-06-14").parts
		if not actors.stacy.wear(outfit) or not actors.stacy.set_makeup("stage"):
			return false
		post.stacy_bar.at_counter = false
		post.stacy_bar._pending = false
		actors.stacy.set_active(true)
		whole_song_heard = false
		post.whole_song_heard = false
	instruments.clear()
	session.reset()
	session.queue_free()
	director.cuts = LiveSet.EDIT
	director.exterior_frames = {}
	director.storm = false
	director.seasonal = false
	performer = 0
	elapsed = 0.
	walk_on_time = 0.
	answered_cue = false
	if not _prepare_set():
		return false
	post.before_show = true
	act = Act.BEFORE_SHOW
	if post.active:
		post._refresh_prompt()
	return true


func choose_show(id: String) -> void:
	if act != Act.BEFORE_SHOW: return
	show_id = id
	trim.hang(id)
	instruments.registers(Calendar.arrangement(id))
	song_title.text = "Tonight   ·   "+selection()

func selection() -> String:
	return Calendar.arrangement(show_id).title


# Admission can arrive midway through any of the twelve scores. Prepare the
# same room, lights and arrangement, but skip the three staggered aisle walks.
func join_live_set(song_seconds: float) -> bool:
	if act != Act.BEFORE_SHOW or not is_finite(song_seconds):
		return false
	if not shared_curtain.is_valid() or not shared_time.is_valid():
		return false
	_cue_band()
	if act != Act.HOUSE:
		return false
	if song_seconds >= director.duration:
		_back_to_bar()
		return false
	_partial_set = song_seconds > 0.0
	_seat_trio(song_seconds)
	return true


func _seat_trio(song_seconds: float) -> void:
	# A pause can span the walk-on. Release any borrowed walkers before
	# moving the actors to the same contact checks used for late arrivals.
	if walking != null:
		walking.release()
		walking = null
	for entrance: Walk in house_walks.values():
		entrance.release()
	house_walks.clear()
	entrances.clear()
	for id: String in ORDER:
		var actor: Node3D = actors[id]
		var path := session.route(id)
		var heading := path[-1] - path[-2]
		actor.attention.ensemble_target = null
		actor.global_transform = Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), path[-1])
		actor.reset_physics_interpolation()
	performer = ORDER.size()
	act = Act.APPROACH
	director.walk_on(1.0)
	# The transfer sweep belongs in physics. Cover this one frame on a
	# mid-song cut until the first played_at selects the actual camera.
	if song_seconds >= 0.0:
		director.veil.modulate.a = 1.0
		director.veil.show()


func _cue_band() -> void:
	_scheduled_set = not shared_time.is_null()
	post.suspend()
	if show_id != "pull_up_a_chair":
		if not preload("res://showcase/cloudburst.gd").arrange(session,director,show_id):
			_stage_fault("Score and recording disagree for " + selection())
			return
	session.curtain_call = true
	director.score_exteriors(show_id)
	get_parent().concert_sky(show_id)
	post.before_show = false
	post.on_stage = true
	# A listener can cue the band right beside the piano. Exclude their
	# stationary capsule only while the ensemble crosses to its marks.
	visitor_layer = player.collision_layer
	player.set_collision_layer_value(1, false)
	# Starting from the vestibule leaves the solid stage wing between the
	# visitor and the trio. Admit them to the centre aisle during walk-on.
	var here := room.to_local(player.global_position)
	if here.x > 1. and absf(here.z - 34.4) < .96:
		player.global_position = post.entry
		player.reset_physics_interpolation()
	var toward := room.to_global(Vector3(-1.53, -1.42, 36.31)) - player.camera.global_position
	player.global_rotation.y = atan2(-toward.x, -toward.z)
	player.camera.rotation = Vector3(asin(clampf(toward.normalized().y, -.9, .9)), 0, 0)
	act = Act.HOUSE
	director.begin(world.finale.lights if is_instance_valid(world.finale) else null)
	director.walk_on(0.0)
	director.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _restore_listener() -> void:
	if visitor_layer >= 0:
		player.collision_layer = visitor_layer
		visitor_layer = -1


func _floor_changed(walking_now: bool) -> void:
	if walking_now:
		post.pad_mode = InputDevice.is_pad()
		post.show_floor()
	else:
		post.suspend()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _seat_guests() -> void:
	var guests := 0
	for id: String in world.visiting_patrons:
		var owner: Node3D = world.resident_routes.get(id)
		if not is_instance_valid(owner) or not is_instance_valid(owner.get("actor")):
			continue
		var route: RefCounted = owner.get("_bar_route")
		if route == null:
			continue
		if route.visit == null:
			route.bind_actor()
		var approach := int(route._approach_id)
		if approach < 0 or route.visit == null:
			continue
		owner.force_destination = "harukiya_bar"
		owner._sample = 0.0
		if str(route.visit.phase()) != "occupied":
			owner.current_id = approach
			owner.path.clear()
			owner.planned_id = -1
			owner._set_outside(false)
			owner.actor.global_position = owner.graph.get_point_position(approach)
		owner.actor.show()
		owner.set_physics_process(true)
		guests += 1
	print("SHOWCASE BAR PATRONS ", guests)


func _prepare_cast() -> bool:
	if not is_instance_valid(cast) or not cast.ready_ok or not is_instance_valid(cast.stage_show):
		return false
	# The roof clock may point to any hour the visitor chose. Borrow the
	# venue's attendance override for this detached presentation only.
	cast.finale = true
	cast.refresh_presence()
	cast.set_process(false)
	cast.stage_show.shutdown()
	if is_instance_valid(cast.rehearsal):
		cast.rehearsal.shutdown()
	actors = cast.actors.duplicate()
	actors.merge(cast.performers)
	for id: String in ORDER:
		var actor: Node3D = actors.get(id)
		if not is_instance_valid(actor):
			return false
		actor.set_storey_held(false)
		actor.set_active(true)
		if id != "adela_voss":
			var clothes: Array = cast._rules.parts_for(id, "occasion", {}, "1929-06-14").parts
			if not actor.wear(clothes) or not actor.set_makeup("stage"):
				push_warning("SHOWCASE BAR stage look refused for %s: %s" % [id, actor.last_refusal])
				return false
	return _prepare_set()


func _prepare_set() -> bool:
	for id in ORDER:
		preload("res://showcase/human_skin.gd").apply(actors[id])
		preload("res://showcase/stage_couture.gd").apply(actors[id])
	session = Session.new()
	cast.add_child(session)
	if not session.prepare(room, actors):
		push_warning("SHOWCASE BAR native session could not bind the trio and their instruments")
		return false
	session._contacts.face_snare()
	var action := preload("res://showcase/instrument_action.gd").new()
	if not action.fit(session._contacts):
		action.clear()
		return false
	session._contacts.action = action
	instruments = action
	director.upright = session._contacts.bass
	director.key_frame = action.keyboard
	director.kit = session._contacts.kit
	instruments.registers(Calendar.arrangement(show_id))
	for id: String in ORDER:
		var path := session.route(id).slice(int(PLACES[id]) - 1)
		if path.size() < 3:
			push_warning("SHOWCASE BAR stage approach missing for " + id)
			return false
		var person: Node3D = actors[id]
		person.global_position = path[0]
		entrances[id] = path.slice(1, 2)
		legs[id] = path.slice(2)
	# Lily catches Stacy's eye, Adela acknowledges a listener, then Stacy
	# returns the cue. Their head/eye rigs own the looks above their walking clips.
	_mark("lily", actors.stacy.global_position + Vector3.UP * 1.4, "amusement", .36)
	_mark("stacy", actors.lily.global_position + Vector3.UP * 1.4, "interest", .44)
	_mark("adela_voss", player.camera.global_position, "recognition", .43)
	# Carry one mix to the river, on the same clock as the pose and lyrics.
	var source: AudioStreamPlayer3D = session._transport._player
	source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	source.panning_strength = 0.0
	source.max_distance = 100000.0
	source.volume_db = -2.0
	source.bus = &"Master"
	director.duration = session._transport.score.duration
	session._transport.played_at.connect(_play_note)
	session._transport.ended.connect(_song_ended)
	print("SHOWCASE BAR CAST READY")
	return true


func _mark(id: String, target: Vector3, expression: String, strength: float) -> void:
	var actor: Node3D = actors[id]
	var house := actor.global_position.direction_to(player.camera.global_position)
	var toward := actor.global_position.direction_to(target)
	var facing := house.lerp(toward, .48)
	actor.global_rotation.y = atan2(facing.x, facing.z)
	actor.attention.ensemble_target = target
	actor.express(expression, strength)


func _physics_process(delta: float) -> void:
	# Losing the reservation while waiting must not launch a solo replay.
	if _scheduled_set and act in [Act.HOUSE, Act.APPROACH, Act.DOWNBEAT]:
		if not shared_time.is_valid() or not shared_curtain.is_valid():
			_back_to_bar()
			return
		var at: float = shared_time.call()
		if at >= director.duration:
			_back_to_bar()
			return
		if act in [Act.HOUSE, Act.APPROACH] and performer < ORDER.size() and at >= -curtain_lead():
			_seat_trio(at)
	_fade_walk_on_title(delta)
	intermission_hint.visible = act==Act.LIVE and director.walking and not director.seasonal and not director.invitation.visible and not get_tree().paused
	if intermission_hint.visible:
		intermission_hint.text = InputDevice.pick("Esc", "Start") + "   ·   Pause show"
	match act:
		Act.HOUSE:
			elapsed += delta
			if not answered_cue and elapsed >= .55:
				answered_cue = true
				actors.stacy.attention.ensemble_target = actors.adela_voss.global_position + Vector3.UP * 1.38
				actors.stacy.express("recognition", .45)
				actors.adela_voss.attention.ensemble_target = actors.stacy.global_position + Vector3.UP * 1.38
			for index in ORDER.size():
				var id: String = ORDER[index]
				if elapsed < .58 + index * .5:
					continue
				if entrances.has(id):
					var route: PackedVector3Array = entrances[id]
					entrances.erase(id)
					var entry_walk := Walk.new()
					if not entry_walk.begin(actors[id], route):
						_stage_fault("stage approach unavailable for " + id)
						return
					actors[id].attention.ensemble_target = route[-1] + Vector3.UP * 1.1
					house_walks[id] = entry_walk
				if not house_walks.has(id):
					continue
				var entrance: Walk = house_walks[id]
				entrance.advance(delta)
				if entrance.arrived:
					entrance.release()
					house_walks.erase(id)
					actors[id].attention.ensemble_target = null
			if elapsed >= 2.75 and house_walks.is_empty():
				_next_leg()
			elif elapsed >= 8.0:
				_stage_fault("the cast did not clear the stage aisle")
		Act.APPROACH:
			# All three walks have released their actors. Wait off the walk
			# and transfer timers, before dimming the room or borrowing the rig.
			if performer == ORDER.size():
				_next_leg()
				return
			elapsed += delta
			director.walk_on(smoothstep(0.0, 1.0, (float(performer) + minf(elapsed / 3.0, 1.0)) / 3.0))
			walking.advance(delta)
			if walking.arrived:
				walking.release()
				walking = null
				performer += 1
				_next_leg()
			elif elapsed >= 8.0:
				_stage_fault("stage approach blocked by " + walking.blocked_by)
		Act.DOWNBEAT:
			elapsed += delta
			if elapsed > 3.0:
				_stage_fault("stage transfer timed out")


func _play_note(seconds: float) -> void:
	if act == Act.DOWNBEAT:
		act = Act.LIVE
		ink_band.begin(session)
		_restore_listener()
		for id: String in ["stacy", "adela_voss"]:
			actors[id]._show_drapes(true)
		_quiet_room()
	if act == Act.LIVE:
		instruments.accompany(seconds)
		director.sample(seconds)
		ink_band.sample(seconds,director.cuts[director.mark][1])


func _song_ended() -> void:
	if act == Act.LIVE and is_inside_tree() and screen.is_inside_tree():
		if _partial_set:
			# A late listener hears the coda and then regains the room. Keep
			# both the whole-song rewards and the next full booking intact.
			_back_to_bar()
			return
		whole_song_heard = true
		_show_credits()


func _clear_curtain() -> void:
	shared_curtain = Callable()
	shared_time = Callable()
	_scheduled_set = false
	_partial_set = false
	_curtain_latency = -1.0
	_next_alignment = 0.0


# Count backwards from the first audible beat. Cache the device query per set.
func curtain_lead() -> float:
	if _curtain_latency < 0.0:
		_curtain_latency = AudioServer.get_output_latency()
	return Session.TRANSFER_SECONDS + _curtain_latency


# Catch up after a late entrance or intermission. The transport's next played_at
# still owns the cast, captions, instruments and shots, including walkable cuts.
func align_curtain(song_seconds: float) -> bool:
	if act != Act.LIVE or not shared_curtain.is_valid() or get_tree().paused:
		return false
	if not is_finite(song_seconds) or song_seconds < _next_alignment:
		return false
	var transport = session._transport
	if transport._movie or not transport._running or not transport._player.playing:
		return false
	# Audible time is monotonic. Ignore clock jitter and never rewind a cue.
	var source: AudioStreamPlayer3D = transport._player
	var mix := source.get_playback_position() + AudioServer.get_time_since_last_mix()
	var latency := float(transport._latency)
	var heard := maxf(float(transport._seconds), mix - latency)
	if song_seconds - heard < .2 or song_seconds + latency >= transport.score.duration:
		return false
	# Routine drift correction should not revoke a full listener's bow.
	if _scheduled_set and song_seconds - heard >= .75:
		_partial_set = true
	source.seek(song_seconds + latency)
	_next_alignment = song_seconds + .5
	return true


func _club_mix() -> float:
	if not shared_time.is_valid() or not shared_curtain.is_valid():
		return INF
	var heard: float = shared_time.call()
	_partial_set = _partial_set or heard >= .75
	return heard + _curtain_latency


func _next_leg() -> void:
	elapsed = 0.0
	if performer == ORDER.size():
		director.walk_on(1.0)
		if not shared_curtain.is_null():
			if not shared_curtain.is_valid():
				_back_to_bar()
				return
			if not shared_curtain.call() or act != Act.APPROACH:
				return
		var mix_seconds := -Session.TRANSFER_SECONDS
		if _scheduled_set:
			# Sample again after score loading and any wait for the club gate.
			# The audio device must be fed its output latency ahead of the room.
			curtain_lead()
			mix_seconds = _club_mix()
			if not is_finite(mix_seconds) or mix_seconds >= director.duration:
				_back_to_bar()
				return
		if is_instance_valid(room.hours):
			for fixture: LightFixtureProp in room.hours._fixtures():
				var gain: float = fixture._state_gain
				house_gains[fixture] = gain
				var fade := create_tween()
				dimmers.append(fade)
				fade.tween_method(fixture.set_state_gain, gain, gain * .46, 1.1)
		session.set_listeners(Audience.collect(world))
		# An already seated trio can emit played_at synchronously.
		act = Act.DOWNBEAT
		if not session.start(mix_seconds, _club_mix if _scheduled_set else Callable()):
			_stage_fault("instrument transfer refused")
			return
		print("SHOWCASE BAR TRIO IN PLACE")
		return
	var id: String = ORDER[performer]
	walking = Walk.new()
	if not walking.begin(actors[id], legs[id]):
		_stage_fault("stage approach unavailable for " + id)
		return
	act = Act.APPROACH


func _build_screen() -> void:
	screen = CanvasLayer.new()
	screen.layer = 120
	screen.add_child(intermission_hint)
	intermission_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intermission_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	intermission_hint.offset_left = -240
	intermission_hint.offset_top = 20
	intermission_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intermission_hint.add_theme_constant_override("outline_size",5)
	intermission_hint.hide()
	add_child(screen)
	background = ColorRect.new()
	background.color = Color.BLACK
	screen.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.hide()
	_build_walk_on_title()


# A playbill lower third over the walk-on, which has no control and no words.
func _fade_walk_on_title(delta: float) -> void:
	if walk_on_title == null:
		return
	if act in [Act.HOUSE, Act.APPROACH]:
		var seconds := roundi(director.duration)
		walk_on_details.text = (
			"Live show   ·   %s   ·   Walk between shots   ·   %s   Pause"
			% [
				"%d:%02d" % [floori(seconds / 60.), seconds % 60],
				InputDevice.pick("Esc", "Start")
			]
		)
		walk_on_time += delta
		walk_on_title.modulate.a = smoothstep(.6, 1.6, walk_on_time) * (1.0 - smoothstep(8.0, 9.2, walk_on_time))
	else:
		walk_on_title.modulate.a = maxf(walk_on_title.modulate.a - delta * 2.5, 0.0)
	walk_on_title.visible = walk_on_title.modulate.a > 0.0


func _build_walk_on_title() -> void:
	walk_on_title = VBoxContainer.new()
	walk_on_title.add_theme_constant_override("separation", 4)
	# Keep this lower third legible across the door lights and moving dresses.
	walk_on_title.draw.connect(func():
		var area := Rect2(Vector2.ZERO, walk_on_title.size).grow_individual(18, 8, 22, 10)
		walk_on_title.draw_rect(area, Color("#100d16c9"))
		walk_on_title.draw_rect(Rect2(area.position, Vector2(3, area.size.y)), Color("#ffd9a8"))
	)
	screen.add_child(walk_on_title)
	walk_on_title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	walk_on_title.offset_left = 72
	walk_on_title.offset_top = -180
	walk_on_title.offset_bottom = -64
	walk_on_title.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_playbill_line("Harukiya", FilmTitle, 46, Color("#ffd9a8"))
	var rule := ColorRect.new()
	rule.color = Color("#ffd9a8b0")
	rule.custom_minimum_size = Vector2(260, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	walk_on_title.add_child(rule)
	song_title = _playbill_line("Tonight   ·   "+selection(), BodyFont, 26, Color("#f3e6cf"))
	walk_on_details = _playbill_line("", BodyFont, 24, Color("#f3e6cf"))
	walk_on_title.modulate.a = 0.0
	walk_on_title.hide()


func _playbill_line(words: String, font: Font, size_px: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)
	walk_on_title.add_child(label)
	return label


func _stage_fault(reason: String) -> void:
	push_error("SHOWCASE BAR: " + reason)
	if walking != null:
		walking.release()
		walking = null
	for entrance: Walk in house_walks.values():
		entrance.release()
	house_walks.clear()
	if preparing_backstage: return # Provisional setup must leave the rooftop running.
	if is_instance_valid(post): post.before_show=false
	_show_credits("The band could not start the set.")


func _quiet_room() -> void:
	for index in range(1, AudioServer.bus_count):
		var bus := AudioServer.get_bus_name(index)
		if not saved_buses.has(bus):
			saved_buses[bus] = AudioServer.is_bus_mute(index)
		AudioServer.set_bus_mute(index, true)


func _close_curtain() -> void:
	if has_screen:
		return
	has_screen = true
	prior_disable_3d = get_viewport().disable_3d
	get_viewport().disable_3d = true
	saved_world_mode = world.process_mode
	world.process_mode = Node.PROCESS_MODE_DISABLED


func _input(event: InputEvent) -> void:
	InputDevice.observe(event)
	if not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if act == Act.BEFORE_SHOW:
		var cue := key != null and key.physical_keycode == KEY_F or pad != null and pad.button_index == JOY_BUTTON_Y
		var change := key != null and key.physical_keycode == KEY_T or pad != null and pad.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_LEFT]
		if change and post.can_start_song():
			var step := -1 if (key and key.shift_pressed) or (pad and pad.button_index == JOY_BUTTON_DPAD_LEFT) else 1
			get_parent().select_performance(Calendar.ORDER[posmod(Calendar.ORDER.find(show_id)+step,12)])
			get_viewport().set_input_as_handled()
			return
		if not cue or not post.can_start_song():
			return
		_cue_band()
	elif act in [Act.HOUSE, Act.APPROACH, Act.DOWNBEAT, Act.LIVE]:
		if not (InputDevice.is_escape(event) or InputDevice.is_pause(event) or InputDevice.is_pad_back(event)):
			return
		pause_show()
	else:
		return
	get_viewport().set_input_as_handled()


func pause_show() -> void:
	if post and post.encore != null:
		post.encore.pause()
		return
	match act:
		Act.HOUSE, Act.APPROACH, Act.DOWNBEAT, Act.LIVE:
			get_parent().show_pause_menu(_back_to_bar, "Back to the bar")
			get_parent().pause_card.offer_credits(_show_credits)
		Act.EXPLORE:
			get_parent().show_pause_menu(_show_credits)
		_:
			get_parent().show_pause_menu()


func _back_to_bar() -> void:
	# The reservation can also post a deferred cancellation in this frame.
	if act == Act.BEFORE_SHOW:
		return
	_show_credits("",true)

func _show_credits(problem := "", return_to_floor := false) -> void:
	_clear_curtain()
	if act == Act.CREDITS:
		return
	act = Act.CREDITS
	ink_band.rest()
	if walking != null:
		walking.release()
		walking = null
	for entrance: Walk in house_walks.values(): entrance.release()
	house_walks.clear()
	print("SHOWCASE BAR CREDITS")
	_close_curtain()
	_quiet_room()
	if is_instance_valid(post):
		post.suspend()
		post.on_stage = false
	if is_instance_valid(director):
		director.finish()
	get_parent().restore_weather()
	_restore_listener()
	for id: String in ["stacy", "adela_voss"]:
		if is_instance_valid(actors.get(id)):
			actors[id]._show_drapes(false)
	if is_instance_valid(session):
		session.stop()
	walk_on_title.hide()
	intermission_hint.hide()
	if return_to_floor:
		_explore()
		if not _reset_band():
			push_error("Could not reset the band after intermission")
		return
	background.modulate.a = 1.0
	background.color = Color("#120e19")
	background.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_city_tail()
	_present_bill(problem)


func _refresh_bill() -> void:
	# The same card stays mounted when the street poster books another show.
	var harmony: bool = show_id == "pull_up_a_chair" or (
		not storm_set and not Calendar.arrangement(show_id).voices.lily.is_empty()
	)
	credit_song.text = "“" + selection() + "”"
	credit_rhythm.text = ("Lily  ·  bass and voice" if harmony else "Lily  ·  bass") + "     /     Stacy  ·  drums"


func _present_bill(problem: String) -> void:
	if is_instance_valid(card):
		_refresh_bill()
		card.show()
		explore_button.grab_focus()
		return
	if FileAccess.file_exists(SKYLINE):
		var still := Image.new()
		if still.load_jpg_from_buffer(FileAccess.get_file_as_bytes(SKYLINE)) == OK:
			var skyline := TextureRect.new()
			skyline.texture = ImageTexture.create_from_image(still)
			skyline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			skyline.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			skyline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			skyline.modulate = Color(.80, .80, .86)
			background.add_child(skyline)
			skyline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = CenterContainer.new()
	background.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	if not problem.is_empty():
		_line(column, problem, 18, Color("#ffadae"))
	_line(column, "Please Stay on the Line", 50, Color("#ffb9c2"), FilmTitle)
	_line(column, "A game by Lily Fern Higgins", 28, Color("#a1e6db"))
	credit_song = _line(column, "", 31, Color("#ffd6db"), FilmTitle)
	_line(column, "Adela Voss  ·  piano and voice", 26)
	credit_rhythm = _line(column, "", 26)
	_refresh_bill()
	_line(column, "Thank you for spending an evening at the Orison.", 30)
	_line(column, "Open to Godot development and technical art roles", 26)
	_line(column, _contact_text().trim_prefix("Lily Fern Higgins  ·  "), 26, Color("#a1e6db"))
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 12)
	column.add_child(controls)
	explore_button = Button.new()
	explore_button.text = "Explore Harukiya"
	var primary := StyleBoxFlat.new()
	primary.bg_color = Color("#a1e6db")
	explore_button.add_theme_stylebox_override("normal", primary)
	explore_button.add_theme_color_override("font_color", Color("#13121c"))
	explore_button.add_theme_color_override("font_focus_color", Color("#13121c"))
	explore_button.disabled = not is_instance_valid(room) or not is_instance_valid(room.destination)
	explore_button.pressed.connect(_explore)
	controls.add_child(explore_button)
	if whole_song_heard and not explore_button.disabled:
		encore_button = Button.new()
		encore_button.text = "Shopping arcade"
		encore_button.pressed.connect(_visit_arcade)
		controls.add_child(encore_button)
	var replay := Button.new()
	replay.text = "Restart on roof"
	replay.tooltip_text = "Start again on the roof."
	replay.pressed.connect(func(): replay_requested.emit(), CONNECT_ONE_SHOT)
	controls.add_child(replay)
	var exit_button := Button.new()
	exit_button.text = "Quit"
	exit_button.pressed.connect(func(): get_parent().confirm_quit())
	controls.add_child(exit_button)
	var secondary := StyleBoxFlat.new()
	secondary.bg_color = Color("#242331")
	secondary.border_color = Color("#8c8b98")
	secondary.set_border_width_all(1)
	for button: Button in controls.get_children():
		if button == explore_button: continue
		button.add_theme_stylebox_override("normal", secondary)
	for button: Button in controls.get_children():
		button.add_theme_font_size_override("font_size", 20)
		button.custom_minimum_size = Vector2(180, 44)
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, .45)
	if explore_button.disabled:
		replay.grab_focus()
	else:
		explore_button.grab_focus()


func _visit_arcade() -> void:
	if act != Act.CREDITS or not whole_song_heard or encore_button.disabled:
		return
	var row := encore_button.get_parent()
	for button in row.get_children():
		button.disabled = true
	encore_button.text = "Opening…"
	await RenderingServer.frame_post_draw
	var gallery = post.prepare_arcade()
	if not is_instance_valid(gallery):
		encore_button.text = "Closed tonight"
		for button in row.get_children():
			button.disabled = button == encore_button
		explore_button.grab_focus()
		return
	for button in row.get_children():
		button.disabled = false
	encore_button.text = "Shopping arcade"
	_explore(true)
	post.encore = gallery
	gallery.enter()


func _explore(to_arcade := false) -> void:
	if act != Act.CREDITS:
		return
	act = Act.EXPLORE
	if is_instance_valid(credits_bed):
		credits_bed.stop()
	# Behind the curtain: Stacy goes from the kit to the counter in her bar clothes.
	if whole_song_heard and is_instance_valid(post) and is_instance_valid(post.stacy_bar):
		post.stacy_bar.change_for_the_bar(actors.get("stacy"), cast, session)
	_restore_buses()
	world.process_mode = saved_world_mode
	get_viewport().disable_3d = prior_disable_3d
	has_screen = false
	background.hide()
	for fade in dimmers:
		if fade.is_valid(): fade.kill()
	dimmers.clear()
	for fixture: LightFixtureProp in house_gains:
		fixture.set_state_gain(house_gains[fixture])
	house_gains.clear()
	if post == null:
		_open_floor()
	player.camera.make_current()
	post.pad_mode = InputDevice.is_pad()
	post.whole_song_heard = whole_song_heard
	if not to_arcade:
		post.show_floor()


func _play_city_tail() -> void:
	if not is_instance_valid(credits_bed):
		credits_bed = AudioStreamPlayer.new()
		credits_bed.bus = &"RoomTone"
		var bed := NightBed.duplicate() as AudioStreamOggVorbis
		bed.loop = true
		credits_bed.stream = bed
		add_child(credits_bed)
	# Keep the player's gain and mute settings on this bus and its parents.
	var bus := credits_bed.bus
	while bus != &"Master" and saved_buses.has(bus):
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index, saved_buses[bus])
		bus = AudioServer.get_bus_send(index)
	credits_bed.volume_db = -50.0
	credits_bed.play()
	create_tween().tween_property(credits_bed, "volume_db", -18.0, 1.25)


func _contact_text() -> String:
	var path := OS.get_executable_path().get_base_dir().path_join(CONTACT_FILE)
	if FileAccess.file_exists(path):
		var contact := FileAccess.get_file_as_string(path).strip_edges()
		if not contact.is_empty():
			return contact
	return "Lily Fern Higgins  ·  natehiggins78@gmail.com"


func _line(parent: Control, words: String, size_px: int, tint := Color("#faece5"), font: Font = BodyFont) -> Label:
	var line := Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.text = words
	line.add_theme_font_override("font", font)
	line.add_theme_font_size_override("font_size", size_px)
	line.add_theme_color_override("font_color", tint)
	line.add_theme_color_override("font_outline_color", Color("#160f1a"))
	line.add_theme_constant_override("outline_size", 3)
	parent.add_child(line)
	return line


func _exit_tree() -> void:
	_clear_curtain()
	if instruments:
		instruments.clear()
		instruments = null
	# The transport also emits ended on shutdown. Its parent can outlive
	# the bar, whose credits and audio nodes have already left the tree.
	if is_instance_valid(session) and is_instance_valid(session._transport):
		if session._transport.ended.is_connected(_song_ended):
			session._transport.ended.disconnect(_song_ended)
	if walking != null:
		walking.release()
	for entrance: Walk in house_walks.values():
		entrance.release()
	if has_screen:
		get_viewport().disable_3d = prior_disable_3d
	_restore_buses()


func _restore_buses() -> void:
	for bus: StringName in saved_buses:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_mute(index, saved_buses[bus])
	saved_buses.clear()
