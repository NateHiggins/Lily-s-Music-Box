extends Node
## The telescope samples the centre of its optical image on physics ticks.
const City := preload("res://showcase/scope_city_sights.gd")
const SkySights := preload("res://showcase/scope_sky_sights.gd")
const SAMPLE := 0.18
const DWELL := 0.9
const QUIET := 7.0

var _city := City.new()
var _sky := SkySights.new()
var _voice := AudioStreamPlayer.new()
var _caption := VantrySubtitle.new()
var _roof: Node
var _lines: Dictionary
var _sample_left := 0.0
var _speaking_about := ""
var _material: ShaderMaterial
var _held := ""
var _dwell := 0.0
var _quiet := 0.0
var _heard: Dictionary = {}

func setup(roof: Node) -> void:
	_roof = roof
	_material = roof.manager.sky
	_lines = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/scope_lines.json"))
	_city.setup(roof.world, roof.player)
	_voice.bus = &"Dialogue"
	add_child(_voice)
	add_child(_caption)
	_caption.layer = roof.overlay.layer + 1
	stop()

func start() -> void:
	_material.set_shader_parameter("showcase_eyepiece", true)
	_sample_left = 0.0
	set_physics_process(true)

func stop() -> void:
	if is_instance_valid(_material):
		_material.set_shader_parameter("showcase_eyepiece", false)
	_speaking_about = ""
	set_physics_process(false)
	_voice.stop()
	_caption.clear()
	_held = ""
	_dwell = 0.0
	_quiet = 0.0

func identified() -> bool:
	return not _held.is_empty() and _held == _speaking_about

func _physics_process(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	_sample_left -= delta
	if _sample_left > 0.0:
		return
	_sample_left = SAMPLE
	var camera: Camera3D = _roof.player.camera
	var sight: Dictionary = _city.identify(camera, _roof.player)
	if sight.is_empty() and not _city.last_blocked:
		sight = _sky.identify(_roof.manager.sky, -camera.global_basis.z, camera.fov, true)
	var id := str(sight.get("id", ""))
	if id != _held:
		_held = id
		_dwell = 0.0
		return
	_dwell += SAMPLE
	if _dwell < DWELL:
		return
	if not _speaking_about.is_empty() and _speaking_about != id:
		_voice.stop()
		_caption.clear()
		_speaking_about = ""
	if not _lines.has(id) or _voice.playing or _quiet > 0.0:
		return
	if _heard.has(id):
		return
	# Once per rooftop visit, including when the player leaves and re-enters the scope.
	_heard[id] = true
	_quiet = QUIET
	_speaking_about = id
	_caption.show_words(str(_lines[id]))
	var path := "res://showcase/scope_voice/%s.ogg" % id
	var clip := AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if clip != null:
		_voice.stream = clip
		_voice.play()
