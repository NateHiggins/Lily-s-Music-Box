extends Node
## Life on top of the loop's authored visits. LoopPerformances decides who is
## where, doing what, and what each one attends to; this layer only decides
## how that looks from moment to moment, the way the Harukiya trio do during
## a set (design: the "Pull Up a Chair" performance pass, 2026-11-28):
##
##   - a worker mostly watches her work, but now and then looks up at the
##     person beside her, out into the room, or down;
##   - a resting or visiting body looks about, at company and at the room;
##   - in an overheard exchange the listener holds the speaker's eye, nods,
##     and glances away; the speaker turns between partner and caller;
##   - a standing body shifts its weight; the face carries an authored
##     expression for what the person is doing.
##
## It never moves a body, chooses a line, writes a schedule, a case, an item
## or a gaze owner's fields: it reads LoopPerformances and each resident's
## attention after they have run, and only adjusts that frame's look through
## the pose pipeline. Conversation with the caller is left entirely alone.
const Sway := preload("res://scripts/characters/resident_sway.gd")
## Looks per mode: [kind, weight, shortest, longest seconds].
const HABITS := {
	"work": [["focus", 7.0, 3.0, 7.5], ["companion", 1.2, .8, 1.8], ["room", .8, .8, 1.6], ["down", .5, .6, 1.2]],
	"chores": [["focus", 6.0, 2.5, 6.0], ["companion", 1.0, .8, 1.6], ["room", 1.2, .8, 1.8], ["down", 1.0, .6, 1.4]],
	"hobby": [["focus", 5.0, 2.5, 6.0], ["companion", 2.0, 1.0, 2.5], ["room", 1.0, 1.0, 2.0]],
	"rest": [["companion", 3.0, 2.0, 5.0], ["room", 3.0, 2.0, 5.0], ["clip", 2.5, 2.0, 5.0], ["down", 1.0, 1.0, 2.0]],
	"socializing": [["companion", 6.0, 2.0, 5.0], ["room", 1.5, 1.0, 2.5], ["down", .6, .8, 1.5]],
	"listen": [["partner", 8.0, 3.0, 7.0], ["away", 1.0, .6, 1.2]],
	"speak": [["partner", 5.0, 1.5, 3.5], ["caller", 3.0, 1.2, 3.0], ["room", .6, .6, 1.2]],
}
## Expression per mode: [name, intensity]; a look at company warms it.
const FACES := {
	"work": ["interest", .4], "chores": ["interest", .3], "hobby": ["amusement", .35],
	"rest": ["neutral", 0.0], "socializing": ["amusement", .5], "listen": ["interest", .55],
	"plate_inspection": ["concern", .65],
}
## Standing sway, degrees, per mode.
const SWAY := {"work": .5, "chores": .6, "hobby": .8, "rest": 1.4, "socializing": 1.2, "listen": 1.0, "speak": 1.4}
const COMPANY_M := 4.0

var performances: Node
var _rows := {}
var _clock := 0.0


func setup(owner: Node) -> void:
	performances = owner
	# After every attention owner has told its pipeline where to look.
	process_priority = 50


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(performances) or not is_instance_valid(performances.world):
		_release_all()
		return
	var world: Node3D = performances.world
	var routes: Dictionary = world.get("resident_routes")
	var listener: Node = performances.get("_listener_attention")
	var talk: ResidentConversations = performances.conversations
	var speaker := ""
	if is_instance_valid(talk) and talk.performance_active():
		speaker = str(talk._active_resident)
	var wanted := {}
	for resident: String in performances.get("_presenting"):
		wanted[resident] = "activity"
	var partner_of := {}
	if is_instance_valid(listener) and routes.has(speaker):
		for resident: String in routes:
			var actor: Node = routes[resident].actor
			if is_instance_valid(actor) and performances._resident_attention(actor) == listener:
				wanted[resident] = "listen"
				wanted[speaker] = "speak"
				partner_of[resident] = speaker
				partner_of[speaker] = resident
	for resident: String in _rows.keys():
		if not wanted.has(resident):
			_release(resident)
	for resident: String in wanted:
		var route: Node = routes.get(resident)
		if route == null or not is_instance_valid(route.actor):
			continue
		_drive(resident, route.actor, str(wanted[resident]), str(partner_of.get(resident, "")), routes)


func _row(resident: String, attention: Node) -> Dictionary:
	if _rows.has(resident) and _rows[resident].attention == attention:
		return _rows[resident]
	if _rows.has(resident):
		_release(resident)
	var random := RandomNumberGenerator.new()
	random.seed = hash("loop_presence:" + resident)
	var row := {
		"attention": attention, "random": random, "until": 0.0, "kind": "", "mode": "",
		"yaw": 0.0, "sway": null, "expression": "", "phase": random.randf_range(0.0, TAU),
		"period": random.randf_range(5.5, 8.5), "nodder": random.randf_range(.4, 1.0),
	}
	var pipeline: SkeletonModifier3D = attention.pipeline
	var sway := Sway.new()
	sway.name = "LoopSway"
	if sway.fit(pipeline.profile):
		pipeline.get_parent().add_child(sway)
		row.sway = sway
	else:
		sway.free()
	_rows[resident] = row
	return row


func _drive(resident: String, actor: Node3D, role: String, partner: String, routes: Dictionary) -> void:
	var attention: Node = performances._resident_attention(actor)
	if attention == null or not is_instance_valid(attention.get("pipeline")):
		return
	var pipeline: SkeletonModifier3D = attention.pipeline
	var row := _row(resident, attention)
	var mode := role
	if role == "activity":
		if bool(attention.get("conversing")):
			# Speech owns the face for this turn. Its release may reset the
			# expression while this arrived activity remains the same.
			row.expression = ""
			_still(row)
			return
		var doing: Variant = actor.get("_loop_activity")
		if doing == null:
			doing = actor.get("activity")
		mode = str(doing) if str(doing) in HABITS else "work"
	var focus: Variant = attention.get("staged_target")
	if mode != row.mode:
		row.mode = mode
		row.until = 0.0
	# A specific story mark outranks the listener's ordinary glance habits.
	var authored_reply: bool = mode == "listen" and performances.has_authored_listener_focus(attention)
	var study: String = performances.authored_study_focus(resident, attention) if role == "activity" else ""
	if not study.is_empty():
		pipeline.attend(focus)
		_still(row)
		var face_mode := "plate_inspection" if resident == "sacha_reed" else mode
		_face(row, actor, face_mode, "focus")
		return
	if authored_reply:
		pipeline.attend(attention.ensemble_target)
		_move(row, mode, pipeline)
		_face(row, actor, mode, "focus")
		return
	var eye: Vector3 = pipeline.eye_world() if int(pipeline.frames) > 0 else actor.global_position + Vector3.UP * 1.5
	var partner_eye: Variant = _eye(routes, partner)
	var company: Variant = partner_eye if partner_eye != null else _company(resident, actor, routes)
	if _clock >= float(row.until):
		_choose(row, focus != null, company != null)
	var point: Variant = null
	match str(row.kind):
		"focus":
			point = focus
		"companion", "partner":
			point = company
		"caller":
			var player: Node = performances.world.get("player")
			var camera: Camera3D = player.get("camera") if is_instance_valid(player) else null
			point = camera.global_position if is_instance_valid(camera) else company
		"room":
			var ahead := (actor.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, float(row.yaw))
			point = eye + ahead * 3.0 + Vector3.DOWN * .1
		"down", "away":
			var ahead := (actor.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, float(row.yaw) * .4)
			point = focus if row.kind == "away" and focus != null else eye + ahead * .7 + Vector3.DOWN * .9
	# A body with no focus that has just noticed the caller keeps that look.
	var noticing: bool = role == "activity" and focus == null and pipeline.attending()
	if point is Vector3 and not noticing:
		var target: Vector3 = point
		var reach := maxf(target.distance_to(eye), .5)
		target -= Vector3.UP * reach * tan(deg_to_rad(_nod(row, mode)))
		pipeline.attend(target)
	elif str(row.kind) == "clip" and not noticing:
		pipeline.rest()
	_move(row, mode, pipeline)
	_face(row, actor, mode, str(row.kind))


func _choose(row: Dictionary, has_focus: bool, has_company: bool) -> void:
	var random: RandomNumberGenerator = row.random
	var table: Array = []
	for option: Array in HABITS[row.mode]:
		var kind := str(option[0])
		if (kind == "focus" and not has_focus) or (kind in ["companion", "partner"] and not has_company):
			continue
		table.append(option)
	if table.is_empty():
		table = [["room", 1.0, 2.0, 5.0], ["clip", 1.0, 2.0, 5.0]]
	var total := 0.0
	for option: Array in table:
		total += float(option[1]) * (.4 if str(option[0]) == row.kind and row.kind != "focus" and row.kind != "partner" else 1.0)
	var roll := random.randf() * total
	var picked: Array = table[-1]
	for option: Array in table:
		roll -= float(option[1]) * (.4 if str(option[0]) == row.kind and row.kind != "focus" and row.kind != "partner" else 1.0)
		if roll <= 0.0:
			picked = option
			break
	row.kind = str(picked[0])
	row.until = _clock + random.randf_range(float(picked[2]), float(picked[3]))
	if row.kind in ["room", "down"]:
		row.yaw = random.randf_range(-.9, .9)


## Degrees the look dips now: a listener's nods come in short runs; a worker's
## head follows the small rhythm of the hands.
func _nod(row: Dictionary, mode: String) -> float:
	var phase := float(row.phase)
	if mode == "listen" and row.kind == "partner":
		var run := smoothstep(.2, .6, sin(_clock * .55 + phase))
		return 3.0 * float(row.nodder) * run * maxf(0.0, sin(_clock * TAU * .85 + phase))
	if mode == "speak":
		return 1.5 * sin(_clock * TAU * .45 + phase)
	if row.kind == "focus":
		return 1.2 * sin(_clock * TAU * .35 + phase)
	return 0.0


func _move(row: Dictionary, mode: String, pipeline: SkeletonModifier3D) -> void:
	var sway: Node = row.sway
	if not is_instance_valid(sway):
		return
	# Seated or hands-on-work bodies are held by their own contact owners.
	if pipeline.seated_feet != null or pipeline.work_hands != null or pipeline.sewing_seat != null:
		sway.sway = 0.0
		sway.rock = 0.0
		return
	var amount := float(SWAY.get(mode, .8))
	var phase := float(row.phase)
	sway.sway = amount * sin(_clock * TAU / float(row.period) + phase)
	sway.rock = amount * .35 * sin(_clock * TAU / (float(row.period) * .55) + phase * 1.7)


func _face(row: Dictionary, actor: Node, mode: String, kind: String) -> void:
	# A speaker's face belongs to the line being spoken.
	if mode == "speak" or not FACES.has(mode):
		return
	var feeling: Array = FACES[mode]
	if kind in ["companion", "partner"] and mode != "work":
		feeling = ["amusement", maxf(float(feeling[1]), .55)]
	var key := "%s:%.2f" % [feeling[0], float(feeling[1])]
	if key == str(row.expression):
		return
	var body: Node = actor.get("cast_body")
	if is_instance_valid(body) and body.has_method("express"):
		body.express(str(feeling[0]), float(feeling[1]))
		row.expression = key


func _still(row: Dictionary) -> void:
	if is_instance_valid(row.sway):
		row.sway.sway = 0.0
		row.sway.rock = 0.0


func _eye(routes: Dictionary, resident: String) -> Variant:
	if resident.is_empty() or not routes.has(resident):
		return null
	var attention: Node = performances._resident_attention(routes[resident].actor)
	if attention == null or not is_instance_valid(attention.get("pipeline")) or int(attention.pipeline.frames) == 0:
		return null
	return attention.pipeline.eye_world()


## The nearest other arrived resident sharing this place, within a room's reach.
func _company(resident: String, actor: Node3D, routes: Dictionary) -> Variant:
	var place := str(routes[resident].get("destination"))
	var best: Variant = null
	var nearest := COMPANY_M
	for other: String in routes:
		if other == resident:
			continue
		var route: Node = routes[other]
		var body := route.actor as Node3D
		if not is_instance_valid(body) or not body.is_visible_in_tree() or str(route.get("destination")) != place:
			continue
		var apart := body.global_position.distance_to(actor.global_position)
		if apart < nearest:
			var eye: Variant = _eye(routes, other)
			if eye != null:
				nearest = apart
				best = eye
	return best


func _release(resident: String) -> void:
	var row: Dictionary = _rows[resident]
	if is_instance_valid(row.sway):
		row.sway.queue_free()
	if not str(row.expression).is_empty() and is_instance_valid(performances) and is_instance_valid(performances.world):
		var route: Node = (performances.world.get("resident_routes") as Dictionary).get(resident)
		var body: Node = route.actor.get("cast_body") if route != null and is_instance_valid(route.actor) else null
		var talking: bool = is_instance_valid(row.attention) and bool(row.attention.get("conversing"))
		if is_instance_valid(body) and body.has_method("express") and not talking:
			body.express("neutral", 0.0)
	_rows.erase(resident)


func _release_all() -> void:
	for resident: String in _rows.keys():
		_release(resident)


func _exit_tree() -> void:
	_release_all()
