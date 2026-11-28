extends Node
## "Pull Up a Chair" teaser: one continuous camera move through the Harukiya in
## the comic world (Lily 2026-11-28). Film staging only. It seats the audience
## through their own bar routes, borrows the stage cast through the installed
## show session and seeks it by film time, poses the existing tardigrade
## specimen, plants a few guide bells and steers one waking cell. Nothing here
## changes how Adela, Lily or Stacy behave in the game; the aura, the comic
## look and the lamp-only shadows are the installed presentation's own.
##
## Fixed time: run with --fixed-fps 24. Each film frame is read back from the
## viewport after it is drawn and saved as a PNG. The song is laid under the
## frames in the edit from the same file, so song time == film time.
##
##   TEASER_OUT      directory for frame_%05d.png and teaser_take.json (required)
##   TEASER_FRAMES   frames to run (default the whole move)
##   TEASER_EVERY    save every Nth frame (default 1; a proof uses 24)
##   TEASER_FIRST    first frame to save (frames before it run unsaved)
##   TEASER_PROBE    review close-ups instead of the cut, comma-separated:
##                   brushes, brushes_side, trio, adela, lily, house (one image each per saved frame)

const Runtime := preload("res://scenes/building/orison_v2_runtime.tscn")
const Session := preload("res://scripts/characters/harukiya_show_session.gd")
const Audience := preload("res://scripts/characters/harukiya_show_audience.gd")
const Places := preload("res://scripts/building/orison_v2_bar_resident_places.gd")
const Bell := preload("res://scripts/dream/critters/guide_bell.gd")
const Policy := preload("res://scripts/rendering/shadow_policy.gd")
const FPS := 24
const LENGTH_S := 44.0
const SIZE := Vector2i(1920, 1080)
const SETTLE_FRAMES := 96

## Camera path in the Harukiya's Blender frame (x, y, z) with its aim, seconds
## of film time. Catmull-Rom through the points, eased in time between them.
const CAMERA := [
	{"t": 0.0, "at": [-6.70, -32.55, -1.75], "aim": [-7.25, -34.40, -2.78], "fov": 42.0},
	{"t": 5.0, "at": [-6.80, -32.85, -1.85], "aim": [-7.15, -34.35, -2.78], "fov": 40.0},
	{"t": 9.5, "at": [-6.90, -33.15, -1.95], "aim": [-7.05, -34.20, -2.78], "fov": 38.0},
	{"t": 12.5, "at": [-5.95, -33.85, -2.05], "aim": [-3.60, -35.40, -1.90], "fov": 48.0},
	{"t": 16.0, "at": [-4.15, -33.85, -1.55], "aim": [-2.64, -36.89, -1.45], "fov": 46.0},
	{"t": 21.5, "at": [-3.75, -32.05, -1.20], "aim": [-2.00, -35.20, -1.70], "fov": 46.0},
	{"t": 24.5, "at": [-3.70, -32.15, -1.15], "aim": [1.00, -32.70, -1.70], "fov": 52.0},
	{"t": 28.5, "at": [-3.55, -33.00, -1.00], "aim": [-2.60, -36.70, -1.85], "fov": 44.0},
	{"t": 34.0, "at": [-1.95, -33.55, -0.75], "aim": [-2.50, -36.70, -1.95], "fov": 44.0},
	{"t": 36.5, "at": [-1.95, -33.75, 0.30], "aim": [-2.48, -36.70, -2.05], "fov": 42.0},
	{"t": 44.0, "at": [-1.95, -34.15, 0.70], "aim": [-2.50, -36.70, -2.05], "fov": 40.0},
]
## The lamp pool over the bells (Blender frame).
const LAMP_AT := [-6.55, -33.40, -1.55]
const LAMP_AIM := [-7.05, -34.20, -2.80]
## A small crop of bells on the floor south of the pool table.
const BELLS := [[-7.05, -33.85], [-6.80, -34.20], [-7.35, -34.15], [-7.20, -33.55], [-6.70, -33.80]]
## The tardigrade's run: enters, weaves the bells, stalks, pounces, feeds.
const TARDI := [
	{"t": 0.0, "at": [-8.30, -34.55]}, {"t": 3.0, "at": [-7.60, -34.62]},
	{"t": 5.0, "at": [-7.25, -34.55]}, {"t": 6.5, "at": [-7.08, -34.42]},
	{"t": 7.6, "at": [-7.06, -34.36]}, {"t": 8.1, "at": [-7.05, -34.22]},
	{"t": 13.0, "at": [-7.05, -34.20]}]
const POUNCE_S := 7.9
## The waking cell on the stage floor: rises by the drums, crawls to her feet.
const CELL_UP_S := 20.0
const CELL_FROM := [-0.95, -36.10]
const CELL_TO := [-2.35, -36.45]
const CELL_ARRIVE_S := 43.0
const AUDIENCE_TIMEOUT_S := 90.0
## The music video continues past the teaser's move (Lily 2026-11-28): the
## player arrives and watches, pulls up a chair with the rubber-hose arm, and
## the picture cuts out to the city. Picture runs to VIDEO_S; the edit lays the
## cards over the rest of the song.
const TEASER_S := 44.0
const VIDEO_S := 174.0
## Shots after the teaser move. "frame" is "bar" (Harukiya Blender frame) or
## "world"; a point may instead be {"actor": id, "off": [x, y, z]} in world
## axes from that performer's feet. "pov" shots look through the player's eye.
const SHOTS := [
	{"t": 44.0, "frame": "world", "kind": "roof", "keys": [
		{"t": 44.0, "at": [11.0, 21.4, -17.6], "bearing": 262.0, "pitch": -0.02, "fov": 50.0},
		{"t": 47.9, "at": [11.0, 21.4, -17.6], "bearing": 276.0, "pitch": -0.01, "fov": 50.0}]},
	{"t": 47.9, "frame": "world", "keys": [
		{"t": 47.9, "at": {"actor": "lily", "off": [1.30, 1.40, -2.40]}, "aim": {"actor": "lily", "off": [0.0, 1.30, 0.0]}, "fov": 30.0},
		{"t": 50.4, "at": {"actor": "lily", "off": [1.10, 1.40, -2.20]}, "aim": {"actor": "lily", "off": [0.0, 1.32, 0.0]}, "fov": 28.0}]},
	{"t": 50.4, "frame": "world", "kind": "el", "el_start": 11.0, "keys": [
		{"t": 50.4, "at": [110.0, 1.41, 11.0], "aim": [140.0, 18.0, 34.0], "fov": 56.0},
		{"t": 54.0, "at": [110.5, 1.41, 11.5], "aim": [140.5, 17.5, 34.5], "fov": 56.0}]},
	{"t": 54.0, "frame": "world", "kind": "tram", "tram_x": 4.8, "tram_at": 56.6, "keys": [
		{"t": 54.0, "at": [0.6, 1.7, 3.0], "aim": [4.9, 1.0, 18.6], "fov": 46.0},
		{"t": 58.2, "at": [2.2, 1.7, 3.2], "aim": [4.9, 0.6, 18.6], "fov": 44.0}]},
	{"t": 58.2, "frame": "world", "keys": [
		{"t": 58.2, "at": [4.6, 1.75, 14.9], "aim": {"player": [0.0, 1.0, 0.0]}, "fov": 50.0},
		{"t": 61.0, "at": [4.8, 2.0, 17.8], "aim": {"player": [0.0, 0.9, 0.0]}, "fov": 52.0},
		{"t": 63.6, "at": [4.8, 0.6, 20.6], "aim": {"player": [0.0, 0.9, 0.0]}, "fov": 56.0},
		{"t": 66.0, "at": [4.2, -1.1, 23.2], "aim": {"player": [0.0, 1.0, 0.0]}, "fov": 56.0}]},
	{"t": 66.0, "frame": "bar", "keys": [
		{"t": 66.0, "at": [1.70, -33.35, -1.45], "aim": [0.10, -31.55, -1.75], "fov": 42.0},
		{"t": 72.0, "at": [1.45, -33.20, -1.40], "aim": [0.10, -31.55, -1.70], "fov": 38.0}]},
	{"t": 72.0, "frame": "bar", "keys": [
		{"t": 72.0, "at": [0.55, -30.95, -1.15], "aim": [-2.77, -36.84, -1.30], "fov": 46.0},
		{"t": 80.5, "at": [0.35, -31.05, -1.25], "aim": [-2.77, -36.84, -1.30], "fov": 40.0}]},
	{"t": 80.5, "kind": "pov"},
	{"t": 100.0, "frame": "world", "keys": [
		{"t": 100.0, "at": {"actor": "stacy", "off": [-0.95, 1.30, -1.45]}, "aim": {"actor": "stacy", "off": [0.0, 1.00, 0.0]}, "fov": 40.0},
		{"t": 106.0, "at": {"actor": "stacy", "off": [-0.75, 1.20, -1.25]}, "aim": {"actor": "stacy", "off": [0.0, 0.95, 0.0]}, "fov": 38.0}]},
	{"t": 106.0, "frame": "world", "keys": [
		{"t": 106.0, "at": {"actor": "adela_voss", "off": [0.45, 1.30, -1.75]}, "aim": {"actor": "adela_voss", "off": [0.0, 1.15, 0.0]}, "fov": 34.0},
		{"t": 111.7, "at": {"actor": "adela_voss", "off": [0.30, 1.25, -1.45]}, "aim": {"actor": "adela_voss", "off": [0.0, 1.15, 0.0]}, "fov": 32.0}]},
	{"t": 111.7, "frame": "world", "keys": [
		{"t": 111.7, "at": {"actor": "lily", "off": [-0.90, 1.30, -2.30]}, "aim": {"actor": "lily", "off": [0.0, 1.20, 0.0]}, "fov": 32.0},
		{"t": 116.0, "at": {"actor": "lily", "off": [-0.70, 1.30, -2.10]}, "aim": {"actor": "lily", "off": [0.0, 1.25, 0.0]}, "fov": 30.0}]},
	{"t": 116.0, "frame": "bar", "keys": [
		{"t": 116.0, "at": [-3.75, -32.05, -1.20], "aim": [-2.40, -36.20, -1.70], "fov": 46.0},
		{"t": 121.5, "at": [-3.45, -32.30, -1.15], "aim": [-2.60, -36.60, -1.60], "fov": 42.0}]},
	{"t": 121.5, "frame": "world", "kind": "tram", "tram_x": 3.0, "tram_at": 124.8, "lamps": true, "keys": [
		{"t": 121.5, "at": [8.5, 1.5, 3.2], "aim": [4.6, 1.2, 18.6], "fov": 44.0},
		{"t": 127.5, "at": [7.0, 1.6, 3.4], "aim": [4.6, 0.9, 18.6], "fov": 42.0}]},
	{"t": 127.5, "frame": "world", "keys": [
		{"t": 127.5, "at": [8.5, 1.50, 3.7], "aim": [2.5, 11.0, 0.0], "fov": 58.0},
		{"t": 133.5, "at": [7.5, 1.50, 3.6], "aim": [1.5, 13.0, 0.0], "fov": 56.0}]},
	{"t": 133.5, "frame": "world", "kind": "roof", "keys": [
		{"t": 133.5, "at": [11.0, 21.4, -17.6], "bearing": 300.0, "pitch": -0.03, "fov": 46.0},
		{"t": 139.5, "at": [11.0, 21.4, -17.6], "bearing": 318.0, "pitch": -0.02, "fov": 46.0}]},
	{"t": 139.5, "frame": "bar", "keys": [
		{"t": 139.5, "at": [-6.55, -32.55, -1.75], "aim": [-7.10, -34.35, -2.70], "fov": 42.0},
		{"t": 145.0, "at": [-6.70, -32.75, -1.85], "aim": [-7.05, -34.30, -2.70], "fov": 38.0}]},
	{"t": 145.0, "kind": "pov"},
	{"t": 150.4, "frame": "bar", "keys": [
		{"t": 150.4, "at": [-1.95, -33.70, 0.25], "aim": [-2.40, -36.60, -2.15], "fov": 46.0},
		{"t": 160.6, "at": [-1.95, -34.15, 0.70], "aim": [-2.40, -36.60, -2.15], "fov": 40.0}]},
	{"t": 160.6, "frame": "world", "keys": [
		{"t": 160.6, "at": {"actor": "adela_voss", "off": [0.20, 1.30, -1.50]}, "aim": {"actor": "adela_voss", "off": [0.0, 1.15, 0.0]}, "fov": 32.0},
		{"t": 164.9, "at": {"actor": "adela_voss", "off": [0.10, 1.28, -1.30]}, "aim": {"actor": "adela_voss", "off": [0.0, 1.15, 0.0]}, "fov": 30.0}]},
	{"t": 164.9, "frame": "bar", "keys": [
		{"t": 164.9, "at": [-2.00, -33.55, -1.30], "aim": [-2.70, -36.10, -1.35], "fov": 42.0},
		{"t": 170.6, "at": [-2.10, -33.85, -1.25], "aim": [-2.70, -36.10, -1.35], "fov": 38.0}]},
	{"t": 170.6, "frame": "bar", "keys": [
		{"t": 170.6, "at": [-1.95, -34.15, 0.70], "aim": [-2.50, -36.70, -2.05], "fov": 40.0},
		{"t": 172.3, "at": [-1.95, -33.85, 1.05], "aim": [-2.45, -36.60, -1.90], "fov": 46.0},
		{"t": 174.0, "at": [-1.95, -33.55, 1.35], "aim": [-2.40, -36.50, -1.80], "fov": 54.0}]},
]
## The player's arrival: feet in world coordinates, seconds of film time.
const ARRIVE := [
	{"t": 58.2, "at": [4.8, 0.01, 16.9]}, {"t": 60.4, "at": [4.8, 0.02, 20.2]},
	{"t": 63.9, "at": [4.8, -2.8, 24.7]}, {"t": 64.7, "at": [3.7, -2.8, 24.7]},
	{"t": 65.6, "at": [1.5, -2.8, 24.1]}, {"t": 66.4, "at": [0.10, -2.8, 21.55]},
	{"t": 67.2, "at": [0.05, -2.8, 21.76]}]
## Where she stands at the back of the house (bar frame), and the empty seat
## she pulls up: floor bench 04, two places from the nearest listener.
const BACK := [0.05, -31.55, -2.80]
const AT_GLASS := [1.20, -31.60, -2.80]
const AT_CHAIR := [-0.20, -32.05, -2.80]
const GLASS := [0.95, -30.22, -1.70]
const CHAIR := "floor_bench_04"
## Her point of view: look at the stage, reach and slide the counter glass,
## reach for the chair and sit, watch.
const POV_LOOK_S := 80.5
const POV_GLASS_S := 84.0
const POV_GRAB_S := 85.4
const POV_LET_GO_S := 87.6
const POV_CHAIR_S := 88.6
const POV_SIT_S := 90.2
const POV_SAT_S := 93.4
const TO2 := [-1.75, -36.25]
const CELL_AGAIN_S := 150.4
const CELL_AGAIN_ARRIVE_S := 168.0

var world: OrisonV2RuntimeRoot
var player: PlayerController
var bar: OrisonV2BarRegion
var cast: Node3D
var session: Node3D
var camera: Camera3D
var lamp: SpotLight3D
var controller: DreamCritterController
var specimen: Dictionary
var original: Dictionary
var cell: DreamMossColonyRenderer
var bells: Array[Node3D] = []
var out_dir := ""
var failures: Array[String] = []
var record := {"schema": "orison.teaser-take.v1", "evidence_class": "INERT", "fps": FPS}
var frames: Array = []
var _feed: Node
var _shot := -1
var _el: Node3D
var _traffic: Node
var _tram: Dictionary
var _pov_state := ""
var _jpg := true


## The carried lamp (Vantry's, the only shadow caster) hangs from the
## player's hand. For the take, after the hand has moved, it is held over the
## bells; everything it lights is lit by the game's own lamp path.
class LampHold extends Node:
	var lamp: SpotLight3D
	var pose: Transform3D

	func _ready() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		if lamp != null:
			lamp.global_transform = pose


func _ready() -> void:
	process_priority = -200
	_run.call_deferred()


func _run() -> void:
	out_dir = OS.get_environment("TEASER_OUT")
	if out_dir.is_empty() or DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		push_error("TEASER: set TEASER_OUT to a writable directory")
		get_tree().quit(2)
		return
	get_window().borderless = true
	get_window().size = SIZE
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion or event is InputEventJoypadButton:
				InputMap.action_erase_event(action, event)
	if not RealityState.begin_preview_campaign(self):
		_fail("no private preview campaign")
		return
	CampaignTime.set_frozen_for_tests(true)
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	GameBoot.settings.weather_network_enabled = false
	OS.set_environment("ORISON_WORLD_LOOK", "comic")
	# Friday 14 June 1929, 20:00: Adela, Lily and Stacy are at the Harukiya.
	if not CampaignClock.new().configure_date(1929, 6, 14, 1200):
		_fail("civil date refused")
		return
	world = Runtime.instantiate()
	add_child(world)
	while world.startup_ms <= 0.0 and not world.startup_failed:
		await get_tree().process_frame
	if world.startup_failed or world.bar_region == null or world.harukiya_counter == null:
		_fail("the V2 world did not start with the Harukiya")
		return
	player = world.player
	bar = world.bar_region
	cast = world.harukiya_counter.get("cast") as Node3D
	record.startup_ms = world.startup_ms
	# The player stands at the bells so the companion is born there; then it
	# steps out of the shot. Its body is never drawn in this film.
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.global_position = _g([-6.40, -33.30, -2.80])
	if is_instance_valid(world.player_avatar):
		world.player_avatar.hide()
	camera = Camera3D.new()
	camera.name = "TeaserCamera"
	camera.cull_mask = player.camera.cull_mask | (1 << 14) | (1 << 15) | (1 << 17)
	camera.near = 0.03
	camera.far = 3000.0
	world.add_child(camera)
	camera.make_current()
	_stage_camera(0.0)
	_hide_hud()
	if not await _seat_audience():
		return
	if not await _stage_band():
		return
	if not await _bind_tardigrade():
		return
	if not _plant_bells():
		return
	if not _raise_cell():
		return
	await _shoot()


func _g(p: Array) -> Vector3:
	return bar.to_global(GameBoot.b2g(p))


func _hide_hud() -> void:
	for node: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false


## Each listener walks in through her own bar route from its approach point
## and takes her own registered seat; residents not in the audience stay home.
func _seat_audience() -> bool:
	var seated_wanted: Array[String] = []
	for owner: Node3D in world.resident_routes.values():
		var id := str(owner.get("resident"))
		if not Places.DESTINATION_PLACES.has(id) or owner.get("_bar_route") == null:
			owner.set_physics_process(false)
			if owner.get("actor") != null:
				owner.actor._set_walking(false)
				owner.actor.hide()
			continue
		var bar_route: RefCounted = owner._bar_route
		bar_route.bind_actor()
		var approach := int(bar_route._approach_id)
		if approach < 0:
			continue
		owner.current_id = approach
		owner.path.clear()
		owner.planned_id = -1
		owner.force_destination = "harukiya_bar"
		owner._sample = 0.0
		owner._set_outside(false)
		owner.actor.show()
		owner.actor.global_position = owner.graph.get_point_position(approach)
		owner.set_physics_process(true)
		seated_wanted.append(id)
	if world.mina_routine != null:
		world.mina_routine.set_physics_process(false)
	var deadline := Time.get_ticks_msec() + int(AUDIENCE_TIMEOUT_S * 1000.0)
	var seated: Array[String] = []
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		seated.clear()
		for id: String in seated_wanted:
			var bar_route: RefCounted = world.resident_routes[id]._bar_route
			if bar_route.visit != null and str(bar_route.visit.phase()) == "occupied" and str(bar_route._transition).is_empty():
				seated.append(id)
		if seated.size() == seated_wanted.size():
			break
	record.audience = {"asked": seated_wanted, "seated": seated}
	print("TEASER: audience seated %d of %d" % [seated.size(), seated_wanted.size()])
	if seated.size() < 6:
		_fail("fewer than six listeners took their seats")
		return false
	return true


## The installed session, borrowed for the film: the trio are set at the ends
## of their own stage routes, take their places, and the film seeks the song.
func _stage_band() -> bool:
	if cast == null or not is_instance_valid(cast.stage_show):
		_fail("no Harukiya cast owner")
		return false
	cast.stage_show.shutdown()
	var actors: Dictionary = (cast.actors as Dictionary).duplicate()
	actors.merge(cast.performers)
	for id: String in Session.PERFORMERS:
		if not actors.has(id) or not (actors[id] as Node3D).is_visible_in_tree():
			_fail("%s is not at the Harukiya at the film's hour" % id)
			return false
	session = Session.new()
	cast.add_child(session)
	if not session.prepare(bar, actors):
		_fail("show session refused the cast")
		return false
	for id: String in Session.PERFORMERS:
		(actors[id] as Node3D).global_position = session.route(id)[-1]
	await get_tree().physics_frame
	if not session.start():
		_fail("show session refused to start")
		return false
	var deadline := Time.get_ticks_msec() + 8000
	while not bool(session._performing) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if not bool(session._performing):
		_fail("the trio never reached their instruments")
		return false
	# The film owns song time; the room's own speaker stays quiet.
	var transport: Node3D = session._transport
	transport.set_process(false)
	transport._player.stop()
	session.set_listeners(Audience.collect(world))
	record.listeners = session._audience.listeners.keys()
	session._seek(0.0)
	var adela: Node3D = cast.performers.adela_voss
	record.adela = {"position": _v(adela.global_position), "body": str(adela.get_path())}
	record.cast_at = {"lily": _v((cast.actors.lily as Node3D).global_position), "stacy": _v((cast.actors.stacy as Node3D).global_position)}
	return true


func _bind_tardigrade() -> bool:
	for candidate: Node in world.get_children():
		if candidate is DreamCritterController and (candidate as DreamCritterController).companion != null:
			controller = candidate
	if controller == null:
		_fail("no tardigrade companion")
		return false
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		for c: Dictionary in controller.critters:
			if int(c.id) == int(controller.companion.specimen_id):
				specimen = c
		if not specimen.is_empty():
			break
		await get_tree().physics_frame
	if specimen.is_empty() or controller.blender_visuals == null:
		_fail("the specimen was not born")
		return false
	original = specimen.duplicate(true)
	var m: Dictionary = specimen.morph
	record.tardigrade = {"length_m": float(m.length), "tall_m": float(m.tall), "wide_m": float(m.wide)}
	controller.set_physics_process(false)
	controller.show()
	# The lamp: the player's own carried lamp, held over the bells.
	var air: Node3D = world.get_node_or_null("LampAtmosphere")
	if air == null or air.field == null:
		_fail("no lamp atmosphere")
		return false
	lamp = player.flashlight
	player.set_lamp_enabled(true)
	var pose := Transform3D(Basis.IDENTITY, _g(LAMP_AT))
	pose = pose.looking_at(_g(LAMP_AIM), Vector3.UP)
	lamp.global_transform = pose
	_feed = LampHold.new()
	_feed.lamp = lamp
	_feed.pose = pose
	add_child(_feed)
	return true


func _plant_bells() -> bool:
	var air: Node3D = world.get_node("LampAtmosphere")
	var space := world.get_world_3d().direct_space_state
	for i in BELLS.size():
		var p: Array = BELLS[i]
		var above := _g([p[0], p[1], -2.2])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 1.2))
		if hit.is_empty():
			_fail("no floor under bell %d" % i)
			return false
		var bell := Bell.new()
		bell.name = "TeaserBell%d" % i
		world.add_child(bell)
		var at: Vector3 = hit.position
		if not bell.start({"owner": hit.collider, "position": at, "coordinate": at}, 10.0,
				at + Vector3(0.3, 0.0, 0.2).rotated(Vector3.UP, i * 1.7), 61025 + i * 97, 1.0, air.field):
			_fail("bell %d refused its floor" % i)
			return false
		bells.append(bell)
	return true


func _raise_cell() -> bool:
	var colony := DreamMossColony.new()
	colony.configure(9129, 77)
	colony.seed_at(_g([CELL_FROM[0], CELL_FROM[1], -2.58]))
	cell = DreamMossColonyRenderer.new()
	world.add_child(cell)
	cell.setup(colony)
	if cell._waking == null:
		_fail("the waking cell did not build")
		return false
	# The film steers it; its own arc and wandering are off for the take.
	cell.crawl_enabled = false
	cell.arc_enabled = false
	cell._arc_out = 0.0
	cell._waking.position = Vector3.ZERO
	return true


func _shoot() -> void:
	var total := int(OS.get_environment("TEASER_FRAMES")) if OS.has_environment("TEASER_FRAMES") else int(VIDEO_S * FPS)
	_jpg = OS.get_environment("TEASER_FORMAT") != "png"
	var every := maxi(1, int(OS.get_environment("TEASER_EVERY")) if OS.has_environment("TEASER_EVERY") else 1)
	var first := int(OS.get_environment("TEASER_FIRST")) if OS.has_environment("TEASER_FIRST") else 0
	var probes: PackedStringArray = OS.get_environment("TEASER_PROBE").split(",", false)
	var presentation: Node = null
	for node: Node in player.find_children("*", "Node", true, false):
		if node.has_method("look") and "presence" in node:
			presentation = node
	# Warm the frame at its first pose: pipelines, streaming, the look.
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
		_pose(0.0)
	record.look = presentation.look() if presentation != null else "missing"
	if controller != null:
		var draw := controller.mesh_instance
		record.tardigrade_draw = {"controller_visible": controller.is_visible_in_tree(),
			"mesh_visible": draw.visible, "mesh_in_tree": draw.is_visible_in_tree(), "layers": draw.layers,
			"mesh_at": _v(draw.global_position), "specimen_at": _v(specimen.pos), "has_mesh": draw.mesh != null,
			"blender_error": str(controller.blender_visuals.get("error")), "keys": specimen.keys(),
			"camera_mask": camera.cull_mask, "critters": controller.critters.size(),
			"temporal_hidden": controller.get("_temporal_hidden"), "enabled": controller.get("enabled")}
	var started := Time.get_ticks_msec()
	for index in total:
		await get_tree().process_frame
		var seconds := float(index) / FPS
		_pose(seconds)
		await RenderingServer.frame_post_draw
		var presence: Node = presentation.presence if presentation != null else null
		var row := {"frame": index, "s": snappedf(seconds, 0.001),
			"presence": snappedf(float(presence.presence), 0.001) if presence != null else -1.0,
			"target": snappedf(float(presence.target_presence), 0.001) if presence != null else -1.0}
		if not specimen.is_empty():
			var body: Vector3 = specimen.pos
			var view := get_viewport().get_camera_3d()
			row.tardigrade_px = [] if view.is_position_behind(body) else _v2(view.unproject_position(body))
		if cell != null and cell._waking != null:
			var mass: Vector3 = cell.waking_cell_position()
			var eye := get_viewport().get_camera_3d()
			row.cell_px = [] if eye.is_position_behind(mass) else _v2(eye.unproject_position(mass))
		row.shot = _shot
		row.pov = _pov_state
		frames.append(row)
		if index >= first and (index - first) % every == 0 and not probes.is_empty():
			for probe: String in probes:
				_probe_camera(probe)
				await RenderingServer.frame_post_draw
				var shot := get_viewport().get_texture().get_image()
				if shot.save_jpg(out_dir.path_join("probe_%s_%05d.jpg" % [probe, index]), 0.94) != OK:
					_fail("could not write probe " + probe)
					return
		elif index >= first and (index - first) % every == 0:
			var image := get_viewport().get_texture().get_image()
			var path := out_dir.path_join(("frame_%05d.jpg" if _jpg else "frame_%05d.png") % index)
			if (image.save_jpg(path, 0.94) if _jpg else image.save_png(path)) != OK:
				_fail("could not write " + path)
				return
		if index % 48 == 0:
			print("TEASER: frame %d presence %.3f wall %.1f s" % [index, float(row.presence), (Time.get_ticks_msec() - started) / 1000.0])
	record.frames = frames
	record.wall_s = (Time.get_ticks_msec() - started) / 1000.0
	record.failures = failures
	_write()
	print("TEASER: PASS frames=%d look=%s" % [total, str(record.look)])
	get_tree().quit(0)


## A review camera on the band or the house, from the instruments' own frames.
func _probe_camera(probe: String) -> void:
	var contacts: RefCounted = session._contacts
	var kb: Basis = (contacts.kit as Node3D).global_basis.orthonormalized()
	var hands := Vector3.ZERO
	for brush: Node3D in contacts.brushes.values():
		hands += brush.global_position / float(contacts.brushes.size())
	var at := Vector3.ZERO
	var aim := Vector3.ZERO
	var fov := 30.0
	match probe:
		"brushes":
			# Over the drummer's shoulder, under the cymbals' edge.
			aim = hands + Vector3.DOWN * .06
			at = aim + kb * Vector3(.12, .62, .55)
			fov = 34.0
		"brushes_side":
			# From above the floor tom, across the kit to the snare.
			aim = hands + Vector3.DOWN * .06
			at = aim + kb * Vector3(.75, .55, -.15)
			fov = 30.0
		"trio":
			at = _g([-3.75, -32.05, -1.20])
			aim = _g([-2.40, -36.20, -1.70])
			fov = 46.0
		"adela":
			at = _point("world", {"actor": "adela_voss", "off": [0.45, 1.30, -1.75]})
			aim = _point("world", {"actor": "adela_voss", "off": [0.0, 1.15, 0.0]})
		"lily":
			at = _point("world", {"actor": "lily", "off": [-0.90, 1.30, -2.30]})
			aim = _point("world", {"actor": "lily", "off": [0.0, 1.20, 0.0]})
		"house":
			at = contacts.placements.adela_voss.origin + Vector3.UP * 1.7
			aim = contacts.audience_eyeline
			fov = 62.0
	camera.global_transform = Transform3D(Basis.looking_at(aim - at, Vector3.UP), at)
	camera.fov = fov
	camera.make_current()


## Everything on screen at one film time.
func _pose(seconds: float) -> void:
	if seconds < TEASER_S:
		_stage_camera(seconds)
	else:
		_stage_shot(seconds)
	if session != null and bool(session._performing):
		session._seek(seconds)
	_pose_player(seconds)
	_pose_tardigrade(seconds)
	_pose_bells(seconds)
	_pose_cell(seconds)
	if roundi(seconds * FPS) % 24 == 0:
		_hide_hud()


## The shot at a film time after the teaser move.
func _stage_shot(seconds: float) -> void:
	var k := 0
	while k < SHOTS.size() - 1 and seconds >= float(SHOTS[k + 1].t):
		k += 1
	var shot: Dictionary = SHOTS[k]
	if k != _shot:
		_shot = k
		_begin_shot(shot)
		_hide_hud()
	if str(shot.get("kind", "")) == "pov":
		if not player.camera.current:
			player.camera.make_current()
		return
	if not camera.current:
		camera.make_current()
	if str(shot.get("kind", "")) == "el" and _el != null:
		_el.set("_elapsed", fposmod(float(shot.el_start) + seconds - float(shot.t), 66.0))
		_el.call("_update_cars")
		if not record.has("el_" + str(_shot)):
			var cars := _el as MultiMeshInstance3D
			var count: int = cars.multimesh.visible_instance_count if cars != null else -1
			record["el_" + str(_shot)] = {"count": count, "visible": _el.is_visible_in_tree(),
				"origin": _v(_el.global_position), "class": _el.get_class(),
				"first": _v(cars.global_transform * cars.multimesh.get_instance_transform(0).origin) if cars != null and count > 0 else []}
	var keys: Array = shot["keys"]
	var i := 0
	while i < keys.size() - 2 and seconds >= float(keys[i + 1].t):
		i += 1
	var a: Dictionary = keys[i]
	var b: Dictionary = keys[mini(i + 1, keys.size() - 1)]
	var u := clampf((seconds - float(a.t)) / maxf(float(b.t) - float(a.t), 0.001), 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, u)
	var frame := str(shot.get("frame", "bar"))
	var at := _point(frame, a.at).lerp(_point(frame, b.at), e)
	camera.global_position = at
	if a.has("bearing"):
		var bearing := deg_to_rad(lerpf(float(a.bearing), float(b.bearing), e))
		var pitch := lerpf(float(a.pitch), float(b.pitch), e)
		camera.look_at(at + Vector3(sin(bearing), pitch, -cos(bearing)) * 60.0, Vector3.UP)
	else:
		camera.look_at(_point(frame, a.aim).lerp(_point(frame, b.aim), e), Vector3.UP)
	camera.fov = lerpf(float(a.fov), float(b.fov), e)


func _point(frame: String, p: Variant) -> Vector3:
	if p is Dictionary:
		var d: Dictionary = p
		if d.has("player"):
			var o: Array = d.player
			return player.global_position + Vector3(o[0], o[1], o[2])
		var actor: Node3D = _actor(str(d.actor))
		var off: Array = d.off
		return actor.global_position + Vector3(off[0], off[1], off[2])
	var a: Array = p
	return Vector3(a[0], a[1], a[2]) if frame == "world" else _g(a)


func _actor(id: String) -> Node3D:
	if id == "adela_voss":
		return cast.performers.adela_voss
	return cast.actors[id]


## What a shot needs from the city when it starts.
func _begin_shot(shot: Dictionary) -> void:
	if _traffic == null:
		_traffic = world.period_traffic
		_el = world.find_child("QueensboroElCars", true, false) as Node3D
		if _el != null:
			_el.set_process(false)
		# The street lamps light at June dusk; for the film they are lit.
		var lit := {"valid": true, "day": "fri", "month": 6, "day_of_month": 14, "year": 1929, "minute_of_day": 1262.0}
		for clock: Node in get_tree().get_nodes_in_group("v2_street_lamp_clocks"):
			clock.set("clock_override", lit)
			if clock.has_method("refresh"):
				clock.call("refresh")
		if _traffic != null:
			_traffic.set("clock_override", lit)
			_traffic.call("_read_clock")
		record.city = {"el": _el != null, "traffic": _traffic != null}
	if str(shot.get("kind", "")) == "tram" and _traffic != null and _traffic.get("rail") != null:
		# One car east along the far lane, past the Harukiya's street door.
		var line: Object = _traffic.get("rail")
		var v: Dictionary = _traffic.call("rail_journey", int(line.get("kind_index")), false)
		v.phase = "street"
		v.cruise = 5.0
		v.speed = 5.0
		v.p = float(shot.tram_x) - 5.0 * (float(shot.tram_at) - float(shot.t))
		(_traffic.get("_live") as Array).append(v)
		_tram = v


## The player: by the bells (unseen) through the teaser move, then down the
## street stair into the house, standing at the back, and then her own eyes.
func _pose_player(seconds: float) -> void:
	var avatar: Node3D = world.player_avatar
	if seconds < float(ARRIVE[0].t):
		return
	if seconds < POV_LOOK_S:
		var feet := _arrive_at(seconds)
		var ahead := _arrive_at(seconds + 0.2)
		var step := (ahead - feet) / 0.2
		player.global_position = feet
		player.velocity = Vector3(step.x, 0.0, step.z)
		if Vector2(step.x, step.z).length() > 0.05:
			player.rotation.y = atan2(-step.x, -step.z)
		else:
			player.rotation.y = lerp_angle(player.rotation.y, PI, 0.15)
		var look := _actor("adela_voss").global_position + Vector3.UP * 1.3 if seconds > 66.0 else ahead + Vector3.UP * 1.5 + Vector3(step.x, 0.0, step.z)
		player.camera.look_at(look, Vector3.UP)
		if not avatar.visible:
			avatar.show()
		avatar.call("_process", 1.0 / FPS)
		return
	if avatar.visible:
		avatar.hide()
	_pose_pov(seconds)


func _note_aim(what: String, grab: RefCounted) -> void:
	var found: Dictionary = grab.call("find_target")
	var hit: Dictionary = grab.get("last_hit")
	var gestures: Node = world.seat_gestures
	var cam := player.camera
	var mid := cam.get_viewport().get_visible_rect().size * 0.5
	var holder := get_tree().get_first_node_in_group("player_controller")
	record["seat_probe_" + what] = {"aimed": (gestures.call("aimed", cam.project_ray_origin(mid), cam.project_ray_normal(mid), 5.0) as Dictionary).keys(),
		"grip": (gestures.call("_grip", CHAIR) as Dictionary).keys(), "holder": str(holder.get_path()) if holder != null else "",
		"seat_id": str(gestures.get("seat_id")), "inspecting": player.inspecting(), "cam_current": cam.current}
	record["aim_" + what] = {"target": found.keys(), "hit": str((hit.collider as Node).get_path()) if hit.has("collider") and hit.collider is Node else "",
		"call_locked": player.get("call_locked"), "eye": _v(player.camera.global_position),
		"taken": (world.seat_gestures.get("taken") as Dictionary).keys(), "seat": _v((world.seat_gestures.get("seats")[CHAIR].area as Node3D).global_position)}


func _arrive_at(seconds: float) -> Vector3:
	var k := 0
	while k < ARRIVE.size() - 2 and seconds >= float(ARRIVE[k + 1].t):
		k += 1
	var a: Dictionary = ARRIVE[k]
	var b: Dictionary = ARRIVE[k + 1]
	var u := clampf((seconds - float(a.t)) / (float(b.t) - float(a.t)), 0.0, 1.0)
	var pa: Array = a.at
	var pb: Array = b.at
	return Vector3(pa[0], pa[1], pa[2]).lerp(Vector3(pb[0], pb[1], pb[2]), u)


## Her eyes and the rubber-hose arm. The arm works the installed grab: the
## counter glass slides on its own constraint, and the bench end is a seat
## the hand pulls her down onto.
func _pose_pov(seconds: float) -> void:
	var grab: RefCounted = player.get("_grab")
	var adela := _actor("adela_voss").global_position + Vector3.UP * 1.2
	if _pov_state == "":
		_pov_state = "look"
		player.velocity = Vector3.ZERO
		player.global_position = _g(AT_GLASS)
		player.rotation.y = PI
		player.set("touch_input", true)
		player.camera.fov = 70.0
		var carrier: Variant = world.get("service_set_carrier")
		if carrier is Node3D:
			(carrier as Node3D).hide()
	var glass := _g(GLASS)
	var seats: Dictionary = world.seat_gestures.get("seats")
	var chair: Node3D = seats[CHAIR].area
	var gaze := adela
	match _pov_state:
		"look":
			if seconds >= POV_GLASS_S:
				_pov_state = "to_glass"
		"to_glass":
			gaze = adela.lerp(glass, smoothstep(POV_GLASS_S, POV_GRAB_S - 0.2, seconds))
			if seconds >= POV_GRAB_S:
				player.camera.look_at(glass, Vector3.UP)
				_note_aim("glass", grab)
				player.use_primary_interaction()
				record["glass_grab"] = bool(grab.call("active"))
				_pov_state = "slide"
		"slide":
			gaze = glass
			if bool(grab.call("active")):
				grab.call("move", Vector2(0.0, -2.8))
				var held: Dictionary = grab.get("target")
				if held.has("part"):
					gaze = (held.part as Node3D).to_global(grab.get("contact"))
			if seconds >= POV_LET_GO_S:
				if bool(grab.call("active")):
					player.use_primary_interaction()
				_pov_state = "to_chair"
		"to_chair":
			var step := smoothstep(POV_LET_GO_S, POV_SIT_S - 0.3, seconds)
			player.global_position = _g(AT_GLASS).lerp(_g(AT_CHAIR), step)
			gaze = glass.lerp(chair.global_position, step)
			if seconds >= POV_SIT_S:
				player.camera.look_at(chair.global_position, Vector3.UP)
				_note_aim("chair", grab)
				# The bench back stops the grab's own ray short of the seat
				# marker; the seat owner offers the same seat for this view.
				var cam := player.camera
				var mid := cam.get_viewport().get_visible_rect().size * 0.5
				var offered: Dictionary = world.seat_gestures.call("aimed", cam.project_ray_origin(mid), cam.project_ray_normal(mid), 3.0)
				if not offered.is_empty():
					grab.call("acquire", offered)
				record["chair_grab"] = bool(grab.call("active"))
				_pov_state = "sit"
		"sit":
			gaze = chair.global_position.lerp(adela, smoothstep(POV_SIT_S + 1.0, POV_SAT_S + 1.5, seconds))
			if bool(grab.call("active")):
				grab.call("move", Vector2(0.0, 6.0))
			if seconds >= POV_SAT_S:
				if bool(grab.call("active")):
					player.use_primary_interaction()
				record["seated"] = str(world.seat_gestures.get("seat_id"))
				_pov_state = "watch"
		"watch":
			gaze = adela
	player.camera.look_at(gaze, Vector3.UP)


func _stage_camera(seconds: float) -> void:
	var k := 0
	while k < CAMERA.size() - 2 and seconds >= float(CAMERA[k + 1].t):
		k += 1
	var a: Dictionary = CAMERA[k]
	var b: Dictionary = CAMERA[k + 1]
	var u := clampf((seconds - float(a.t)) / (float(b.t) - float(a.t)), 0.0, 1.0)
	var before: Dictionary = CAMERA[maxi(k - 1, 0)]
	var after: Dictionary = CAMERA[mini(k + 2, CAMERA.size() - 1)]
	var at := _spline(_g(before.at), _g(a.at), _g(b.at), _g(after.at), u)
	var aim := _spline(_g(before.aim), _g(a.aim), _g(b.aim), _g(after.aim), u)
	camera.global_position = at
	camera.look_at(aim, Vector3.UP)
	camera.fov = lerpf(float(a.fov), float(b.fov), smoothstep(0.0, 1.0, u))


static func _spline(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	return p1.cubic_interpolate(p2, p0, p3, u)


func _path_at(path: Array, seconds: float) -> Vector3:
	var k := 0
	while k < path.size() - 2 and seconds >= float(path[k + 1].t):
		k += 1
	var a: Dictionary = path[k]
	var b: Dictionary = path[k + 1]
	var u := smoothstep(0.0, 1.0, clampf((seconds - float(a.t)) / maxf(float(b.t) - float(a.t), 0.001), 0.0, 1.0))
	var pa: Array = a.at
	var pb: Array = b.at
	return _g([lerpf(pa[0], pb[0], u), lerpf(pa[1], pb[1], u), -2.8])


## The stinger's eight-legged gait along the film's path, packed into the
## specimen's own slot without changing the population.
func _pose_tardigrade(seconds: float) -> void:
	if specimen.is_empty():
		return
	var here := _path_at(TARDI, seconds)
	var ahead := _path_at(TARDI, seconds + 0.15)
	var travelled := _travelled(seconds)
	var m: Dictionary = specimen.morph
	var forward := ahead - here
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.0005 else (specimen.fwd as Vector3)
	var pounce := smoothstep(POUNCE_S - 0.5, POUNCE_S, seconds) * (1.0 - smoothstep(POUNCE_S + 0.4, POUNCE_S + 1.2, seconds))
	specimen.pos = here + Vector3.UP * float(m.tall) * 0.52
	specimen.up = Vector3.UP
	specimen.fwd = forward
	specimen.moving = ahead.distance_to(here) > 0.003
	specimen.gait = float(original.gait) + travelled / 0.085 * TAU
	specimen.spin = float(original.spin) + pounce * 0.12
	specimen.tun = 0
	specimen.meal = Vector4.ZERO
	var side := Vector3.UP.cross(forward).normalized()
	var legs: Array = []
	for index in 8:
		var flank := -1.0 if index < 4 else 1.0
		var row := index % 4
		var fore := lerpf(0.40, -0.40, float(row) / 3.0)
		var offset := float(index % 2) * 0.5 + float(row) / 3.0 * 0.20 + float(m.limb_stagger) * index
		var phase := fposmod(travelled / 0.085 + offset, 1.0)
		var swing := clampf((phase - 0.73) / 0.27, 0.0, 1.0)
		var base := here + forward * fore * float(m.length) + side * flank * float(m.wide) * 0.70
		var foot := base + forward * (swing - 0.5) * 0.085 * (1.0 if specimen.moving else 0.0)
		foot += Vector3.UP * sin(swing * PI) * float(m.tall) * 0.25 * (1.0 if specimen.moving else 0.0)
		if row == 0:
			foot += (Vector3.UP * 0.075 + forward * 0.035) * pounce
		legs.append({"foot": foot, "was_stance": phase < 0.73 and not (row == 0 and pounce > 0.0), "phase": phase})
	specimen.leg_state = legs
	var population: Array = controller.critters
	controller.critters = [specimen]
	controller._push()
	controller.critters = population
	# A player-only percept draws only for the player's own eye; for the take
	# that eye is the film camera.
	for micro: ShaderMaterial in controller.blender_visuals.micro_materials:
		micro.set_shader_parameter("micro_pc_eye", camera.global_position)


func _travelled(seconds: float) -> float:
	var length := 0.0
	var last := _path_at(TARDI, 0.0)
	var t := 0.0
	while t < seconds:
		t = minf(t + 0.05, seconds)
		var p := _path_at(TARDI, t)
		length += p.distance_to(last)
		last = p
	return length


## The bells lean toward the hunter and their symbionts shy as it passes.
func _pose_bells(_seconds: float) -> void:
	if specimen.is_empty():
		return
	var hunter: Vector3 = specimen.pos
	for bell: Node3D in bells:
		var near := bell.global_position.distance_to(hunter)
		bell.colony_alarm = 1.0 - smoothstep(0.35, 1.1, near)
		if near < 0.9:
			bell.direction_target = bell.global_position + (bell.global_position - hunter).normalized() * 0.5


func _pose_cell(seconds: float) -> void:
	if cell == null or cell._waking == null:
		return
	var rise := smoothstep(CELL_UP_S, CELL_UP_S + 3.5, seconds)
	cell._arc_out = rise
	var from := Vector3.ZERO
	var to := cell.to_local(_g([CELL_TO[0], CELL_TO[1], -2.58]))
	to.y = 0.0
	var go := clampf((seconds - CELL_UP_S - 2.5) / (CELL_ARRIVE_S - CELL_UP_S - 2.5), 0.0, 1.0)
	if seconds >= CELL_AGAIN_S:
		from = to
		to = cell.to_local(_g([TO2[0], TO2[1], -2.58]))
		to.y = 0.0
		go = clampf((seconds - CELL_AGAIN_S) / (CELL_AGAIN_ARRIVE_S - CELL_AGAIN_S), 0.0, 1.0)
	# It surges, as its own crawl does, rather than gliding.
	var surge := go + 0.012 * sin(seconds * 0.9)
	var at := from.lerp(to, clampf(surge, 0.0, 1.0))
	var was: Vector3 = cell._waking.position
	cell._waking.position = at
	var way := Vector2(to.x - from.x, to.z - from.z).normalized()
	cell._crawl_heading = way
	cell._crawl_effort = (0.55 + 0.45 * sin(seconds * 0.9)) * (1.0 if go > 0.0 and go < 1.0 else 0.15)
	cell._crawl_travelled += was.distance_to(at)
	cell._feel_clock -= 1.0 / FPS
	if cell._feel_clock <= 0.0 and rise > 0.6:
		cell._feel_clock = 0.3
		cell._feel()
	cell._shape_body(1.0 / FPS)


func _v2(p: Vector2) -> Array:
	return [roundi(p.x), roundi(p.y)]


func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]


func _write() -> void:
	var file := FileAccess.open(out_dir.path_join("teaser_take.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(record, "\t"))
		file.close()


func _fail(reason: String) -> void:
	failures.append(reason)
	push_error("TEASER: " + reason)
	record.failures = failures
	if not out_dir.is_empty():
		_write()
	get_tree().quit(1)
