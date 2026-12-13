extends Node
## The five seated Harukiya patrons behave like an audience.
##
## Three authored behaviours, no speech:
##  * Before the show and on the floor afterwards: now and then a patron glances
##    at the neighbour on the same bench or lounge, and sometimes the
##    neighbour looks back. Noticing the visitor stays native (resident_attention
##    looks at a caller who comes within 3.2 m); a glance never starts while the
##    visitor is that close, and a running glance ends if they come close.
##  * During LIVE: each patron keeps time their own way (hand tap, foot tap or
##    shoulder bob) on the song's beat map, at their own subdivision and phase,
##    stronger when the music is full. The native show audience keeps sole
##    ownership of gaze, nods and sway; this layer adds bones it leaves alone.
##  * After a natural end (bar.whole_song_heard): applause when the floor comes
##    back, 3-5 s each, staggered, hands brought together from the seated pose.
##    If a patron's arms are owned by another layer this frame, a nod toward the
##    stage instead. Nothing after a skip.
##
## Ownership rules: gaze goes only through attention.ensemble_target, which the
## banter and the show audience also use. This layer writes it only when it is
## not LIVE, the banter is neither holding nor speaking to that patron, and the
## patron is not in a conversation. It remembers the value it replaced and
## puts it back. If someone else has changed the target since, it leaves it alone.
## Bone writes skip any bone the patron's pose pipeline has claimed this frame
## (PosePipeline.writers). Everything fades out while a patron speaks.

const LIVE: int = 4
const CREDITS: int = 5
const EXPLORE: int = 6
const BEFORE_SHOW: int = 7
## Room-local point between the trio on the stage.
const STAGE_LOCAL: Vector3 = Vector3(-1.5, -1.35, 36.2)
const NOTICE_METRES: float = 3.2

## Authored habits. tap: which body part keeps time. beats: which beats of the bar
## get a tap (1-based); "chorus_beats" when the music is full. lag: seconds the
## patron sits behind (+) or ahead (-) of the beat. glance: seconds between glances.
const PATRONS: Dictionary = {
	"evelyn_marsh": {"pair": "cam_ortiz", "tap": "hand", "side": "right", "degrees": 13.0,
		"beats": [1, 2, 3, 4], "chorus_beats": [1, 2, 3, 4], "lag": .07,
		"glance": [11.0, 19.0], "hold": [1.4, 2.4], "answer": .35, "applause": [3.4, 4.2], "rate": 3.9},
	"cam_ortiz": {"pair": "evelyn_marsh", "tap": "foot", "side": "right", "degrees": 15.0,
		"beats": [1, 2, 3, 4], "chorus_beats": "eighths", "lag": -.05,
		"glance": [6.0, 12.0], "hold": [1.0, 1.8], "answer": .6, "applause": [4.2, 5.0], "rate": 5.1},
	"peter_wren": {"pair": "juno_kells", "tap": "hand", "side": "left", "degrees": 10.0,
		"beats": [2, 4], "chorus_beats": [1, 2, 3, 4], "lag": .12,
		"glance": [9.0, 16.0], "hold": [.8, 1.5], "answer": .3, "applause": [3.0, 3.8], "rate": 3.6},
	"juno_kells": {"pair": "peter_wren", "tap": "shoulders", "side": "both", "degrees": 7.0,
		"beats": "bursts", "chorus_beats": [1, 2, 3, 4], "lag": -.02,
		"glance": [8.0, 14.0], "hold": [1.2, 2.2], "answer": .55, "applause": [3.8, 4.8], "rate": 4.6},
	"lena_ortiz": {"pair": "", "tap": "foot", "side": "left", "degrees": 13.0,
		"beats": [1, 3], "chorus_beats": [1, 2, 3, 4], "lag": .0,
		"glance": [12.0, 22.0], "hold": [1.6, 2.8], "answer": .0, "applause": [3.2, 4.0], "rate": 3.4},
}

var bar: Node
var rows: Dictionary = {}
var armed_applause: bool = false
var applauded: bool = false
var last_act: int = -1
var clock: float = 0.0
var bound: bool = false
var _bind_wait: float = 0.0


class BeatLayer extends SkeletonModifier3D:
	## Runs after the pose pipeline and the show groove on the same skeleton.
	var pipeline: Node
	var profile: RefCounted
	var tap_kind: String = ""
	var tap_side: String = "right"
	var tap_degrees: float = 0.0
	var tap: float = 0.0
	var clap: float = 0.0
	var gap: float = 1.0
	var refused: int = 0
	var clapped: bool = false

	func _bone(joint: String) -> int:
		return int(profile.bones.get(joint, -1)) if profile != null else -1

	func _free(bone: int) -> bool:
		if bone < 0:
			return false
		var claimed: Dictionary = pipeline.get("writers") if is_instance_valid(pipeline) else {}
		if claimed.has(bone):
			refused += 1
			return false
		return true

	## Rotate a bone's global pose about its own origin.
	func _turn(body: Skeleton3D, bone: int, axis: Vector3, degrees: float) -> void:
		if axis.length_squared() < .000001 or is_zero_approx(degrees):
			return
		var pose: Transform3D = body.get_bone_global_pose(bone)
		body.set_bone_global_pose(bone, Transform3D(Basis(axis.normalized(), deg_to_rad(degrees)) * pose.basis, pose.origin))

	## Lift the far end of a bone toward `up`.
	func _lift(body: Skeleton3D, bone: int, tip: int, up: Vector3, degrees: float) -> void:
		if tip < 0:
			return
		var along: Vector3 = body.get_bone_global_pose(tip).origin - body.get_bone_global_pose(bone).origin
		_turn(body, bone, along.cross(up), degrees)

	func _process_modification_with_delta(_delta: float) -> void:
		var body: Skeleton3D = get_skeleton()
		if body == null or profile == null:
			return
		var up: Vector3 = profile.up
		if tap > .001:
			_tap(body, up)
		clapped = false
		if clap > .001:
			clapped = _clap(body, up)

	func _tap(body: Skeleton3D, up: Vector3) -> void:
		var degrees: float = tap_degrees * tap
		var sides: Array = ["left", "right"] if tap_side == "both" else [tap_side]
		for side: String in sides:
			if tap_kind == "foot":
				var foot: int = _bone(side + "_foot")
				if _free(foot):
					_lift(body, foot, _bone(side + "_toe"), up, degrees)
			elif tap_kind == "hand":
				var hand: int = _bone(side + "_hand")
				if _free(hand):
					_lift(body, hand, _bone(side + "_middle_1"), up, degrees)
			elif tap_kind == "shoulders":
				var shoulder: int = _bone(side + "_shoulder")
				if _free(shoulder):
					_lift(body, shoulder, _bone(side + "_upper_arm"), up, degrees)

	## Two-bone reach of both wrists to points in front of the chest, thumbs up.
	func _clap(body: Skeleton3D, up: Vector3) -> bool:
		var chest: int = _bone("chest")
		for joint: String in ["left_upper_arm", "left_forearm", "left_hand", "right_upper_arm", "right_forearm", "right_hand"]:
			if not _free(_bone(joint)):
				return false
		if chest < 0:
			return false
		var chest_pose: Transform3D = body.get_bone_global_pose(chest)
		var chest_rest: Transform3D = body.get_bone_global_rest(chest)
		var forward: Vector3 = (chest_pose.basis * chest_rest.basis.inverse() * profile.forward).normalized()
		forward = (forward - up * forward.dot(up)).normalized()
		var across: Vector3 = up.cross(forward).normalized()
		var reach: float = 0.0
		for side: String in ["left", "right"]:
			reach += body.get_bone_global_pose(_bone(side + "_forearm")).origin.distance_to(body.get_bone_global_pose(_bone(side + "_upper_arm")).origin)
			reach += body.get_bone_global_pose(_bone(side + "_hand")).origin.distance_to(body.get_bone_global_pose(_bone(side + "_forearm")).origin)
		reach *= .5
		var centre: Vector3 = chest_pose.origin + forward * reach * .6 + up * reach * .02
		for side: String in ["left", "right"]:
			var hand_now: Vector3 = body.get_bone_global_pose(_bone(side + "_hand")).origin
			var sign_side: float = signf((hand_now - chest_pose.origin).dot(across))
			if is_zero_approx(sign_side):
				sign_side = 1.0 if side == "left" else -1.0
			var goal: Vector3 = centre + across * sign_side * reach * (.04 + .26 * gap)
			_reach(body, side, hand_now.lerp(goal, clap), up, across * sign_side)
			_thumb_up(body, side, up, clap)
		return true

	func _reach(body: Skeleton3D, side: String, goal: Vector3, up: Vector3, outward: Vector3) -> void:
		var upper: int = _bone(side + "_upper_arm")
		var fore: int = _bone(side + "_forearm")
		var hand: int = _bone(side + "_hand")
		var s: Vector3 = body.get_bone_global_pose(upper).origin
		var e: Vector3 = body.get_bone_global_pose(fore).origin
		var w: Vector3 = body.get_bone_global_pose(hand).origin
		var l1: float = s.distance_to(e)
		var l2: float = e.distance_to(w)
		var to_goal: Vector3 = goal - s
		var d: float = clampf(to_goal.length(), absf(l1 - l2) + .001, (l1 + l2) * .985)
		var dir: Vector3 = to_goal.normalized()
		var a: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
		var h: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
		# Elbows bend down and a little out, the way they hang from a seated pose.
		var hint: Vector3 = (e - s) + (outward * .4 - up * .6) * l1
		var bend: Vector3 = hint - dir * hint.dot(dir)
		if bend.length_squared() < .000001:
			bend = -up - dir * (-up).dot(dir)
		var elbow: Vector3 = s + dir * a + bend.normalized() * h
		var upper_pose: Transform3D = body.get_bone_global_pose(upper)
		var turn_upper: Quaternion = Quaternion((e - s).normalized(), (elbow - s).normalized())
		body.set_bone_global_pose(upper, Transform3D(Basis(turn_upper) * upper_pose.basis, upper_pose.origin))
		var e2: Vector3 = body.get_bone_global_pose(fore).origin
		var w2: Vector3 = body.get_bone_global_pose(hand).origin
		var fore_pose: Transform3D = body.get_bone_global_pose(fore)
		var target: Vector3 = s + dir * d
		var turn_fore: Quaternion = Quaternion((w2 - e2).normalized(), (target - e2).normalized())
		body.set_bone_global_pose(fore, Transform3D(Basis(turn_fore) * fore_pose.basis, fore_pose.origin))

	## Roll the hand about its own length until the thumb points up: palms face.
	func _thumb_up(body: Skeleton3D, side: String, up: Vector3, weight: float) -> void:
		var hand: int = _bone(side + "_hand")
		var middle: int = _bone(side + "_middle_1")
		var thumb: int = _bone(side + "_thumb_1")
		if middle < 0 or thumb < 0:
			return
		var pose: Transform3D = body.get_bone_global_pose(hand)
		var length: Vector3 = (body.get_bone_global_pose(middle).origin - pose.origin).normalized()
		var thumb_dir: Vector3 = body.get_bone_global_pose(thumb).origin - pose.origin
		thumb_dir -= length * thumb_dir.dot(length)
		var want: Vector3 = up - length * up.dot(length)
		if thumb_dir.length_squared() < .000001 or want.length_squared() < .000001:
			return
		var angle: float = thumb_dir.normalized().signed_angle_to(want.normalized(), length)
		body.set_bone_global_pose(hand, Transform3D(Basis(length, angle * weight) * pose.basis, pose.origin))


func setup(owner_bar: Node) -> void:
	bar = owner_bar
	set_process(true)


func _bind() -> bool:
	var world: Node = bar.get("world")
	if world == null:
		return false
	var routes: Variant = world.get("resident_routes")
	if routes is not Dictionary:
		return false
	var found: int = 0
	var guests: Array = world.visiting_patrons
	for id: String in guests:
		if rows.has(id) and is_instance_valid(rows[id].actor):
			found += 1
			continue
		var owner: Object = (routes as Dictionary).get(id)
		if not is_instance_valid(owner):
			continue
		var actor: Node3D = owner.get("actor") as Node3D
		if actor == null or not actor.is_visible_in_tree():
			continue
		var attention: Node = actor.get("attention")
		if attention == null or not is_instance_valid(attention.get("pipeline")):
			continue
		var pipeline: SkeletonModifier3D = attention.get("pipeline")
		var profile: RefCounted = pipeline.get("profile")
		if profile == null:
			continue
		var layer: BeatLayer = BeatLayer.new()
		layer.name = "Audience18"
		layer.pipeline = pipeline
		layer.profile = profile
		var habit: Dictionary = PATRONS[id]
		layer.tap_kind = str(habit.tap)
		layer.tap_side = str(habit.side)
		layer.tap_degrees = float(habit.degrees)
		pipeline.get_parent().add_child(layer)
		var random: RandomNumberGenerator = RandomNumberGenerator.new()
		random.seed = hash("audience18:" + id)
		rows[id] = {
			"actor": actor, "attention": attention, "pipeline": pipeline, "layer": layer, "random": random,
			"next_glance": random.randf_range(2.5, float(habit.glance[1])), "glance_until": -1.0,
			"glance_at": "", "wrote": null, "replaced": null, "tap": 0.0, "live": 0.0,
			"clap_from": -1.0, "clap_until": -1.0, "clap_rate": float(habit.rate) * random.randf_range(.93, 1.07),
		}
		found += 1
	return found == guests.size()


func _process(delta: float) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	clock += delta
	if not bound:
		_bind_wait -= delta
		if _bind_wait <= 0.0:
			bound = _bind()
			_bind_wait = 1.0
	var act: int = int(bar.get("act"))
	if act != last_act:
		_on_act(last_act, act)
		last_act = act
	var banter: Node = _banter()
	var eye: Vector3 = _eye()
	var seconds: float = _song_seconds() if act == LIVE else -1.0
	for id: String in rows:
		var row: Dictionary = rows[id]
		if not is_instance_valid(row.actor) or not is_instance_valid(row.layer):
			continue
		var speaking: bool = banter != null and str(banter.get("speaking")) == id
		var held: bool = banter != null and (str(banter.get("_held")) == id or (banter.get("_prior") as Dictionary).has(id))
		var busy: bool = speaking or held or bool(row.attention.get("conversing"))
		_beat(id, row, seconds, speaking, delta)
		_applause(id, row, busy, delta)
		if act == BEFORE_SHOW or act == EXPLORE:
			_glance(id, row, busy, eye)
		elif str(row.glance_at) != "":
			_end_glance(row)


func _on_act(from: int, to: int) -> void:
	if to == CREDITS and from == LIVE and bool(bar.get("whole_song_heard")):
		armed_applause = true
	if to == EXPLORE and armed_applause and not applauded:
		applauded = true
		armed_applause = false
		for id: String in rows:
			var row: Dictionary = rows[id]
			var habit: Dictionary = PATRONS[id]
			var random: RandomNumberGenerator = row.random
			row.clap_from = clock + .6 + random.randf_range(0.0, 1.1)
			row.clap_until = row.clap_from + random.randf_range(float(habit.applause[0]), float(habit.applause[1]))
	if to == LIVE:
		for id: String in rows:
			_end_glance(rows[id])


func _banter() -> Node:
	var post: Variant = bar.get("post")
	if not is_instance_valid(post):
		return null
	var banter: Variant = (post as Node).get("banter")
	return banter if is_instance_valid(banter) else null


func _eye() -> Vector3:
	var viewport: Viewport = get_viewport()
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	return camera.global_position if camera != null else Vector3(INF, INF, INF)


func _song_seconds() -> float:
	var session: Variant = bar.get("session")
	if not is_instance_valid(session):
		return -1.0
	var transport: Variant = (session as Node).get("_transport")
	return float((transport as Node).get("_seconds")) if is_instance_valid(transport) else -1.0


func head(actor: Node3D) -> Vector3:
	var attention: Node = actor.get("attention")
	var pipeline: Node = attention.get("pipeline") if attention != null else null
	if is_instance_valid(pipeline) and int(pipeline.get("frames")) > 0:
		var skeleton: Skeleton3D = (pipeline as SkeletonModifier3D).get_skeleton()
		var profile: RefCounted = pipeline.get("profile")
		if skeleton != null and profile != null:
			return skeleton.global_transform * skeleton.get_bone_global_pose(int(profile.bones.head)).origin + Vector3.UP * .06
	return actor.global_position + Vector3.UP * 1.12


# --- LIVE: keeping time ---------------------------------------------------

func _tap_beat(id: String, beat: int, full: bool) -> bool:
	var habit: Dictionary = PATRONS[id]
	var pattern: Variant = habit.chorus_beats if full else habit.beats
	var in_bar: int = posmod(beat, 4) + 1
	if pattern is String:
		if str(pattern) == "eighths":
			return true
		if str(pattern) == "bursts":
			# Two bars on, one bar off, so Juno comes and goes.
			return posmod(floori(float(beat) / 4.0), 3) != 2
	return (pattern as Array).has(in_bar)


func _beat(id: String, row: Dictionary, seconds: float, speaking: bool, delta: float) -> void:
	var layer: BeatLayer = row.layer
	var want: float = 1.0 if seconds >= 0.0 and not speaking else 0.0
	# Settle into it over the first bars; stop at once when someone speaks.
	row.live = move_toward(float(row.live), want, delta * (.35 if want > 0.0 else 2.5))
	if float(row.live) <= .001:
		layer.tap = 0.0
		return
	var session: Node = bar.get("session")
	var feel: RefCounted = session.get("_feel") if is_instance_valid(session) else null
	if feel == null or seconds < 0.0:
		layer.tap = move_toward(layer.tap, 0.0, delta * 3.0)
		return
	var habit: Dictionary = PATRONS[id]
	var t: float = seconds - float(habit.lag)
	var level: float = float(feel.call("level", seconds))
	var full: bool = level > .62
	var position: float = float(feel.call("position", t))
	var eighths: bool = full and habit.chorus_beats is String and str(habit.chorus_beats) == "eighths"
	var count: float = position * (2.0 if eighths else 1.0)
	var beat: int = floori(count)
	var frac: float = count - float(beat)
	var shape: float = 0.0
	# Lift after a beat and come down on the next, if the next is one this patron taps.
	if _tap_beat(id, beat + 1, full):
		shape = smoothstep(0.0, .3, frac) * (1.0 - smoothstep(.78, 1.0, frac))
	var strength: float = (.75 + .55 * smoothstep(.45, .8, level)) * float(row.live)
	layer.tap = shape * strength
# --- Applause after a natural end -----------------------------------------

func _applause(id: String, row: Dictionary, busy: bool, delta: float) -> void:
	var layer: BeatLayer = row.layer
	if float(row.clap_from) < 0.0 or clock < float(row.clap_from):
		layer.clap = 0.0
		return
	if busy and clock < float(row.clap_until):
		row.clap_until = clock
	var into: float = clock - float(row.clap_from)
	var left: float = float(row.clap_until) - clock
	var weight: float = smoothstep(0.0, .45, into) * smoothstep(-.55, 0.0, left - .55)
	if left <= -.6:
		layer.clap = 0.0
		row.clap_from = -1.0
		_restore(row)
		return
	layer.clap = clampf(weight, 0.0, 1.0)
	# The last claps slow and soften, as people stop.
	var rate: float = float(row.clap_rate) * (1.0 - .35 * smoothstep(1.2, 0.0, left))
	row.clap_phase = fposmod(float(row.get("clap_phase", 0.)) + delta * rate, 1.)
	var phase: float = row.clap_phase
	layer.gap = pow(absf(sin(PI * phase)), .45)
	if not layer.clapped and into > .5:
		# Arms owned elsewhere: a nod toward the stage instead.
		_attend(row, _stage() - Vector3.UP * .25 * absf(sin(PI * phase * .5)), busy)
	else:
		_attend(row, _stage(), busy)



func _stage() -> Vector3:
	var room: Node3D = bar.get("room")
	return room.to_global(STAGE_LOCAL) if room != null else Vector3.ZERO


# --- Glances between neighbours -------------------------------------------

func _attend(row: Dictionary, target: Vector3, busy: bool) -> void:
	if busy:
		_restore(row)
		return
	var attention: Node = row.attention
	var current: Variant = attention.get("ensemble_target")
	if row.wrote == null:
		row.replaced = current
	elif current != row.wrote:
		# Someone else has taken the look: theirs now.
		row.wrote = null
		return
	attention.set("ensemble_target", target)
	row.wrote = target


func _restore(row: Dictionary) -> void:
	if row.wrote == null:
		return
	var attention: Node = row.attention
	if attention.get("ensemble_target") == row.wrote:
		attention.set("ensemble_target", row.replaced)
	row.wrote = null
	row.replaced = null


func _end_glance(row: Dictionary) -> void:
	if str(row.glance_at) != "" and float(row.clap_from) < 0.0:
		_restore(row)
	row.glance_at = ""
	row.glance_until = -1.0
	row.erase("answer_from")


func _glance(id: String, row: Dictionary, busy: bool, eye: Vector3) -> void:
	if float(row.clap_from) >= 0.0:
		return
	var mine: Vector3 = head(row.actor)
	var near: bool = eye.distance_to(mine) < NOTICE_METRES
	var habit: Dictionary = PATRONS[id]
	if str(row.glance_at) != "":
		if busy or near or clock >= float(row.glance_until):
			_end_glance(row)
			row.next_glance = clock + row.random.randf_range(float(habit.glance[0]), float(habit.glance[1]))
			return
		if row.has("answer_from") and clock < float(row.answer_from):
			return
		_attend(row, _glance_point(str(row.glance_at)), busy)
		return
	if busy or near or clock < float(row.next_glance):
		return
	var pair: String = str(habit.pair)
	var at: String = pair if pair != "" and rows.has(pair) and is_instance_valid(rows[pair].actor) else "floor"
	_start_glance(id, at)
	# Sometimes the neighbour looks back.
	if at != "floor" and rows.has(at):
		var other: Dictionary = rows[at]
		if str(other.glance_at) == "" and float(other.clap_from) < 0.0 and row.random.randf() < float(habit.answer):
			other.glance_at = id
			other.glance_until = clock + row.random.randf_range(.35, .7) + row.random.randf_range(.8, 1.4)
			other.next_glance = other.glance_until + 1.0
			other["answer_from"] = clock + row.random.randf_range(.35, .7)


func _start_glance(id: String, at: String) -> void:
	var row: Dictionary = rows[id]
	var habit: Dictionary = PATRONS[id]
	row.glance_at = at
	row.glance_until = clock + row.random.randf_range(float(habit.hold[0]), float(habit.hold[1]))


func _glance_point(at: String) -> Vector3:
	if at == "floor":
		# Lena on the balcony looks down at the floor and the empty stage.
		return _stage() + Vector3(0.0, -.6, 0.0)
	return head(rows[at].actor)


func _exit_tree() -> void:
	for id: String in rows:
		if is_instance_valid(rows[id].attention): _restore(rows[id])
		if is_instance_valid(rows[id].layer):
			rows[id].layer.queue_free()
