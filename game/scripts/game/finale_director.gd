extends Node
## The last night's finale (Lily 2026-11-28, rulings finale_performance_20261128 and
## finale_staging_20261128): when the bridge closes at 23:59 on 9 November, in either
## ending, the paper takes the night man down to the Harukiya. The clock holds at 23:59
## while Lily, Adela and Stacy play Pull Up a Chair on the stage in neon; the player is
## free to watch. Then the 7.30 epilogue prints.
##
## The temporal loop owns the night: it marks the finale due at the close and prints the
## epilogue only when finale_done() is called. This owner only stages: the hold, the
## carry to the bar, the neon (the music video's six stage spots and its interior air, on
## the player's own camera) and the show, which the Harukiya cast plays through its own
## begin_finale(). Anything that cannot stage ends the finale at once, so the epilogue is
## never stranded.
const Score := preload("res://scripts/characters/harukiya_show_score.gd")
const HOLD := "finale"
const LOOK := "neon"
const FADE_SECONDS := .8
## Longer than the song and the walk on and off; past it the finale ends regardless.
const CEILING_SECONDS := 300.0
## The music video's stage spill (C:/ov/reports/pull_up_a_chair_music_video_20261112,
## production/music_video.gd), in the bar region's own frame: from, toward, colour,
## energy, reach.
const SPOTS := [
	[Vector3(-3.4, -.25, 33.0), Vector3(-.7, -1.2, 35.3), Color(.06, .8, 1), 7.0, 12.0],
	[Vector3(.5, -.1, 37.4), Vector3(-1.2, -1.3, 35.2), Color(1, .025, .12), 8.0, 10.0],
	[Vector3(-4.1, -.15, 37.3), Vector3(-2.8, -1.2, 36.0), Color(.85, .035, .5), 5.0, 9.0],
	[Vector3(1.6, -.7, 33.1), Vector3(-.7, -1.1, 35.3), Color(1, .72, .57), 2.8, 9.0],
	[Vector3(-3, -.3, 32), Vector3(-1.5, -1.4, 29.2), Color(.55, .15, .45), 5.0, 8.0],
	[Vector3(-.65, -.7, 30.5), Vector3(-1.55, -1.38, 29.15), Color(1, .68, .43), 8.0, 4.0],
]

enum Phase { IDLE, OPENING, PLAYING, CLOSING }

signal finished

var world: Node3D
var loop: Node
var phase := Phase.IDLE
## Why the last finale ended without its show, or "" (for tests and the log).
var skipped := ""
var lights: Node3D
var _pace: CampaignPace
var _camera: Camera3D
var _prior_environment: Environment
var _environment: Environment
var _veil: ColorRect
var _layer: CanvasLayer
var _cast: Node
var _seconds := 0.0


func setup(runtime: Node3D, temporal_loop: Node) -> bool:
	world = runtime
	loop = temporal_loop
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_veil)
	return loop != null and loop.has_method("finale_due")


func _physics_process(delta: float) -> void:
	if world == null or loop == null or world.get("startup_ms") == null or float(world.startup_ms) <= 0.0:
		return
	match phase:
		Phase.IDLE:
			if loop.finale_due():
				_open()
		Phase.PLAYING:
			_seconds += delta
			if _seconds >= CEILING_SECONDS:
				_close("the show ran past its ceiling")


func playing() -> bool:
	return phase != Phase.IDLE


## Hold the clock, fade, carry the player to the bar, light it and start the show.
func _open() -> void:
	phase = Phase.OPENING
	skipped = ""
	_seconds = 0.0
	_pace = _pace_owner()
	if _pace != null:
		_pace.stop(HOLD)
	GameBoot.look_override = LOOK
	await _fade(1.0)
	if phase != Phase.OPENING:
		return
	var bar: Node3D = world.get("bar_region")
	if bar == null or bar.get("destination") == null:
		_close("the Harukiya is not mounted")
		return
	_carry(bar)
	_light(bar)
	_cast = _harukiya_cast()
	var show: Node = _cast.get("stage_show") if _cast != null else null
	phase = Phase.PLAYING
	if show == null or not show.has_method("begin_finale") or not show.has_signal("show_finished"):
		_close("the Harukiya show has no finale entry")
		return
	_cast.set("finale", true)
	show.show_finished.connect(_on_show_finished, CONNECT_ONE_SHOT)
	if not show.begin_finale():
		if show.show_finished.is_connected(_on_show_finished):
			show.show_finished.disconnect(_on_show_finished)
		_close("the Harukiya show refused the finale")
		return
	_fade(0.0)


func _on_show_finished() -> void:
	if phase == Phase.PLAYING:
		_close("")


## Give everything back and let the loop print the epilogue.
func _close(reason: String) -> void:
	if phase == Phase.IDLE or phase == Phase.CLOSING:
		return
	phase = Phase.CLOSING
	skipped = reason
	if not reason.is_empty():
		push_warning("Finale ended early: %s" % reason)
	await _fade(1.0)
	if _cast != null:
		_cast.set("finale", false)
	_cast = null
	if is_instance_valid(lights):
		lights.queue_free()
	lights = null
	if is_instance_valid(_camera):
		_camera.environment = _prior_environment
	_camera = null
	_prior_environment = null
	GameBoot.look_override = ""
	if _pace != null:
		_pace.resume(HOLD)
	phase = Phase.IDLE
	loop.finale_done()
	_fade(0.0)
	finished.emit()


## The player stands in the main aisle, facing the stage.
func _carry(bar: Node3D) -> void:
	var player: Node3D = world.get("player")
	var aisle: Node3D = bar.destination.get_node_or_null("Navigation/main_aisle_c")
	if not is_instance_valid(player) or aisle == null:
		return
	var score := Score.new()
	var stage := bar.to_global(score.anchors.music_source) if score.load_score() else aisle.global_position + bar.global_basis.z
	player.global_position = aisle.global_position
	var facing := (stage - aisle.global_position).slide(Vector3.UP)
	if facing.length_squared() > .0001:
		player.global_rotation = Vector3(0.0, atan2(-facing.x, -facing.z), 0.0)
	player.set("velocity", Vector3.ZERO)


## The video's stage spill and interior air: shadows on, filmic, glow, a little fog.
func _light(bar: Node3D) -> void:
	lights = Node3D.new()
	lights.name = "FinaleNeon"
	bar.add_child(lights)
	for row: Array in SPOTS:
		var light := SpotLight3D.new()
		lights.add_child(light)
		light.position = row[0]
		light.look_at(bar.to_global(row[1]), Vector3.UP)
		light.light_color = row[2]
		light.light_energy = row[3]
		light.spot_range = row[4]
		light.spot_angle = 46.0
		light.shadow_enabled = true
		light.light_size = .025
		light.light_volumetric_fog_energy = 1.6
	var player: Node = world.get("player")
	_camera = player.get("camera") if player != null else null
	if not is_instance_valid(_camera):
		return
	_prior_environment = _camera.environment
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color(.012, .007, .014)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(.15, .22, .28)
	_environment.ambient_light_energy = .05
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.ssao_enabled = true
	_environment.ssao_intensity = 1.1
	_environment.glow_enabled = true
	_environment.glow_intensity = .42
	_environment.glow_hdr_threshold = 1.2
	_environment.volumetric_fog_enabled = true
	_environment.volumetric_fog_density = .0045
	_environment.volumetric_fog_length = 22.0
	_camera.environment = _environment


func _harukiya_cast() -> Node:
	var counter: Node = world.get("harukiya_counter")
	return counter.get("cast") if counter != null else null


func _pace_owner() -> CampaignPace:
	var driver := get_tree().get_first_node_in_group("campaign_time_owner")
	return driver.get("pace") if driver != null and driver.get("pace") is CampaignPace else null


func _fade(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_veil, "color:a", alpha, FADE_SECONDS)
	await tween.finished
