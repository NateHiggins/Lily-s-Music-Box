class_name DoorProp
extends Node3D
## A 1928 reopening-era leaf hung in the Orison's older openings.  These are
## deliberately plain Node3D actors, not FunctionalProps: a hinge can be used
## by residents and the player without becoming one hundred and twenty new
## subscribers to the building's possession network.
##
## The subtype is layout data, never inferred from width or lock state.  The
## old leaf made every wide door an apartment entry and every locked door
## galvanized; a deadbolt is not a material specification.

var width := 0.81
var height := 2.03
var leaf_state := "closed"  # closed | open | locked
var swing_out := false
var door_kind := "apartment_interior"
var unit := ""
var finish_variant := 0
var knob_mesh: Mesh # optional fabricated presentation; V1 retains primitive hardware
var hinge_meshes: Dictionary = {} # optional fixed/moving halves for both hinge faces

const HINGE_SETBACK := 0.026
const StandingOccupancy := preload("res://scripts/characters/standing_occupancy.gd")

var open := false
# Transient accepted-motion identity. A route's pending close must not take
# ownership back after somebody else has operated this leaf.
var motion_revision := 0
var _hinge_offset := 0.0
var _body: AnimatableBody3D
var _fixed: Node3D
# Reserved for the LandmarkEntryDoor override. Ordinary leaves leave both null.
var _click: AudioStreamPlayer3D
var _squeak: AudioStreamPlayer3D
var _moving := false
var _relock_after_close := false
var _key_turning := false
var _hand_gripped := false
signal manipulation_changed
var _leaf_motion: Tween
var _easy: RefCounted
var _settlement_generation := 0
# Passage custody is a short-lived lease, never a saved latch or spring state.
const PASSAGE_HOLD_MS := 1000
var _passage_holds: Dictionary = {}


func warehouse_variants() -> Array[Dictionary]:
	return [
		{"label": "1928 apartment entry", "properties": {
			"door_kind": "apartment_entry", "width": 0.91, "height": 2.13,
			"unit": "2A"}},
		{"label": "1928 apartment interior", "properties": {
			"door_kind": "apartment_interior", "width": 0.81, "height": 2.03}},
		{"label": "service leaf", "properties": {
			"door_kind": "service", "width": 0.96, "height": 2.10}},
		{"label": "glazed storefront", "properties": {
			"door_kind": "storefront", "width": 0.95, "height": 2.10}},
		{"label": "exterior service", "properties": {
			"door_kind": "exterior_service", "width": 0.90, "height": 2.10}},
		{"label": "cabinet leaf", "properties": {
			"door_kind": "cabinet", "width": 0.55, "height": 0.72}},
	]


func warehouse_rotation_y() -> float:
	return PI


func _ready() -> void:
	leaf_state = DoorKeyring.initial_state(self, leaf_state)
	if height >= 1.2 and door_kind != "cabinet":
		add_to_group("passage_doors")
	if door_kind == "apartment_entry" and unit != "":
		add_to_group("apartment_doors")
	_build_leaf()
	_build_audio()
	if height >= 1.2 and door_kind != "cabinet":
		_build_keyhole()
	if door_kind == "apartment_entry" and unit != "" and unit != DoorKeyring.player_unit():
		_build_knock()
	if leaf_state == "open":
		open = true
		_set_leaf_angle(motion_target_angle(true))
	apply_hinge_setback()
	_configure_easy_motion()


func _exit_tree() -> void:
	# The host owns its semantic pool source even after a one-shot has finished.
	# Leave other doors and other users of the shared voice pool intact.
	if _easy!=null:_easy.release()
	_passage_holds.clear()
	if is_instance_valid(AudioPolicy):
		AudioPolicy.release_source(StringName(name))


## Landmark subclasses may retain a deliberately authored private acoustic
## body. Ordinary leaves use the shared semantic pool and allocate nothing.
func _build_audio() -> void:
	pass


func _build_leaf() -> void:
	_body = AnimatableBody3D.new()
	_body.name = "HingedLeaf"
	_body.sync_to_physics = true
	_hinge_offset = HINGE_SETBACK * (-1.0 if swing_out else 1.0)
	_body.position.z = -_hinge_offset
	add_child(_body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# A 20 mm undercut: the leaf's shell clears a finished floor that sits a
	# little proud of the door's datum (the arcade terrazzo is ~10 mm up), so
	# the swing sweep is not refused at the first step. The top edge is unchanged.
	var closed_bounds := closed_leaf_bounds()
	box.size = closed_bounds.size
	shape.shape = box
	shape.position = closed_bounds.get_center() + Vector3.BACK * _hinge_offset
	_body.add_child(shape)
	_fixed = Node3D.new()
	_fixed.name = "FixedIronmongery"
	add_child(_fixed)

	if door_kind == "cabinet" or height < 1.2:
		_build_cabinet()
	elif door_kind == "storefront":
		_build_storefront()
	elif door_kind in ["service", "exterior_service"]:
		_build_service()
	else:
		_build_domestic(door_kind == "apartment_entry")
	if door_kind != "cabinet" and height >= 1.2:
		_build_fixed_hardware()
	StaticMeshBatcher.merge(_body)
	StaticMeshBatcher.merge(_fixed)


## The reopening contractor used one economical two-panel pattern throughout
## the residential work. Entries get darker corridor paint and accumulated
## security hardware; room leaves are the same stock joinery without pretending
## every bedroom needs a closer, peephole and kick plate.
func _build_domestic(is_entry: bool) -> void:
	# Dossier BW-016: room leaves blew out to white under the carried lamp at
	# night; the cream paints sit a step lower so panels keep their relief.
	var palette := [Color(0.38, 0.34, 0.25), Color(0.25, 0.34, 0.29),
		Color(0.35, 0.27, 0.24)] if is_entry else [Color(0.69, 0.66, 0.58),
		Color(0.58, 0.61, 0.53), Color(0.62, 0.55, 0.50)]
	var tint: Color = palette[finish_variant % palette.size()]
	var paint := MatLib.get_mat("trim", tint, 0.85)
	var shadow := MatLib.get_mat("trim", tint.darkened(0.18), 0.85)
	var brass := MatLib.get_mat("brass_dull", Color(0.82, 0.74, 0.55))
	# Fabricated escutcheons need a clear lock stile instead of sitting on moulding.
	var stile := .16 if knob_mesh!=null else .095
	_box(_body, Vector3(width - 0.02, height - 0.02, 0.044),
			Vector3(width * 0.5, height * 0.5, 0), paint)
	# Recesses are shallow dark beds surrounded by physical rails. From a
	# glancing hallway angle the rail casts the line; it is not a rectangle
	# pasted onto a featureless slab.
	for face in [-1.0, 1.0]:
		for field in [[0.18, 0.84], [0.98, height - 0.16]]:
			var cy: float = (field[0] + field[1]) * 0.5
			var fh: float = field[1] - field[0]
			_box(_body, Vector3(width-2*stile-.045 if knob_mesh!=null else width-.24, fh, 0.006),
					Vector3(width * 0.5, cy, face * 0.025), shadow)
			for x in [stile, width - stile]:
				_box(_body, Vector3(0.045, fh + 0.045, 0.018),
						Vector3(x, cy, face * 0.031), paint)
			for y in [field[0] - 0.022, field[1] + 0.022]:
				_box(_body, Vector3(width-2*stile+.045 if knob_mesh!=null else width-.15, 0.045, 0.018),
						Vector3(width * 0.5, y, face * 0.031), paint)
	_build_knob_set(brass)
	if is_entry:
		# One outer kick plate, polished only in the crescent where shoes land.
		_box(_body, Vector3(width - 0.13, 0.17, 0.008),
				Vector3(width * 0.5, 0.13, -0.029), brass)
		_cyl(_body, 0.014, 0.018, Vector3(width * 0.5, 1.49, -0.034),
				brass, 90)
		var iron := MatLib.get_mat("cast_iron", Color(0.42, 0.40, 0.36))
		_box(_body, Vector3(0.22, 0.055, 0.065),
				Vector3(width - 0.18, height - 0.115, -0.055), iron)
		var arm := _box(_body, Vector3(0.33, 0.018, 0.018),
				Vector3(width - 0.34, height - 0.07, -0.065), iron)
		arm.rotation.z = -0.16


## A SERVICE LEAF MAY BE PAINTED, and one of these two is canonically red.
##
## This built every exterior_service door in galvanized grey and ignored
## `finish_variant` entirely, so the Harukiya's door — specified in the
## evidence ledger as "battered painted **red steel**", with Otomo's
## teal-offset-by-red named as the staircase composition
## (docs/harukiya_reference_notes.md) — has been rendering grey since it
## was built. A canonical element was quietly absent and no test looked,
## because no test asserts a colour. Found by the bar audit, 2026-08-16.
##
## Variant 0 keeps the galvanized finish for the plain service leaf.
## Variant 1 is oxblood-red enamel gone chalky: still obviously steel,
## still battered, never a bright pillarbox.
const SERVICE_FINISHES: Array[Color] = [
	Color(0.48, 0.50, 0.47),        # 0 — galvanized, unpainted
	Color(0.44, 0.13, 0.11),        # 1 — battered red enamel
]


func _build_service() -> void:
	var leaf_tint: Color = SERVICE_FINISHES[
			finish_variant % SERVICE_FINISHES.size()]
	var galvanized := MatLib.get_mat("metal", leaf_tint)
	var iron := MatLib.get_mat("cast_iron", Color(0.36, 0.35, 0.32))
	_box(_body, Vector3(width - 0.02, height - 0.02, 0.052),
			Vector3(width * 0.5, height * 0.5, 0), galvanized)
	# Riveted Z-brace: cheap reinforcement on a hard-used service leaf, not
	# domestic panel moulding recoloured grey.
	for y in [0.16, height - 0.16]:
		_box(_body, Vector3(width - 0.10, 0.065, 0.018),
				Vector3(width * 0.5, y, -0.035), iron)
	var brace_span := Vector2(width-.20,height-.32)
	var brace := _box(_body, Vector3(brace_span.length() if knob_mesh!=null else width*.92, 0.065, 0.018),
			Vector3(width*.5,height*.5 if knob_mesh!=null else height*.51,-.035),iron)
	brace.rotation.z=brace_span.angle() if knob_mesh!=null else atan2(height-.40,width-.12)-PI*.5
	# Dossier slice 44 (F03_B_KITCHEN-004, CITY_ALLEY-004): the face without the brace was a
	# featureless slab. A flat-bar frame, a mid rail below the lock and a kick plate give it the
	# panels of a fitted service leaf; the brace face takes a kick plate too. Visual only: the
	# leaf's collision, pivot and lock positions are unchanged.
	var bar := MatLib.get_mat("metal", leaf_tint.darkened(0.14))
	var plate := MatLib.get_mat("cast_iron", Color(0.30, 0.29, 0.27))
	for x in [0.0345, width - 0.0345]:
		_box(_body, Vector3(0.045, height - 0.024, 0.008), Vector3(x, height * 0.5, 0.030), bar)
	for y in [height - 0.041, 0.7275]:
		_box(_body, Vector3(width - 0.114, 0.055 if y < 1.0 else 0.058, 0.008), Vector3(width * 0.5, y, 0.030), bar)
	for face in [-1.0, 1.0]:
		_box(_body, Vector3(width - 0.12, 0.168, 0.006), Vector3(width * 0.5, 0.096, face * 0.029), plate)
	_build_knob_set(MatLib.get_mat("brass_dull", Color(0.64, 0.58, 0.43)))


func _build_storefront() -> void:
	var oak := MatLib.get_mat("oak_quartered", Color(0.42, 0.30, 0.20), 0.8)
	var brass := MatLib.get_mat("brass_dull", Color(0.80, 0.70, 0.47))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	glass.albedo_color = Color(0.16, 0.22, 0.20, 0.34)
	glass.roughness = 0.18
	glass.metallic = 0.08
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# A real glazed shop leaf: narrow timber carcass around a transparent field,
	# so the eleven interiors remain the point of building them.
	for x in [0.065, width - 0.065]:
		_box(_body, Vector3(0.13, height - 0.02, 0.055),
				Vector3(x, height * 0.5, 0), oak)
	for y in [0.065, 0.78, height - 0.065]:
		_box(_body, Vector3(width - 0.02, 0.13, 0.055),
				Vector3(width * 0.5, y, 0), oak)
	_box(_body, Vector3(width - 0.19, height - 0.98, 0.012),
			Vector3(width * 0.5, 1.39, 0), glass)
	for face in [-1.0, 1.0]:
		_cyl(_body, 0.014, 0.34, Vector3(width - 0.16, 1.03,
				face * 0.07), brass, 0)
		for y in [0.86, 1.20]:
			_cyl(_body, 0.012, 0.065, Vector3(width - 0.16, y,
					face * 0.045), brass, 90)


func _build_cabinet() -> void:
	var paint := MatLib.get_mat("trim", Color(0.70, 0.68, 0.61), 0.65)
	var brass := MatLib.get_mat("brass_dull", Color(0.70, 0.62, 0.44))
	_box(_body, Vector3(width - 0.015, height - 0.015, 0.032),
			Vector3(width * 0.5, height * 0.5, 0), paint)
	_box(_body, Vector3(width - 0.12, height - 0.12, 0.006),
			Vector3(width * 0.5, height * 0.5, -0.020),
			MatLib.get_mat("trim", Color(0.56, 0.54, 0.48), 0.65))
	_cyl(_body, 0.014, 0.026, Vector3(width - 0.055, height * 0.53,
			-0.030), brass, 90)


func _build_knob_set(material: StandardMaterial3D) -> void:
	if knob_mesh!=null:
		var half_depth := .026 if door_kind in ["service","exterior_service"] else .022
		for face in [-1.0,1.0]:
			var part := MeshInstance3D.new()
			part.mesh=knob_mesh
			part.material_override=material
			part.position=Vector3(width-.085,1.0,face*half_depth)
			part.rotation.y=PI if face<0 else 0
			_body.add_child(part)
		return
	for face in [-1.0, 1.0]:
		var z: float = float(face) * 0.038
		_box(_body, Vector3(0.055, 0.17, 0.010),
				Vector3(width - 0.085, 0.94, z), material)
		_cyl(_body, 0.029, 0.048, Vector3(width - 0.085, 1.00,
				face * 0.065), material, 90)
		_box(_body, Vector3(0.012, 0.030, 0.006),
				Vector3(width - 0.085, 0.89, face * 0.045), material)


func _build_fixed_hardware() -> void:
	var metal := MatLib.get_mat("brass_dull", Color(0.58, 0.52, 0.39)) \
			if door_kind in ["apartment_entry", "apartment_interior", "storefront"] \
			else MatLib.get_mat("cast_iron", Color(0.38, 0.37, 0.34))
	# The saddle and jamb-side barrels do not rotate with the leaf. The old
	# model parented both hinge leaves to the door and visibly tore the jamb
	# half away whenever it opened.
	_box(_fixed, Vector3(width + 0.045, 0.004, 0.14),
			Vector3(width * 0.5, 0.002, 0), metal)
	if not hinge_meshes.is_empty():
		var face := "Front" if _hinge_offset>0 else "Back"
		for y in [.26,height*.5,height-.26]:
			for moving in [false,true]:
				var part := MeshInstance3D.new()
				part.mesh=hinge_meshes[("Moving" if moving else "Fixed")+face]
				part.material_override=metal
				# The body batch receives apply_hinge_setback once after merging.
				# Subtract it here so the moving barrels finish on the body axis.
				part.position=Vector3(0,y,-_hinge_offset)
				(_body if moving else _fixed).add_child(part)
		return
	for y in [0.26, height * 0.5, height - 0.26]:
		_cyl(_fixed, 0.010, 0.105, Vector3(0, y, -HINGE_SETBACK),
				metal, 0, 8)


func interact_prompt() -> String:
	# interact() refuses another command until this physical leaf settles.
	# Do not offer an action on the carried paper that cannot be accepted.
	if _moving:
		return ""
	# A story hold (the prologue keeps her in 4B) offers no way through: the
	# leaf rattles when tried instead (interact()), and no prompt
	# promises an opening the door will refuse.
	if story_held() and not open:
		return ""
	if leaf_state == "locked":
		return "Unlock and open door" if DoorKeyring.player_has_key(self) else "[E]  Locked"
	return "[E]  Close door" if open else "[E]  Open door"


func key_prompt() -> String:
	if _moving or _key_turning: return ""
	if story_held(): return ""
	if open: return "Close door to use the lock"
	if not DoorKeyring.player_has_key(self): return "Needs key for " + DoorKeyring.unit_for(self)
	return "Unlock door" if leaf_state == "locked" else "Lock door"


func interact_key(_player: Node) -> Dictionary:
	if _moving or _key_turning or open or story_held() or RealityState.save_write_blocked or not DoorKeyring.player_has_key(self): return {}
	var locked := leaf_state != "locked"
	leaf_state = "locked" if locked else "closed"
	_relock_after_close = false
	_passage_holds.clear()
	motion_revision += 1
	_play_latch()
	_turn_key(_player)
	DoorKeyring.remember_lock(self, locked)
	return {"title":"DOOR KEY", "body":"Door locked." if locked else "Door unlocked.", "stamp":"KEY RING"}


## A place to knock: the upper panel of a neighbour's entry leaf, well clear
## of the knob and the edge the hand grabs. The door owns no conversation; it
## asks the building's ResidentConversations who, if anyone, answers.
func _build_knock() -> void:
	var knock := PropControlArea.new()
	knock.name = "KnockPanel"
	knock.configure("knock")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Through both faces of the leaf, proud of each by four centimetres, so
	# the ray from the corridor reaches the knock before it reaches the leaf.
	box.size = Vector3(0.18, 0.18, 0.044 + 0.08)
	shape.shape = box
	knock.add_child(shape)
	knock.position = Vector3(width * 0.5, minf(height - 0.55, 1.48), _hinge_offset)
	_body.add_child(knock)


## The existing key barrel is a separate physical click target. It does not
## replace the knock panel or add a modal door menu.
func _build_keyhole() -> void:
	var keyhole := PropControlArea.new()
	keyhole.name = "KeyholeControl"
	keyhole.configure("keyhole")
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.12, .12, .14)
	collision.shape = box
	keyhole.add_child(collision)
	keyhole.position = Vector3(lock_x(), .89, _hinge_offset)
	_body.add_child(keyhole)


func control_prompt(control_id: String) -> String:
	if control_id == "keyhole": return key_prompt()
	if control_id != "knock" or open or _moving:
		return ""
	if get_tree().get_first_node_in_group("resident_conversations") == null:
		return ""
	return "Knock"


func interact_control(control_id: String, player: Node) -> Variant:
	if control_id == "keyhole": return interact_key(player)
	if control_id != "knock" or open or _moving:
		return {}
	var conversations := get_tree().get_first_node_in_group("resident_conversations")
	if conversations == null:
		return {}
	_play_knock()
	return conversations.call("knock", unit, player)


## The knock's cue id, read here by name: "door_knock" in audio_cues.json.
const KNOCK_CUE := "door_knock"
## Clear gap between the leaf's collision shell and the door datum.
const LEAF_UNDERCUT := 0.02

## Width describes the complete aperture; each actual moving leaf has its own
## radius and angular sign. Singles keep exactly the historical one-body path.
func motion_leaves() -> Array[Dictionary]:
	return [{"body":_body,"width":width,"ratio":1.0}]

func passage_swing_radius() -> float:
	return width

func lock_x() -> float:
	return width-.085

func _set_leaf_angle(angle: float) -> void:
	for leaf: Dictionary in motion_leaves():
		var body: AnimatableBody3D = leaf.body
		body.rotation.y = angle*float(leaf.ratio)

func _sync_leaf_bodies(enabled: bool, publish: bool = false) -> void:
	for leaf: Dictionary in motion_leaves():
		var body: AnimatableBody3D = leaf.body
		if publish: body.force_update_transform()
		body.sync_to_physics = enabled

func closed_leaf_bounds() -> AABB:
	return AABB(Vector3(.01, LEAF_UNDERCUT, -.022),
			Vector3(width - .02, height - LEAF_UNDERCUT - .01, .044))

func hose_blocks_close() -> bool:
	for hose: Node in get_tree().get_nodes_in_group("deployed_fire_hoses"):
		if hose.crosses_doorway(global_transform, closed_leaf_bounds()):
			return true
	return false


func _play_knock() -> void:
	AudioPolicy.present_3d(StringName("interaction." + KNOCK_CUE),
			global_position + Vector3(0, 1.4, 0), 1.0, StringName(name))


func interact(_player: Node) -> void:
	_configure_easy_motion()
	if RealityState.save_write_blocked or _hand_gripped: return
	if _moving or (_key_turning and _player != null):
		return
	if _player != null and story_held() and not open:
		_rattle()
		return
	if leaf_state == "locked":
		if _player != null and height >= 1.2 and door_kind != "cabinet" and passage_allowed():
			if request_passage(_player as Node3D): _passage_holds.clear()
			return
		_rattle()
		return
	if not motion_clear(not open) or (open and hose_blocks_close()): return
	_passage_holds.clear()
	_begin_motion(not open)


func _begin_motion(want_open: bool) -> void:
	_moving = true
	open = want_open
	motion_revision += 1
	_play_move()
	var tween := create_tween()
	_leaf_motion = tween
	if open:
		tween.tween_method(_move_commanded_open, _body.rotation.y, motion_target_angle(true), 0.5).set_trans(Tween.TRANS_SINE)
	else:
		tween.tween_method(_move_commanded_close, _body.rotation.y, motion_target_angle(false), 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_settled)


func _move_commanded_open(angle: float) -> void:
	if not _sweep_clear(angle):
		_stop_obstructed_motion()
		return
	_set_leaf_angle(angle)


func _stop_obstructed_motion() -> void:
	if _leaf_motion != null and _leaf_motion.is_valid(): _leaf_motion.kill()
	open = absf(_body.rotation.y) > .01
	_settled()

func _move_commanded_close(angle: float) -> void:
	if hose_blocks_close() or not _sweep_clear(angle):
		_stop_obstructed_motion()
		return
	_set_leaf_angle(angle)

## The leaf owner retains its authored angular stop.
func motion_target_angle(want_open: bool) -> float:
	return deg_to_rad(-100.0 if swing_out else 100.0) if want_open else 0.0


func opening_clear() -> bool:
	return motion_clear(true)

## Query an initial standing position without moving an actor or operating the
## leaf. Use the actual fitted boxes over the complete closed-to-open arc.
func standing_position_clear(foot: Vector3, radius: float, body_height: float) -> bool:
	if not is_instance_valid(_body) or not is_inside_tree(): return false
	for leaf: Dictionary in motion_leaves():
		var body: AnimatableBody3D = leaf.body
		if not is_instance_valid(body): return false
		var target := motion_target_angle(true)*float(leaf.ratio)
		var steps := maxi(1, ceili(absf(target) / deg_to_rad(2.0)))
		var margin := .03 + 2.0 * (float(leaf.width) + .1) * sin(absf(target) / steps * .25)
		for child: Node in body.get_children():
			var collision := child as CollisionShape3D
			if collision == null or collision.disabled: continue
			if not collision.shape is BoxShape3D: return false
			var box := collision.shape as BoxShape3D
			var half := box.size * .5
			for index in range(steps + 1):
				var pose := body.transform
				pose.basis = Basis(Vector3.UP, target * float(index) / steps - body.rotation.y) * pose.basis
				var at := global_transform * pose * collision.transform
				if foot.y >= at.origin.y + half.y + margin or foot.y + body_height <= at.origin.y - half.y - margin: continue
				var local := at.affine_inverse() * foot
				var dx := maxf(absf(local.x) - half.x, 0.0)
				var dz := maxf(absf(local.z) - half.z, 0.0)
				if dx * dx + dz * dz <= pow(radius + margin, 2): return false
	return true


## People and carried stock keep their real collision throughout passage.
## Sample the authored leaf sweep, including its hinge setback, and inflate
## between samples. This is occupant clearance; the route motor still checks
## the floor, jambs, walls and furniture along the character's own movement.
func motion_clear(opening: bool) -> bool:
	return _sweep_clear(motion_target_angle(opening))


func _sweep_clear(target: float) -> bool:
	if not is_instance_valid(_body) or not is_inside_tree(): return false
	for leaf: Dictionary in motion_leaves():
		if not is_instance_valid(leaf.body): return false
	var angle := target - _body.rotation.y
	var steps := maxi(1, ceili(absf(angle) / deg_to_rad(2.0)))
	var margin := .03 + 2.0 * (width + .1) * sin(absf(angle) / steps * .25)
	var people: Array[Node] = get_tree().get_nodes_in_group("animated_residents")
	people.append_array(get_tree().get_nodes_in_group("player_controller"))
	var occupants: Array[Dictionary] = []
	var carried_bounds: Array[AABB] = []
	for person: Node in people:
		var actor := person as Node3D
		if actor == null or not actor.is_visible_in_tree() or actor.get_world_3d() != get_world_3d(): continue
		var is_player := actor.is_in_group("player_controller")
		var radius := .33 if is_player else .28
		var body_height := 1.524 if is_player else 1.55
		var foot := actor.global_position
		if is_player:
			var capsule := actor.get("_capsule") as CapsuleShape3D
			if capsule != null:
				radius = capsule.radius
				body_height = capsule.height
		else:
			var occupancy: Dictionary = StandingOccupancy.read(actor)
			if bool(occupancy.get("invalid", false)): return false
			if not occupancy.is_empty():
				foot = occupancy.base
				radius = float(occupancy.radius)
				body_height = float(occupancy.height)
		var relative := to_local(foot)
		if relative.y <= height + margin and relative.y + body_height >= -margin \
				and Vector2(relative.x, relative.z).length() <= width + radius + margin + .1:
			occupants.append({"foot": foot, "radius": radius, "height": body_height})
		if actor.has_method("held_stock_body"):
			var stock := actor.call("held_stock_body") as PhysicsBody3D
			if is_instance_valid(stock):
				for node: Node in stock.find_children("*", "CollisionShape3D", true, false):
					var shape := node as CollisionShape3D
					if shape.disabled or shape.shape == null: continue
					# A conservative bound from the actual held collision shape,
					# independent of collision masks or owner exceptions.
					var mesh := shape.shape.get_debug_mesh()
					if mesh == null: return false
					carried_bounds.append(shape.global_transform * mesh.get_aabb())
	if occupants.is_empty() and carried_bounds.is_empty(): return true
	for leaf: Dictionary in motion_leaves():
		var body: AnimatableBody3D = leaf.body
		if not is_instance_valid(body): return false
		var leaf_angle := target*float(leaf.ratio)-body.rotation.y
		var leaf_steps := maxi(1, ceili(absf(leaf_angle)/deg_to_rad(2.0)))
		var leaf_margin := .03+2.0*(float(leaf.width)+.1)*sin(absf(leaf_angle)/leaf_steps*.25)
		for child: Node in body.get_children():
			var collision := child as CollisionShape3D
			if collision == null or collision.disabled: continue
			if not collision.shape is BoxShape3D: return false
			var box := collision.shape as BoxShape3D
			var half := box.size * .5
			for i in range(leaf_steps + 1):
				var pose := body.transform
				pose.basis = Basis(Vector3.UP, leaf_angle * float(i) / leaf_steps) * pose.basis
				var at := global_transform * pose * collision.transform
				var inverse := at.affine_inverse()
				for occupant: Dictionary in occupants:
					var foot: Vector3 = occupant.foot
					if foot.y >= at.origin.y + half.y + leaf_margin \
							or foot.y + float(occupant.height) <= at.origin.y - half.y - leaf_margin: continue
					var local := inverse * foot
					var dx := maxf(absf(local.x) - half.x, 0.0)
					var dz := maxf(absf(local.z) - half.z, 0.0)
					if dx * dx + dz * dz <= pow(float(occupant.radius) + leaf_margin, 2): return false
				var leaf_bounds := AABB(-half, box.size).grow(leaf_margin)
				for bounds: AABB in carried_bounds:
					if leaf_bounds.intersects(inverse * bounds): return false
	return true


func npc_set_open(want_open: bool, resident_id := "") -> void:
	_configure_easy_motion()
	if want_open:
		var holder: Node3D
		for candidate in get_tree().get_nodes_in_group("resident_placeholders"):
			if str(candidate.get("resident_id")) == resident_id: holder = candidate as Node3D; break
		# An empty NPC identity is not the player and cannot borrow her key.
		request_passage(holder, resident_id if not resident_id.is_empty() else "__unidentified_npc__")
	elif open:
		interact(null) # An explicit close remains available to authored actions.


## Story owners that keep this door shut to the player (the prologue keeps her
## in 4B until the opening ends). Residents and their keys are unaffected.
var _story_holds := {}


func hold_shut(owner: Object, on: bool) -> void:
	if on:
		_story_holds[owner.get_instance_id()] = true
		# An open leaf closes when the hold begins, if nothing stands in it.
		if open and not _moving and not _hand_gripped and motion_clear(false) and not hose_blocks_close():
			_passage_holds.clear()
			_begin_motion(false)
	else:
		_story_holds.erase(owner.get_instance_id())


func story_held() -> bool:
	return not _story_holds.is_empty()


func passage_allowed(resident_id := "") -> bool:
	if resident_id.is_empty() and story_held(): return false
	if leaf_state != "locked": return true
	return DoorKeyring.player_has_key(self) if resident_id.is_empty() else DoorKeyring.resident_has_key(resident_id, self)


## Approach owners renew this each active frame and release it on exit/cancel.
## A vanished owner or a stopped controller cannot hold a real closer forever.
func hold_passage(actor: Node3D) -> void:
	if not is_instance_valid(actor) or not actor.is_inside_tree() or actor.is_queued_for_deletion(): return
	_passage_holds[actor.get_instance_id()] = {
		"owner": weakref(actor), "until": Time.get_ticks_msec() + PASSAGE_HOLD_MS}


func release_passage(actor: Node3D) -> void:
	var was_held := not _passage_holds.is_empty()
	if is_instance_valid(actor): _passage_holds.erase(actor.get_instance_id())
	_prune_passage_holds()
	if was_held and _passage_holds.is_empty(): _passage_released()


func passage_held() -> bool:
	var was_held := not _passage_holds.is_empty()
	_prune_passage_holds()
	if was_held and _passage_holds.is_empty(): _passage_released()
	return not _passage_holds.is_empty()


func _prune_passage_holds() -> void:
	var now := Time.get_ticks_msec()
	for identity: int in _passage_holds.keys():
		var lease: Dictionary = _passage_holds[identity]
		var actor := (lease.owner as WeakRef).get_ref() as Node3D
		if actor == null or not actor.is_inside_tree() or actor.is_queued_for_deletion() or now >= int(lease.until):
			_passage_holds.erase(identity)


func _passage_released() -> void:
	# The last approach owner has let go. A real closer receives the same
	# release notification as a hand, and decides its own proof/refusal.
	# Pending leaf motion will publish its own single settled notification.
	if not is_inside_tree() or _moving or _hand_gripped or _key_turning or not open or leaf_state == "locked": return
	manipulation_changed.emit()


## Directional passage uses the same key and durable lock owner as a deliberate
## key click. No hidden relock is left behind when the door stays open.
func request_passage(actor: Node3D, resident_id := "") -> bool:
	if RealityState.save_write_blocked or _hand_gripped or not passage_allowed(resident_id): return false
	if _moving: return open
	if _key_turning: return true
	if is_ready_for_passage() and is_equal_approx(_body.rotation.y, motion_target_angle(true)): return true
	if not opening_clear(): return false
	if leaf_state == "locked":
		leaf_state = "closed"
		_relock_after_close = false
		DoorKeyring.remember_lock(self, false)
		_play_latch()
		_turn_key(actor)
	_begin_motion(true)
	return true


func manipulation_target(hit: Dictionary) -> Dictionary:
	var owned := false
	for leaf: Dictionary in motion_leaves():
		if hit.get("collider") == leaf.body: owned = true
	if not owned or _key_turning: return {}
	# Lily's November13 door exception: a full-size leaf uses ordinary click
	# open/close. The legacy marker deliberately falls through ConstrainedGrab.
	if height >= 1.2 and door_kind != "cabinet": return {"legacy": true}
	_configure_easy_motion()
	return {"owner":self,"part":_body,"frame":self,"kind":"hinge","axis":Vector3.UP,
		"minimum":minf(0,motion_target_angle(true)),"maximum":maxf(0,motion_target_angle(true)),
		"gesture_travel_px":240.0,"gesture_screen_axis":Vector2.RIGHT*signf(motion_target_angle(true)),
		"bind_holder":_easy.bind_holder,"unobstructed_hold":true,
		"reach_point":func():return to_global(Vector3(width*.5,1.0,0)),
		"read":func(): return _body.rotation.y,"write":_move_by_hand,
		"owns":func(): return _hand_gripped,
		"begin":_take_leaf,"end":_release_leaf}

func _take_leaf() -> bool:
	if _key_turning: return false
	_configure_easy_motion()
	_easy.stop()
	if _leaf_motion!=null and _leaf_motion.is_valid():_leaf_motion.kill()
	# Pointer events arrive between physics ticks. Sync-to-physics can discard
	# the first incremental angle before the next tick, shortening a fixed
	# gesture by one event. Publish hand motion immediately while held; the
	# existing closer/NPC physics synchronisation resumes on release.
	_sync_leaf_bodies(false)
	_hand_gripped = true
	_moving = true
	_passage_holds.clear()
	motion_revision += 1
	return true

func _move_by_hand(angle: float) -> void:
	if not _hand_gripped: return
	if leaf_state == "locked":
		if not has_meta("hand_motion_sound"):
			_play_locked()
			set_meta("hand_motion_sound",true)
		return
	var old := _body.rotation.y
	var accepted:=clampf(angle,minf(0,motion_target_angle(true)),maxf(0,motion_target_angle(true)))
	if absf(accepted)<absf(old) and hose_blocks_close():return
	if not _sweep_clear(accepted): return
	_set_leaf_angle(accepted)
	open = absf(accepted) > .01
	if not is_equal_approx(old,accepted) and not has_meta("hand_motion_sound"):
		_play_move()
		set_meta("hand_motion_sound",true)

func _release_leaf() -> void:
	_sync_leaf_bodies(true,true)
	_hand_gripped = false
	remove_meta("hand_motion_sound")
	_settled()

func mechanism_snapshot() -> Dictionary:
	# Normalize float32 transform endpoints before entering the durable record.
	return {"angle":clampf(_body.rotation.y,minf(0,motion_target_angle(true)),maxf(0,motion_target_angle(true)))}

func valid_mechanism(value: Variant) -> bool:
	return value is Dictionary and value.size()==1 and typeof(value.get("angle")) in [TYPE_FLOAT,TYPE_INT] \
		and is_finite(float(value.angle)) and float(value.angle)>=minf(0,motion_target_angle(true))-.000001 \
		and float(value.angle)<=maxf(0,motion_target_angle(true))+.000001

func restore_mechanism(value: Dictionary) -> void:
	if not valid_mechanism(value): return
	_settlement_generation += 1
	if _leaf_motion != null and _leaf_motion.is_valid(): _leaf_motion.kill()
	_hand_gripped = false;_moving = false
	_sync_leaf_bodies(false)
	_set_leaf_angle(clampf(float(value.angle),minf(0,motion_target_angle(true)),maxf(0,motion_target_angle(true))))
	_sync_leaf_bodies(true,true)
	open = absf(_body.rotation.y)>.01
	_configure_easy_motion()
	_easy.schedule()


func _turn_key(holder: Node) -> void:
	_key_turning = true
	var key := preload("res://assets/props/resident_key.glb").instantiate() as Node3D
	var face := signf(to_local(holder.global_position).z) if holder is Node3D else 1.0
	if is_zero_approx(face): face = 1.0
	key.position = Vector3(lock_x(),.89,_hinge_offset+face*.050)
	if door_kind == "cabinet" or height < 1.2:
		key.position = Vector3(width-.055,height*.53,_hinge_offset+face*.05)
	key.basis = Basis(Vector3.UP,face*PI*.5)*Basis(Vector3.RIGHT,PI*.5)
	var brass := MatLib.get_mat("brass_dull").duplicate() as StandardMaterial3D
	brass.uv1_triplanar = false
	for mesh: MeshInstance3D in key.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = brass
	_body.add_child(key)
	var turn := create_tween()
	turn.tween_property(key,"rotation:x",key.rotation.x+PI*.5,.22)
	turn.tween_interval(.12)
	turn.tween_callback(func():
		key.queue_free()
		_key_turning = false)


## An NPC may cross only after this owner's real opening motion has settled.
## A locked leaf remains a refused passage even if someone locked it while open.
func is_ready_for_passage() -> bool:
	if not is_instance_valid(_body) or leaf_state == "locked" or not open or _moving: return false
	for leaf: Dictionary in motion_leaves():
		var body: AnimatableBody3D = leaf.body
		if not is_instance_valid(body) or absf(body.rotation.y-motion_target_angle(true)*float(leaf.ratio)) > deg_to_rad(2.0): return false
	return true


func _settled() -> void:
	# Tween callbacks run before AnimatableBody publishes its last transform.
	# Keep the leaf owned until that publication; a closer must not start and
	# a save subscriber must not capture the penultimate angle meanwhile.
	_settlement_generation += 1
	var generation := _settlement_generation
	var accepted_revision := motion_revision
	var tree := get_tree()
	await tree.physics_frame
	await tree.physics_frame
	if not is_inside_tree() or not is_instance_valid(_body) or _hand_gripped \
			or generation != _settlement_generation or accepted_revision != motion_revision: return
	_moving = false
	_configure_easy_motion()
	_easy.schedule()
	if not open:
		_play_latch()
	_relock_after_close = false
	manipulation_changed.emit()


func _configure_easy_motion() -> void:
	# Some fabricated/landmark subclasses build their leaf without base _ready.
	# This shared finalizer registers their passage and lock targets too.
	if is_inside_tree() and height >= 1.2 and door_kind != "cabinet" and is_instance_valid(_body):
		add_to_group("passage_doors")
		if not _body.has_node("KeyholeControl"): _build_keyhole()
	if _easy!=null:return
	_easy=preload("res://scripts/props/easy_door_motion.gd").new(self)
	set_physics_process(false)
	if open:_easy.schedule()

func _physics_process(delta: float) -> void:
	if _easy!=null:_easy.update(delta)

func _rattle() -> void:
	var tween := create_tween()
	for i in 3:
		tween.tween_callback(_play_locked)
		tween.tween_interval(0.09)


func _play_move() -> void:
	if _squeak:
		_squeak.play()
	else:
		AudioPolicy.present_3d(&"interaction.door_move", global_position, 1.0,
				StringName(name))


func _play_latch() -> void:
	if _click:
		_click.play()
	else:
		AudioPolicy.present_3d(&"interaction.door_latch", global_position, 1.0,
				StringName(name))


func _play_locked() -> void:
	if _click:
		_click.play()
	else:
		AudioPolicy.present_3d(&"interaction.door_locked", global_position, 1.0,
				StringName(name))


func apply_hinge_setback() -> void:
	if _body == null or is_zero_approx(_hinge_offset):
		return
	for child in _body.get_children():
		if child is MeshInstance3D:
			child.position.z += _hinge_offset


## Compatibility builder for the landmark leaf. Its detailed ball-tipped
## hinge is collapsed with the rest of that hero's brass in _ready().
func butt_hinge(parent: Node3D, at_y: float,
		material: StandardMaterial3D) -> void:
	_cyl(parent, 0.011, 0.105, Vector3(0, at_y, -HINGE_SETBACK),
			material, 0, 10)
	for end in [-1.0, 1.0]:
		_cyl(parent, 0.014, 0.014,
				Vector3(0, at_y + end * 0.059, -HINGE_SETBACK),
				material, 0, 8)


func _box(parent: Node3D, size: Vector3, at: Vector3,
		material: StandardMaterial3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	node.material_override = material
	parent.add_child(node)
	return node


func _cyl(parent: Node3D, radius: float, length: float, at: Vector3,
		material: StandardMaterial3D, x_rotation: float,
		segments := 12) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = segments
	node.mesh = mesh
	node.position = at
	node.rotation_degrees.x = x_rotation
	node.material_override = material
	parent.add_child(node)
	return node
