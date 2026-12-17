extends "res://showcase/roof.gd"

const PauseCard := preload("res://showcase/pause_card.gd")
const Frontage := preload("res://showcase/frontage.gd")
const Street := preload("res://showcase/street.gd")
const Bar := preload("res://showcase/bar.gd")

const Gloves := preload("res://showcase/gloves.gd")
var gloves: Gloves
var errands
var neighbourhood_path := ""
var pause_card: PauseCard
var orchestra
var street_scene: Node
var _galleries := preload("res://showcase/ward_galleries.gd").new()
var bar_scene: Node
var parked_bar: Node
var bar_pose: Transform3D
var bar_eye: Transform3D
var bar_mask: int
var bar_hold: Callable
var loading_caption: Label
var loading_progress: ProgressBar
var loading_views: Array[SubViewport] = []
var last_caption := ""
var next_present := 0
var marquee_still: TextureRect
var marquee_started := 0
var marquee_bed: AudioStreamPlayer


func _create_world() -> OrisonV2RuntimeRoot:
	var venue_world := preload("res://showcase/showcase_world.gd").new()
	venue_world.programme = programme
	venue_world.name = "OrisonV2Runtime"
	return venue_world


func _marquee_status(subject: String) -> String:
	return "Roof to Harukiya    /    " + subject

func _ready() -> void:
	# A controller connected at launch speaks first (once per process).
	preload("res://showcase/input_device.gd").seed_from_joypads(Input.get_connected_joypads())
	GameBoot.settings.quality = 1
	get_viewport().msaa_3d = Viewport.MSAA_2X
	GameBoot.apply_render_profile()
	preload("res://showcase/preferences.gd").restore()
	child_entered_tree.connect(_watch_showcase_world)
	drop_requested.connect(_start_street, CONNECT_ONE_SHOT)
	arcade_requested.connect(_direct_arcade, CONNECT_ONE_SHOT)
	super()
	# Rebuild the preview's temporary full-screen message as the marquee's own
	# two-line title block. Both labels share the dark backing's local origin.
	loading.get_child(0).free()
	var still := TextureRect.new()
	var picture := Image.new()
	if picture.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://showcase/exhibits/presentation/curtain.jpg")) == OK:
		still.texture = ImageTexture.create_from_image(picture)
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	loading.add_child(still)
	still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A slow push-in on the curtain still while the city composes.
	marquee_still = still
	marquee_started = Time.get_ticks_msec()
	# A quiet city bed under the marquee. The mixer runs on its own thread,
	# so it keeps playing through the synchronous city build.
	marquee_bed = AudioStreamPlayer.new()
	var bed := preload("res://assets/audio/freesound/processed/beds/ambient_city_night.ogg").duplicate() as AudioStreamOggVorbis
	bed.loop = true
	marquee_bed.stream = bed
	marquee_bed.bus = &"RoomTone" if AudioServer.get_bus_index(&"RoomTone") >= 0 else &"Master"
	marquee_bed.volume_db = -40.0
	add_child(marquee_bed)
	marquee_bed.play()
	var lower := ColorRect.new()
	lower.color = Color("#100c18e8")
	loading.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_top = -159
	var caption := Label.new()
	caption.name = "MarqueeTitle"
	caption.text = "Please Stay on the Line"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", preload("res://assets/fonts/limelight/Limelight-Regular.ttf"))
	caption.add_theme_font_size_override("font_size", 44)
	caption.add_theme_color_override("font_color", Color("#ffced2"))
	# Explicit rectangles keep the very first presented frame independent of
	# the inherited preview message's previous text and deferred layout.
	lower.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.offset_left = 42
	caption.offset_right = -42
	caption.offset_top = 13
	caption.offset_bottom = 99
	loading_caption = Label.new()
	loading_caption.name = "MarqueeStatus"
	loading_caption.add_theme_color_override("font_color", Color("#a5e0d6"))
	loading_caption.add_theme_font_size_override("font_size", 20)
	loading_caption.text = _marquee_status("Loading the city")
	lower.add_child(loading_caption)
	loading_caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	loading_caption.offset_left = 44
	loading_caption.offset_right = -44
	loading_caption.offset_top = 96
	loading_caption.offset_bottom = 134
	loading_progress = ProgressBar.new()
	loading_progress.show_percentage = false
	loading_progress.max_value = 14
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#302433")
	var beam := StyleBoxFlat.new()
	beam.bg_color = Color("#90d7c8")
	loading_progress.add_theme_stylebox_override("background", track)
	loading_progress.add_theme_stylebox_override("fill", beam)
	lower.add_child(loading_progress)
	loading_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	loading_progress.offset_left = 44
	loading_progress.offset_right = -44
	loading_progress.offset_top = -15
	loading_progress.offset_bottom = -12

func _build() -> void:
	# Present the marquee before composition starts doing synchronous engine work.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if _closing:
			return
	# The standalone client bypasses the campaign title, which normally starts
	# streaming the skyline. The native exterior collects the requests at mount.
	var horizon := preload("res://scripts/building/orison_v2_city_horizon_warmup.gd")
	var count := horizon.request()
	print("SHOWCASE preloading skyline scenes ", count)
	await super()
	if count > 0 and not horizon.requested().is_empty():
		# An early startup refusal may never reach exterior composition.
		horizon.release()

# The release composes its city synchronously. Present the title between real
# construction events while holding offscreen 3D views, as in the native veil.
func _refresh_loading(node: Node) -> void:
	if node is SubViewport:
		loading_views.append(node as SubViewport)
	var now := Time.get_ticks_msec()
	if now < next_present or not world._loading_3d_held:
		return
	next_present = now + 950
	var marks: Array = world.startup_milestones
	var last := "" if marks.is_empty() else str(marks.back().stage)
	var subject := "Building the Orison"
	match last:
		"layout_ready": subject = "Fitting the roof (this can take a moment)"
		"showcase_roof_ready", "exterior_begin": subject = "Opening the street"
		"street_arcade_bar_and_receiving_ready": subject = "Raising the skyline"
		"city_shells_roof_equipment_transport_and_streets_ready", "city_horizon_ready": subject = "Lighting the windows"
		"exterior_complete": subject = "Calling the residents"
		"showcase_company_ready": subject = "Tuning the weather"
		"showcase_weather_ready", "startup_complete": subject = "Preparing the rooftop"
	if last != "" and subject != last_caption:
		last_caption = subject
		print("SHOWCASE MARQUEE ", marks.size(), " ", subject)
	loading_caption.text = _marquee_status(subject)
	loading_progress.value = mini(marks.size(), 10)
	# Frames arrive only between construction events, so the push is set from
	# wall time rather than tweened: 1.0 to 1.05 over the ~30 s startup.
	var push := 1.0 + .05 * smoothstep(0.0, 32.0, (now - marquee_started) / 1000.0)
	marquee_still.pivot_offset = marquee_still.size * Vector2(.5, .42)
	marquee_still.scale = Vector2.ONE * push
	marquee_bed.volume_db = lerpf(-40.0, -22.0, smoothstep(0.0, 3.0, (now - marquee_started) / 1000.0))
	var held: Array = []
	for view: SubViewport in loading_views:
		if is_instance_valid(view) and view.is_inside_tree():
			held.append([view, view.render_target_update_mode])
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	RenderingServer.force_draw(true)
	for pair: Array in held:
		if is_instance_valid(pair[0]):
			pair[0].render_target_update_mode = pair[1]

var startup_refused := false

func close_preview(exit_code := 0) -> void:
	if exit_code!=0 and not startup_refused and is_instance_valid(loading_caption) and is_instance_valid(world) and world.startup_failed:
		startup_refused=true
		ready_for_input=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		loading_caption.text="Unable to open Orison. "+str(world.startup_failure_reason)+"   ·   Esc to quit"
		loading_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		loading_caption.offset_bottom=188
		var quit:=Button.new()
		quit.text="Close"
		loading.add_child(quit)
		quit.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		quit.pressed.connect(close_preview.bind(1))
		quit.grab_focus()
		return
	await super.close_preview(exit_code)

func _input(event: InputEvent) -> void:
	if roof_active and not ready_for_input and not _closing:
		if event.is_pressed() and not event.is_echo() and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.physical_keycode==KEY_ESCAPE)):
			close_preview(1 if startup_refused else 0)
		if not startup_refused:get_viewport().set_input_as_handled()
		return
	super(event)

func _preview_ready() -> void:
	if get_tree().node_added.is_connected(_refresh_loading):
		get_tree().node_added.disconnect(_refresh_loading)
	loading_views.clear()
	if is_instance_valid(marquee_bed):
		var fade := create_tween()
		fade.tween_property(marquee_bed, "volume_db", -60.0, 2.0)
		fade.tween_callback(marquee_bed.queue_free)
	# These directors belong to the detached campaign world, which also owns
	# the cast, sky and city. Keep unrelated incident beats out of this show.
	if is_instance_valid(world.sanity):
		world.sanity.enabled = false
		world.sanity.set_process(false)
	if is_instance_valid(world.organism_incidents):
		world.organism_incidents.set("enabled", false)
		world.organism_incidents.process_mode = Node.PROCESS_MODE_DISABLED
	pause_card = PauseCard.new()
	add_child(pause_card)
	super()
	gloves = Gloves.new()
	add_child(gloves)
	gloves.setup(self)
	preload("res://showcase/ink_local.gd").clear_gateway(world)
	Frontage.new().install(world.bar_region,programme)
	orchestra=preload("res://showcase/ink_city.gd").new()
	add_child(orchestra)
	orchestra.setup(self)
	var optics=preload("res://showcase/vantry_light.gd").new()
	add_child(optics)
	optics.bind(self)
	if OS.get_environment("ORISON_PLAY_LOG")=="1" or "--play-log" in OS.get_cmdline_user_args():
		var recorder=preload("res://showcase/visit_log.gd").new()
		recorder.demo=self
		add_child(recorder)
	# Keep the marquee over the first live frames while sky buffers settle.
	# The preview has already queued its original loading layer for deletion.
	if DisplayServer.get_name() != "headless":
		var curtain := CanvasLayer.new()
		curtain.layer = 220
		add_child(curtain)
		for control in loading.get_children():
			control.reparent(curtain, false)
		ready_for_input = false
		player.set_physics_process(false)
		_venue_progress(11, "Opening the shopping arcade")
		_prepare_venue()
		_reveal_roof(curtain)

# Construct expensive cast and cabinet meshes while the marquee is up.
# Admission, visitor input and Vantry still belong to the first crossing.
var first_visit := false

func _venue_progress(step: int, caption: String) -> void:
	# This setup is synchronous. Present each completed stage before
	# the next expensive build, keeping the unfinished world under cover.
	loading_caption.text = _marquee_status(caption)
	loading_progress.value = step
	print("SHOWCASE MARQUEE ", step, " ", caption)
	var screen := get_viewport()
	var held := screen.disable_3d
	screen.disable_3d = true
	RenderingServer.force_draw(true)
	screen.disable_3d = held

func _prepare_venue() -> void:
	var since := Time.get_ticks_msec()
	_escort()
	var gallery := preload("res://showcase/gallery.gd").new()
	gallery.name = "StreetGallery"
	world.passage_region.add_child(gallery)
	if not gallery.install(world.passage_region):
		gallery.free()
		return
	_venue_progress(12, "Dressing the band")
	parked_bar = Bar.new()
	add_child(parked_bar)
	parked_bar.replay_requested.connect(_replay, CONNECT_ONE_SHOT)
	parked_bar.start(world,player,true)
	if not is_instance_valid(parked_bar.post):
		parked_bar.queue_free()
		parked_bar=null
		return
	if is_instance_valid(orchestra.horizon) and is_instance_valid(parked_bar.director):
		parked_bar.director.carillon=orchestra.horizon.lead
	bar_hold=parked_bar.post.escort.hold
	parked_bar.post.escort.hold=func():return get_tree().paused
	_venue_progress(13, "Winding the penny machines")
	var hall=parked_bar.post.prepare_arcade(true)
	if is_instance_valid(hall) and is_instance_valid(orchestra.deck):
		orchestra.hall=orchestra.install(preload("res://showcase/ink_arcade.gd"),hall)
	# Give the cast and attract screens their first frame under cover.
	if is_instance_valid(hall):
		hall.process_mode=Node.PROCESS_MODE_INHERIT
		hall.show()
	first_visit=true
	print("VENUE READY ms ",Time.get_ticks_msec()-since)

func _reveal_roof(curtain: CanvasLayer) -> void:
	loading_caption.text = _marquee_status("Raising the curtain")
	loading_progress.value = loading_progress.max_value
	for frame in 3:
		await RenderingServer.frame_post_draw
		if _closing or not is_inside_tree():
			return
	if is_instance_valid(parked_bar):
		var hall=parked_bar.post.resident_hall
		if is_instance_valid(hall):hall.park()
		parked_bar.process_mode=Node.PROCESS_MODE_DISABLED
	_limit_remote_shadows()
	curtain.queue_free()
	_setup_errands()
	ready_for_input = true
	get_tree().process_frame.connect(_prepare_street_paths)
	player.set_physics_process(true)

# Include every facade reachable inside the new mist ring. Change only the
# existing horizon collision owner's reach before it builds its native shapes.
func _watch_showcase_world(node: Node) -> void:
	if node != world:
		return
	child_entered_tree.disconnect(_watch_showcase_world)
	loading_views.assign(get_tree().root.find_children("*", "SubViewport", true, false))
	node.child_entered_tree.connect(_watch_city_shells)
	get_tree().node_added.connect(_refresh_loading)

func _watch_city_shells(node: Node) -> void:
	if node.name != &"CityShells":
		return
	world.child_entered_tree.disconnect(_watch_city_shells)
	node.child_entered_tree.connect(_limit_horizon_collision)

func _limit_horizon_collision(node: Node) -> void:
	if node.name != &"CityHorizon":
		return
	node.get_parent().child_entered_tree.disconnect(_limit_horizon_collision)
	node.set("reach_radius_m", 256.0)

# Reserve the demonstration crossing before a visitor can leave the roof.
# A tram takes 13 metres to clear the landing. Waiting until the player hits
# the road is too late for the normal pedestrian detector to stop it.
var _lamp_minute=-1
func _process(delta: float) -> void:
	super(delta)
	if not _closing and is_instance_valid(world) and (ready_for_input or is_instance_valid(street_scene)):
		_sync_street_lamps()
	if _closing or (not ready_for_input and not is_instance_valid(street_scene)) or is_instance_valid(bar_scene):
		return
	var road = world.period_traffic
	if not is_instance_valid(road): return
	var bar: Node3D = world.bar_region
	var a: Vector3 = road.to_local(bar.to_global(Vector3(Street.FRONTAGE.position.x, 0., 19.35)))
	var b: Vector3 = road.to_local(bar.to_global(Vector3(Street.FRONTAGE.end.x, 0., 19.35)))
	var bouncing: bool = is_instance_valid(street_scene) and street_scene.phase in [Street.Phase.FALL, Street.Phase.REBOUND]
	for car: Dictionary in road._live:
		var kind: Dictionary = road._kinds[car.kind]
		# Release every lane to the native driver and pedestrian model after landing.
		if not bouncing:
			_release_vehicle(car)
			continue
		if car.phase != "street": continue
		var front := float(car.p) + float(kind.extent[1])
		var edge := minf(a.x,b.x) if car.dir > 0 else -maxf(a.x,b.x)
		var gap := edge - 2.0 - front
		if gap > 30.0 or gap < -1.0: continue
		if not car.has("showcase_cruise"): car.showcase_cruise = car.cruise
		# Ease down to the boundary even on the last frame before braking.
		car.cruise = minf(car.showcase_cruise, sqrt(3.0 * maxf(0.0, gap)))
		car.speed = minf(car.speed, maxf(0.0, gap) / maxf(delta, .10))


func _release_vehicle(car: Dictionary) -> void:
	if car.has("showcase_cruise"):
		car.cruise = car.showcase_cruise
		car.erase("showcase_cruise")

func select_performance(id: String) -> void:
	var venue = bar_scene if is_instance_valid(bar_scene) else parked_bar
	if not is_instance_valid(venue): return
	if venue == parked_bar and venue.act == venue.Act.EXPLORE and venue.whole_song_heard:
		if not venue._reset_band(): return
	if venue.act != venue.Act.BEFORE_SHOW: return
	venue.choose_show(id)
	var poster := world.bar_region.find_child("StreetShowbill",true,false)
	if poster: poster.get_parent().reprint(id)
	book_show(id)

func _direct_arcade() -> void:
	# Prepare the same return route as a visitor who walked in from the street.
	_start_street()
	street_scene.phase=Street.Phase.ENTERED
	street_scene.hud.hide()
	_start_bar(true)

func _prepare_street_paths() -> void:
	if not _closing and roof_active and is_instance_valid(world):
		var city: Node = world.get_node_or_null("Midground")
		if city and not _galleries.prepare_paths(city, 1600):
			return
	get_tree().process_frame.disconnect(_prepare_street_paths)


func _start_street() -> void:
	street_scene = Street.new()
	street_scene.house.exterior.galleries = _galleries
	add_child(street_scene)
	street_scene.bar_entered.connect(_start_bar)
	street_scene.arcade_entered.connect(_start_bar.bind(true))
	street_scene.start(world, player)
	street_scene.escort = _escort()
	_setup_errands()
	move_child(errands,-1)

func _setup_errands() -> void:
	if is_instance_valid(errands): return
	errands = preload("res://showcase/errands.gd").new()
	if not neighbourhood_path.is_empty(): errands.memory.save_path = neighbourhood_path
	add_child(errands)
	errands.install(self)

## Vantry leaves the roof with the visitor and floats with them below.
func _escort() -> Node:
	if world.has_meta("showcase_escort") and is_instance_valid(world.get_meta("showcase_escort")):
		return world.get_meta("showcase_escort")
	var escort: Node = preload("res://showcase/vantry_escort.gd").new()
	escort.name = "VantryEscort"
	add_child(escort)
	escort.setup(world, player)
	world.set_meta("showcase_escort", escort)
	return escort

func _start_bar(arcade := false) -> void:
	var road = world.period_traffic
	if is_instance_valid(road):
		for car: Dictionary in road._live:
			_release_vehicle(car)
	_escort()
	if is_instance_valid(parked_bar):
		bar_scene = parked_bar
		parked_bar = null
		bar_scene.process_mode = Node.PROCESS_MODE_INHERIT
		bar_scene.post.escort.hold = bar_hold
		if first_visit:
			first_visit=false
			bar_scene.admit()
		else:
			player.global_transform = bar_pose
			player.camera.transform = bar_eye
			player.camera.cull_mask = bar_mask
			player.camera.fov = 74.
			bar_scene.post.show_floor()
	else:
		bar_scene = Bar.new()
		add_child(bar_scene)
		bar_scene.replay_requested.connect(_replay, CONNECT_ONE_SHOT)
		bar_scene.start(world, player)
		if is_instance_valid(orchestra.horizon) and is_instance_valid(bar_scene.director):
			bar_scene.director.carillon=orchestra.horizon.lead
	if is_instance_valid(street_scene) and is_instance_valid(bar_scene.post) and is_instance_valid(bar_scene.post.jukebox):
		bar_scene.post.jukebox.take_pressing(street_scene.house.exterior.calls.pressing)
	if arcade and is_instance_valid(bar_scene.post):
		bar_scene.post.visit_arcade(is_instance_valid(street_scene))
	player.reset_physics_interpolation()

# Keep a single venue and all its game state while the visitor is outside.
func return_to_street(from_bar := false) -> void:
	bar_pose = player.global_transform
	bar_eye = player.camera.transform
	bar_mask = player.camera.cull_mask
	bar_hold = bar_scene.post.escort.hold
	bar_scene.post.suspend()
	player.camera.environment = bar_scene.street_air
	parked_bar = bar_scene
	bar_scene = null
	parked_bar.process_mode = Node.PROCESS_MODE_DISABLED
	if from_bar:
		# The next visit starts just inside the leaf, facing into the room.
		bar_pose = Transform3D(Basis(Vector3.UP, world.bar_region.global_rotation.y + PI * .5), parked_bar.post.entry)
		bar_eye = Transform3D(Basis.IDENTITY, Vector3.UP * PlayerController.STANDING_EYE)
	street_scene.resume_outside(from_bar)

func _replay() -> void:
	if _closing:
		return
	_closing = true
	# The venue, exhibits and their actors still borrow the city's nodes.
	# Scene replacement retires those later children before the world, then
	# the preview's exit handler releases its detached campaign context.
	var result := get_tree().reload_current_scene()
	if result != OK:
		_closing = false
		push_error("Showcase rooftop reload failed: " + error_string(result))

## `curtain_call` adds the intermission's route to the credits (the aftershow only).
func show_pause_menu(curtain_call := Callable(), curtain_label := "Curtain call") -> void:
	if is_instance_valid(pause_card) and not _closing:
		pause_card.present(false, curtain_call, curtain_label)

func show_controls() -> void:
	pause_card.present()
	pause_card.open_controls(true)

func confirm_quit() -> void:
	if is_instance_valid(pause_card):
		pause_card.present(true)

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(errands) and errands.bag.visible: return
	super(what)
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT or roof_active or _closing:
		return
	if not is_instance_valid(pause_card) or pause_card.visible:
		return
	if is_instance_valid(bar_scene):
		if bar_scene.act == 5:
			return
		if bar_scene.act in [6, 7] and bar_scene.post._open_exhibit() != null:
			return
		bar_scene.pause_show()
		# The arcade has its own restore policy for pointer-driven machines.
		if bar_scene.post and bar_scene.post.encore != null:
			return
	else:
		show_pause_menu()
	# The OS can release pointer capture before sending focus-out. Returning
	# from this intermission must restore the street or venue's mouse look.
	if pause_card.visible and (not is_instance_valid(bar_scene) or bar_scene.act in [4, 6, 7]):
		pause_card.previous_mouse = Input.MOUSE_MODE_CAPTURED

# PreviewClock, unlike the campaign clock, can cross a season in one frame.
# Light the deep avenues during the last two hours of low sun.
func _sync_street_lamps():
	var stamp=floori(preview_clock.position_minutes)
	if stamp==_lamp_minute:return
	_lamp_minute=stamp
	var date=preview_clock.local_datetime()
	var month=int(date.month)
	var minute=preview_clock.minute_of_day()
	# The showcase can jump seasons while the campaign clock stays put.
	# Publish the same civil day to traffic, including its Sunday schedule.
	var greenery=world.get_node_or_null("CityGreenery")
	if greenery and greenery.month_override!=month:
		greenery.month_override=month
		greenery._refresh()
	var traffic=world.period_traffic
	if is_instance_valid(traffic):
		traffic.clock_override={"valid":true,"month":month,"minute_of_day":minute,
			"day":CampaignClock.DAY_NAMES[posmod(int(date.weekday)-1,7)],
			"day_of_month":date.day,"year":date.year}
		traffic._read_clock()
	for clock in get_tree().get_nodes_in_group("v2_street_lamp_clocks"):
		if clock.get_viewport() != get_viewport(): continue
		if not clock.has_meta("ward_lamps"):
			clock.set_meta("ward_lamps",true)
			clock.dusk=clock.dusk.duplicate()
			clock.dawn=clock.dawn.duplicate()
			for i in clock.dusk.size():
				clock.dusk[i]=minf(1080.,float(clock.dusk[i])-65.)
				clock.dawn[i]=float(clock.dawn[i])+56.
			clock.energy*=1.85
		clock.clock_override={"valid":true,"month":month,"minute_of_day":minute}
		clock.refresh()


# Keep near-store shadows, including through windows and on approach. Fade
# just the shadow well outside the light volume, per camera. The shadow
# policy, light switches and authored brightness continue to own the lamps.
func _limit_remote_shadows() -> void:
	var policy = preload("res://scripts/rendering/shadow_policy.gd")
	for venue in [world.bar_region, world.exterior_cell, world.get_node_or_null("VantryArcade")]:
		if not is_instance_valid(venue):
			continue
		for lamp: Light3D in venue.find_children("*", "Light3D", true, false):
			if lamp is DirectionalLight3D or lamp.distance_fade_enabled or policy.is_kept(lamp):
				continue
			if not policy.wanted(lamp) and lamp.get_parent().name != "FinaleNeon":
				continue
			var reach: float = lamp.omni_range if lamp is OmniLight3D else lamp.spot_range
			lamp.distance_fade_begin = 1000.
			lamp.distance_fade_length = 10.
			lamp.distance_fade_shadow = 24. + reach
			lamp.distance_fade_enabled = true
			lamp.set_meta("v3_remote_shadow", true)
