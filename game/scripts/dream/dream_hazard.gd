class_name DreamHazard
extends RefCounted
## N7: one authored danger in the dream, and the fairness contract around it.
##
## The brief's bar is not "the hazard works", it is **"the player
## understands in the half-second before impact"**. So every hazard here
## owns three things in order: a TELL that starts at tell_radius, a
## CONDITION that decides whether the danger is live at all, and only
## then a CONTACT inside clearance_radius. A hazard that can contact
## before its tell has started is a bug by construction, and the field
## measures the realised warning on every impact so the claim is a
## number rather than an intention.
##
## Geometry comes from the catalog through DreamMazeBuilder's plan.
## Behaviour comes from the profile's tuning block. Nothing here is
## hardcoded per case: the same class runs Mina's three and the five the
## later slots introduce.

## Returned by evaluate() when nothing happens. An outcome string means
## the run ends and must be one of DreamDirector.OUTCOMES.
const NONE := ""
const DreamAssist := preload("res://scripts/dream/dream_assist.gd")
const Lifecycle := preload("res://scripts/dream/dream_organelle_lifecycle.gd")

var id := ""
## The catalog socket this instance came from. See configure(): `id` is which
## hazard, `socket` is which KIND of hazard, and the fractal is what separated
## them.
var socket := ""
var kind := ""
var module := ""
var position := Vector3.ZERO
var clearance_radius := 0.35
var tell_radius := 4.60
var minimum_warning_s := 0.50
## True for a hazard whose mouth the builder cut out of the floor. Such a
## hazard is resolved by gravity, not by proximity — see evaluate().
var falls_through := false

## From the profile, not the catalog: what this does to a case's run.
var outcome := ""
var caption := ""
var condition := ""
var break_speed_mps := 3.8
## The height it reaches, metres above its floor (Lily's ruling dream_parkour_pressure_20261117, "hazards by height"):
## a body is touched only where it overlaps this band. Unbounded when the catalogue gives none.
var band := Vector2(-INF, INF)
## Period and live window in seconds for a hazard live only on a beat; zero when it is always live.
var rhythm := Vector2.ZERO
## How tall a body is when the caller cannot say (a crouched body passes its own, shorter capsule height).
const BODY_HEIGHT_M := 1.7

## Tell state. -1.0 means the player has not been close enough yet.
var tell_started_s := -1.0
var contacted := false
var contact_s := -1.0
var lifecycle_stage := Lifecycle.Stage.MATURE
## The distance at which the tell first fired, kept for the impact record
## so a reviewer can see the player had room as well as time.
var tell_distance := 0.0

## Substantial organic limbs are contact geometry belonging to THIS hazard,
## not to their renderer. DreamHazardGrowth publishes the exact centerlines
## it drew and this owner evaluates them with the player's standing capsule.
## A path is absent for the old catalog hazards and for purely decorative
## capillary veins, so the original clearance-circle contract is unchanged.
var contact_paths: Array[PackedVector3Array] = []
var contact_tube_radius := 0.0


func classify_lifecycle(run_elapsed_s: float, run_cap_s: float) -> int:
	lifecycle_stage = Lifecycle.bounded_run_stage(run_elapsed_s, run_cap_s)
	return lifecycle_stage


func lifecycle_stage_name() -> String:
	return Lifecycle.stage_name(lifecycle_stage)


func configure(record: Dictionary, tuning: Dictionary) -> void:
	id = str(record.get("id", ""))
	# WHICH CATALOG SOCKET THIS IS, as distinct from WHICH INSTANCE OF IT.
	# The chain placed every module at most once, so a socket id named exactly
	# one hazard in the world and the two were the same fact. The fractal can
	# have three live rooms all remembering D03, and then "open_lift_void"
	# names three different holes in three different floors. `id` stays unique
	# so a tell, a contact and a caption can never be attributed to the wrong
	# one; `socket` is what the profile's allowlist and tuning are written
	# against. On the chain path they are identical and nothing changes.
	socket = str(record.get("socket", record.get("id", "")))
	kind = str(record.get("kind", ""))
	module = str(record.get("module", ""))
	var p: Array = record.get("position", [0.0, 0.0])
	position = Vector3(float(p[0]), 0.0, float(p[1]))
	clearance_radius = float(record.get("clearance_radius_m", 0.35))
	# The same rule the builder used to decide what to cut, read from the
	# same field, so geometry and behaviour can never disagree about which
	# hazards are holes.
	falls_through = kind == "positional"
	# DREAM ASSIST scales the live hazard only; the record (and every room built from it) is left as authored.
	tell_radius = float(record.get("tell_radius_m", 4.60)) * DreamAssist.tell_reach()
	minimum_warning_s = float(record.get("minimum_warning_s", 0.50)) * DreamAssist.tell_lead()
	outcome = str(tuning.get("outcome", ""))
	caption = str(tuning.get("caption", ""))
	condition = str(tuning.get("condition", ""))
	break_speed_mps = float(tuning.get("break_speed_mps", 3.8))
	var b: Array = record.get("band_m", [])
	band = Vector2(float(b[0]), float(b[1])) if b.size() == 2 else Vector2(-INF, INF)
	var r: Array = record.get("rhythm_s", [])
	rhythm = Vector2(float(r[0]), float(r[1])) if r.size() == 2 and float(r[0]) > 0.0 else Vector2.ZERO
	contact_paths.clear()
	contact_tube_radius = 0.0


func set_contact_paths(paths: Array[PackedVector3Array], radius_m: float) -> void:
	contact_paths = paths.duplicate()
	contact_tube_radius = maxf(0.0, radius_m)


## One deterministic step. `elapsed` is the run clock, so the warning a
## player actually got is measurable rather than inferred.
##
## Returns "" for nothing, or an outcome string when the run should end.
## A non-terminating hazard (the hollow runner breaks a floor rather than
## ending a dream) carries outcome "" and reports its contact through
## `contacted` instead.
func evaluate(player_pos: Vector3, lamp_on: bool, speed: float,
		elapsed: float, body_height := BODY_HEIGHT_M) -> String:
	if contacted:
		return NONE
	var flat := Vector3(player_pos.x, 0.0, player_pos.z)
	var d := flat.distance_to(position)

	# THE TELL COMES FIRST AND IT IS UNCONDITIONAL. You hear the chain in
	# the shaft and the hiss in the trunk whether or not your lamp is on
	# and whether or not the danger is currently live -- that is the whole
	# point of darkness being survivable. Arming it here, before any
	# condition is consulted, is what makes the warning honest.
	if tell_started_s < 0.0 and d <= tell_radius:
		tell_started_s = elapsed
		tell_distance = d

	# A void does not "contact" anyone. The builder cut its mouth out of the
	# floor, so the player falls through real missing floor under real
	# gravity, and this only reads the result. Attribution is generous enough
	# to cover the square mouth's corners, which sit outside the clearance
	# circle, and a body below the trigger is necessarily inside a shaft.
	if falls_through:
		if player_pos.y > DreamMazeBuilder.FALL_TRIGGER_Y:
			return NONE
		if d > clearance_radius * 1.5:
			return NONE
		contacted = true
		contact_s = elapsed
		return outcome

	var touches_growth := _touches_contact_path(player_pos)
	if d > clearance_radius and not touches_growth:
		return NONE
	# By height: a body on furniture above a floor hazard, or crouched under a high one, is not touched.
	if not reaches(player_pos.y, body_height):
		return NONE
	if not live_at(elapsed):
		return NONE
	if not _condition_live(lamp_on, speed):
		return NONE
	# A room can become live shortly before a sprint reaches its hazard.
	# Preserve the authored reaction time even when geometric distance alone
	# cannot provide it. Positional voids above remain governed by real gravity.
	if tell_started_s < 0.0 or elapsed - tell_started_s + 0.000001 < minimum_warning_s:
		return NONE
	contacted = true
	contact_s = elapsed
	return outcome


## True when a body with its feet at `feet_y` and `body_height` tall overlaps the hazard's band.
func reaches(feet_y: float, body_height := BODY_HEIGHT_M) -> bool:
	return feet_y < band.y and feet_y + body_height > band.x


## True when a beat hazard is in its live window at run time `elapsed` (always, for a hazard with no beat).
func live_at(elapsed: float) -> bool:
	if rhythm.x <= 0.0:
		return true
	return fposmod(elapsed, rhythm.x) >= rhythm.x - rhythm.y


func _touches_contact_path(player_pos: Vector3) -> bool:
	if contact_paths.is_empty() or contact_tube_radius <= 0.0:
		return false
	# PlayerController's standing capsule is 1.524 m high with a 0.33 m
	# radius. The line between its spherical caps is the exact primitive a
	# swept tube needs to meet; adding the two radii gives contact. Keeping the
	# dimensions here avoids a rules owner depending on the player's script.
	var body_a := player_pos + Vector3.UP * 0.33
	var body_b := player_pos + Vector3.UP * (1.524 - 0.33)
	var contact_r := contact_tube_radius + 0.33
	var contact_r2 := contact_r * contact_r
	for path in contact_paths:
		for i in path.size() - 1:
			if _segment_distance_squared(body_a, body_b, path[i], path[i + 1]) \
					<= contact_r2:
				return true
	return false


## Squared distance between two finite 3-D segments. Kept scalar and
## allocation-free because every live tendril asks it every fixed step.
static func _segment_distance_squared(p1: Vector3, q1: Vector3,
		p2: Vector3, q2: Vector3) -> float:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 0.000001 and e <= 0.000001:
		return p1.distance_squared_to(p2)
	if a <= 0.000001:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 0.000001:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if absf(denom) > 0.000001:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	var closest := (p1 + d1 * s) - (p2 + d2 * t)
	return closest.dot(closest)


## Whether the danger is live at this instant. An unconditional hazard is
## always live inside its clearance; a conditional one is the interesting
## case, because it is where the light stops being purely a benefit.
func _condition_live(lamp_on: bool, speed: float) -> bool:
	match condition:
		"lamp_on":
			# The Vantry trunk's arc reaches for the beam. Darkness leaves
			# a clean narrow passage, which is the ruled lesson: light can
			# activate the danger it reveals.
			return lamp_on
		"running":
			# The hollow runner breaks under a run and holds under a walk.
			return speed >= break_speed_mps
		_:
			return true


## The fairness record the brief requires on every impact: when the tell
## started, how far away the player was when it did, the realised warning
## in seconds, the light state at contact, and the hazard that caused it.
func impact_record(lamp_on: bool) -> Dictionary:
	return {
		"hazard_id": id,
		"kind": kind,
		"module": module,
		"tell_start_s": tell_started_s,
		"tell_distance_m": tell_distance,
		"contact_s": contact_s,
		"realised_warning_s": (contact_s - tell_started_s)
				if tell_started_s >= 0.0 else -1.0,
		"minimum_warning_s": minimum_warning_s,
		"lamp_on": lamp_on,
		"outcome": outcome,
	}
