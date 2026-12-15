extends Node
## Vantry floats with the visitor from the street landing to the after-show
## (Lily, 2026-12-11: "have the vantry bot float around the player observing
## and making comments"). It reuses the one companion instance the roof
## already borrows: the same story-absence hand-off, no second robot.
##
## It holds a point 1.6 m out near the edge of the visitor's field of view
## and 0.3 m above the eye, on a critically damped spring, so it eases in and
## out. If a turn brings it across the visitor’s gaze it yields quickly. It
## pulls in rather than go through a wall, and its face turns to whatever the
## visitor has studied for half a second. A comment turns it to the visitor.
## Comments come only from events, at most one every 25 s, each once.
const Lines := preload("res://showcase/showcase_lines.gd")
const DISTANCE := 1.6
const NARROW := 1.2
const ABOVE := 0.3
const BOB := 0.05
const CRUISE_RATE := 5.5
const YIELD_RATE := 21.0
const THROTTLE := 25.0
const DWELL := 0.5
const SCALE := 1.15
## The faces it already has, by the brief's names.
const FACES := {
	"neutral": "listening",
	"curious": "thoughtful",
	"amused": "grinning",
	"concerned": "sympathetic"
}

var world: OrisonV2RuntimeRoot
var player: PlayerController
var carrier: Node
var bot: Node3D
var present := false
var narrow := false
## Returns true while a comment must wait (film, a modal, a patron's line).
var hold: Callable = func() -> bool: return false
## While someone else speaks: their head (Vector3), or null. Vantry keeps
## to the far side of the frame from it and out of its patch of the view.
var avoid: Callable = func() -> Variant: return null
## Keep one camera-side mark for this approach. A speaking head moves around
## the reticle; its tiny shifts must never send Vantry across the face.
var _speaker_side := 0.0
var _velocity := Vector3.ZERO
var _shoulder := 1.0
var _previous_eye := Vector3.INF
var _yield_time := 0.0
var _clock := 0.0
## Real time (ms) before which no ordinary comment may start; it keeps
## running while Vantry is hidden for the film.
var _quiet_until := 0
## An earned cue (the whole-song callback) waits for the first allowed moment.
var _owed := ""
var _owed_face := "amused"
var _heard := {}
var _speaking := 0.0
var _studied := Vector3.ZERO
var _studied_for := 0.0
var _subject := Vector3.ZERO
var _voice := AudioStreamPlayer3D.new()
var _strip: CanvasLayer
var _idle_game := preload("res://showcase/vantry_idle.gd").new()
var _curious := false
var rescuing = false
var rescued_from = Vector3.ZERO
var claw_screen = Vector2.ZERO
var linkage: Node3D
var rods: Array[MeshInstance3D] = []
var _rig_home := Transform3D.IDENTITY


func setup(runtime: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	world = runtime
	player = viewer
	carrier = world.service_set_carrier
	_voice.bus = &"Dialogue"
	add_child(_voice)
	_strip = Lines.subtitle("Vantry")
	add_child(_strip)
	set_process(false)


## Take the companion from wherever it is, and appear beside the visitor.
func arrive() -> bool:
	if present:
		return true
	if (
		not is_instance_valid(carrier)
		or not carrier.acquire_story_absence(self)
		or not carrier.begin_story_world(self)
	):
		return false
	carrier.set_capture_hidden(false)
	bot = carrier.motion
	_rig_home = carrier.rig.transform
	carrier.rig.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE), Vector3.ZERO)
	_idle_game.bind(carrier.rig)
	carrier.rig.set_process(true)
	carrier.rig.process_mode = Node.PROCESS_MODE_ALWAYS
	_face("neutral")
	# Drop in from above and behind, as if following down from the roof.
	bot.global_position = _goal() + Vector3.UP * 2.2 - _flat_forward() * 1.2
	_velocity = Vector3.ZERO
	bot.show()
	present = true
	set_process(true)
	return true


## Out of sight for the film and credits; the companion stays borrowed.
func withdraw() -> void:
	if not present:
		return
	present = false
	_previous_eye = Vector3.INF
	_yield_time = 0.
	_idle_game.rest_face()
	_speaking = 0.0
	_strip.call("clear")
	_voice.stop()
	carrier.set_capture_hidden(true)
	set_process(false)


func reappear() -> void:
	if present or not is_instance_valid(bot):
		arrive()
		return
	carrier.set_capture_hidden(false)
	bot.global_position = _goal() + Vector3.UP * 1.2
	_velocity = Vector3.ZERO
	present = true
	set_process(true)


func release() -> void:
	withdraw()
	if is_instance_valid(carrier):
		carrier.rig.transform = _rig_home
		carrier.end_story_world(self)
		carrier.release_story_absence(self)


func _exit_tree() -> void:
	if is_instance_valid(carrier) and carrier.is_story_absent():
		release()


func _flat_forward() -> Vector3:
	var ahead := -player.camera.global_basis.z
	ahead.y = 0.0
	return ahead.normalized() if ahead.length_squared() > .0001 else Vector3.FORWARD


func _goal() -> Vector3:
	var eye := player.camera.global_position
	var ahead := _flat_forward()
	var right := ahead.cross(Vector3.UP).normalized()
	var reach := NARROW if narrow else DISTANCE
	# Frame the *centre* of the device at 82% (or 18%) of the actual
	# viewport. A fixed world angle drifts into the subject on wide screens.
	var camera := player.camera
	var view := camera.get_viewport().get_visible_rect().size
	var ray := camera.project_ray_normal(view * Vector2(.82,.5))
	var side := clampf(acos(clampf(-ray.dot(camera.global_basis.z),-1.,1.)),.49,1.07)
	if present and not narrow:
		var current := bot.global_position-eye
		if current.dot(right)*_shoulder < -.21 and current.dot(ahead) > .0:
			_shoulder = -_shoulder
	side *= _shoulder
	var speaker: Variant = avoid.call()
	if speaker is Vector3 and not player.camera.is_position_behind(speaker):
		if _speaker_side == 0.0:
			# Stay on the bot's current side of the sightline as the player
			# turns. Walking across the centre to reach the opposite shoulder
			# can silhouette the speaker even with a well-framed destination.
			_speaker_side = (
				-1.0
				if is_instance_valid(bot) and (bot.global_position - eye).dot(right) < 0.0
				else 1.0
			)
		side = maxf(absf(side),deg_to_rad(52.0)) * _speaker_side
		_shoulder = _speaker_side
	else:
		_speaker_side = 0.0
	var offset := (ahead * cos(side) + right * sin(side)) * reach
	if narrow:
		# In the stair it drops behind the visitor's shoulder.
		offset = (-ahead * .55 + right * .45).normalized() * reach
	return _wall_limit(eye + offset + Vector3.UP * (ABOVE + sin(_clock * 1.7) * BOB))


func _wall_limit(goal: Vector3) -> Vector3:
	var eye := player.camera.global_position
	if eye.distance_squared_to(goal)<.0001:
		return goal
	# Never through a wall: stop short of the first surface on the way.
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(eye, goal + (goal - eye).normalized() * .25)
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		goal = eye + (hit.position - eye) * .72
	return goal


## Push out of the central 30% of the view, toward the side it already favours.
func _clear_of_centre(goal: Vector3) -> Vector3:
	var camera := player.camera
	if camera.is_position_behind(goal):
		return goal
	var view := camera.get_viewport().get_visible_rect().size
	var mark := camera.unproject_position(goal) / view
	if absf(mark.x - .5) < .15 and absf(mark.y - .5) < .15:
		var right := _flat_forward().cross(Vector3.UP).normalized()
		var away := 1.0 if mark.x >= .5 else -1.0
		goal += right * away * .45
	var speaker: Variant = avoid.call()
	if speaker is Vector3 and not camera.is_position_behind(speaker):
		var face := camera.unproject_position(speaker) / view
		mark = camera.unproject_position(goal) / view
		if absf(mark.x - face.x) < .26 and absf(mark.y - face.y) < .3:
			var right := _flat_forward().cross(Vector3.UP).normalized()
			goal += right * (1.0 if mark.x >= face.x else -1.0) * .6
	return goal


func _follow_shoulder(goal: Vector3, delta: float) -> void:
	var camera := player.camera
	var eye := camera.global_position
	var position := bot.global_position
	# Carry most of the walk with the shoulder. Keep the floating lag on
	# the remainder, ignoring jumps between coordinate frames.
	if _previous_eye.is_finite() and eye.distance_squared_to(_previous_eye)<1.:
		position += (eye-_previous_eye)*.82
	_previous_eye = eye
	var dt := minf(delta,.135)
	_yield_time = maxf(0.,_yield_time-dt)
	if not narrow and not camera.is_position_behind(position):
		var mark := camera.unproject_position(position)/camera.get_viewport().get_visible_rect().size
		if absf(mark.x-.5)<.235 and absf(mark.y-.5)<.26:
			_yield_time = .32
	# Closed-form critically damped step. Avoid overshoot at low street FPS.
	var rate := YIELD_RATE if _yield_time>0. else CRUISE_RATE
	var error := position-goal
	var impulse := _velocity+rate*error
	var decay := exp(-rate*dt)
	var next := goal+(error+impulse*dt)*decay
	_velocity = (_velocity-impulse*(rate*dt))*decay
	var safe := _wall_limit(next)
	if safe.distance_squared_to(next)>.0001:
		_velocity = Vector3.ZERO
	bot.global_position = safe


## Start the line only after the actual spring-mounted bot has eased to the
## chosen side with margin. The patron's head-turn timeout bounds this wait.
func has_cleared_speaker() -> bool:
	if not present or not is_instance_valid(bot):
		return true
	var camera := player.camera
	if camera.is_position_behind(bot.global_position):
		return true
	var position_on_screen := (
		camera.unproject_position(bot.global_position)
		/ camera.get_viewport().get_visible_rect().size
	)
	return (
		(position_on_screen.x - .5) * _speaker_side > .20 or absf(position_on_screen.y - .5) > .23
	)


func _process(delta: float) -> void:
	if not present or not is_instance_valid(bot):
		return
	if rescuing:
		return
	_clock += delta
	if not get_tree().has_group("quarter_conversation") and not _owed.is_empty() and _speaking <= 0.0 and not hold.call():
		var id := _owed
		_owed = ""
		_say(id, _owed_face)
	var goal := _clear_of_centre(_goal())
	_follow_shoulder(goal,delta)
	delta = minf(delta,.06)
	_observe(delta)
	_idle_game.tick(delta, _speaking <= 0.0 and not hold.call() and not narrow)
	var eye := player.camera.global_position
	var look := eye if _speaking > 0.0 else (_subject if _studied_for >= DWELL else _studied)
	if look.distance_squared_to(bot.global_position) > .01:
		var turned := bot.global_transform.looking_at(look, Vector3.UP, true)
		bot.global_basis = bot.global_basis.slerp(
			turned.basis.orthonormalized(), 1.0 - exp(-delta * 4.0)
		)
	if _speaking > 0.0:
		_speaking -= delta
		# A reader, an inspection or a menu takes the room: cut the cue
		# outright. A cut line is spent; it never resumes later.
		if hold.call() or get_tree().has_group("quarter_conversation"):
			_speaking = 0.0
			_strip.call("clear")
			_voice.stop()
		if _speaking <= 0.0:
			_face("neutral")


## What the visitor is studying: the point their view rests on.
func _observe(delta: float) -> void:
	var camera := player.camera
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		camera.global_position, camera.global_position - camera.global_basis.z * 8.0
	)
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	var point: Vector3 = (
		hit.position if not hit.is_empty() else camera.global_position - camera.global_basis.z * 4.0
	)
	if point.distance_to(_studied) > .6:
		_curious = false
		_studied = point
		_studied_for = 0.0
		return
	_studied_for += delta
	if _studied_for >= DWELL:
		_subject = point
		if _speaking <= 0.0 and not _curious:
			_curious = true
			_idle_game.rest_face()
			_face("curious")


func _face(name: String) -> void:
	if is_instance_valid(carrier) and is_instance_valid(carrier.rig):
		carrier.rig.display.set_expression(FACES.get(name, "listening"))


func speaking() -> bool:
	return present and _speaking > 0.0


func heard(id: String) -> bool:
	return _heard.has(id)


## One authored comment, if this moment allows one. Returns whether it spoke.
func comment(id: String, face := "amused") -> bool:
	if (
		not present
		or _heard.has(id)
		or Time.get_ticks_msec() < _quiet_until
		or _speaking > 0.0
		or hold.call()
	):
		return false
	return _say(id, face)


## A cue the visitor has earned: it ignores the throttle and plays at the
## first moment nothing holds the room, once.
func owe(id: String, face := "amused") -> void:
	if not _heard.has(id) and not Lines.text(id).is_empty():
		_owed = id
		_owed_face = face


func _say(id: String, face: String) -> bool:
	if not present or _heard.has(id) or get_tree().has_group("quarter_conversation"):
		return false
	var words := Lines.text(id)
	if words.is_empty():
		return false
	_heard[id] = true
	_idle_game.rest_face()
	_quiet_until = Time.get_ticks_msec() + int(THROTTLE * 1000.0)
	_strip.call("show_words", words)
	_speaking = maxf(1.6, words.length() / 14.0 + 1.0)
	var clip := Lines.voice(id)
	if clip != null:
		_voice.stream = clip
		_voice.global_position = bot.global_position
		_voice.play()
		_speaking = maxf(_speaking, clip.get_length() + .3)
	else:
		var tick: Variant = (
			carrier.device.get("_printer_tick") if carrier.get("device") != null else null
		)
		if tick is AudioStreamPlayer:
			(tick as AudioStreamPlayer).play()
	_face(face)
	print("SHOWCASE VANTRY LINE ", id)
	return true


## A valiant rescue by a finger designed to depress a typewriter key.
## Sample the real bay and folding linkage. No keyboard ownership or text events.
func chase(street):
	rescued_from = (
		carrier.motion.global_position
		if is_instance_valid(carrier.motion)
		else street.origin + Vector3.UP
	)
	if rescued_from.distance_to(street.origin) > 15.:
		rescued_from = street.origin + Vector3.UP
	if not arrive():
		return
	rescuing = true
	_face("concerned")
	_velocity = Vector3.ZERO
	bot.global_position = rescued_from


func catch_up(street):
	if not rescuing:
		return
	var eye = player.camera
	var arm = carrier.rig.typing_arm
	var t = street.elapsed
	var falling = street.phase == street.Phase.FALL
	var goal: Vector3
	if falling:
		var u = smoothstep(.05, street.FALL_SECONDS, t)
		var dive = (
			street.landing + Vector3.UP * 2.65 + eye.global_basis.x * 1.1 - eye.global_basis.z * 1.6
		)
		goal = rescued_from.lerp(dive, u) + Vector3.UP * sin(PI * u) * 1.45
	else:
		var lean = smoothstep(.75, 1.68, t) * (1. - smoothstep(2.91, 3.75, t))
		carrier.rig.scale = Vector3.ONE * SCALE * (1. + .36 * lean)
		var strain = sin(22. * t) * .027 * lean
		var tug = (
			sin(PI * clampf((t - 2.08) / .48, 0., 1.))
			+ .63 * sin(PI * clampf((t - 2.59) / .43, 0., 1.))
		)
		var near = eye.to_global(
			Vector3(
				.24 + .46 * (1. - lean) + strain,
				.045 + .33 * tug + .17 * (1. - lean),
				-1.08 - .67 * (1. - lean) - .15 * tug
			)
		)
		goal = bot.global_position.lerp(
			near, 1. - exp(-minf(street.get_physics_process_delta_time(), .1) * 11.)
		)
		if is_instance_valid(arm) and not arm.active():
			var deploy = smoothstep(1.02, 1.94, t)
			var stow = smoothstep(3.01, 3.84, t)
			var sec = (
				arm.DEPLOY_END * deploy
				if stow <= 0.
				else lerpf(arm.RETURN_START, arm.animator.get_animation(arm.clip).length, stow)
			)
			arm._seek(sec)
			arm.finger.position.y = -.026 * tug
	bot.global_position = goal
	var toward = eye.global_position + eye.global_basis * Vector3(-.14, -.29, 0.)
	if goal.distance_to(toward) > .1:
		bot.look_at(toward, Vector3.UP, true)
	if not falling and is_instance_valid(arm):
		_rescue_grip(eye, arm.tip.global_position, t)
	if not falling and t >= street.REBOUND_SECONDS:
		rescuing = false
		if linkage:
			linkage.hide()
		if is_instance_valid(arm) and not arm.active():
			arm._seek(0.)
			arm.finger.position.y = 0.
		_face("amused")


func through_door(tight: bool):
	narrow = tight
	reappear()
	if present:
		_velocity = Vector3.ZERO
		bot.global_position = _goal()
		_previous_eye = Vector3.INF
		_studied_for = 0.
		_studied = player.camera.global_position - player.camera.global_basis.z * 3.
		bot.reset_physics_interpolation()


# The short typing finger gets a folding reach attachment. Keep the socket
# on the animated tip and stage the jaws in profile against the white glove.
func _rescue_grip(eye: Camera3D, socket: Vector3, t: float):
	if not linkage:
		linkage = Node3D.new()
		add_child(linkage)
		for i in 8:
			var rod = MeshInstance3D.new()
			var mesh = CylinderMesh.new()
			mesh.height = 1.
			mesh.top_radius = [.023, .017, .014, .012, .012, .009, .009, .027][i]
			mesh.bottom_radius = mesh.top_radius
			mesh.radial_segments = 12
			var mat = StandardMaterial3D.new()
			mat.albedo_color = Color("24202a") if i in [1, 3, 4] else Color("f7ac43")
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = .68
			mesh.material = mat
			rod.mesh = mesh
			linkage.add_child(rod)
			rods.append(rod)
	var extend = smoothstep(1.17, 1.88, t) * (1. - smoothstep(3.18, 3.76, t))
	linkage.visible = extend > .035
	var squeeze = smoothstep(1.88, 2.09, t) * (1. - smoothstep(2.91, 3.11, t))
	var right = eye.global_basis.x
	var up = eye.global_basis.y
	var end = socket + (-right * .229 - up * .215 + eye.global_basis.z * .18) * extend
	var elbow = socket.lerp(end, .5) - right * .073 * extend + up * .063 * extend
	_rod(0, socket, elbow)
	_rod(1, elbow, end)
	_rod(2, elbow.lerp(end, .56), end)
	_rod(7, elbow - eye.global_basis.z * .026, elbow + eye.global_basis.z * .026)
	for j in 2:
		var side = right * (1 if j else -1)
		var hinge = end + (side * .05 - up * .035) * extend
		_rod(3 + j, end, hinge)
		_rod(5 + j, hinge, hinge + (side * (.02 - .048 * squeeze) - up * .043) * extend)
	claw_screen = (
		eye.unproject_position(end - up * .075 * extend)
		/ eye.get_viewport().get_visible_rect().size
	)


func _rod(i: int, a: Vector3, b: Vector3):
	var span = b - a
	if span.length() < .001:
		return
	var axis = span.normalized()
	var ref = Vector3.UP if absf(axis.y) < .95 else Vector3.RIGHT
	var x = axis.cross(ref).normalized()
	rods[i].global_transform = Transform3D(Basis(x, span, x.cross(axis)), (a + b) * .5)
