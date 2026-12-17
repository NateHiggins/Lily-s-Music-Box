extends Node
const Thresholds := preload("res://showcase/arcade_thresholds.gd")
## Showcase-only controller. All authored positions are relative to the Harukiya
## source frame, which follows the registered front-door threshold.
signal bar_entered
signal arcade_entered

var counter_strip := StyleBoxFlat.new()
const Shows := preload("res://showcase/programme.gd")
var songpost
var poster: Sprite3D
var gateway: Vector3
var street_mask: int

const InputDevice := preload("res://showcase/input_device.gd")

const RubberStreet := preload("res://showcase/rubber_street.gd")
const FRONTAGE := Rect2(-11.5, 13.0, 32.1, 15.32)
var subway = preload("res://showcase/ink_local.gd").new()
var house=preload("res://showcase/tenement.gd").new()
var grocery = preload("res://showcase/bodega.gd").new()
const STAIR := Rect2(4.52, 28.32, 1.15, 6.55)
const FALL_SECONDS := 1.56
const REBOUND_SECONDS := 3.94
const COMPRESSION_SECONDS := 0.38
enum Phase { IDLE, FALL, REBOUND, WALK, ENTERED }

var phase := Phase.IDLE
var player: PlayerController
var bar: Node3D
var door: DoorProp
var passage_age := -1.
var passage_walk := false
var origin: Vector3
var landing: Vector3
var fall_pitch: float
var fall_yaw: float
var elapsed := 0.0
var patch: RubberStreet
var street_yaw := 0.0
var street_pitch := 0.0
var eye_home := Vector3.ZERO
var spring := 0.0
var hud: CanvasLayer
var hint: Label
var zoom := false
var zoom_pad := -1
var grocery_found := false
var pad_hints := false
var release_sound := false
var impact: AudioStreamPlayer
var release: AudioStreamPlayer
## Vantry, borrowed from the roof once the bounce settles (patrons_vantry 06).
var escort: Node
var _walk_time := 0.0
var _facade_for := 0.0

func start(world: OrisonV2RuntimeRoot, body: PlayerController) -> void:
	player = body
	Input.joy_connection_changed.connect(_pad_changed)
	pad_hints = InputDevice.is_pad()
	impact = _foley(preload("res://assets/audio/freesound/processed/objects/book_tap.ogg"), .66, -7.)
	release = _foley(preload("res://assets/audio/freesound/processed/objects/toaster_pop.ogg"), .78, -14.)
	bar = world.bar_region
	poster = bar.find_child("StreetShowbill",true,false) as Sprite3D
	street_mask = player.camera.cull_mask
	gateway = bar.to_local(world.passage_region.to_global(Vector3(14.,0.,28.38)))
	var sign := Label3D.new()
	sign.text = "VANTRY ARCADE"
	sign.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	sign.font_size = 100
	sign.pixel_size = .00468
	sign.modulate = Color("#82ffea")
	sign.outline_size = 12
	sign.rotation.y = PI
	bar.add_child(sign)
	sign.position = gateway + Vector3(0,3.53,-.55)
	door = world.bar_region.doors["F01_BAR_RED_DOOR"]
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.camera.make_current()
	origin = player.global_position
	eye_home = player.camera.position
	var local_x := clampf(bar.to_local(origin).x, 2.6, 6.1)
	landing = bar.to_global(Vector3(local_x, -0.09, 19.35))
	var entrance := bar.to_global(Vector3(4.875, 1.60, 28.26))
	var sightline := entrance - (landing + Vector3.UP * PlayerController.STANDING_EYE)
	street_yaw = atan2(-sightline.x, -sightline.z)
	street_pitch = atan2(sightline.y, Vector2(sightline.x, sightline.z).length())
	fall_yaw = player.rotation.y
	fall_pitch = player.camera.rotation.x
	process_physics_priority = 20
	_make_hud()
	patch = RubberStreet.new()
	add_child(patch)
	patch.global_position = landing
	patch.open_carriageway()
	_light_street()
	preload("res://showcase/street_polish.gd").new().install(world, bar)
	preload("res://showcase/stair_rug_roll.gd").new().install(world, bar)
	# The gateway now opens onto a walkable passage. Its distant proxy
	# pane would otherwise cover the actual glass doors with a white glint.
	var screen := world.get_node_or_null("VantryArcade/gateway/F01_OWN_STREET_retail_passage_proxy_glassish") as GeometryInstance3D
	if screen: screen.hide()
	if not world.passage_region.has_node("StreetGallery"):
		var gallery := preload("res://showcase/gallery.gd").new()
		gallery.name = "StreetGallery"
		world.passage_region.add_child(gallery)
		if not gallery.install(world.passage_region):
			gallery.queue_free()
	grocery.install(self,world)
	house.install(self,world)
	subway.install(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	phase = Phase.FALL
	hint.text = ""

func _foley(clip: AudioStream, pitch: float, db: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = clip
	sound.pitch_scale = pitch
	sound.volume_db = db
	add_child(sound)
	return sound

func _physics_process(delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.ENTERED or not is_instance_valid(player):
		return
	elapsed += delta
	if phase == Phase.FALL:
		if is_instance_valid(escort) and not escort.rescuing:escort.chase(self)
		var t := minf(elapsed / FALL_SECONDS, 1.0)
		var point := origin.lerp(landing, smoothstep(0.0, 0.9, t))
		point.y = lerpf(origin.y, landing.y + 0.04, t * t) + 1.15 * sin(PI * t)
		player.global_position = point
		player.rotation.y = lerp_angle(fall_yaw, street_yaw, smoothstep(0.0, 0.72, t))
		player.camera.rotation.x = lerpf(fall_pitch, -0.98, smoothstep(0.0, 0.32, t)) + .30 * smoothstep(.78, 1., t)
		if is_instance_valid(escort):escort.catch_up(self)
		player.camera.fov = 76.0 + 11.0 * sin(PI * t)
		spring = 0.0
		if t >= 1.0:
			phase = Phase.REBOUND
			impact.play()
			hint.text = "THE ORISON   /   STREET LEVEL"
			elapsed = 0.0
	elif phase == Phase.REBOUND:
		_bounce(delta)
	else:
		_walk(delta)

func _bounce(_delta: float) -> void:
	# The first downward stroke is a real depression below the street datum.
	# For a beat the hands and the eye follow the bottom of the bowl. Once the
	# pavement throws the player clear, their trajectories separate.
	var dent := sin(0.5 * PI * pow(minf(elapsed / COMPRESSION_SECONDS, 1.0), .64))
	var crest := 0.0
	var feet_y := -RubberStreet.DEPTH * dent
	var oscillation := 0.0
	if elapsed > COMPRESSION_SECONDS:
		if not release_sound:
			release_sound = true
			release.play()
		var active_time := elapsed - COMPRESSION_SECONDS
		var cycle := 0.96
		var bounce_no := floori(active_time / cycle)
		var beat := fposmod(active_time, cycle) / cycle
		var strength := pow(0.25, bounce_no)
		oscillation = sin(TAU * beat) * strength
		dent = strength * (1.0 - smoothstep(0.0, 0.21, beat))
		dent += strength * 0.25 * smoothstep(0.82, 1.0, beat)
		crest = strength * sin(PI * clampf((beat - 0.16) / 0.42, 0.0, 1.0))
		var flight := clampf((beat - 0.18) / 0.64, 0.0, 1.0)
		var thrown := 4.0 * flight * (1.0 - flight) * 1.65 * strength
		feet_y = -RubberStreet.DEPTH * dent + RubberStreet.CREST * crest + thrown
	# Give maximum contact a short extra squash before recoil. The subsequent
	# smaller hops settle at their original depth.
	var squash := lerpf(1.0, .74, smoothstep(.035, .18, absf(elapsed - .345)))
	feet_y += RubberStreet.DEPTH * dent * (1.0 - squash)
	dent *= squash
	var fade := 1.0 - smoothstep(REBOUND_SECONDS - 0.34, REBOUND_SECONDS, elapsed)
	patch.drive(dent * fade, crest * fade)
	player.global_position = landing + Vector3.UP * (0.04 + feet_y * fade)
	# The body stretches into the depression while the head leans back:
	# keep the lip, the sloping paint and the gloves together in frame.
	# Leave clearance to a wide bus already passing in the west lane.
	player.camera.position = eye_home + Vector3(0.0, 0.93, .62) * dent * fade
	player.camera.fov = 76.0 + 8.0 * dent * fade
	player.camera.rotation.x = lerpf(-0.66, street_pitch, smoothstep(0.7, 2.3, elapsed))
	player.camera.rotation.z = oscillation * 0.042
	# Two hopeful tugs barely move the visitor. The final rise is the player's.
	var seated=smoothstep(1.,1.86,elapsed)*(1.-smoothstep(3.02,3.84,elapsed))
	var pull=sin(PI*clampf((elapsed-2.08)/.48,0.,1.))+.63*sin(PI*clampf((elapsed-2.59)/.43,0.,1.))
	player.camera.position.y+=-.69*seated+.036*pull
	player.camera.rotation.x+=.11*seated
	if is_instance_valid(escort):escort.catch_up(self)
	spring = oscillation
	if elapsed < REBOUND_SECONDS:
		return
	player.camera.rotation.z = 0.0
	player.camera.position = eye_home
	player.global_position = landing + Vector3.UP * 0.18
	player.reset_physics_interpolation()
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	patch.restore_carriageway()
	phase = Phase.WALK
	hint.text = "Arcade   •   Blue-green arch      Bar   •   Red lantern"

func _walk(delta: float) -> void:
	if subway.update(delta):return
	if house.update(delta):return
	_retry_level_step(delta)
	var local := bar.to_local(player.global_position)
	# The native shells remain walkable while their fixtures are parked.
	# Switch on physical entry, even while strafing or following an errand.
	var gallery_feet: Vector3 = get_parent().world.passage_region.to_local(player.global_position)
	if Thresholds.admits(gallery_feet):
		_enter(true, true)
		return
	# Let the player see through a doorway before they step across it.
	# The parked venue remains asleep, with no UI or live controls.
	var venue = get_parent().parked_bar
	if is_instance_valid(venue) and is_instance_valid(venue.post.resident_hall):
		var hall: Node3D = venue.post.resident_hall
		var approaching := Thresholds.nearby(gallery_feet)
		if hall.visible != approaching:
			hall.visible = approaching
	# At the narrow iron jamb a shallow approach can catch the front
	# edge of the rail. Slide inward only while walking into the opening.
	if local.z>27.75 and local.z<28.54 and absf(local.x-STAIR.get_center().x)<.52:
		var approach := bar.global_basis.inverse()*-player.global_basis.z
		var offset := STAIR.get_center().x-local.x
		if approach.z>.8 and approach.x*offset>=-.015 and Input.is_action_pressed("move_forward") and absf(offset)>.16:
			var correction := move_toward(local.x,STAIR.get_center().x,delta*.94)-local.x
			player.move_and_collide(bar.global_basis.x*correction)
			local = bar.to_local(player.global_position)
	var shopping: bool = grocery.approach(local)
	if shopping: grocery_found = true
	grocery.advance(delta)
	if grocery.mode!=grocery.Mode.ROAM:
		hint.text = grocery.prompt()
		return
	_update_stair_cover(local)
	if not shopping: _accompany(delta, local)
	var before := local
	if local.z > STAIR.position.y and local.z < 35.4 and local.x >= STAIR.position.x - 0.10 and local.x <= STAIR.end.x + 0.10:
		local.x = clampf(local.x, STAIR.position.x, STAIR.end.x)
		local.z = minf(local.z, STAIR.end.y)
	else:
		local = grocery.confine(local)
	if local.y < -32.:
		house.enter(true)
		return
	if local != before:
		player.global_position = bar.to_global(local)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look_rate(Input.get_vector("look_left","look_right","look_up","look_down"), delta * preload("res://showcase/preferences.gd").gain())
	var focus_till: bool = shopping and grocery.action=="counter" and grocery.watching.dot((grocery.till.position-grocery.eye).normalized())>.94
	player.camera.fov = lerpf(player.camera.fov, 35.0 if zoom else (68. if focus_till else 76.), 1.0 - exp(-8.0 * delta))
	pad_hints = InputDevice.is_pad()
	var near := _near_leaf()
	if passage_age>=0.:
		if not near or Input.is_action_pressed("move_back"):
			passage_age=-1.
		else:
			passage_age+=delta
			# Early turns leave the visitor on the last tread facing the jamb.
			# Finish the lateral step under collision before handing off.
			if passage_walk:
				var middle := door.to_global(Vector3(door.width*.5,0.,0.))
				var along := bar.global_basis.z
				var advance := along.dot(middle-player.global_position)
				player.move_and_collide(along*clampf(advance,-delta*2.65,delta*2.65))
			if door.is_ready_for_passage():
				_enter(passage_walk)
			elif passage_age>1.5:
				passage_age=-1.
			return
	var outward := player.global_basis.z.dot(bar.global_basis.z) > .55
	var calls=house.exterior.calls
	if not house.exterior.railway.hint.is_empty():
		hint.text=house.exterior.railway.hint
	elif calls.guide.freight_stop and not shopping:
		var stop = calls.guide.freight_stop
		if calls.nearby == stop:
			hint.text = InputDevice.pick("E / click","A") + "   Enter " + stop.title
		else:
			hint.text = stop.title + "   •   " + calls.guide.direction()
	elif calls.nearby:
		var offer := "Job pays 2¢"
		if calls.paid.has(calls.nearby.key):
			offer = "Encore" if calls.nearby.kind == 10 else "Play again   •   No pay"
		if calls.nearby.venue >= 0:
			offer = "Free"
		if calls.nearby == calls.letter_to:
			offer = "Deliver a note   1¢"
		hint.text = InputDevice.pick("E / click","A")+"   Enter "+calls.nearby.title+"   •   "+offer
		if calls.nearby.address=="H84":
			hint.text+="   /   ♫  High Heels on Polished Oak"
		elif calls.Annex.HOUSES.has(calls.nearby.address):
			hint.text+="   /   ♫  "+calls.Annex.NAMES[calls.Annex.HOUSES[calls.nearby.address]]
		elif calls.nearby.lot < 0 and not calls.letter_to:
			hint.text+="   /   "+calls.Room.ROOMS[3+calls.nearby.kind%3]
		elif not calls.letter_to:
			hint.text+="   /   "+calls.guide_offer()
	elif house.exterior.blocks.tip_ready() and not shopping:
		hint.text = InputDevice.pick("E / click","A")+"   "+house.exterior.blocks.tip_text(calls)
	elif not shopping and not calls.letter_to and calls.guide.band<0 and not house.exterior.galleries.piano.notice.is_empty():
		hint.text = house.exterior.galleries.piano.notice
	elif not calls.letter_to and calls.guide.band<0 and not calls.trail.is_empty() and player.global_position.distance_to(house.gate)>30. and not shopping:
		hint.text=calls.trail+"    /    "+_home_bearing(local)
	elif house.door:
		hint.text = InputDevice.pick("E / click","A")+"   Go to the Orison night desk"
	elif shopping or grocery.close_by:
		hint.text = grocery.prompt()
	elif _reading_bill():
		var id := str(poster.get_meta("performance"))
		var first: bool = get_parent().booked_show == ""
		var action := "Set show date" if first else "Next show"
		var controls := InputDevice.pick("E / click   " + action + "    •    Wheel / ← →   Pick a show",
			"A   " + action + "    •    D-pad ← →   Pick a show")
		hint.text = Shows.billing(id)+"\n"+controls
	elif outward and local.z >= 27.8 and local.x >= STAIR.position.x and local.x <= STAIR.end.x:
		hint.text = "Up the steps   •   Turn right for Vantry Arcade"
	elif _near_arcade():
		hint.text = "VANTRY ARCADE    •    Walk in or press " + InputDevice.pick("E", "A")
	elif near:
		hint.text = "HARUKIYA   /   Walk in or press %s" % ("A" if pad_hints else "E or click")
		var forward := -player.global_basis.z
		var toward := door.global_position - player.global_position
		if Input.is_action_pressed("move_forward") and forward.dot(toward.normalized()) > .6 and forward.dot(-bar.global_basis.x) > .5:
			_request_entry(true)
	elif local.z >= 27.8 and local.z<35.4 and absf(local.x-5.1)<2.1:
		hint.text = "Harukiya   •   Go down the steps. Turn right at the red door."
	else:
		hint.text = calls.guide_hint() if calls.guide.band>=0 else (calls.post_hint() if calls.letter_to else _landmark(local))
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		hint.text = InputDevice.pick("Click   Play   •   Esc   Menu", "A   Play   •   Start   Menu")

func _reading_bill() -> bool:
	if not is_instance_valid(poster) or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return false
	var venue = get_parent().parked_bar
	if not is_instance_valid(venue): return false
	if venue.act != venue.Act.BEFORE_SHOW and not (venue.act == venue.Act.EXPLORE and venue.whole_song_heard): return false
	var eye := poster.to_local(player.camera.global_position)
	var gaze := poster.global_basis.inverse() * -player.camera.global_basis.z
	if eye.z<=0. or eye.length()>5.5 or gaze.z>=-.25: return false
	var hit := eye-gaze*(eye.z/gaze.z)
	return absf(hit.x)<poster.texture.get_width()*poster.pixel_size*.5+.13 and absf(hit.y)<1.08

func _bill_press(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo() or not _reading_bill(): return false
	var key: int = event.physical_keycode if event is InputEventKey else 0
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var mouse: int = event.button_index if event is InputEventMouseButton else -1
	var step := 1
	if key==KEY_LEFT or pad==JOY_BUTTON_DPAD_LEFT or mouse==MOUSE_BUTTON_WHEEL_UP:
		step = -1
	elif key==KEY_E or event.is_action_pressed("interact") or InputDevice.is_use(event) or mouse==MOUSE_BUTTON_LEFT:
		if get_parent().booked_show=="": step = 0
	elif key!=KEY_RIGHT and pad!=JOY_BUTTON_DPAD_RIGHT and mouse!=MOUSE_BUTTON_WHEEL_DOWN:
		return false
	var index := Shows.ORDER.find(poster.get_meta("performance"))
	get_parent().select_performance(Shows.ORDER[posmod(index+step,Shows.ORDER.size())])
	return true

func _home_bearing(local: Vector3) -> String:
	var look := bar.global_basis.inverse() * -player.global_basis.z
	var facing := Vector2(look.x,look.z).normalized()
	var home := bar.to_local(house.gate)
	var offset := Vector2(home.x-local.x,home.z-local.z)
	var alignment := facing.dot(offset.normalized())
	var arrow := "Left" if facing.cross(offset)<0. else "Right"
	if alignment>.82: arrow="Ahead"
	elif alignment<-.82: arrow="Behind"
	return "THE ORISON    •    "+arrow+"   "+str(roundi(offset.length()))+" m"

func _landmark(local: Vector3) -> String:
	var look := bar.global_basis.inverse() * -player.global_basis.z
	var facing := Vector2(look.x, look.z).normalized()
	var origin_2d := Vector2(local.x, local.z)
	var best := .80
	var clue := "Left stick   Walk   •   Right stick   Look" if pad_hints else "WASD   Walk"
	var home=bar.to_local(house.gate)
	if origin_2d.distance_to(Vector2(home.x,home.z))>30.:
		return _home_bearing(local)
	var kiosk: Vector3 = subway.entrance.to_local(player.global_position)
	if kiosk.z>.45 and kiosk.z<12. and absf(kiosk.x)<6.:
		var to_stairs := player.global_position.direction_to(subway.entrance.global_position)
		if -player.global_basis.z.dot(to_stairs)>.94:
			return "Toon Town Subway   •   Go down to watch the trains"
	var places := [Vector2(home.x,home.z),Vector2(gateway.x, gateway.z), Vector2(STAIR.get_center().x, STAIR.position.y),
		Vector2(grocery.front.x, grocery.front.z)]
	var signs := ["The Orison   •   Night desk and residents","Vantry Arcade   ·   Through the arch", "Harukiya   ·   Down the red lantern steps",
		"Half Baked Grocery   ·   Look for the green OPEN sign" if origin_2d.distance_to(places[3])>6. else "Half Baked Grocery   ·   Through the glass doors"]
	for i in places.size():
		var alignment := facing.dot(origin_2d.direction_to(places[i]))
		if alignment > best:
			best = alignment
			clue = signs[i]
	# The first errand already supplies a live bearing. Show the storefront
	# landmark here instead of sending the player into a different building.
	if not grocery_found and not zoom and local.distance_to(bar.to_local(landing)) < 4.5:
		var session = get_parent().get("table")
		if session and session.connected and session.state.chapter == 0:
			return "Half Baked   •   Look for the green OPEN sign"
	if clue not in signs.slice(1) and not house.has_visited and not zoom and local.distance_to(bar.to_local(landing))<4.5 and _walk_time<13.:
		var bearing=origin_2d.direction_to(places[0])
		var direction="straight ahead" if facing.dot(bearing)>.78 else ("behind you" if facing.dot(bearing)<-.78 else ("to your left" if facing.cross(bearing)<0. else "to your right"))
		return "Help Mina Vale in 2A   •   Orison door "+direction
	# A first visitor faces the bar on landing. Give the off-axis shop a bearing.
	if not grocery_found and not zoom and local.distance_to(bar.to_local(landing)) < 3.5 and clue != signs[3]:
		var toward := origin_2d.direction_to(places[3])
		var turn := "left" if facing.cross(toward) < 0. else "right"
		return clue + "    •    Turn " + turn + " for Half Baked’s green OPEN sign"
	return clue + ("    •    Hold RT   Zoom" if pad_hints else "    •    Hold right mouse   Zoom")

# Layer 19 carries camera-relative precipitation. Keep the outside
# world visible through the stair mouth while sheltering the visitor.
func _update_stair_cover(local: Vector3) -> void:
	var inside := local.z > STAIR.position.y and local.z<35.4 and absf(local.x - STAIR.get_center().x) < .68
	var show_rain: bool = not inside and not grocery.inside and (street_mask & (1 << 18)) != 0
	if player.camera.get_cull_mask_value(19) != show_rain:
		player.camera.set_cull_mask_value(19, show_rain)

func _accompany(delta: float, local: Vector3) -> void:
	if not is_instance_valid(escort):
		return
	_walk_time += delta
	if _walk_time < 1.5:
		return
	if not escort.present:
		escort.hold = func() -> bool: return get_tree().paused or (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not InputDevice.is_pad())
		escort.arrive()
		return
	escort.narrow = STAIR.has_point(Vector2(local.x,local.z))
	escort.comment("vantry_land", "amused")
	if Input.is_action_just_pressed("jump") and player.velocity.y > 0.5:
		var from_landing := player.global_position - landing
		if Vector2(from_landing.x, from_landing.z).length() < RubberStreet.RADIUS:
			escort.comment("vantry_bounce2", "concerned")
	# Rain on the open pavement, after a while out in it (not on the stair).
	var weather: Variant = get_parent().get("manager")
	if weather != null and not escort.narrow and _walk_time > 9.0:
		var wet := float((weather.get("current") as Dictionary).get("precipitation_intensity", 0.0))
		if wet > .15:
			escort.comment("vantry_rain", "concerned")
	if _near_leaf():
		escort.comment("vantry_red_door", "amused")
		return
	if escort.narrow and local.y < -0.9:
		escort.comment("vantry_enter_bar", "curious")
		return
	# Studying the Harukiya front from the pavement.
	var toward := door.global_position + Vector3.UP * 2.2 - player.camera.global_position
	if toward.length() > 3.5 and (-player.camera.global_basis.z).dot(toward.normalized()) > .93:
		_facade_for += delta
		if _facade_for >= .5:
			escort.comment("vantry_facade", "curious")
	else:
		_facade_for = 0.0

func _pad_changed(device: int, connected: bool) -> void:
	if connected: return
	if device == zoom_pad:
		zoom = false
		zoom_pad = -1
	if Input.get_connected_joypads().is_empty() and InputDevice.is_pad():
		GameBoot.input_context.set("family", InputDevice.KBM)

func _input(event: InputEvent) -> void:
	if get_tree().paused or phase != Phase.WALK:
		return
	InputDevice.observe(event)
	pad_hints = InputDevice.is_pad()
	if songpost and songpost.use(event):
		get_viewport().set_input_as_handled()
		return
	if subway.check_pass(event) or house.handle(event):
		get_viewport().set_input_as_handled()
		return
	if house.exterior.calls.room and not InputDevice.is_escape(event) and not InputDevice.is_pause(event):
		if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			player.apply_look(event.screen_relative*preload("res://showcase/preferences.gd").gain())
		elif event is InputEventMouseButton and event.pressed:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		return
	if house.active and event.is_pressed() and not event.is_echo():
		get_parent().gloves.try_touch(event)
	if not house.active and _bill_press(event):
		get_viewport().set_input_as_handled()
		return
	if not house.active and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and grocery.handle(event):
		if grocery.mode != grocery.Mode.ROAM:
			zoom = false
			zoom_pad = -1
		get_viewport().set_input_as_handled()
		return
	# Start or Esc pauses. B is "back" and there is nothing to back out of here.
	if InputDevice.is_escape(event) or InputDevice.is_pause(event):
		zoom = false
		get_viewport().set_input_as_handled()
		get_parent().show_pause_menu()
		return
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if InputDevice.is_pad_back(event):
			get_viewport().set_input_as_handled()
		elif InputDevice.is_use(event) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		elif (InputDevice.is_use(event) or event.is_action_pressed("interact")) and _at_entrance():
			_request_entry()
			get_viewport().set_input_as_handled()
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
			if event.axis_value > .35:
				zoom_pad = event.device
				zoom = true
			elif zoom_pad == event.device and event.axis_value < .23:
				zoom_pad = -1
				zoom = false
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look(event.screen_relative * preload("res://showcase/preferences.gd").gain())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if (event.physical_keycode == KEY_E or event.is_action_pressed("interact")) and _at_entrance():
			_request_entry()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			zoom_pad = -1
			zoom = event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif _at_entrance():
				_request_entry()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		zoom = false
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not get_tree().paused and phase == Phase.WALK:
		get_parent().call_deferred("show_pause_menu")

func _near_arcade() -> bool:
	var local := bar.to_local(player.global_position)
	return absf(local.x - gateway.x) < 2.52 and absf(local.z - gateway.z) < 2.25 and absf(local.y - gateway.y) < 1.4

func _at_entrance() -> bool:
	return _near_arcade() or _near_leaf()

func resume_outside(from_bar: bool) -> void:
	var landing_point := gateway + Vector3(0,.2,-2.65)
	if from_bar:
		landing_point = bar.to_local(bar.destination.get_node("Navigation/entry_descent_foot").global_position)
		landing_point.x = STAIR.get_center().x
		landing_point.y += .08
	player.global_position = bar.to_global(landing_point)
	player.global_rotation = Vector3(0, bar.global_rotation.y + (0. if from_bar else .65), 0)
	player.camera.transform = Transform3D(Basis.IDENTITY,eye_home)
	player.camera.cull_mask = street_mask
	_update_stair_cover(landing_point)
	player.camera.fov = 76.
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	zoom = false
	phase = Phase.WALK
	hud.show()
	if is_instance_valid(escort):
		escort.narrow = false
		escort.hold = func() -> bool: return get_tree().paused
		escort.reappear()

func _near_leaf() -> bool:
	return player.global_position.distance_to(door.global_position) < 1.55 and bar.to_local(player.global_position).y < -1.9

# Leave the first half-second of the swing on the street camera. Backing
# away cancels the crossing, and an already open door needs no extra wait.
func _request_entry(walk := false) -> void:
	if passage_age>=0.: return
	if _near_arcade() or door.is_ready_for_passage():
		_enter(walk)
		return
	if not door.request_passage(player): return
	passage_walk=walk
	passage_age=0.

func _enter(on_foot := false, through_arcade := false) -> void:
	if phase != Phase.WALK:
		return
	# Scene setup also records a return point in the bar. A walker keeps
	# their actual street transform after that synchronous handoff.
	passage_age=-1.
	var feet := player.global_transform
	var gaze := player.camera.transform
	var momentum := player.velocity
	phase = Phase.ENTERED
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.camera.fov = 68.0
	var arcade := through_arcade or _near_arcade()
	if not arcade: door.request_passage(player)
	hud.hide()
	if is_instance_valid(escort):
		escort.withdraw()
	if arcade: arcade_entered.emit()
	else: bar_entered.emit()
	if on_foot and not arcade:
		# The stair and venue have separate walking bounds. Land just
		# beyond the jamb, maintaining the look and heading of the step.
		var sill: Node3D=bar.destination.get_node("Navigation/entry_threshold")
		feet.origin=sill.global_position-bar.global_basis.x*.48+Vector3.UP*.04
		player.global_transform=feet
		player.camera.transform=gaze
		player.velocity=momentum.slide(Vector3.UP)
		player.reset_physics_interpolation()
	elif arcade and on_foot:
		player.global_transform = feet
		player.camera.transform = gaze
		player.camera.fov = 76.
		player.velocity = momentum
		player.reset_physics_interpolation()

func _light_street() -> void:
	# An oblique ambient bounce along the front pavement ties the warm stair
	# and the cold road together while leaving roof weather and skyline alone.
	_light_pool("FrontageWash", bar.to_global(Vector3(2.0, 5.6, 22.2)),
			bar.to_global(Vector3(4.875, 1.6, 28.45)), Color(0.53, 0.68, 0.87), 7.0, 20.0, 64.0)
	# Local practical spill, confined to the carriageway and stair. The sky,
	# weather owner, exposure and the distant city all keep their chosen look.
	_lamp_bounce("MarqueeSpill", landing + Vector3(-3.5, 2.25, 1.8), Color(.28, .90, 1.), 4.8)
	_lamp_bounce("StreetLampRake", landing + Vector3(3.4, 3.1, -2.4), Color(1., .61, .30), 3.4)
	_sidewalk_joints()
	_lamp_bounce("ArcadeAmber", bar.to_global(gateway + Vector3(0, 2.62, 2.4)), Color(1., .57, .28), 4.2)
	_light_pool("HarukiyaStairSpill", bar.to_global(Vector3(5.8, 3.6, 31.9)),
			bar.to_global(Vector3(5.1, -0.4, 27.4)), Color(1.0, 0.43, 0.27), 4.0, 14.0, 57.0)

func _lamp_bounce(id: String, at: Vector3, tint: Color, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = id
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = 11.
	lamp.omni_attenuation = 1.6
	lamp.light_specular = .52
	add_child(lamp)
	lamp.global_position = at

func _sidewalk_joints() -> void:
	# Seat the joints on the existing flat sidewalk at its measured grade.
	# Only mortar and lightly chipped stone edges contribute fragments.
	var at := bar.to_global(Vector3(4.4, .36, 26.1))
	var contact := bar.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * .65))
	if contact.is_empty():
		return
	var imprint := MeshInstance3D.new()
	imprint.name = "SidewalkSlabJoints"
	var surface := PlaneMesh.new()
	surface.size = Vector2(27., 4.0)
	imprint.mesh = surface
	imprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var joints := ShaderMaterial.new()
	joints.shader = preload("res://showcase/road_markings.gdshader")
	joints.set_shader_parameter("pavement_joints", true)
	imprint.material_override = joints
	add_child(imprint)
	imprint.global_basis = bar.global_basis
	imprint.global_position = Vector3(contact.position) + Vector3.UP * .007

func _light_pool(id: String, at: Vector3, target: Vector3, tint: Color, energy: float, reach: float, angle: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.name = id
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.spot_attenuation = 0.65
	lamp.spot_angle_attenuation = 0.9
	lamp.spot_angle = angle
	lamp.spot_range = reach
	lamp.shadow_enabled = false
	add_child(lamp)
	lamp.global_position = at
	lamp.look_at(target, Vector3.UP)

func _make_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 182
	add_child(hud)
	var margin := MarginContainer.new()
	hud.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_left = 16
	margin.offset_right = -16
	margin.offset_top = -82
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_constant_override("outline_size", 5)
	counter_strip.bg_color = Color("100f19cb")
	counter_strip.set_corner_radius_all(6)
	counter_strip.content_margin_top = 4.
	counter_strip.content_margin_bottom = 4.
	hint.add_theme_font_size_override("font_size",26)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.size_flags_horizontal=Control.SIZE_FILL
	counter_strip.content_margin_left=17
	counter_strip.content_margin_right=17
	hint.add_theme_stylebox_override("normal",counter_strip)
	margin.add_child(hint)
	preload("res://showcase/world_prompt.gd").mount(hint)


# At the join between the landing slab and the rest of 41st, the
# character can exhaust every slide on repeated, straight-up contacts.
# Retry just the untravelled step with a little floor clearance. Sweep
# the capsule clear of the snag and let normal floor snapping settle it.
func _retry_level_step(delta: float) -> void:
	if not player.is_on_floor() or player.get_slide_collision_count() < player.max_slides:
		return
	var motion := player.velocity.slide(Vector3.UP)*delta
	if motion.length_squared()<.000001 or player.get_position_delta().length_squared()>.000001:
		return
	for i in player.get_slide_collision_count():
		if player.get_slide_collision(i).get_normal().y < .999:
			return
	var lift := Vector3.UP*.06
	var start := player.global_transform
	var raised := start.translated(lift)
	# The same floor contact can also reject an upward sweep at time
	# zero. Verify the raised capsule is clear, including initial overlaps.
	var overhead := KinematicCollision3D.new()
	if player.test_move(start,lift,overhead) and overhead.get_normal().y < .999:
		return
	if player.test_move(raised,motion,null,.001,true):
		return
	# A downward capsule cast can miss the same seam. Check the road
	# directly beneath the foot and let the next physics tick settle it.
	var foot := raised.origin + motion
	var ray := PhysicsRayQueryParameters3D.create(
		foot, foot - lift * 2., player.collision_mask, [player.get_rid()]
	)
	var ground := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y < .99 or absf(ground.position.y-start.origin.y)>.025:
		return
	player.global_position = foot
