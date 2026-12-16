extends RefCounted
## Native instrument contacts for the approved trio choreography.
const BassVisual := preload("res://scripts/props/harukiya_bass_visual.gd")
const Brush := preload("res://scripts/props/drum_brush.gd")
## "Pull Up a Chair" is a brush ballad. Where each fan works on the snare
## head, kit-local metres from the snare contact (+x the drummer's right,
## +z toward the drummer).
const SWEEP_CENTRE := Vector3(-.035, 0.0, .015)
const SWEEP_RADIUS := .055
const DRAG_FROM := Vector3(.0, 0.0, .035)
const DRAG_TO := Vector3(.085, 0.0, -.005)
const TAP_AT := Vector3(.06, 0.0, -.045)
## How each brush lies, kit-local, from the hand toward the fan, before it is
## normalised: across (+x right), down (-y), into the kit (-z).
const BRUSH_LEAN := {"Left": Vector3(.5, -.42, -.62), "Right": Vector3(-.42, -.46, -.66)}
## Brush grip: per finger, the bend at each of three joints, degrees. The
## handle runs diagonally from under the heel of the hand out between thumb
## and index, so the fingers close by degrees from index to little finger.
const BRUSH_GRIP := {
	"Thumb": [8.0, 14.0, 10.0], "Index": [34.0, 52.0, 28.0], "Middle": [46.0, 60.0, 34.0],
	"Ring": [52.0, 60.0, 34.0], "Pinky": [58.0, 56.0, 30.0],
}
## How far the handle angles off the hand's own long axis toward the thumb.
const GRIP_SPLAY_DEG := 24.0
## The handle sits this far from the knuckle line toward the palm.
const GRIP_DEPTH_M := .024
const CONTACT_SKIN_WEIGHT := .35
const BASS_SCALE := .88
var pluck_position := .70
const STRINGS := [
	{"open_midi": 28, "nut": [-0.018, 1.665, 0.157], "bridge": [-0.069, 0.62, 0.245]},
	{"open_midi": 33, "nut": [-0.006, 1.665, 0.161], "bridge": [-0.023, 0.62, 0.265]},
	{"open_midi": 38, "nut": [0.006, 1.665, 0.161], "bridge": [0.023, 0.62, 0.265]},
	{"open_midi": 43, "nut": [0.018, 1.665, 0.157], "bridge": [0.069, 0.62, 0.245]}
]
var bar: OrisonV2BarRegion
var kit: Node3D
var bass: Node3D
var kit_data := {}
var moving := {}
var rest_props := {}
var seated := {}
var placements := {}
var notes: Array[Dictionary] = []
var attacks := {}
var seconds := 0.0
var piano_frame := Transform3D.IDENTITY
var player_frame := Transform3D.IDENTITY
var audience_eyeline := Vector3.ZERO
var feel: RefCounted
var brushes := {}
var _snare_yaw := 0.0
var _traditional := false
var action: RefCounted
const UNDERHAND := {"Thumb":[16.,24.,18.], "Index":[31.,50.,25.], "Middle":[38.,52.,28.],
	"Ring":[40.,61.,34.], "Pinky":[50.,64.,35.]}
const OVERHAND := {"Thumb":[12.,23.,17.], "Index":[45.,64.,34.], "Middle":[56.,71.,39.],
	"Ring":[61.,72.,40.], "Pinky":[63.,70.,39.]}

# V4 traditional brush hold. Each row gives the three flexions and the
# spread at the first knuckle. The left fans out over the ring finger,
# the right pinches the shaft between the index pad and opposing thumb.
const BRUSH_CLOSURE := {
	"Left": {"Thumb": [5., -11., 21., -35.], "Index": [59., 49., 29., -7.],
		"Middle": [32., 38., 24., 8.], "Ring": [50., 70., 34., -3.], "Pinky": [17., 35., 30., -4.]},
	"Right": {"Thumb": [-1., -11., 18., -41.], "Index": [26., 51., 25., 11.],
		"Middle": [26., 49., 25., 0.], "Ring": [37., 79., 31., 7.], "Pinky": [45., 56., 32., -8.]},
}
var _fit_brushes := false
var _brush_sockets := {}

# The snare sits left of the bass drum. Aim the whole seated pose and
# brush handles together, leaving both pedal targets and the score intact.
func face_snare() -> void:
	_traditional = true
	_fit_brushes = ProjectSettings.get_setting("application/run/main_scene") == "res://showcase/v4.tscn"
	_brush_sockets.clear()
	var support := _contact("seat") + kit.global_basis * Vector3(-.09, 0., -.017)
	var toward := _contact("Snare") - support
	toward.y = 0.
	_snare_yaw = (kit.global_basis * Vector3.FORWARD).signed_angle_to(toward.normalized(), Vector3.UP)
	_place_seated("stacy", support, toward.normalized())


func prepare(room: OrisonV2BarRegion, performers: Dictionary, score: RefCounted) -> bool:
	bar = room
	kit = room.destination.get_node_or_null("HarukiyaDrumKit") as Node3D
	if kit == null:
		return false
	kit_data = kit.get_meta("source", {})
	if kit_data.is_empty():
		return false
	for draw: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		var identity := str(draw.get_meta("harukiya_drum_part", ""))
		for group: String in ["StickLeft", "StickRight", "BassPedal", "HiHatPedal", "BassBeater"]:
			if identity.begins_with("DrumKit_" + group + "_"):
				if not moving.has(group):
					moving[group] = []
				moving[group].append(draw)
				rest_props[draw] = draw.transform
	if moving.size() != 5:
		return false
	for side: String in ["Left", "Right"]:
		var brush := Brush.create()
		if brush == null:
			return false
		brush.name = "ShowBrush" + side
		brush.visible = false
		kit.add_child(brush)
		brushes[side] = brush
	var piano: Dictionary = room.destination.spec.relocations.piano
	piano_frame = room.destination.global_transform * Transform3D(
		Basis(Vector3.UP, deg_to_rad(float(piano.yaw_deg))), GameBoot.b2g(piano.at))
	for id: String in performers:
		if not _fit(performers[id]):
			return false
	var bench: Dictionary = bar.destination.spec.architecture.stage.piano_bench
	var bench_top := bar.destination.to_global(GameBoot.b2g(bench.at)) + Vector3.UP * float(bench.height)
	_place_seated("adela_voss", bench_top + piano_frame.basis * Vector3(0, 0, .16), piano_frame.basis * Vector3.BACK)
	_place_seated("stacy", _contact("seat") + kit.global_basis * Vector3(-.095, 0, -.125), kit.global_basis * Vector3.FORWARD)
	var bass_at: Vector3 = score.anchors.bass_endpin
	if not is_equal_approx(bass_at.y, float(bar.destination.spec.architecture.stage.floor_z)):
		return false
	audience_eyeline = bar.to_global(score.anchors.audience_eyeline)
	var yaw := Basis(Vector3.UP, deg_to_rad(175.0))
	var base := bass_at + yaw * Vector3(-.30, 0, -.33)
	var stance := Basis(Vector3.UP, deg_to_rad(225.0))
	var angle := Basis(Vector3.FORWARD, .10) * yaw * Basis(Vector3.RIGHT, -.32)
	if ProjectSettings.get_setting("application/run/main_scene") == "res://showcase/v4.tscn":
		# Present the narrow rib beside Lily's hip. The old front-on lean
		# put the upper bout through her waist. Keep the pin on the boards,
		# angle the neck over her left shoulder and pluck at the fingerboard.
		stance = Basis(Vector3.UP, deg_to_rad(223.0))
		bass_at += Vector3(-.166, 0, -.074)
		base = bass_at - stance * Vector3(.05, 0, .742)
		angle = stance * Basis(Vector3.UP, -1.24) * Basis(Vector3.BACK, .365) * Basis(Vector3.RIGHT, -.326)
		pluck_position = 18.0 / 32.0
	player_frame = bar.global_transform * Transform3D(stance, base)
	placements["lily"] = player_frame
	bass = BassVisual.instantiate(BASS_SCALE)
	if bass == null:
		return false
	bar.add_child(bass)
	bass.global_transform = bar.global_transform * Transform3D(
		angle.scaled(Vector3.ONE * BASS_SCALE), bass_at)
	bass.visible = false
	return bind_notes(score)


func bind_notes(score: RefCounted) -> bool:
	attacks.clear()
	notes.clear()
	for index in score.attacks.size():
		var row: Dictionary = score.attacks[index]
		var key := str(row.instrument) + str(row.get("side", "") if row.instrument == "piano" else "")
		if not attacks.has(key):
			attacks[key] = []
		var attack := row.duplicate()
		attack["index"] = index
		attacks[key].append(attack)
	for row: Dictionary in score.bass_notes:
		var selected := -1
		var semitones := 99
		for index in STRINGS.size():
			var interval := int(row.midi) - int(STRINGS[index].open_midi)
			if interval >= 0 and interval <= 12 and interval < semitones:
				selected = index
				semitones = interval
		if selected < 0:
			return false
		notes.append({"seconds": row.seconds, "string": selected, "semitones": semitones,
			"stop": 1.0 - pow(2.0, -float(semitones) / 12.0), "velocity": row.velocity})
	return not notes.is_empty()


func _fit(driver: Node) -> bool:
	var id: String = driver.person_id
	var body: Skeleton3D = driver.skeleton
	var datum := {} if id == "lily" else _pelvis_datum(driver)
	if id != "lily" and datum.is_empty():
		return false
	datum["fingertips"] = {}
	if id != "stacy":
		for side: String in ["Left", "Right"]:
			var tip := _fingertip_datum(driver, side)
			if tip.is_empty():
				return false
			datum.fingertips[side] = tip
	var pose: Dictionary = driver.stand.poses.at_ease.duplicate(true)
	pose.hips = {"turn":0.0, "tilt":0.0, "shift_x":0.0, "shift_z":0.0}
	pose.spine = {"forward": {"adela_voss":16.0, "lily":8.0, "stacy":2.0}[id], "side":0.0, "twist":0.0}
	for side: String in ["left", "right"]:
		if id == "lily":
			pose[side].thigh = [2.0, 0.0]
			pose[side].shin = [2.0, 0.0]
			pose[side].arm = [25.0, 30.0]
			pose[side].forearm = [12.0, 45.0]
			pose[side].curl = 18.0
		else:
			pose[side].thigh = [5.0, 75.0]
			pose[side].shin = [4.0, 0.0]
			pose[side].arm = [65.0, 85.0]
			pose[side].forearm = [10.0, 90.0]
			pose[side].curl = 12.0
	driver.stand.poses["trio"] = pose
	if id != "lily":
		var previous: Array[Transform3D] = []
		for index in body.get_bone_count():
			previous.append(body.get_bone_pose(index))
		body.reset_bone_poses()
		driver.stand.apply(body, "trio", false, 0.0, 0.0)
		datum["base_hips_local"] = body.get_bone_global_pose(body.find_bone("Hips")).origin
		for index in previous.size():
			body.set_bone_pose(index, previous[index])
	seated[id] = datum
	return true


func _place_seated(id: String, support: Vector3, forward: Vector3) -> void:
	var basis := Basis(Vector3.UP, atan2(forward.x, forward.z))
	var datum: Dictionary = seated[id]
	datum["world_support"] = support
	placements[id] = Transform3D(basis, support + Vector3.UP * float(datum.hips_above_support) - basis * datum.base_hips_local)


func state_for(id: String) -> Dictionary:
	var target := audience_eyeline
	var weight := .65
	if id == "stacy":
		target = _contact("Snare")
		weight = .22
	elif id == "lily":
		var note := _note_at(seconds)
		target = _string_point(int(note.string), float(note.stop))
		if fposmod(seconds, 11.0) < 2.0:
			target = placements.adela_voss.origin + Vector3.UP * .9
		weight = .28
	return {"pose":"trio", "gaze_target":target, "gaze_weight":weight}


func apply(driver: Node) -> void:
	var id: String = driver.person_id
	if id == "lily":
		_play_bass(driver)
		return
	var body: Skeleton3D = driver.skeleton
	var hips := body.find_bone("Hips")
	var pose := body.get_bone_global_pose(hips)
	pose.origin = body.to_local(seated[id].world_support + Vector3.UP * float(seated[id].hips_above_support))
	# Hinge forward at the seated pelvis before solving the shoulders. The
	# score's breathing and spine motion stay layered above this inclination.
	if action:
		pose.basis = Basis(Vector3.RIGHT, .265 if id=="adela_voss" else .066) * pose.basis
	driver.pipeline._write(hips, pose, "contact")
	if id == "stacy":
		_drums(driver)
	else:
		_piano(driver)


func release() -> void:
	if action:
		action.rest()
		action = null
	for draw: MeshInstance3D in rest_props:
		if is_instance_valid(draw):
			draw.transform = rest_props[draw]
			draw.visible = true
	for brush: Node3D in brushes.values():
		if is_instance_valid(brush):
			brush.queue_free()
	brushes.clear()
	if is_instance_valid(bass):
		bass.hide()
		bass.queue_free()


func _piano(driver: Node) -> void:
	var body: Skeleton3D = driver.skeleton
	for side: String in ["Left", "Right"]:
		var event := _event("piano", side.to_lower())
		var press := float(event.press)
		var variation := int(event.index) % 5 - 2
		var x := (.18 if side == "Left" else -.17) + float(variation)*(1.0/43.0)
		# 2 cm nearer on the same .386..505 m white-key front keeps the
		# longest sampled left reach within this actual arm's .451 m length.
		var target := piano_frame * Vector3(x, .670 + .020*(1.0-press), -.470)
		if action:
			var strike: Dictionary = action.piano(side.to_lower(),seconds)
			target = strike.point
			press = strike.press
		var basis := _hand_basis(body, side, piano_frame.basis*Vector3.BACK)
		var finger_map := _finger_map(body, side, basis, 12.0 + press*5.0, press)
		var index_bone := body.find_bone(side+"HandIndex3")
		var finger: Transform3D = finger_map[index_bone]
		var tip_local: Vector3 = seated[str(driver.person_id)].fingertips[side].bone_local_point
		var finger_tip := finger*tip_local
		var wrist := target - body.global_basis*finger_tip
		_limb(driver, side+"Arm", side+"ForeArm", side+"Hand", wrist,
			body.global_position + body.global_basis*Vector3(.34 if side == "Left" else -.34, .2, -.1), basis, "piano_"+side)
		_fingers(driver, side, finger_map)

	for side: String in ["Left", "Right"]:
		var x := .15 if side == "Left" else -.09
		var support := piano_frame * Vector3(x, .0 if side == "Left" else .077, -.42)
		_foot(driver, side, support, piano_frame.basis*Vector3.BACK)


func _drums(driver: Node) -> void:
	var body: Skeleton3D = driver.skeleton
	# Brushes, not sticks, for this song: the sticks stay off the kit until the set ends.
	for group: String in ["StickLeft", "StickRight"]:
		for draw: Node3D in moving[group]:
			draw.visible = false
	for side: String in ["Left", "Right"]:
		var brush: Node3D = brushes[side]
		var frame := _brush_frame(side, _brush_stroke(side))
		var grip_world: Vector3 = frame * _v(brush.get_meta("contacts").grip.position)
		var basis := _brush_hand_basis(body, side, body.global_basis.inverse() * frame.basis.z)
		var finger_map := _grip_fingers(body, side, basis)
		var wrist := grip_world - body.global_basis * (basis * _brush_grip_local(body, side))
		_limb(driver, side+"Arm", side+"ForeArm", side+"Hand", wrist,
			body.global_position+body.global_basis*Vector3(.34 if side=="Left" else -.34,.20,-.15), basis, "drum_"+side)
		_fingers(driver, side, finger_map)
		# The brush goes where the hand actually closed, not where it was asked to be.
		var hand := body.get_bone_global_pose(body.find_bone(side+"Hand"))
		var held := body.global_transform * (hand * _brush_grip_local(body, side))
		frame.origin += held - grip_world
		brush.global_transform = frame
		brush.visible = true

	var kick := float(_event("kick", "right").press)
	var hat := maxf(float(_event("hihat", "left").press), _two_and_four())
	if action != null and action.has_method("pedal"): action.pedal(hat)
	_move_group("BassPedal",-9.0*kick); _move_group("BassBeater",-12.0*kick); _move_group("HiHatPedal",-9.0*hat)
	for side: String in ["Left", "Right"]:
		var group := "HiHatPedal" if side == "Left" else "BassPedal"
		var amount := hat if side == "Left" else kick
		var pivot := _v(kit_data.pivots[group].position)
		var resting := _v(kit_data.contacts[group].position)
		var support := kit.to_global(pivot+Basis(Vector3.RIGHT,deg_to_rad(-9.0*amount))*(resting-pivot))
		_foot(driver,side,support,kit.global_basis*Vector3.FORWARD)


func _beat() -> float:
	return feel.position(seconds) if feel != null else seconds * 66.5 / 60.0


## The hi-hat closes with the foot on two and four.
func _two_and_four() -> float:
	var at := _beat()
	var into := fposmod(at, 2.0) - 1.0
	if into < -.12:
		into += 2.0
	return smoothstep(-.12, 0.0, into) * (1.0 - smoothstep(.05, .25, into)) if into >= -.12 and into < .25 else 0.0


## Where this brush's fan is on (or above) the snare, and how far it is lifted.
## Left: one slow circle every two beats, never leaving the head. Right: a
## drag across on one and three, lifted over to tap on two and four.
func _brush_stroke(side: String) -> Dictionary:
	var at := _beat()
	var level: float = feel.level(seconds) if feel != null else .5
	if side == "Left":
		var turn := -TAU * at / 2.0
		var radius := .042 if _traditional else SWEEP_RADIUS
		var centre := SWEEP_CENTRE
		# The two wire fans are 108 mm wide. Leave their tips separate
		# when both land on the downbeat without riding the snare rim.
		if _fit_brushes:
			centre.x = -.052
			radius = .037
		return {"at": centre + Vector3(cos(turn), 0.0, sin(turn)) * radius, "lift": 0.0, "turn": turn}
	var pickup := DRAG_FROM
	if _fit_brushes:
		pickup.x = .046
	var u := fposmod(at, 2.0)
	var peak := .035 + .045 * level
	if u < .5:
		return {"at": pickup.lerp(DRAG_TO, smoothstep(0.0, .5, u)), "lift": 0.0, "turn": 0.0}
	if u < 1.0:
		var k := (u - .5) / .5
		return {"at": DRAG_TO.lerp(TAP_AT, smoothstep(0.0, 1.0, k)), "lift": peak * sin(PI * k), "turn": 0.0}
	if u < 1.12:
		return {"at": TAP_AT, "lift": 0.0, "turn": 0.0}
	var k2 := (u - 1.12) / .88
	return {"at": TAP_AT.lerp(pickup, smoothstep(0.0, 1.0, k2)), "lift": peak * .7 * sin(PI * k2), "turn": 0.0}


## The brush's world frame: +Z from the butt to the fan, +Y its back, with
## the fan's contact point on the stroke's place on the head.
func _brush_frame(side: String, stroke: Dictionary) -> Transform3D:
	var kb := kit.global_basis
	var lean: Vector3 = BRUSH_LEAN[side]
	if _traditional:
		lean = Vector3(.61 if side == "Left" else -.59, -.38, -.66)
	var axis := (kb * lean).normalized()
	# Keep the left elbow soft at the far side of the circle, even when
	# the scored sway brings that shoulder back. The fan path stays fixed.
	var wrist_turn := .08 if _fit_brushes else .22
	axis = axis.rotated(Vector3.UP, _snare_yaw + wrist_turn * sin(float(stroke.turn))).normalized()
	var lift := float(stroke.lift)
	if lift > 0.0:
		# The wrist cocks the fan up as it leaves the head.
		var across := axis.cross(Vector3.UP).normalized()
		axis = axis.rotated(across, lift * 4.0).normalized()
	var back := (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()
	var basis := Basis(back.cross(axis).normalized(), back, axis)
	var fan: Vector3 = _v(brushes[side].get_meta("contacts").fan_contact.position)
	# The longest wire projects 0.9 mm below fan_contact at the playing angle.
	var clearance := .00091 if _fit_brushes else .003
	var place: Vector3 = _contact("Snare") + kb * (stroke.at as Vector3) + Vector3.UP * (clearance + lift)
	return Transform3D(basis, place - basis * fan)


## Brush socket in hand-bone space, measured against the 6.5 mm radius
## shaft. Keep the same diagonal through the fingers as the brush lifts.
func _brush_socket(body: Skeleton3D, side: String) -> Transform3D:
	if not _brush_sockets.has(side):
		var hand := body.get_bone_global_rest(body.find_bone(side+"Hand"))
		var index := body.get_bone_global_rest(body.find_bone(side+"HandIndex1")).origin
		var middle := body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
		var pinky := body.get_bone_global_rest(body.find_bone(side+"HandPinky1")).origin
		var left := side == "Left"
		var forward := (middle - hand.origin).normalized()
		var across := (index - pinky).slide(forward).normalized()
		var palm := forward.cross(across) * (1. if left else -1.)
		var shaft := (forward * 1.33 - across - palm * .20 if left
			else forward * 1.24 + across + palm * .09).normalized()
		var at := hand.origin + forward * (.0753 if left else .0806) + palm * (.0299 if left else .0281)
		var back := palm.slide(shaft).normalized()
		var cradle := Basis(back.cross(shaft), back, shaft)
		_brush_sockets[side] = hand.affine_inverse() * Transform3D(cradle, at)
	return _brush_sockets[side]


## Palm down, the hand's long axis turned off the handle toward the little
## finger. `handle` is in skeleton space.
func _brush_hand_basis(body: Skeleton3D, side: String, handle: Vector3) -> Basis:
	var splay := deg_to_rad(GRIP_SPLAY_DEG) * (-1.0 if side == "Left" else 1.0)
	var up := (body.global_basis.inverse() * Vector3.UP).normalized()
	if _fit_brushes:
		var shaft := handle.normalized()
		var back := (up if side == "Left" else -up).slide(shaft).normalized()
		back = back.rotated(shaft, deg_to_rad(5. if side == "Left" else -14.))
		return Basis(back.cross(shaft), back, shaft) * _brush_socket(body, side).basis.inverse()
	if _traditional:
		# A thumb-up cradle on the left, the right fingers over the shaft.
		# Keep the wrist flatter than the handle as it dips toward the head.
		var forward := handle.slide(up).normalized().rotated(up, deg_to_rad(36. if side=="Left" else -29.))
		forward = (forward - up * (.12 if side=="Left" else .31)).normalized()
		var roll := deg_to_rad(154. if side=="Left" else 10.)
		return Basis(forward, roll) * _hand_basis(body, side, body.global_basis * forward)
	return _hand_basis(body, side, body.global_basis * handle.rotated(up, splay).normalized())


## The handle's place in the hand, in hand-bone space: between the first
## knuckles and the heel, pressed toward the palm.
func _brush_grip_local(body: Skeleton3D, side: String) -> Vector3:
	if _fit_brushes:
		return _brush_socket(body, side).origin
	var hand := body.get_bone_global_rest(body.find_bone(side+"Hand"))
	var index := body.get_bone_global_rest(body.find_bone(side+"HandIndex1")).origin
	var middle := body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
	var pinky := body.get_bone_global_rest(body.find_bone(side+"HandPinky1")).origin
	var forward := (middle-hand.origin).normalized()
	var across := (index-pinky).normalized()*(1.0 if side=="Left" else -1.0)
	# This rig's two hands are not mirror images in rest: the left's palm side
	# comes out of this cross product reversed (seen in the close-up probes).
	var palm := -forward.cross(across).normalized() * (-1.0 if side == "Left" else 1.0)
	var at := hand.origin.lerp(index.lerp(middle, .5), .72) + palm * GRIP_DEPTH_M
	if _traditional:
		var pad := hand.origin.lerp(middle, .75)
		at = pad + forward.cross(across).normalized() * (.019 if side=="Left" else .026)
	return hand.affine_inverse() * at


## Each finger closes around the handle joint by joint, about the knuckle line.
func _grip_fingers(body: Skeleton3D, side: String, hand_basis: Basis) -> Dictionary:
	var hand := body.find_bone(side+"Hand")
	var result := {hand: Transform3D(hand_basis, Vector3.ZERO)}
	var rest_hand := body.get_bone_global_rest(hand)
	var index := body.get_bone_global_rest(body.find_bone(side+"HandIndex1")).origin
	var pinky := body.get_bone_global_rest(body.find_bone(side+"HandPinky1")).origin
	var middle := body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
	var to_posed := hand_basis * rest_hand.basis.inverse()
	var knuckles := (to_posed * (index - pinky)).normalized()
	var forward := (to_posed * (middle - rest_hand.origin)).normalized()
	var palm := -forward.cross(knuckles * (1.0 if side == "Left" else -1.0)).normalized()
	if _traditional: palm = -palm
	# Bend so a fingertip travels toward the palm side.
	var bend := knuckles if forward.rotated(knuckles, .1).dot(palm) > 0.0 else -knuckles
	if _fit_brushes:
		bend = forward.cross(palm).normalized()
	for finger: String in ["Thumb","Index","Middle","Ring","Pinky"]:
		var angles: Array = BRUSH_GRIP[finger]
		if _fit_brushes:
			angles = BRUSH_CLOSURE[side][finger]
		elif _traditional:
			angles = UNDERHAND[finger] if side=="Left" else OVERHAND[finger]
		for number in range(1, 4):
			var bone := body.find_bone(side+"Hand"+finger+str(number))
			if bone < 0:
				continue
			var parent := body.get_bone_parent(bone)
			var parent_pose: Transform3D = result.get(parent, Transform3D(hand_basis, Vector3.ZERO))
			var pose := parent_pose * body.get_bone_rest(bone)
			if _fit_brushes and number == 1:
				var spread := deg_to_rad(float(angles[3])) * (1. if side == "Left" else -1.)
				pose.basis = Basis(palm, spread) * pose.basis
			elif finger == "Thumb" and number == 1:
				# The thumb lies along the handle, folded in toward the index side.
				pose.basis = Basis(palm, deg_to_rad(-42.0 if _traditional else 18.0) * (1.0 if side == "Left" else -1.0)) * pose.basis
			pose.basis = Basis(bend, deg_to_rad(float(angles[number - 1]))) * pose.basis
			if _fit_brushes and side == "Left" and finger == "Thumb" and number == 1:
				pose.basis = Basis(forward, deg_to_rad(-20.)) * pose.basis
			result[bone] = pose
	result.erase(hand)
	return result


func _move_group(group: String, degrees: float) -> void:
	var turn := Basis(_v(kit_data.pivots[group].axis),deg_to_rad(degrees))
	for draw: Node3D in moving[group]:
		var original: Transform3D = rest_props[draw]
		draw.transform = Transform3D(turn*original.basis,original.origin)


func _foot(driver: Node, side: String, support: Vector3, forward: Vector3) -> void:
	var body: Skeleton3D = driver.skeleton
	var foot := body.find_bone(side+"Foot")
	var ankle_height := body.get_bone_global_rest(foot).origin.y
	var target := support+Vector3.UP*ankle_height
	var heading := Basis(Vector3.UP,atan2(forward.x,forward.z))
	var basis := body.global_basis.inverse()*heading*body.get_bone_global_rest(foot).basis
	_limb(driver,side+"UpLeg",side+"Leg",side+"Foot",target,
		target+forward*.6+Vector3.UP*.25,basis,"foot_"+side)

## Two-bone analytic IK in skeleton space; no limb scale/stretch. Every joint
## is written once by the contact layer and failures remain visible in report.


func _limb(driver: Node, first: String, middle: String, end: String, world_target: Vector3,
		world_pole: Vector3, end_basis: Basis, label: String) -> void:
	var body: Skeleton3D = driver.skeleton
	var pipe: SkeletonModifier3D = driver.pipeline
	if label.begins_with("drum_"):
		var lateral := .34 if first.begins_with("Left") else -.34
		# Drop the elbows beside the ribs, behind the wrists.
		var bend := Vector3(lateral, .62, -.035) if _traditional else Vector3(lateral, .75, .25)
		world_pole = body.to_global(bend)
	var a := body.find_bone(first); var b := body.find_bone(middle); var c := body.find_bone(end)
	var pa := body.get_bone_global_pose(a); var pb := body.get_bone_global_pose(b); var pc := body.get_bone_global_pose(c)
	var upper := pa.origin.distance_to(pb.origin); var lower := pb.origin.distance_to(pc.origin)
	var target := body.to_local(world_target); var direction := target-pa.origin
	var asked := direction.length(); var distance := clampf(asked,absf(upper-lower)+.0001,upper+lower-.0001)
	if asked < .000001: return
	direction /= asked
	var pole := body.to_local(world_pole)-pa.origin
	pole = (pole-direction*pole.dot(direction)).normalized()
	if pole.length_squared() < .1: pole = direction.cross(Vector3.UP).normalized()
	var along := (upper*upper-lower*lower+distance*distance)/(2.0*distance)
	var height := sqrt(maxf(0.0,upper*upper-along*along))
	var elbow := pa.origin+direction*along+pole*height
	var turn := Basis(Quaternion((pb.origin-pa.origin).normalized(),(elbow-pa.origin).normalized()))
	pipe._write(a,Transform3D(turn*pa.basis,pa.origin),"contact")
	pb = body.get_bone_global_pose(b); pc = body.get_bone_global_pose(c)
	var reached := pa.origin+direction*distance
	turn = Basis(Quaternion((pc.origin-pb.origin).normalized(),(reached-pb.origin).normalized()))
	pipe._write(b,Transform3D(turn*pb.basis,pb.origin),"contact")
	pc = body.get_bone_global_pose(c)
	pipe._write(c,Transform3D(end_basis,pc.origin),"contact")



func _hand_basis(body: Skeleton3D, side: String, world_forward: Vector3) -> Basis:
	var hand := body.get_bone_global_rest(body.find_bone(side+"Hand"))
	var index := body.get_bone_global_rest(body.find_bone(side+"HandIndex1")).origin
	var pinky := body.get_bone_global_rest(body.find_bone(side+"HandPinky1")).origin
	var middle := body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
	var forward := (middle-hand.origin).normalized()
	var across := (index-pinky).normalized()*(1.0 if side=="Left" else -1.0)
	var normal := forward.cross(across).normalized(); across = normal.cross(forward).normalized()
	var wanted := (body.global_basis.inverse()*world_forward).normalized()
	var up := (body.global_basis.inverse()*Vector3.UP).normalized()
	var right := up.cross(wanted).normalized(); up = wanted.cross(right).normalized()
	# Native proof established the index/pinky-derived normal as palm-out.
	# Turn around the long hand axis: piano and matched drum grips palm down.
	return Basis(wanted,PI)*Basis(right,up,wanted)*Basis(across,normal,forward).inverse()*hand.basis


func _grip_local(body: Skeleton3D, side: String) -> Vector3:
	var hand := body.get_bone_global_rest(body.find_bone(side+"Hand"))
	var middle := body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
	return hand.affine_inverse()*(hand.origin.lerp(middle,.68))

## Finger transforms relative to a wrist at origin; computed before writing,
## so fingertip targeting needs neither a second skeletal writer nor iteration.


func _finger_map(body: Skeleton3D, side: String, hand_basis: Basis, curl_degrees: float, press := 0.0) -> Dictionary:
	var hand := body.find_bone(side+"Hand")
	var result := {hand:Transform3D(hand_basis,Vector3.ZERO)}
	var rest_hand := body.get_bone_global_rest(hand)
	var rest_middle := body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
	var forward := (hand_basis*(rest_hand.basis.inverse()*(rest_middle-rest_hand.origin))).normalized()
	# Across the hand, not along the resting arm/fingers. Positive rotation
	# bends fingertips towards the floor and closes the grip around the stick.
	var across := (body.global_basis.inverse()*Vector3.UP).cross(forward).normalized()
	for finger: String in ["Thumb","Index","Middle","Ring","Pinky"]:
		for number in range(1,4):
			var bone := body.find_bone(side+"Hand"+finger+str(number))
			if bone < 0: continue
			var parent := body.get_bone_parent(bone)
			var parent_pose: Transform3D = result.get(parent,Transform3D(hand_basis,Vector3.ZERO))
			var pose := parent_pose*body.get_bone_rest(bone)
			var amount := curl_degrees*(.35 if finger=="Thumb" else 1.0)
			if action and finger!="Index":
				amount = action.piano_curl(finger, number, press)
			pose.basis = Basis(across.normalized(),deg_to_rad(amount))*pose.basis
			result[bone] = pose
	result.erase(hand); return result


func _fingers(driver: Node, side: String, finger_map: Dictionary) -> void:
	var body: Skeleton3D = driver.skeleton
	var origin := body.get_bone_global_pose(body.find_bone(side+"Hand")).origin
	for bone: int in finger_map:
		var pose: Transform3D = finger_map[bone]; pose.origin += origin
		driver.pipeline._write(bone,pose,"contact")


func _contact(identity: String) -> Vector3:
	return kit.to_global(_v(kit_data.contacts[identity].position))


func _v(value: Array) -> Vector3: return Vector3(float(value[0]),float(value[1]),float(value[2]))


func _fingertip_datum(driver: Node, side: String) -> Dictionary:
	var body: Skeleton3D = driver.skeleton
	var terminal := body.find_bone(side+"HandIndex3")
	var to_terminal := body.get_bone_global_rest(terminal).affine_inverse()
	var longest := -INF; var witness := {}
	for draw: MeshInstance3D in driver.model.find_children("*","MeshInstance3D",true,false):
		if str(draw.name) != "Skin_hands" or draw.mesh==null or draw.skin==null: continue
		var joints: Array[int] = []; var rest: Array[Transform3D] = []
		for slot in draw.skin.get_bind_count():
			var name := draw.skin.get_bind_name(slot)
			var bone := body.find_bone(name) if not name.is_empty() else draw.skin.get_bind_bone(slot)
			if bone<0: return {}
			joints.append(bone); rest.append(body.get_bone_global_rest(bone)*draw.skin.get_bind_pose(slot))
		for surface in draw.mesh.get_surface_count():
			var data := draw.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or bones.is_empty(): continue
			var slots := int(bones.size()/vertices.size())
			for vertex in vertices.size():
				var weight := 0.0; var point := Vector3.ZERO
				for slot in slots:
					var index := vertex*slots+slot; var joint := bones[index]
					if joints[joint]==terminal: weight+=weights[index]
					point += (rest[joint]*vertices[vertex])*weights[index]
				if weight<.9999: continue
				var local := to_terminal*point
				if local.y>longest:
					longest=local.y; witness={"mesh":str(draw.name),"surface":surface,"vertex":vertex,
						"bone":side+"HandIndex3","terminal_weight":weight,"bone_local_point":local,
						"point_class":"most distal source vertex, not pad plane"}
	if longest<.016 or longest>.04: return {}
	return witness

## Native skin/bind data, posterior samples dominated by Hips. These are
## source measurements, not a hard-coded offset borrowed from another actor.


func _pelvis_datum(driver: Node) -> Dictionary:
	var body: Skeleton3D = driver.skeleton
	var hips := body.find_bone("Hips")
	var hip := body.get_bone_global_rest(hips).origin
	var low := INF; var witness := {}
	for draw: MeshInstance3D in driver.model.find_children("*","MeshInstance3D",true,false):
		if str(draw.name) != "Skin_body" and str(draw.name) != "Skin_hips": continue
		if draw.mesh==null or draw.skin==null: continue
		var joints: Array[int] = []; var rest: Array[Transform3D] = []
		for slot in draw.skin.get_bind_count():
			var name := draw.skin.get_bind_name(slot)
			var bone := body.find_bone(name) if not name.is_empty() else draw.skin.get_bind_bone(slot)
			joints.append(bone); rest.append(body.get_bone_global_rest(bone)*draw.skin.get_bind_pose(slot))
		for surface in draw.mesh.get_surface_count():
			var data := draw.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or bones.is_empty(): continue
			var slots := int(bones.size()/vertices.size())
			for vertex in vertices.size():
				var weight := 0.0; var point := Vector3.ZERO
				for slot in slots:
					var index := vertex*slots+slot; var joint := bones[index]
					if joints[joint]==hips: weight+=weights[index]
					point += (rest[joint]*vertices[vertex])*weights[index]
				if weight<CONTACT_SKIN_WEIGHT or point.z>hip.z or absf(point.x-hip.x)>.16: continue
				if point.y<low:
					low=point.y; witness={"mesh":str(draw.name),"surface":surface,"vertex":vertex,"hips_weight":weight,"rest_point":point}
	if not is_finite(low) or hip.y-low<.015 or hip.y-low>.22: return {}
	return {"hips_above_support":hip.y-low,"support_witness":witness,"rest_hip":hip}


func _note_at(at: float) -> Dictionary:
	var selected:=0
	for index in notes.size():
		if float(notes[index].seconds)<=at+.10: selected=index
		else: break
	var result: Dictionary=notes[selected].duplicate(true)
	result["index"]=selected; result["age"]=at-float(result.seconds)
	result["left_target"]=_bass_left_target(result)
	result["right_target"]=_bass_right_target(result,float(result.age))
	result["pull"]=_bass_pull(float(result.age))
	result["motion_strength"]=sqrt(clampf(float(result.velocity),.12,1.0))
	# Blend the complete trajectories, not just the next string position. The
	# previous note may still be rebounding when a short next note is prepared.
	# Open-string clearance belongs inside this blend too.
	if selected>0 and result.age<0.0:
		var old: Dictionary=notes[selected-1]
		var u:=smoothstep(-.10,0.0,float(result.age))
		var old_age:=at-float(old.seconds)
		result.left_target=_bass_left_target(old).lerp(result.left_target,u)
		result.right_target=_bass_right_target(old,old_age).lerp(result.right_target,u)
		result.pull=lerpf(_bass_pull(old_age),float(result.pull),u)
		result.motion_strength=lerpf(sqrt(clampf(float(old.velocity),.12,1.0)),float(result.motion_strength),u)
	return result


func _bass_left_target(note: Dictionary) -> Vector3:
	var target:=_string_point(int(note.string),maxf(.025,float(note.stop)))
	if int(note.semitones)==0: target+=bass.global_basis*Vector3(.025,0,.015)
	return target


func _bass_pull(age: float) -> float:
	if age>=-.09 and age<0.0: return smoothstep(-.09,0.0,age)
	if age>=0.0 and age<.16: return 1.0-smoothstep(.015,.16,age)
	return 0.0


func _bass_right_target(note: Dictionary,age: float) -> Vector3:
	var target:=_string_point(int(note.string),pluck_position)
	var strength:=sqrt(clampf(float(note.velocity),.12,1.0))
	var follow:=0.0
	if age>=0.0:
		follow=(.018+.007*strength)*smoothstep(0.0,.045,age)*(1.0-smoothstep(.045,.17,age))
	var idle:=smoothstep(.17,.45,age) if age>=0.0 else 1.0-smoothstep(-.10,0.0,age)
	# Both clearance curves are zero at the acoustic attack. Released/resting
	# fingers are intentionally off the string, with no binary 14mm jump.
	return target+bass.global_basis*Vector3(follow,0,.018*(1.0-_bass_pull(age))+.014*idle)


func _string_point(index: int, t: float) -> Vector3:
	var string: Dictionary=STRINGS[index]
	return bass.to_global(_v(string.nut).lerp(_v(string.bridge),clampf(t,0.0,1.0)))


func _bass_hand_basis(body: Skeleton3D,side: String,world_forward: Vector3,world_normal: Vector3) -> Basis:
	var hand:=body.get_bone_global_rest(body.find_bone(side+"Hand"))
	var index:=body.get_bone_global_rest(body.find_bone(side+"HandIndex1")).origin
	var pinky:=body.get_bone_global_rest(body.find_bone(side+"HandPinky1")).origin
	var middle:=body.get_bone_global_rest(body.find_bone(side+"HandMiddle1")).origin
	var source_forward:=(middle-hand.origin).normalized()
	var source_across:=(index-pinky).normalized()*(1.0 if side=="Left" else -1.0)
	var source_normal:=source_forward.cross(source_across).normalized();source_across=source_normal.cross(source_forward).normalized()
	var forward:=(body.global_basis.inverse()*world_forward).normalized()
	var normal:=(body.global_basis.inverse()*world_normal).normalized()
	var across:=normal.cross(forward).normalized();normal=forward.cross(across).normalized()
	return Basis(across,normal,forward)*Basis(source_across,source_normal,source_forward).inverse()*hand.basis


func _bass_fingers(body: Skeleton3D,side: String,basis: Basis,world_forward: Vector3,world_normal: Vector3,curl: float) -> Dictionary:
	var hand:=body.find_bone(side+"Hand")
	var result: Dictionary={hand:Transform3D(basis,Vector3.ZERO)}
	var axis:=(body.global_basis.inverse()*(world_forward.cross(world_normal))).normalized()
	for finger: String in ["Thumb","Index","Middle","Ring","Pinky"]:
		for number in range(1,4):
			var bone:=body.find_bone(side+"Hand"+finger+str(number))
			if bone<0: continue
			var parent:=body.get_bone_parent(bone)
			var pose: Transform3D=result.get(parent,Transform3D(basis,Vector3.ZERO))*body.get_bone_rest(bone)
			pose.basis=Basis(axis,deg_to_rad(curl*(.35 if finger=="Thumb" else 1.0)))*pose.basis
			result[bone]=pose
	result.erase(hand);return result


func _play_bass(driver: Node) -> void:
	var body: Skeleton3D=driver.skeleton
	var note:=_note_at(seconds)
	if action:
		note.right_target += bass.global_basis * action.sound(note, seconds)
		if note.semitones>0: note.left_target -= bass.global_basis.z*.003
	var pull:=float(note.pull)
	for side: String in ["Left","Right"]:
		var target: Vector3
		var forward: Vector3
		var curl: float
		if side=="Left":
			target=note.left_target
			forward=bass.global_basis*Vector3(-1,-.15,-.05).normalized();curl=27.0
		else:
			target=note.right_target
			forward=bass.global_basis*Vector3(.8,-.6,-.05).normalized()
			curl=18.0+pull*(13.0 if action else 16.0)*(.75+.25*float(note.motion_strength))
		var normal:=bass.global_basis*Vector3(0,0,-1)
		var basis:=_bass_hand_basis(body,side,forward,normal)
		var finger_map:=_bass_fingers(body,side,basis,forward,normal,curl)
		var terminal:=body.find_bone(side+"HandIndex3")
		var local_tip: Vector3=seated.lily.fingertips[side].bone_local_point
		var relative: Transform3D=finger_map[terminal]
		var wrist:=target-body.global_basis*(relative*local_tip)
		var pole:=player_frame * Vector3(.32 if side=="Left" else -.32,1.12 if side=="Left" else .94,.22)
		_limb(driver,side+"Arm",side+"ForeArm",side+"Hand",wrist,pole,basis,"bass_"+side)
		_fingers(driver,side,finger_map)



func _event(instrument: String, side: String) -> Dictionary:
	var key := instrument + (side if instrument == "piano" else "")
	var rows: Array = attacks.get(key, [])
	var lo := 0
	var hi := rows.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if float(rows[mid].time) < seconds:
			lo = mid + 1
		else:
			hi = mid
	if rows.is_empty():
		return {"index":0, "press":0.0}
	var next := mini(lo, rows.size() - 1)
	var previous := maxi(lo - 1, 0)
	var index := previous if absf(seconds - float(rows[previous].time)) <= absf(seconds - float(rows[next].time)) else next
	var attack: Dictionary = rows[index]
	var age := seconds - float(attack.time)
	var press := 0.0
	if age >= -.11 and age < 0.0:
		press = smoothstep(-.11, 0.0, age)
	elif age >= 0.0 and age < .16:
		press = 1.0 - smoothstep(.015, .16, age)
	return {"index":attack.index, "press":press if float(attack.strength) > .01 else 0.0}
