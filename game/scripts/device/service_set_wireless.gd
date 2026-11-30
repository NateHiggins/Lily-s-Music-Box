extends Node
## The service set's own wireless (Lily, radio_player_form_20261129): knobs on
## the set itself. R, or the existing radio switch, is power. Beside it a
## selector steps through the records unlocked in the record library, a
## play/stop knob and a volume knob. The player turns them in the close look
## (RUL-013 direct manipulation: grab, motion within detents, release); on a
## controller the D-pad steps the selector and A plays.
##
## The house broadcast stays the one station (OrisonV2Broadcast) and the
## record library stays the one authority for what the player holds. Playing
## asks the station for the selected record, exactly as the library's own list
## does, and puts this set's speaker on the air. Stop takes it off the air.
## Power off silences it; power on with the knob at play rejoins the station.

const Broadcast := preload("res://scripts/audio/orison_v2_broadcast.gd")

## One detent per record, twelve to a turn.
const SELECT_STEP := TAU / 12.0
## The play knob has two stops: stop at zero, play here.
const PLAY_ANGLE := 1.0
## The volume knob sweeps three quarters of a turn.
const VOLUME_SWEEP := 4.7
const VOLUME_FLOOR_DB := -42.0
const VOLUME_TOP_DB := -8.0
const SELECT_PIXELS_PER_DETENT := 48.0
const KEYS := ["wireless_select", "wireless_play", "wireless_volume"]

var carrier: Node
var device: Node
var knobs: Dictionary = {}
var speaker: AudioStreamPlayer3D
var selected := 0
var playing := false
var volume := 0.5
var held := ""
var _click: AudioStreamPlayer3D


func setup(owner: Node, set_device: Node, parts: Dictionary, speaker_parent: Node3D) -> void:
	carrier = owner
	device = set_device
	knobs = parts
	speaker = AudioStreamPlayer3D.new()
	speaker.name = "WirelessSpeaker"
	speaker.bus = &"Broadcast"
	speaker.unit_size = 1.2
	speaker.max_distance = 8.0
	speaker_parent.add_child(speaker)
	_click = AudioStreamPlayer3D.new()
	_click.name = "WirelessDetent"
	_click.stream = PropAudio.get_stream("tick")
	_click.volume_db = -30.0
	_click.unit_size = .6
	speaker_parent.add_child(_click)
	if device != null and device.has_signal("power_changed"):
		device.power_changed.connect(_on_power_changed)
	var library := _library()
	if library != null and library.has_signal("library_changed"):
		library.library_changed.connect(_on_library_changed)
	_pose_all()


func _exit_tree() -> void:
	if speaker != null:
		Broadcast.leave(speaker)


# --- the records ------------------------------------------------------------

func _library() -> Node:
	return get_tree().get_first_node_in_group("music_director") if is_inside_tree() else null


## The records the selector steps through: the library's, in the order shared.
func records() -> Array:
	var library := _library()
	return library.library() if library != null else []


func selected_record() -> String:
	var held_records := records()
	return str(held_records[selected]) if selected < held_records.size() else ""


func record_title(record_id: String) -> String:
	var library := _library()
	if library == null:
		return record_id
	var track: Dictionary = library.catalog.get("tracks", {}).get(record_id, {})
	return str(track.get("title", record_id))


func powered() -> bool:
	return device != null and bool(device.radio_powered)


## The set's speaker is on the air: powered, play down, and joined.
func heard() -> bool:
	return speaker != null and speaker.has_meta("broadcast_on")


## One line for the paper's footer while the set is powered: which record the
## selector is on, whether it is playing, and the volume from 0 to 10. The
## knobs sit on the set's side, seen edge on in the close look, so each one's
## turn shows here.
func footer_line() -> String:
	if not powered():
		return ""
	var record := selected_record()
	if record.is_empty():
		return ""
	var title := record_title(record).to_upper()
	if title.length() > 24:
		title = title.left(23) + "."
	return "WIRELESS %d/%d  %s  %s  VOL %d" % [selected + 1, records().size(),
			title, "PLAYING" if playing else "STOPPED", roundi(volume * 10.0)]


# --- the controls -------------------------------------------------------------

## Steps the selector one detent (the controller's D-pad). The knob turns.
func step_selector(direction: int) -> bool:
	if held != "" or direction == 0:
		return false
	return _select(selected + signi(direction))


## Play or stop (the controller's A). The knob turns to its other stop.
func toggle_play() -> bool:
	if held != "":
		return false
	_set_playing(not playing)
	_pose_all()
	return true


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	_pose_all()


func _select(index: int) -> bool:
	var count := records().size()
	if count == 0:
		return false
	index = clampi(index, 0, count - 1)
	if index == selected:
		_pose_all()
		return false
	selected = index
	_click.play()
	if playing and powered():
		_request_selected()
	_pose_all()
	return true


func _set_playing(on: bool) -> void:
	if on == playing:
		return
	playing = on
	_click.play()
	if playing:
		if powered():
			_request_selected()
	else:
		Broadcast.leave(speaker)


## Asks the station for the selected record through the library, then puts
## this set on the air at the record's first bar.
func _request_selected() -> void:
	var library := _library()
	var record := selected_record()
	if library != null and not record.is_empty():
		library.play_track(record, "SERVICE SET")
	Broadcast.join(speaker, _volume_db())


func _volume_db() -> float:
	if volume <= .001:
		return -80.0
	return lerpf(VOLUME_FLOOR_DB, VOLUME_TOP_DB, sqrt(volume))


func _apply_volume() -> void:
	var db := _volume_db()
	speaker.set_meta("broadcast_db", db)
	if speaker.has_meta("broadcast_record"):
		speaker.volume_db = db


func _on_power_changed(on: bool) -> void:
	if not on:
		Broadcast.leave(speaker)
	elif playing:
		# Power returns to the live station; the selector is not a new request.
		Broadcast.join(speaker, _volume_db())


func _on_library_changed() -> void:
	selected = clampi(selected, 0, maxi(0, records().size() - 1))
	_pose_all()


# --- the hand (ServiceSetHand delegates its wireless knobs here) ---------------

func limits(key: String) -> Vector2:
	match key:
		"wireless_select":
			return Vector2(0.0, maxf(SELECT_STEP * .25, SELECT_STEP * (records().size() - 1)))
		"wireless_play":
			return Vector2(0.0, PLAY_ANGLE)
		_:
			return Vector2(0.0, VOLUME_SWEEP)


func gesture_pixels(key: String) -> float:
	match key:
		"wireless_select":
			return maxf(SELECT_PIXELS_PER_DETENT * .25, SELECT_PIXELS_PER_DETENT * (records().size() - 1))
		"wireless_play":
			return 70.0
		_:
			return 220.0


func begin(key: String) -> bool:
	if held != "" or not knobs.has(key):
		return false
	held = key
	return true


func end() -> void:
	held = ""
	# Released, a knob settles into the detent it is nearest.
	_pose_all()


func read(key: String) -> float:
	return (knobs[key] as Node3D).rotation.x


func write(value: float, key: String) -> void:
	if held != key or not is_finite(value):
		return
	var bounds := limits(key)
	value = clampf(value, bounds.x, bounds.y)
	(knobs[key] as Node3D).rotation.x = value
	match key:
		"wireless_select":
			var index := clampi(roundi(value / SELECT_STEP), 0, maxi(0, records().size() - 1))
			if index != selected:
				selected = index
				_click.play()
				if playing and powered():
					_request_selected()
		"wireless_play":
			_set_playing(value > PLAY_ANGLE * .5)
		_:
			volume = clampf(value / VOLUME_SWEEP, 0.0, 1.0)
			_apply_volume()


## Puts every knob the hand is not holding at its detent.
func _pose_all() -> void:
	for key: String in knobs:
		if key == held:
			continue
		var knob := knobs[key] as Node3D
		match key:
			"wireless_select":
				knob.rotation.x = SELECT_STEP * selected
			"wireless_play":
				knob.rotation.x = PLAY_ANGLE if playing else 0.0
			_:
				knob.rotation.x = volume * VOLUME_SWEEP
