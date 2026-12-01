class_name OrisonAudioPolicy
extends Node
## Presentation policy for source-owned facts. Callers decide what happened;
## this node only resolves bus, voice, priority, cooldown and diagnostics.

signal cue_presented(cue_id: StringName, snapshot: Dictionary)
signal cue_refused(cue_id: StringName, reason: String)

const CATALOG_PATH := "res://data/audio_cues.json"
const VOICE_CAP := 16
const EVENT_HISTORY_CAP := 256
const REQUIRED_FIELDS := ["stream_key", "purpose", "bus", "priority",
		"volume_db", "unit_size", "max_distance", "cooldown",
		"max_instances", "caption", "graph_transmitted"]
const BUS_SPECS := [
	["Gameplay", "Master"],
	["Interaction", "Gameplay"],
	["State", "Gameplay"],
	["Navigation", "Gameplay"],
	["Hazard", "Gameplay"],
	["Voice", "Master"],
	["Dialogue", "Voice"],
	["Telephone", "Voice"],
	["World", "Master"],
	["RoomTone", "World"],
	["Architecture", "World"],
	["Weather", "World"],
	["Machinery", "World"],
	["Broadcast", "World"],
	["Music", "Master"],
	["Diegetic", "Music"],
	["Nondiegetic", "Music"],
	["UI", "Master"],
]
const MIX_STATES := {
	"normal": {},
	"dialogue": {"World":-5.0, "Music":-8.0, "Gameplay":-1.5},
	"telephone": {"World":-7.0, "Music":-10.0, "Gameplay":-3.0,
			"Telephone":1.5},
	"stopped_ears": {"World":-14.0, "Gameplay":-10.0, "Music":-6.0, "Navigation":-6.0},
	"sleep_onset": {"World":-4.0, "Music":-9.0, "Navigation":-2.0},
	"dream_embrace": {"World":-8.0, "Music":-12.0, "Gameplay":-4.0,
			"Hazard":1.0},
	"paused": {"World":-10.0, "Gameplay":-10.0, "Music":-6.0},
}

var cues: Dictionary = {}
var errors: Array[String] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_state: Array[Dictionary] = []
var _source_streams: Dictionary = {}
var _last_presented: Dictionary = {}
var _mix_requests: Dictionary = {}
var _event_history: Array[Dictionary] = []
var _clock := 0.0
var _presented := 0
var _refused := 0
var _stolen := 0
var _listener: Node3D
var _caption_layer: CanvasLayer


## The caption layer the game speaks through (cues and sung lyrics).
func caption_layer() -> CanvasLayer:
	return _caption_layer


func _ready() -> void:
	name = "AudioPolicy"
	if not setup():
		for error in errors:
			push_error("AudioPolicy: %s" % error)
	_caption_layer = preload("res://scripts/ui/audio_caption_layer.gd").new()
	_caption_layer.name = "AudioCaptionLayer"
	add_child(_caption_layer)
	_caption_layer.call("listen_to", self)
	var radio_lyrics := preload("res://scripts/audio/radio_song_captions.gd").new()
	radio_lyrics.name = "RadioSongCaptions"
	add_child(radio_lyrics)
	# Nothing in the game uses audio reverb areas, so no 3D voice looks for one.
	get_tree().node_added.connect(_no_reverb_area_query)


## Lily 2026-11-24, ruling audio3d_simplify_20261124 (A): the game has no
## reverb Area3Ds, so a 3D voice's per-tick area lookup only ever finds nothing.
func _no_reverb_area_query(node: Node) -> void:
	if node is AudioStreamPlayer3D:
		(node as AudioStreamPlayer3D).area_mask = 0


## Same ruling: a machinery loop held at or below SILENT_LOOP_DB is stopped,
## not played inaudibly, and resumes when its owner fades it up. Only the
## loops this gate stopped are restarted; an owner's own stop() stands.
const SILENT_LOOP_DB := -55.0
const SILENT_LOOP_CHECK_SECONDS := .25
## Watched loops by instance id; the autoload outlives every world, so a retired
## voice's entry (and its gated mark) is dropped together, never left behind.
var _silent_loops: Dictionary[int, WeakRef] = {}
var _gated: Dictionary[int, bool] = {}
var _silent_loop_age := 0.0


func gate_silent_loop(voice: AudioStreamPlayer3D) -> void:
	if voice == null: return
	var id := voice.get_instance_id()
	if _silent_loops.has(id): return
	_silent_loops[id] = weakref(voice)
	_apply_silent_gate(id, voice)


func _apply_silent_gate(id: int, voice: AudioStreamPlayer3D) -> void:
	if voice.volume_db <= SILENT_LOOP_DB:
		if voice.playing:
			voice.stop()
			_gated[id] = true
	elif _gated.has(id):
		_gated.erase(id)
		if not voice.playing and voice.is_inside_tree(): voice.play()


func _gate_silent_loops() -> void:
	for id: int in _silent_loops.keys():
		var voice := _silent_loops[id].get_ref() as AudioStreamPlayer3D
		if voice == null:
			_silent_loops.erase(id)
			_gated.erase(id)
			continue
		if not voice.is_inside_tree(): continue
		_apply_silent_gate(id, voice)


func setup(catalog_path := CATALOG_PATH, build_voices := true) -> bool:
	errors.clear()
	_load_catalog(catalog_path)
	ensure_bus_tree()
	GameBoot.apply_audio_settings(false)
	if build_voices and _voices.is_empty():
		_build_voice_pool()
	return errors.is_empty()


func _process(delta: float) -> void:
	_clock += delta
	_silent_loop_age += delta
	if _silent_loop_age >= SILENT_LOOP_CHECK_SECONDS:
		_silent_loop_age = 0.0
		_gate_silent_loops()


func bind_listener(listener: Node3D) -> void:
	_listener = listener


func ensure_bus_tree() -> void:
	for spec in BUS_SPECS:
		var bus_name: String = spec[0]
		var parent_name: String = spec[1]
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, parent_name)


func present_3d(cue_id: StringName, at: Vector3, strength := 1.0,
		source_id := &"") -> bool:
	if not is_instance_valid(_listener):
		_listener = get_tree().get_first_node_in_group("player_controller") \
				as Node3D
	if not cues.has(cue_id):
		return _refuse(cue_id, "unknown_cue")
	if _voices.is_empty():
		return _refuse(cue_id, "no_voice_pool")
	var cue: Dictionary = cues[cue_id]
	var cooldown := float(cue.cooldown)
	var cooldown_key := "%s|%s" % [cue_id, source_id]
	if cooldown > 0.0 and _clock - float(_last_presented.get(
			cooldown_key, -INF)) < cooldown:
		return _refuse(cue_id, "cooldown")
	var active_same := 0
	for state in _voice_state:
		if float(state.until) > _clock and state.cue_id == cue_id:
			active_same += 1
	if active_same >= int(cue.max_instances):
		return _refuse(cue_id, "instance_limit")
	var slot := _choose_voice(int(cue.priority))
	if slot < 0:
		return _refuse(cue_id, "lower_than_active_budget")
	var voice := _voices[slot]
	var previous: Dictionary = _voice_state[slot]
	if float(previous.until) > _clock:
		_stolen += 1
	if previous.get("cue_id", &"") != &"":
		# Replacing a queued 3D Vorbis playback before its physics update
		# retains the old decoder in Godot 4.7. Retire the occupied slot just
		# as release_source does; keep the same voice cap and policy counts.
		voice.stop()
		voice.stream=null
		voice.free()
		voice=_make_voice(slot)
		_voices[slot]=voice
	var stream := PropAudio.get_stream(str(cue.stream_key))
	if stream == null:
		return _refuse(cue_id, "missing_stream")
	if source_id!=&"":
		if not _source_streams.has(source_id):_source_streams[source_id]={}
		_source_streams[source_id][cue_id]={"key":str(cue.stream_key),"stream":weakref(stream)}
	voice.stream = stream
	voice.bus = str(cue.bus)
	voice.global_position = at
	voice.volume_db = float(cue.volume_db) + linear_to_db(
			clampf(strength, 0.05, 1.0))
	voice.unit_size = float(cue.unit_size)
	voice.max_distance = float(cue.max_distance)
	voice.pitch_scale = float(cue.get("pitch_scale", 1.0))
	voice.play()
	var duration := maxf(0.05, stream.get_length())
	_voice_state[slot] = {"cue_id":cue_id, "priority":int(cue.priority),
			"until":_clock + duration, "source_id":source_id}
	_last_presented[cooldown_key] = _clock
	_presented += 1
	var snapshot := {"slot":slot, "cue_id":cue_id, "source_id":source_id,
			"purpose":str(cue.purpose), "bus":str(cue.bus), "at":at,
			"priority":int(cue.priority), "caption":str(cue.caption),
			"outcome":"presented", "at_second":_clock,
			"listener_distance":_listener.global_position.distance_to(at)
					if is_instance_valid(_listener) else -1.0}
	snapshot["sector"] = relative_sector(_listener, at)
	_record_event(snapshot)
	cue_presented.emit(cue_id, snapshot)
	return true


## Migration seam for a source that must retain a bespoke player (a held loop,
## physically timed machine, or procedural stream). Call only after the source
## actually starts playback. Policy publishes diagnostics and caption parity
## but deliberately allocates no duplicate voice and cannot veto source truth.
func observe_existing_3d(cue_id: StringName, at: Vector3,
		source_id := &"") -> bool:
	if not cues.has(cue_id):
		return _refuse(cue_id, "unknown_observed_cue")
	if not is_instance_valid(_listener):
		_listener = get_tree().get_first_node_in_group("player_controller") \
				as Node3D
	var cue_data: Dictionary = cues[cue_id]
	_presented += 1
	var snapshot := {"cue_id":cue_id, "source_id":source_id,
			"purpose":str(cue_data.purpose), "bus":str(cue_data.bus), "at":at,
			"priority":int(cue_data.priority), "caption":str(cue_data.caption),
			"outcome":"observed_existing", "at_second":_clock,
			"listener_distance":_listener.global_position.distance_to(at)
					if is_instance_valid(_listener) else -1.0}
	snapshot["sector"] = relative_sector(_listener, at)
	_record_event(snapshot)
	cue_presented.emit(cue_id, snapshot)
	return true


static func relative_sector(listener: Node3D, at: Vector3) -> String:
	if not is_instance_valid(listener):
		return ""
	var delta := at - listener.global_position
	if delta.length() < 0.75:
		return "HERE"
	var right := listener.global_transform.basis.x.normalized()
	var forward := -listener.global_transform.basis.z.normalized()
	var angle := rad_to_deg(atan2(delta.dot(right), delta.dot(forward)))
	var index := wrapi(roundi(angle / 45.0), -4, 4)
	return {
		-4:"BEHIND", -3:"BEHIND LEFT", -2:"LEFT", -1:"AHEAD LEFT",
		0:"AHEAD", 1:"AHEAD RIGHT", 2:"RIGHT", 3:"BEHIND RIGHT",
	}.get(index, "BEHIND")


func advance_for_test(seconds: float) -> void:
	_clock += maxf(0.0, seconds)


func stop_source(source_id: StringName, cue_id := StringName()) -> int:
	if source_id == &"":
		return 0
	var stopped := 0
	for i in _voice_state.size():
		var state: Dictionary = _voice_state[i]
		if float(state.until) <= _clock or state.source_id != source_id:
			continue
		if cue_id != &"" and state.cue_id != cue_id:
			continue
		_voices[i].stop()
		_voice_state[i] = {"cue_id":&"", "priority":-1, "until":_clock,
				"source_id":&""}
		stopped += 1
		_record_event({"cue_id":state.cue_id, "source_id":source_id,
				"outcome":"stopped", "at_second":_clock})
	return stopped


## Retire every pooled voice owned by one semantic source. Unlike
## `stop_source`, this is an ownership/teardown operation: it also detaches
## an already-finished stream, releases the matching PropAudio cache entry,
## and forgets the source's cooldown keys. It deliberately walks the policy's
## own slot table; callers never need to know pooled-node names.
func release_source(source_id: StringName, cue_id := StringName()) -> int:
	if source_id == &"":
		return 0
	var released := 0
	for i in _voice_state.size():
		var state: Dictionary = _voice_state[i]
		if state.get("source_id", &"") != source_id:
			continue
		var owned_cue := StringName(state.get("cue_id", &""))
		if cue_id != &"" and owned_cue != cue_id:
			continue
		# A duration may have elapsed while the pooled player still owns its
		# stream. Release by semantic ownership, not only by active playback.
		if i < _voices.size() and is_instance_valid(_voices[i]):
			var voice := _voices[i]
			var stream := voice.stream
			voice.stop()
			voice.stream = null
			var cue_data: Dictionary = cues.get(owned_cue, {})
			var stream_key := str(cue_data.get("stream_key", ""))
			if stream != null and not stream_key.is_empty():
				PropAudio.release_stream(stream_key, stream)
			# Godot 4.7 retains a queued 3D playback if it is stopped before
			# its first physics update. Retire the player with this source;
			# replace only its slot so other owners and the voice cap survive.
			voice.free()
			_voices[i] = _make_voice(i)
		_voice_state[i] = {"cue_id":&"", "priority":-1, "until":_clock,
				"source_id":&""}
		released += 1
		_record_event({"cue_id":owned_cue, "source_id":source_id,
				"outcome":"released", "at_second":_clock})
	_clear_source_cooldowns(source_id, cue_id)
	# A voice may have been reused since this owner's earlier cue. Its cache
	# ownership must survive slot replacement without retaining the resource.
	var remembered: Dictionary=_source_streams.get(source_id,{})
	for owned_cue: StringName in remembered.keys():
		if cue_id!=&"" and owned_cue!=cue_id:continue
		var entry: Dictionary=remembered[owned_cue]
		var stream: AudioStream=(entry.stream as WeakRef).get_ref() as AudioStream
		if stream!=null:PropAudio.release_stream(str(entry.key),stream)
		remembered.erase(owned_cue)
	if remembered.is_empty():_source_streams.erase(source_id)
	return released


func active_voice(source_id: StringName,
		cue_id := StringName()) -> AudioStreamPlayer3D:
	for i in _voice_state.size():
		var state: Dictionary = _voice_state[i]
		if float(state.until) <= _clock or state.source_id != source_id:
			continue
		if cue_id == &"" or state.cue_id == cue_id:
			return _voices[i]
	return null


func cue(cue_id: StringName) -> Dictionary:
	return (cues.get(cue_id, {}) as Dictionary).duplicate(true)


func request_mix(owner_id: StringName, state_name: StringName,
		weight := 1.0) -> bool:
	if owner_id == &"" or not MIX_STATES.has(state_name):
		return false
	_mix_requests[owner_id] = {"state":state_name,
			"weight":clampf(weight, 0.0, 1.0)}
	_apply_mix()
	return true


func release_mix(owner_id: StringName) -> bool:
	if not _mix_requests.erase(owner_id):
		return false
	_apply_mix()
	return true


func reapply_mix() -> void:
	_apply_mix()


func mix_snapshot() -> Dictionary:
	var buses := {}
	for spec in BUS_SPECS:
		var bus_name: String = spec[0]
		var index := AudioServer.get_bus_index(bus_name)
		buses[bus_name] = AudioServer.get_bus_volume_db(index) if index >= 0 \
				else -INF
	return {"requests":_mix_requests.duplicate(true), "buses":buses}


func event_history() -> Array[Dictionary]:
	return _event_history.duplicate(true)


func clear_diagnostics() -> void:
	_event_history.clear()
	_presented = 0
	_refused = 0
	_stolen = 0


func census() -> Dictionary:
	var active := 0
	for state in _voice_state:
		if float(state.until) > _clock:
			active += 1
	return {"voices":_voices.size(), "active":active,
			"presented":_presented, "refused":_refused, "stolen":_stolen,
			"catalog_size":cues.size(), "mix_requests":_mix_requests.size(),
			"history":_event_history.size(),
			"errors":errors.duplicate()}


func _load_catalog(path: String) -> void:
	cues.clear()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("catalog_missing:%s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or int(parsed.get("schema_version", 0)) != 1:
		errors.append("catalog_schema")
		return
	var records: Dictionary = parsed.get("cues", {})
	for raw_id in records:
		var cue_id := StringName(str(raw_id))
		var record: Variant = records[raw_id]
		if not record is Dictionary:
			errors.append("%s:not_dictionary" % cue_id)
			continue
		var missing: Array[String] = []
		for field in REQUIRED_FIELDS:
			if not record.has(field):
				missing.append(field)
		if not missing.is_empty():
			errors.append("%s:missing:%s" % [cue_id, ",".join(missing)])
			continue
		if not _known_bus(str(record.bus)):
			errors.append("%s:unknown_bus:%s" % [cue_id, record.bus])
			continue
		if int(record.max_instances) < 1 or float(record.max_distance) <= 0.0:
			errors.append("%s:invalid_limits" % cue_id)
			continue
		cues[cue_id] = (record as Dictionary).duplicate(true)


func _known_bus(bus_name: String) -> bool:
	for spec in BUS_SPECS:
		if spec[0] == bus_name:
			return true
	return false


func _build_voice_pool() -> void:
	for i in VOICE_CAP:
		_voices.append(_make_voice(i))
		_voice_state.append({"cue_id":&"", "priority":-1, "until":0.0,
				"source_id":&""})


func _make_voice(slot: int) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = "PolicyVoice%02d" % slot
	# A presented cue replaces the idle role with its catalog bus.
	voice.bus = "State"
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	voice.panning_strength = 1.0
	add_child(voice)
	return voice


func _choose_voice(wanted_priority: int) -> int:
	for i in _voice_state.size():
		if float(_voice_state[i].until) <= _clock:
			return i
	var weakest := 0
	for i in range(1, _voice_state.size()):
		if int(_voice_state[i].priority) < int(_voice_state[weakest].priority):
			weakest = i
	if wanted_priority <= int(_voice_state[weakest].priority):
		return -1
	return weakest


func _clear_source_cooldowns(source_id: StringName,
		cue_id: StringName) -> void:
	var exact := "%s|%s" % [cue_id, source_id]
	var suffix := "|%s" % source_id
	for key: Variant in _last_presented.keys():
		var text := str(key)
		if (cue_id != &"" and text == exact) \
				or (cue_id == &"" and text.ends_with(suffix)):
			_last_presented.erase(key)


func _apply_mix() -> void:
	var ducks := {}
	var boosts := {}
	for spec in BUS_SPECS:
		ducks[spec[0]] = 0.0
		boosts[spec[0]] = 0.0
	for request in _mix_requests.values():
		var state: Dictionary = MIX_STATES.get(request.state, {})
		var weight := float(request.weight)
		for bus_name in state:
			var wanted := float(state[bus_name]) * weight
			if wanted < 0.0:
				ducks[bus_name] = minf(float(ducks.get(bus_name, 0.0)), wanted)
			else:
				boosts[bus_name] = maxf(float(boosts.get(bus_name, 0.0)), wanted)
	for bus_name in ducks:
		var index := AudioServer.get_bus_index(str(bus_name))
		if index >= 0:
			var duck := float(ducks[bus_name])
			# A requested duck always wins over a focus boost on the same bus.
			var offset := duck if duck < 0.0 else float(boosts[bus_name])
			AudioServer.set_bus_volume_db(index,
					GameBoot.audio_bus_db(str(bus_name)) + offset)


func _refuse(cue_id: StringName, reason: String) -> bool:
	_refused += 1
	_record_event({"cue_id":cue_id, "outcome":"refused", "reason":reason,
			"at_second":_clock})
	cue_refused.emit(cue_id, reason)
	return false


func _record_event(event: Dictionary) -> void:
	if str(event.get("outcome", "")) == "observed_existing" \
			and not _event_history.is_empty():
		var previous: Dictionary = _event_history[-1]
		if str(previous.get("outcome", "")) == "observed_existing" \
				and previous.get("cue_id") == event.get("cue_id") \
				and previous.get("source_id") == event.get("source_id"):
			previous["occurrences"] = int(previous.get("occurrences", 1)) + 1
			previous["last_second"] = float(event.get("at_second", _clock))
			previous["at"] = event.get("at", previous.get("at", Vector3.ZERO))
			previous["sector"] = event.get("sector", previous.get("sector", ""))
			previous["listener_distance"] = event.get("listener_distance",
					previous.get("listener_distance", -1.0))
			return
	_event_history.append(event.duplicate(true))
	if _event_history.size() > EVENT_HISTORY_CAP:
		_event_history.pop_front()
