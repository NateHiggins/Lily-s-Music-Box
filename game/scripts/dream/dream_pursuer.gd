class_name DreamPursuer
extends CharacterBody3D
## N6: the Tenant as one invisible navigation body wearing the just-integrated
## subject's shadows-only silhouette.
##
## The pursuit numbers and rules are N3's measured contract, unchanged
## (art/renders/dream_light_n3): lamp-on with a clear physics line refreshes
## the target continuously at the lit speed; darkness decays to a coarse
## last-known point sampled from footsteps, at the dark speed; a stop is one
## final audible plant so darkness delays capture but can never make the run
## endless. What N6 adds is the real maze: movement follows the assembled
## chain's door waypoints, so the body never teleports and never crosses
## closed collision, and acquisition rays are blocked by real module walls.
##
## No mesh, face, attack animation or true form exists here. The silhouette
## is the resident's own hero model forced to SHADOW_CASTING_SETTING_SHADOWS_ONLY;
## it can fall on a wall, and it can never be looked at.

signal captured

const DreamAssist := preload("res://scripts/dream/dream_assist.gd")
const BODY_RADIUS := 0.28
const BODY_HEIGHT := 1.70
const RAY_HEIGHT := 1.05
const ARRIVE_M := 0.05
const HERO_MODEL_DIR := "res://assets/characters"
const Lifecycle := preload("res://scripts/dream/dream_organelle_lifecycle.gd")
const CastPresentation := preload("res://scripts/characters/cast_model_presentation.gd")
const WardrobeRules := preload("res://scripts/characters/wardrobe_rules.gd")

var plan: Dictionary = {}
var profile: Dictionary = {}
var player: Node3D
var silhouette_source := ""

var elapsed_s := 0.0
var acquisition_time_s := -1.0
var capture_time_s := -1.0
var acquired := false
var is_captured := false
var last_known_position := Vector3.ZERO
var lifecycle_stage := Lifecycle.Stage.MATURE


## Classification only: the root supplies its existing bounded run clock.
func classify_lifecycle(run_elapsed_s: float, run_cap_s: float) -> int:
	lifecycle_stage = Lifecycle.bounded_run_stage(run_elapsed_s, run_cap_s)
	return lifecycle_stage


func lifecycle_stage_name() -> String:
	return Lifecycle.stage_name(lifecycle_stage)

var _lit_speed_mps := 6.35
var _dark_speed_mps := 3.35
var _hearing_period_s := 0.72
var _capture_radius_m := 0.75
var _hearing_due_s := 0.0
var _last_target_position := Vector3.ZERO
var _target_was_moving := false
## A case profile may name one room-grammar event that makes the player's
## present position immediately legible. This is still the same Tenant and the
## same last-known-position pursuit; the profile changes what counts as a
## footfall, not who owns movement.
var _attention_event := ""
var _profile_event_count := 0


## The fractal, when the world is one. Null on the chain path, and every use
## of it below falls back to the chain helpers -- so this file works unchanged
## against either world rather than being ported to the new one.
var rooms: DreamRoomBuilder


func setup(maze_plan: Dictionary, pursuit_profile: Dictionary,
		target_player: Node3D, seed_hex: String) -> void:
	plan = maze_plan
	profile = pursuit_profile
	player = target_player
	name = "TenantNavigationBody"
	collision_layer = 2
	collision_mask = 1
	var body_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	body_shape.shape = capsule
	body_shape.position.y = BODY_HEIGHT * 0.5
	add_child(body_shape)
	_seed_run(seed_hex)
	_borrow_silhouette(str(profile.get("silhouette_resident", "")))
	var spawn: Array = plan.get("spawn_pursuer", [0.0, 0.0])
	position = Vector3(spawn[0], 0.0, spawn[1])
	if player != null:
		last_known_position = _flat(player.global_position)
		_last_target_position = last_known_position


## The exact campaign seed arrives as sixteen hex digits. Consume the two
## 32-bit halves (N4's contract) and fold them into one in-range RNG seed;
## same campaign, same pursuit jitter, forever.
func _seed_run(seed_hex: String) -> void:
	var halves := DreamMazeBuilder.seed_halves(seed_hex)
	var rng := RandomNumberGenerator.new()
	rng.seed = (halves[0] << 21) ^ halves[1] ^ 0x51E77
	_lit_speed_mps = float(profile.get("lit_speed_mps", 6.35)) \
			+ rng.randf_range(-1.0, 1.0) \
			* float(profile.get("lit_speed_jitter_mps", 0.12))
	_dark_speed_mps = float(profile.get("dark_speed_mps", 3.35)) \
			+ rng.randf_range(-1.0, 1.0) \
			* float(profile.get("dark_speed_jitter_mps", 0.08))
	_hearing_period_s = float(profile.get("hearing_period_s", 0.72)) \
			+ rng.randf_range(-1.0, 1.0) \
			* float(profile.get("hearing_period_jitter_s", 0.08))
	_capture_radius_m = float(profile.get("capture_radius_m", 0.75))
	_attention_event = str(profile.get("attention_event", ""))
	_profile_event_count = 0
	_hearing_due_s = _hearing_period_s


## Called by DreamMazeRoot only after DreamRoomBuilder has accepted a real
## data-authored transition event. Profiles that do not name it ignore it.
## Peter's junction reversal therefore refreshes the ordinary last-known point
## immediately; Mina's pursuit remains byte-for-byte the same path.
func notify_profile_event(event_name: String) -> bool:
	if event_name.is_empty() or event_name != _attention_event or player == null:
		return false
	last_known_position = _flat(player.global_position)
	_hearing_due_s = _hearing_period_s
	_profile_event_count += 1
	return true


## Borrow the subject's own hero model as a shadows-only proxy. Every
## geometry instance is forced out of the beauty pass; any light or autoplay
## the source scene carries is removed. If the model is missing the contract
## survives on a proportioned capsule, loudly.
func _borrow_silhouette(resident_slug: String) -> void:
	var proxy: Node3D = null
	if not resident_slug.is_empty() and CastBodies.wears_cast_body(resident_slug):
		proxy = _rebuilt_silhouette(resident_slug)
		if proxy != null:
			silhouette_source = resident_slug
			proxy.name = "BorrowedSilhouette"
			_force_shadows_only(proxy)
			return
	if not resident_slug.is_empty():
		var path := "%s/%s/%s.gltf" % [HERO_MODEL_DIR, resident_slug,
				resident_slug]
		var packed := load(path) as PackedScene
		if packed != null:
			proxy = packed.instantiate()
			silhouette_source = resident_slug
	if proxy == null:
		push_warning("dream silhouette model missing for '%s'; capsule proxy"
				% resident_slug)
		var stand_in := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = BODY_RADIUS
		capsule.height = BODY_HEIGHT
		stand_in.mesh = capsule
		stand_in.position.y = BODY_HEIGHT * 0.5
		proxy = stand_in
		silhouette_source = "capsule_fallback"
	proxy.name = "BorrowedSilhouette"
	_force_shadows_only(proxy)
	add_child(proxy)


## A resident who wears a rebuilt body casts that body's shadow, dressed as the wardrobe rules dress them at home
## and standing in the cast's own pose, as they are met in the building (order w9189b10b24ac: the dream was the last
## place still reading the old bodies). Null, and nothing left behind, when the rebuilt body refuses to build.
func _rebuilt_silhouette(resident_slug: String) -> Node3D:
	var who := CastBodies.cast_person(resident_slug)
	var model := CastBodies.cast_model(resident_slug)
	var probe: RefCounted = CastPresentation.Wardrobe.new()
	probe.person_id = who
	probe.read_wardrobe(model.get_base_dir())
	var rules := WardrobeRules.new()
	if not rules.load_table():
		return null
	var at_home := {"place": "home", "activity": "rest"}
	var parts: Array = rules.parts_for(who, rules.choose(who, at_home), probe.notes, "", at_home).parts
	var body: Node3D = CastPresentation.new()
	body.configure(who, model, parts)
	add_child(body)
	if not bool(body.ready_ok):
		remove_child(body)
		body.queue_free()
		return null
	return body


func _force_shadows_only(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if node is Light3D:
		node.queue_free()
		return
	if node is AnimationPlayer:
		(node as AnimationPlayer).stop()
	for child in node.get_children():
		_force_shadows_only(child)


## How high above the floor a body may stand and still be taken. The dream's Tenant walks the floor and cannot
## climb (Lily's ruling dream_parkour_tenant_20261117), so a body on a high enough perch is beyond it. Unset (INF)
## is the old behaviour: distance alone.
var reach_height_m := INF


func _within_reach() -> bool:
	if player == null or not is_finite(reach_height_m):
		return true
	return player.global_position.y <= reach_height_m


## One deterministic pursuit step. DreamMazeRoot drives this from its physics
## loop in production; tests drive it directly at a fixed rate.
func advance_fixed(delta: float) -> void:
	if is_captured or player == null:
		return
	elapsed_s += delta
	var target := _flat(player.global_position)
	var target_moving := target.distance_to(_last_target_position) > 0.00001
	if _target_was_moving and not target_moving:
		# The final shoe plant is audible (N3's corrected rule): a stop is a
		# real place the body can finish reaching, never a hiding state.
		last_known_position = target
	_last_target_position = target
	_target_was_moving = target_moving

	var clear_light := lamp_finds_target()
	if clear_light:
		if not acquired:
			acquisition_time_s = elapsed_s
		acquired = true
		last_known_position = target
	else:
		_hearing_due_s -= delta
		if _hearing_due_s <= 0.0:
			if target_moving:
				last_known_position = target
			_hearing_due_s += _hearing_period_s

	# THE LIGHT IS A DETERRENT. Owner ruling 2026-08-18: "remove the light
	# causing capture thing, i want the world reacting to the light being a
	# deterrent but the world needs to be navigatable without the light on."
	#
	# This inverts N3 and the brief's "light on gives information and gives the
	# player away". It used to read `_lit_speed_mps if clear_light and
	# acquired`, with lit at 6.35 m/s against a 4.6 m/s run -- so switching the
	# lamp on made the Tenant strictly faster than the player could run, and
	# light was the thing that got you caught.
	#
	# Now the light HOLDS IT OFF, and the cost of using it is that the building
	# answers: the trunk's `condition: lamp_on` and the surfaces the shader
	# wakes are the world reacting. So the continuous decision survives intact
	# and only changes sides -- lamp on keeps the Tenant back and rouses the
	# room; lamp off quiets the room and lets the Tenant close.
	#
	# `acquired` is deliberately no longer part of this. It still records that
	# the Tenant knows where the player is, which is what the hearing pings and
	# last_known_position are for, but knowing must not also mean moving
	# faster: that was the second half of light causing capture.
	_advance_along_route(step_speed(clear_light) * delta)
	if _flat(position).distance_to(target) <= _capture_radius_m and _within_reach():
		is_captured = true
		capture_time_s = elapsed_s
		captured.emit()


## N3's acquisition gate against the real light owner: the player's actual
## service lamp must be on AND an unobstructed physics line must exist.
## Module walls are real layer-1 collision, so acquisition can never cross
## opaque architecture.
##
## "Finds" is the right word and "acquires" is not, now that the Tenant is
## characterised (design/THE_TENANT.md): the lamp does not target her, it
## EXPOSES her. What follows is not her locking on, it is her being seen.
func lamp_finds_target() -> bool:
	if player == null or not player.has_method("lamp_is_enabled") \
			or not player.call("lamp_is_enabled"):
		return false
	return has_clear_line_to_target()


func has_clear_line_to_target() -> bool:
	var from := global_position + Vector3.UP * RAY_HEIGHT
	var to: Vector3 = player.global_position + Vector3.UP * RAY_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var exclude: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Test hook mirroring N3: one acquisition scan without movement.
func scan_light_once() -> bool:
	if lamp_finds_target():
		acquired = true
		acquisition_time_s = elapsed_s
		last_known_position = _flat(player.global_position)
	return acquired


## Reset for a paired measurement run without changing seeded parameters.
func reset_run(at: Vector3) -> void:
	elapsed_s = 0.0
	acquisition_time_s = -1.0
	capture_time_s = -1.0
	acquired = false
	is_captured = false
	_hearing_due_s = _hearing_period_s
	position = at
	if player != null:
		last_known_position = _flat(player.global_position)
		_last_target_position = last_known_position
		_target_was_moving = false


## The speed it moves at this step: lit or dark, slowed by DREAM ASSIST when that is on.
func step_speed(clear_light: bool) -> float:
	return (_lit_speed_mps if clear_light else _dark_speed_mps) * DreamAssist.pursuer_speed()

func run_parameters() -> Dictionary:
	return {
		"lit_speed_mps": _lit_speed_mps,
		"dark_speed_mps": _dark_speed_mps,
		"hearing_period_s": _hearing_period_s,
		"capture_radius_m": _capture_radius_m,
		"attention_event": _attention_event,
		"profile_event_count": _profile_event_count,
	}


## Move a distance budget along the chain toward the last-known point:
## straight to it inside the same module, otherwise through the connecting
## door centers in order. Segments stay inside convex module rects, so the
## body follows the validated graph and cannot cut a wall corner.
func _advance_along_route(budget: float) -> void:
	var here := _flat(position)
	var goal := _flat(last_known_position)
	# ROUTE OVER WHATEVER THE WORLD IS. The chain resolved a room by its
	# module id and joined two of them by index arithmetic; the pocket
	# resolves by path key and walks its doors. Both answer the same two
	# questions and both return the same near/centre/far waypoint shape, so
	# the prune loop below and everything after it is untouched.
	var my_module := rooms.nav_room_at(here.x, here.z) if rooms != null \
			else DreamMazeBuilder.nav_module_at(plan, here.x, here.z)
	var goal_module := rooms.nav_room_at(goal.x, goal.z) if rooms != null \
			else DreamMazeBuilder.nav_module_at(plan, goal.x, goal.z)
	var waypoints: Array = []
	if my_module != "" and goal_module != "" and my_module != goal_module:
		waypoints = rooms.route(my_module, goal_module) if rooms != null \
				else DreamMazeBuilder.chain_route(plan, my_module, goal_module)
	waypoints.append(goal)
	# The route is recomputed every step, so waypoints already passed must be
	# pruned or the body walks back to them forever at a doorway.
	while waypoints.size() >= 2:
		var w0 := _flat(waypoints[0])
		var w1 := _flat(waypoints[1])
		if here.distance_to(w1) <= w0.distance_to(w1) + 0.01:
			waypoints.pop_front()
		else:
			break
	for waypoint in waypoints:
		if budget <= 0.0:
			break
		var flat_goal := _flat(waypoint)
		var leg := flat_goal - _flat(position)
		var length := leg.length()
		if length <= ARRIVE_M:
			continue
		var step := minf(budget, length)
		position += leg.normalized() * step
		budget -= step


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
