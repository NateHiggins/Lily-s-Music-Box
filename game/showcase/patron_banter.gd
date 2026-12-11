extends Node
## After the show, each of the five seated patrons has three authored lines
## (Lily, 2026-12-11: "give the bar patrons some provocative behavior and
## lines"). A patron speaks when the visitor is within 2.5 m and has looked at
## them for half a second; the lines play once each, in order, then they are
## quiet. Gesture uses what the residents already have: their attention owner
## holds the visitor's eye, the face takes an authored expression, and the
## mouth moves for the length of the line. No new rig, no new pose.
const Lines := preload("res://showcase/showcase_lines.gd")
const REACH := 2.5
const DWELL := 0.5
## Between one patron's lines, so a single stare does not empty them.
const BETWEEN := 4.0
## The cone, in cosine, that counts as looking at a seated head.
const LOOK_COS := 0.965
const PEOPLE := {
	"evelyn_marsh": {"key": "evelyn", "name": "Evelyn Marsh", "faces": ["interest", "amusement", "frustration"]},
	"cam_ortiz": {"key": "cam", "name": "Cam Ortiz", "faces": ["interest", "amusement", "surprise"]},
	"juno_kells": {"key": "juno", "name": "Juno Kells", "faces": ["neutral", "amusement", "interest"]},
	"lena_ortiz": {"key": "lena", "name": "Lena Ortiz", "faces": ["interest", "amusement", "concern"]},
	"peter_wren": {"key": "peter", "name": "Peter Wren", "faces": ["concern", "interest", "recognition"]},
}

signal third_line_heard(resident: String)

var world: OrisonV2RuntimeRoot
var player: PlayerController
var post: Node
var active := false
## Another voice holds the room (Vantry mid-comment); no patron starts over it.
var busy: Callable = func() -> bool: return false
var speaking := ""
var _said := {}
var _rest := {}
var _dwell := 0.0
var _held := ""
var _left := 0.0
var _voice := AudioStreamPlayer3D.new()
var _strips := {}
var _prior := {}
var _bones := {}
var _head_memo := {}


func setup(runtime: OrisonV2RuntimeRoot, viewer: PlayerController, aftershow: Node) -> void:
	world = runtime
	player = viewer
	post = aftershow
	_voice.bus = &"Dialogue"
	_voice.unit_size = 3.0
	add_child(_voice)
	for id: String in PEOPLE:
		_said[id] = 0
		_rest[id] = 0.0
		var strip: CanvasLayer = Lines.subtitle(PEOPLE[id].name)
		strip.visible = false
		add_child(strip)
		_strips[id] = strip


func _body(id: String) -> Node3D:
	var owner: Node = world.resident_routes.get(id)
	if not is_instance_valid(owner):
		return null
	var actor := owner.get("actor") as Node3D
	return actor if is_instance_valid(actor) and actor.is_visible_in_tree() else null


## The visible seated head is the aim authority: the skeleton's head bone,
## not the route origin (a seat can sit well away from the actor's root).
## The skeleton and bone index are cached per body (cast_body.skeleton, no
## tree scans), and each head is computed at most once per frame.
func _head(actor: Node3D) -> Vector3:
	var frame := Engine.get_process_frames()
	var key := actor.get_instance_id()
	var memo: Array = _head_memo.get(key, [])
	if not memo.is_empty() and memo[0] == frame:
		return memo[1]
	var bone: Array = _bones.get(key, [])
	if bone.is_empty() or not is_instance_valid(bone[0]):
		bone = _bind_head(actor)
		_bones[key] = bone
	var at: Vector3 = actor.global_position + Vector3.UP * 1.12
	if not bone.is_empty() and bone[1] >= 0:
		var skeleton: Skeleton3D = bone[0]
		at = skeleton.global_transform * skeleton.get_bone_global_pose(bone[1]).origin + Vector3.UP * .06
	_head_memo[key] = [frame, at]
	return at


## Once per body (again only if the body is rebuilt): its skeleton and head bone.
func _bind_head(actor: Node3D) -> Array:
	var body: Node = actor.get("cast_body")
	var skeleton: Skeleton3D = body.get("skeleton") if is_instance_valid(body) else null
	if skeleton == null:
		return []
	for name: String in ["head", "Head", "DEF-head", "mixamorig:Head"]:
		var index := skeleton.find_bone(name)
		if index >= 0:
			return [skeleton, index]
	return [skeleton, -1]


## The patron in view who still has something to say, for the floor hint.
func aimed_name() -> String:
	return str(PEOPLE[_held].name) if not _held.is_empty() and speaking.is_empty() and _said[_held] < 3 else ""


## Nothing else is speaking or open, and the visitor is free on the floor.
func quiet() -> bool:
	return speaking.is_empty()


func _blocked() -> bool:
	return not active or not is_instance_valid(post) or not post.active or post._open_exhibit() != null or get_tree().paused


func _process(delta: float) -> void:
	for id: String in _rest:
		_rest[id] = maxf(0.0, _rest[id] - delta)
	if not speaking.is_empty():
		_left -= delta
		var actor := _body(speaking)
		if actor != null:
			_attend(actor, player.camera.global_position)
		if _left <= 0.0 or _blocked():
			_finish()
		return
	if _blocked():
		_dwell = 0.0
		return
	var looked := _looked_at()
	if looked != _held:
		_held = looked
		_dwell = 0.0
		return
	if looked.is_empty():
		return
	_dwell += delta
	if _dwell >= DWELL and _rest[looked] <= 0.0 and _said[looked] < 3 and not busy.call():
		_speak(looked)


func _looked_at() -> String:
	var eye := player.camera.global_position
	var ray := -player.camera.global_basis.z
	var best := ""
	var best_cos := LOOK_COS
	for id: String in PEOPLE:
		if _said[id] >= 3:
			continue
		var actor := _body(id)
		if actor == null:
			continue
		var to := _head(actor) - eye
		if to.length() > REACH:
			continue
		var facing := ray.dot(to.normalized())
		if facing > best_cos and _in_sight(eye, actor):
			best_cos = facing
			best = id
	return best


## Not through a wall, a rail or another seated body: the first thing on the
## line from the eye must be this patron (or nothing before their head).
func _in_sight(eye: Vector3, actor: Node3D) -> bool:
	var head := _head(actor)
	var query := PhysicsRayQueryParameters3D.create(eye, head)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and not actor.is_ancestor_of(hit.collider) and eye.distance_to(hit.position) < eye.distance_to(head) - .25:
		return false
	for id: String in PEOPLE:
		var other := _body(id)
		if other == null or other == actor:
			continue
		var at := _head(other)
		var along := (at - eye).dot((head - eye).normalized())
		if along > .2 and along < eye.distance_to(head) - .3:
			var closest := eye + (head - eye).normalized() * along
			if closest.distance_to(at) < .28:
				return false
	return true


func _attend(actor: Node3D, target: Vector3) -> void:
	var attention: Node = actor.get("attention")
	if attention != null:
		attention.set("ensemble_target", target)


func _speak(id: String) -> void:
	var actor := _body(id)
	if actor == null:
		return
	var line := "%s_%d" % [PEOPLE[id].key, _said[id] + 1]
	var words := Lines.text(line)
	if words.is_empty():
		_said[id] = 3
		return
	_said[id] += 1
	speaking = id
	_dwell = 0.0
	var strip: CanvasLayer = _strips[id]
	strip.call("show_words", words)
	_left = maxf(1.6, words.length() / 14.0 + 1.0)
	var clip := Lines.voice(line)
	if clip != null:
		_voice.stream = clip
		_voice.global_position = _head(actor)
		_voice.play()
		_left = maxf(_left, clip.get_length() + .3)
	var body: Node = actor.get("cast_body")
	if body != null:
		body.call("express", PEOPLE[id].faces[_said[id] - 1], 1.0)
		if body.has_method("speak_untimed"):
			# With a recording the mouth runs for the clip; without one, for the reading time.
			body.call("speak_untimed", clip.get_length() if clip != null else minf(_left - .4, words.length() / 15.0))
	var attention: Node = actor.get("attention")
	if attention != null:
		_prior[id] = attention.get("ensemble_target")
	_attend(actor, player.camera.global_position)
	print("SHOWCASE PATRON LINE ", line)


func _finish() -> void:
	var id := speaking
	speaking = ""
	_voice.stop()
	var actor := _body(id)
	if actor != null:
		_attend_release(actor, _prior.get(id))
		var body: Node = actor.get("cast_body")
		if body != null:
			body.call("express", "neutral", 1.0)
			if body.has_method("stop_speaking"):
				body.call("stop_speaking")
	(_strips[id] as CanvasLayer).call("clear")
	_rest[id] = BETWEEN
	if _said[id] >= 3:
		third_line_heard.emit(id)


func _attend_release(actor: Node3D, prior: Variant) -> void:
	var attention: Node = actor.get("attention")
	if attention != null:
		attention.set("ensemble_target", prior)


func stop() -> void:
	if not speaking.is_empty():
		_finish()
	active = false
