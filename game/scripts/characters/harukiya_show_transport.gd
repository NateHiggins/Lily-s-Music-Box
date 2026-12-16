extends Node3D
## Spatial playback for the Harukiya stage. The cast samples the player clock.
const Score := preload("res://scripts/characters/harukiya_show_score.gd")
const Timing := preload("res://scripts/characters/harukiya_ensemble_timing.gd")

signal played_at(seconds: float)
signal ended

var score := Score.new()
var _player: AudioStreamPlayer3D
var _running := false
var _movie := false
var _frame := 0
var _fps := 0
var _latency := 0.0
var _seconds := 0.0
## Lyric captions for the song, heard within the stage speaker's reach (the show and the finale alike).
var _captions := SongCaptions.new("pull_up_a_chair")


func _ready() -> void:
	_player = AudioStreamPlayer3D.new()
	_player.stream = Score.SONG
	_player.bus = &"Diegetic"
	_player.unit_size = 4.0
	_player.max_distance = 26.0
	_player.volume_db = -8.0
	_player.finished.connect(_stream_finished)
	add_child(_player)
	set_process(false)


func prepare() -> bool:
	return score.duration > 0.0 or score.load_score()


func start(mix_seconds := 0.0) -> bool:
	if _running or not is_instance_valid(_player) or not prepare():
		return false
	if not is_finite(mix_seconds) or mix_seconds < 0.0 or mix_seconds >= score.duration:
		return false
	_running = true
	_movie = not Engine.get_write_movie_path().is_empty()
	_frame = 0
	if _movie:
		# The capture launcher sets this alongside --fixed-fps. MovieWriter
		# advances one frame per iteration even when the process delta clamps.
		_fps = int(OS.get_environment("ORISON_FILM_FPS"))
		if _fps <= 0:
			var args := OS.get_cmdline_args()
			var index := args.find("--fixed-fps")
			_fps = int(args[index + 1]) if index >= 0 and index + 1 < args.size() else int(ProjectSettings.get_setting("editor/movie_writer/fps", 60))
		if _fps <= 0:
			_running = false
			return false
		_frame = roundi(mix_seconds * _fps)
	_latency = 0.0 if _movie else AudioServer.get_output_latency()
	_seconds = maxf(0.0, mix_seconds - _latency)
	# Queue the correct sample directly. A play-then-seek can leak the opening
	# through the audio thread and sample the first camera and mouth cues.
	_player.play(mix_seconds)
	set_process(true)
	if mix_seconds > 0.0:
		played_at.emit(_seconds)
		if not _movie:
			_captions.update(_seconds, _heard())
	return true


func stop() -> void:
	if not _running:
		return
	_running = false
	set_process(false)
	_player.stop()
	_captions.update(0.0, false)
	ended.emit()


func _stream_finished() -> void:
	if not _movie and _running:
		played_at.emit(score.duration)
		stop()


func _process(_delta: float) -> void:
	if not _running:
		return
	if _movie:
		_seconds = Timing.frame_seconds(_frame, _fps, score.duration)
		_frame += 1
		played_at.emit(_seconds)
		if _seconds >= score.duration:
			stop()
	elif _player.playing:
		_seconds = Timing.audible_seconds(_seconds, _player.get_playback_position(),
				AudioServer.get_time_since_last_mix(), _latency, score.duration)
		played_at.emit(_seconds)
		_captions.update(_seconds, _heard())


func _heard() -> bool:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	return camera != null and camera.global_position.distance_to(_player.global_position) <= _player.max_distance
