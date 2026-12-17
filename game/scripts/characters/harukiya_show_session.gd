extends Node3D
## Borrows the existing cast writers and stage instruments for one performance.
const Contacts := preload("res://scripts/characters/harukiya_show_contacts.gd")
const Pose := preload("res://scripts/characters/harukiya_show_pose.gd")
const Transport := preload("res://scripts/characters/harukiya_show_transport.gd")
const Timing := preload("res://scripts/characters/harukiya_ensemble_timing.gd")
const Feel := preload("res://scripts/characters/harukiya_show_feel.gd")
const Motion := preload("res://scripts/characters/harukiya_show_motion.gd")
const Audience := preload("res://scripts/characters/harukiya_show_audience.gd")
## How much of the ordinary breath and sway the stage pose keeps.
const LIFE := .7
const PERFORMERS := ["adela_voss", "lily", "stacy"]
const TRANSFER_SECONDS := .75

signal finished

var _transport: Node3D
var _contacts: RefCounted
var _poses := {}
var _performing := false
var curtain_call := false
var _room: OrisonV2BarRegion
var _standing := {}
var _transition := 0
var _mix_clock := Callable()
var _progress := 0.0
var _timing := Timing.new()
var _feel := Feel.new()
var _motion := Motion.new()
var _audience := Audience.new()


func prepare(room: OrisonV2BarRegion, actors: Dictionary) -> bool:
	if _transport != null or room.destination == null:
		return false
	_room = room
	for id: String in PERFORMERS:
		var actor: Node3D = actors.get(id)
		if not is_instance_valid(actor) or not actor.ready_ok or not actor.is_visible_in_tree():
			return false
	_transport = Transport.new()
	add_child(_transport)
	if not _transport.prepare():
		_clear()
		return false
	_timing.prepare(_transport.score.voices)
	_transport.global_position = room.to_global(_transport.score.anchors.music_source)
	for id: String in PERFORMERS:
		var pose := Pose.new()
		_poses[id] = pose
		if not pose.attach(actors[id]):
			_clear()
			return false
	if not _feel.load_map():
		_clear()
		return false
	_contacts = Contacts.new()
	_contacts.feel = _feel
	if not _contacts.prepare(room, _poses, _transport.score):
		_clear()
		return false
	var bases := {}
	for id: String in PERFORMERS:
		bases[id] = _poses[id].stand.poses.trio
	_motion.prepare(_feel, _transport.score.voices, float(_transport.score.duration), bases)
	_audience.prepare(_feel, _motion)
	_transport.played_at.connect(_seek)
	_transport.ended.connect(_on_end)
	return true


## Who is in the house to play to: residents seated in the room, by id. The
## owner calls this as people come and go; listeners are let go at the end.
func set_listeners(found: Dictionary) -> void:
	if _contacts != null:
		_audience.refresh(found)


func destinations() -> Dictionary:
	return _contacts.placements.duplicate() if _contacts != null else {}


func route(id: String) -> PackedVector3Array:
	var result := PackedVector3Array()
	for point: Vector3 in _transport.score.routes[id]:
		result.append(_room.to_global(point))
	return result


# Signed time at the audio mixer. Negative values leave all or part of
# the physical transfer to play. A score in progress needs contact now.
func start(mix_seconds: float = -TRANSFER_SECONDS, clock := Callable()) -> bool:
	if _contacts == null or _performing or _transition != 0:
		return false
	if not is_finite(mix_seconds) or mix_seconds >= _transport.score.duration:
		return false
	for id: String in PERFORMERS:
		var actor: Node3D = _poses[id].actor
		var approach := route(id)
		if not actor.is_visible_in_tree() or actor.global_position.distance_to(approach[-1]) > .06:
			return false
		if not _transfer_clear(id, actor.global_position, _contacts.placements[id].origin):
			return false
	for id: String in PERFORMERS:
		var pose: SkeletonModifier3D = _poses[id]
		_standing[id] = pose.actor.global_transform
		pose.acquire(_transport.score.voices.get(id, []))
	_transition = 1
	_mix_clock = clock
	_progress = clampf(1.0 + mix_seconds / TRANSFER_SECONDS, 0.0, 1.0)
	_contacts.bass.show()
	if mix_seconds >= 0.0:
		for id: String in PERFORMERS:
			var actor: Node3D = _poses[id].actor
			actor.global_transform = _contacts.placements[id]
			actor.reset_physics_interpolation()
		_play(mix_seconds)
		return _performing
	return true


func _transfer_clear(id: String, from: Vector3, to: Vector3) -> bool:
	var torso := CapsuleShape3D.new()
	torso.radius = .28
	torso.height = .75 if id == "stacy" else 1.0
	var state := PhysicsShapeQueryParameters3D.new()
	state.shape = torso
	state.collision_mask = 1
	# Check the drummer's upper body above the rim, throne and resting sticks.
	# The contact pose brings her legs under the kit and her hands onto the grips.
	var torso_height := 1.19 if id == "stacy" else 1.0
	state.transform.origin = from + Vector3.UP * torso_height
	state.motion = to - from
	var space := _room.get_world_3d().direct_space_state
	var sweep := space.cast_motion(state)
	if sweep.size() != 2 or sweep[0] < 1.0:
		return false
	state.transform.origin += state.motion
	state.motion = Vector3.ZERO
	return space.intersect_shape(state, 1).is_empty()


func _physics_process(delta: float) -> void:
	if _transition == 0:
		return
	_progress = clampf(_progress + float(_transition) * delta / TRANSFER_SECONDS, 0.0, 1.0)
	# During a local pause the club keeps playing. Sample its mixer time
	# before the first audible buffer, even halfway through a transfer.
	var mix := 0.0
	if _transition == 1 and _mix_clock.is_valid():
		mix = _mix_clock.call()
		if not is_finite(mix) or mix >= _transport.score.duration:
			_on_end()
			return
		_progress = clampf(1.0 + mix / TRANSFER_SECONDS, 0.0, 1.0)
	var weight := smoothstep(0.0, 1.0, _progress)
	for id: String in PERFORMERS:
		var origin: Transform3D = _standing[id]
		var pose: SkeletonModifier3D = _poses[id]
		pose.actor.global_transform = origin.interpolate_with(_contacts.placements[id], weight)
		pose.settle(weight, _contacts.state_for(id))
	if _transition == 1 and _progress >= 1.0:
		_play(maxf(0.0, mix))
	elif _transition == -1 and _progress <= 0.0:
		_finish()


func _play(mix_seconds := 0.0) -> void:
	_transition = 0
	for pose: SkeletonModifier3D in _poses.values():
		pose.contact = _contacts.apply
	_performing = true
	if mix_seconds == 0.0:
		_seek(0.0)
	if not _transport.start(mix_seconds):
		_on_end()


func stop() -> void:
	if _performing:
		_transport.stop()
	elif _transition == 1:
		_on_end()


func reset() -> void:
	# Venue shutdown can interrupt a transfer before another physics frame.
	for id: String in _standing:
		var pose: SkeletonModifier3D = _poses.get(id)
		if is_instance_valid(pose) and is_instance_valid(pose.actor):
			pose.actor.global_transform = _standing[id]
	_clear()


# Keep instrument contacts and mouth cues on the unaltered song clock.
# The seated players acknowledge the room a fraction after the bassist.
func _acknowledge(id: String, state: Dictionary, seconds: float) -> void:
	var remaining := float(_transport.score.duration) - seconds
	if remaining > 1.6:
		return
	var delay := .0 if id == "lily" else .075 if id == "adela_voss" else .13
	var t := 1.6 - remaining - delay
	var dip := smoothstep(.0, .56, t) * (1. - smoothstep(.72, 1.31, t))
	var pose: Dictionary = state.pose_data
	# The pianist already leans over the keyboard. Let the upright pair
	# lead from the spine instead of curling their necks into the instruments.
	pose.spine.forward += dip * (10. if id == "adela_voss" else 17.)
	pose.head.nod = float(pose.head.get("nod", 0.)) + 12. * dip
	state.gaze_weight *= 1. - .92 * dip


func _seek(seconds: float) -> void:
	_contacts.seconds = seconds
	var heads := {}
	var work := {}
	for id: String in PERFORMERS:
		var pose: SkeletonModifier3D = _poses[id]
		heads[id] = pose.eye_world() if pose.frames > 0 else _contacts.placements[id].origin + Vector3.UP * 1.2
		work[id] = _contacts.state_for(id).gaze_target
	# The pianist's work is her hands on the keys.
	work["adela_voss"] = _contacts.piano_frame * Vector3(0.0, .70, -.45)
	var points := {"heads": heads, "work": work, "house": _audience.heads(), "eyeline": _contacts.audience_eyeline}
	var lead: Vector3 = heads.adela_voss
	for id: String in PERFORMERS:
		var state: Dictionary = _contacts.state_for(id)
		var look: Dictionary = _motion.gaze(id, seconds, points)
		state.gaze_target = look.head
		state.eye_target = look.eyes
		state.gaze_weight = look.weight
		var cue := _timing.look_to_lead(id, seconds)
		if cue > 0.0:
			state.gaze_target = (state.gaze_target as Vector3).lerp(lead, cue)
			state.eye_target = (state.eye_target as Vector3).lerp(lead, minf(cue * 1.6, 1.0))
			state.gaze_weight = lerpf(float(state.gaze_weight), .55, cue)
		state.pose = "trio_live"
		state.pose_data = _motion.pose(id, seconds)
		if curtain_call:
			_acknowledge(id, state, seconds)
		state.life = LIFE
		state.expression = _motion.face(id, seconds, "adela_voss" if cue > .5 else str(look.kind))
		_poses[id].seek(seconds, state)
	_audience.sample(seconds, heads)


func _on_end() -> void:
	_performing = false
	_audience.release()
	_transition = -1
	for pose: SkeletonModifier3D in _poses.values():
		pose.contact = Callable()
		pose.actor.face.stop_speaking()
		pose.actor.face.step(.25)


func _finish() -> void:
	_clear()
	finished.emit()


func _clear() -> void:
	_transition = 0
	_performing = false
	if is_instance_valid(_transport):
		if _transport.played_at.is_connected(_seek):
			_transport.played_at.disconnect(_seek)
		if _transport.ended.is_connected(_on_end):
			_transport.ended.disconnect(_on_end)
		_transport.stop()
	for pose: SkeletonModifier3D in _poses.values():
		if is_instance_valid(pose):
			pose.release()
			pose.queue_free()
	_poses.clear()
	_standing.clear()
	_audience.release()
	if _contacts != null:
		_contacts.release()
		_contacts = null
	if is_instance_valid(_transport):
		_transport.queue_free()
		_transport = null


func _exit_tree() -> void:
	_clear()
