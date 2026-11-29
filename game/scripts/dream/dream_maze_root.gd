class_name DreamMazeRoot
extends Node3D
## N6: the production dream world. From the committed transaction context it
## deterministically assembles the campaign slot's module chain (N2 catalog),
## spawns the dream body of the player with the real service lamp, and runs
## the Tenant as one invisible navigation body wearing the subject's
## shadows-only silhouette (N3 contract). Capture reaches DreamDirector's
## existing outcome seam; no failure state exists here.
##
## N4's boundary contract is unchanged: identity and revision arrive through
## configure_dream before this node enters the tree, and every (re)build
## starts at D00. A chase frame is never reconstructed.

const START_MODULE_ID := "D00_4B_THRESHOLD"
const PROFILES_PATH := "res://data/dream_profiles.json"
const DreamHazardGrowthScript := preload(
		"res://scripts/dream/dream_hazard_growth.gd")
const DreamViewPortalScript := preload(
		"res://scripts/dream/dream_view_portal.gd")
const DreamEmbraceScript := preload(
		"res://scripts/dream/dream_embrace.gd")
const DreamFaunaDirectorScript := preload(
		"res://scripts/dream/dream_fauna_director.gd")
const DreamIncarnationProfileScript := preload(
		"res://scripts/dream/dream_incarnation_profile.gd")
const DreamIncarnationPlateCacheScript := preload(
		"res://scripts/dream/dream_incarnation_plate_cache.gd")

signal capture_presentation_started
signal capture_presentation_finished

## Tests drive pursuit steps manually when false.
var autonomous := true

## N7. The slot's authored ceiling, read from the catalog, and the clock
## against it. A passage that cannot end is not a passage.
var run_cap_s := 0.0
var run_elapsed_s := 0.0
## One outcome per dream, and it closes the door behind itself. Without
## this, a hazard firing in the same frame as capture would call
## end_dream twice and the second call would be into a director whose
## phase has already moved on.
var _outcome_committed := false

var dream_context: Dictionary = {}
var start_marker: Marker3D
var plan: Dictionary = {}
## The fractal, when it is the world. Null on the chain path.
var rooms: DreamRoomBuilder
## Which room the body is in, as a path and as its key. Only meaningful on the
## fractal path; the chain has no such notion because every module is always
## present.
var _here_path := PackedInt32Array()
var _here_key := ""
## Where the pocket's rooms hang. Named to match the chain builder's own
## container so anything looking for the building finds it on either path.
var _architecture: Node3D
var player: PlayerController
var pursuer: DreamPursuer
var hazards: DreamHazardField
var fauna: Node3D
## Kept so a harness can re-arm the field for a fresh trial without
## reloading the profile or rebuilding the world.
var profile_hazards: Dictionary = {}
## The active case's sentence and spatial grammar come from the same profile
## as pursuit and hazards; neither creates a case-specific owner.
var profile_grammar: Dictionary = {}
var profile_truth: Dictionary = {}
## THE FLOOR IS THE WAKING WORLD (Lily, 2026-11-17; rulings dream_parkour_*_20261117). See dream_parkour.gd.
const Parkour := preload("res://scripts/dream/dream_parkour.gd")
var parkour: Node3D
## The outcome this root last asked the director for, kept so a test without a campaign shell can see it.
var last_outcome_requested := ""
## Lily's ruling dream_parkour_ceiling_20261117: no time limit; a run lasts until the floor or the Tenant ends it.
## The run clock still counts (the lamp and the lifecycle read it); only the fold at the old ceiling is gone.
var run_ceiling_folds := false
## The dream body (ruling dream_parkour_body_20261117): lighter, jumps higher, hauls itself up onto ledges.
const DREAM_JUMP_MPS := 5.2
## The Tenant walks the floor and cannot climb (ruling dream_parkour_tenant_20261117): feet above this are beyond it.
const TENANT_REACH_M := 0.6
## The release print's subject, whose day the dream is partly made of.
var profile_subject := ""
## Inside the Cell: the being's skin across every open doorway of the pocket.
const ThresholdMembranes := preload("res://scripts/dream/dream_threshold_membranes.gd")
var membranes: Node3D
## Inside the Cell, second round: the cell's rainbow trail where the dream body has stood.
const BodyTrail := preload("res://scripts/dream/dream_body_trail.gd")
var body_trail: MeshInstance3D
## INC-V1: one immutable presentation record, reduced and validated before any
## geometry exists. Missing data is the exact current look.
var profile_presentation: Dictionary = DreamIncarnationProfileScript.default_bundle()
var presentation_plates: RefCounted
var _channel_was_open := false
var _channel_sustain_s := 0.0
var _channel_echo_due: Array[float] = []
var _channel_echo_ordinal := 0
## Accessibility text for the hazard tells. Present always, silent unless the
## player has turned the setting on.
var captions: DreamCaptionLayer
var maze_built := false

## One warm fixture beyond each connector; exactly one ever burns.
## See _build_practicals().
var _practicals: Array[OmniLight3D] = []
var _lit_practical := -1

## Head height for the practical, and how far past the doorway it stands. The
## setback is short on purpose: far enough to be a fixture in the next room
## rather than a lamp in the opening, near enough that the aperture frames it.
const PRACTICAL_Y := 1.95
const PRACTICAL_SETBACK_M := 1.5

## How hard the floor gives way. `PlayerController.stagger()` clamps its push
## to 4.2 m/s, so this is well inside what the body already accepts from every
## other stagger in the game — the runner is a stumble, not a launch.
const STUMBLE_PUSH_MPS := 2.6

## The conduit and the arc it throws. See _build_hazard_visuals().
var _arcs: Array[Dictionary] = []
## One batched organic surface for the pocket's hazards that remain live in
## darkness. Contact stays in DreamHazardField; this is its bodily evidence.
var _hazard_growth: MeshInstance3D
## R5's one governed world light. It is fixed to the dominant wound, reads only
## the durable field and never casts a shadow. A zero-energy node is retained
## below threshold so the light itself never pops in and out of ownership.
var _phase_reflected_light: OmniLight3D

## THE INTRUSION, AND THE EMBRACE IT CAN COMMIT. Owner 2026-08-20: the
## warping gold resolves into animated tentacles that intrude into the room
## "and embrace the player if they get too close." The limbs are built by
## DreamHazardGrowth into its one batched surface; what lives here is the
## other half of the ruling -- how much of them EXISTS, and what proximity
## means.
##
## One number owns both. `_intrusion_reach` is derived from the durable
## exposure field at the breach anchor -- the same sample the reflected gold
## light reads -- pushed to the lineage shader as one uniform, and used
## unchanged by the CPU proximity test. Shader and danger cannot disagree,
## because neither ever computes its own copy.
##
## Proximity commits the CAPTURE, through the landed R8 embrace, not a hazard
## outcome: the limbs are her, and touching her has always ended the passage
## the same one way. DreamHazardField keeps sole ownership of every hazard
## outcome; no collision object, no damage volume, no second combat system.
## The grace window exists so brushing past a limb in flight is survivable --
## the embrace takes a player who STAYS in reach, which at these speeds is a
## choice.
var _intrusion_paths: Array = []
var _intrusion_anchor := Vector3.ZERO
var _intrusion_reach := 0.0
var _embrace_grace := 0.0
## Field value at which limbs begin to leave the breach, and the value of a
## full crossing. The low end sits above the reflected light's first return
## (0.28) so the room is already answering before anything moves in it.
const INTRUSION_REACH_FIELD_LO := 0.30
const INTRUSION_REACH_FIELD_HI := 0.85
## No embrace below this much limb: a stub at the breach mouth does not read
## as a traversable obstacle and must not act like one.
const EMBRACE_MIN_REACH := 0.55
## "Too close", measured centerline to the player capsule's axis. Root tubes
## are 0.30 m and sway up to ~0.16 m, so this is a hand's width beyond the
## surface at the thickest point -- an embrace, not a hitscan.
const EMBRACE_RADIUS_M := 0.78
const EMBRACE_GRACE_S := 0.7
var _phase_reflected_sample := Vector3.ZERO
const PHASE_LIGHT_THRESHOLD_LOW := 0.78
const PHASE_LIGHT_THRESHOLD_HIGH := 0.96
const PHASE_LIGHT_MAX_ENERGY := 0.42
const PHASE_LIGHT_RANGE_M := 3.2
## R6's renderer is a consumer of an already-live RoomBuilder destination. It
## shares this world and owns only one camera; no room or route hangs below it.
var _view_portal: SubViewport
## EN-2: the last portal_live pushed to the molten surfaces.
var _portal_live_pushed := -1.0
var _view_portal_fault: Dictionary = {}
## The capture latch is separate from `_outcome_committed`: the 1.5-second
## embrace must stop pursuit immediately, but the persistent outcome is not
## handed to DreamDirector until its final held frame has been seen.
var _embrace: Node
var _embrace_active := false
## Every Klimt material in the world, so the lamp can be pushed into all of
## them each frame. See _collect_molten_materials().
var _molten_materials: Array[ShaderMaterial] = []
var _optical_material_bridge: Node3D

## THE GOLD THAT STAYS. See dream_exposure_field.gd -- this is workstream A of
## the surface brief, and the reason it lives on the root rather than in the
## shader is that the same field is read by two very different consumers: the
## Klimt materials sample it per pixel, and the pursuer reads room_exposure()
## to decide where she is least willing to go.
var exposure: DreamExposureField
## The GPU's copy. One sampler3D shared by every Klimt material, so this adds
## no draw submissions on a frame that is submission-bound.
var _exposure_tex: ImageTexture3D
## The field is written at a fixed low rate rather than per frame. Nothing in
## it moves fast: CONVERT_PER_S takes six seconds of held beam to finish a
## surface, so fifteen updates a second is far more resolution than the effect
## has, and it keeps the CPU cone walk off the per-frame budget.
const EXPOSURE_HZ := 15.0
var _exposure_due := 0.0
## Chest height: where a conduit's arc would find a body, and where the beam
## splash it reaches for actually lands.
const ARC_Y := 1.20
## Where the beam splash lands: the floor just in front of the conduit.
const SPLASH_Y := 0.16
## The riser runs the module's full clear height. Read from the catalog at
## build time in `_build_world`; this is the catalog's own default and only
## stands in if that lookup is ever absent.
const CLEAR_CEILING_M := 3.015
## How lit this world tells the beam mask it is. Not 1.0: the torch must stay
## the reason you can see, and the vignette is most of why it feels carried.
## Back to zero with the ambient gone: there is no longer a floor for the mask
## to crush, and the vignette at full strength is more of the dramatic falloff
## the owner asked for rather than less.
const DREAM_LIFT_FLOOR := 0.0

## THE GUTTERING LAMP. In the waking Orison the service lamp throws 7.5 m,
## because a maintenance man wants to see the end of a corridor. In the dream
## it is the only light there is, and a torch that reaches the far wall of a
## 19.30 m hall shows you the whole hall — which hands over the maze, kills the
## claustrophobia and makes the gold uniform instead of found.
##
## So it is pulled to a POOL. Range is the hard cut; attenuation is the shape,
## and above 1.0 it falls off faster than physical inverse-square, which is
## what makes the edge of the pool arrive quickly rather than fading out over
## metres. Narrower and hotter, so what it does find is brilliant.
## Owner: "i think the lamp needs more range." It was pulled to 4.6 to stop a
## torch handing over the whole 19.30 m hall, but the shader now falls the
## response off on its own curve, so the hard range cut is doing less work than
## it was and can afford to reach further.
const DREAM_LAMP_RANGE := 8.5
const DREAM_LAMP_ATTENUATION := 1.9
const DREAM_LAMP_ANGLE := 40.0
const DREAM_LAMP_ANGLE_ATTENUATION := 2.4
## The real lamp supplies both native surfaces and the shared optical field.
const DREAM_LAMP_SHADOW_ENERGY := preload("res://scripts/lamp/lamp_gameplay_profile.gd").DREAM_ENERGY

## Deliberately small: Compatibility turns every particle into a submission and
## this frame is submission-bound. See _build_motes().
## Off while the surface treatment is being settled. See _build_world().
const PARTICLES_ENABLED := false

const MOTE_COUNT := 110

## Fewer than the motes and much faster. Same submission caution: Compatibility
## turns every particle into a draw, and TASKS.md P8b bars particle counts from
## the "the GPU is free" rule.
const JEWEL_RAIN_COUNT := 64


func configure_dream(context: Dictionary) -> void:
	dream_context = context.duplicate(true)


func _ready() -> void:
	add_to_group("dream_world")
	start_marker = Marker3D.new()
	start_marker.name = START_MODULE_ID
	add_child(start_marker)
	_build_world()


func _exit_tree() -> void:
	if presentation_plates != null:
		presentation_plates.unload()


func start_module_id() -> String:
	return _here_key if not _here_key.is_empty() else START_MODULE_ID


func active_case_truth() -> Dictionary:
	return profile_truth.duplicate(true)


func active_presentation() -> Dictionary:
	return profile_presentation.duplicate(true)


## Build the pocket and hand it to the plan. Returns false when the world could
## not be made, in which case the caller must not continue: a plan with no
## rooms would put the body at the origin, outside everything.
func _build_fractal(seed_hex: String) -> bool:
	var atlas := DreamAtlas.new()
	# The two clocks the director stamped onto this passage. `night_index` is
	# how forgotten the building is; `spawn_anchor` is where the campaign
	# wakes, and it holds until a case is solved (owner ruling 2026-08-18).
	# WHICH HAUNTING THIS IS. Owner ruling 2026-08-18: the maze's structure and
	# character follow the case and its poltergeist attachment, and a new case
	# is a new building rather than the same one redressed. The case id is the
	# stable identity of that attachment; the profile carries its CHARACTER
	# already (the borrowed silhouette, the lit and dark speeds, the hearing
	# period, and which hazards arm with what tuning), so structure is the half
	# that was missing.
	var lived := _day_just_lived_info()
	var selected: Dictionary = preload("res://scripts/dream/dream_resident_day.gd").new().resolve(
			profile_subject, lived, DreamMazeBuilder.load_catalog())
	if not selected.errors.is_empty():
		push_error("Dream resident day refused: " + str(selected.errors))
		return false
	atlas.setup(seed_hex, int(dream_context.get("night_index", 0)),
			str(dream_context.get("case_id", "")), profile_subject, str(lived.get("day", "mon")), selected.rooms)
	rooms = DreamRoomBuilder.new()
	rooms.setup(atlas, profile_hazards.get("allow", []), profile_grammar)
	# Before advance(). The pocket owns stamping and clearing because it is
	# the only thing that knows when a room stops being real, and that
	# lifecycle is what makes the field's tiling sound.
	rooms.exposure = exposure
	_here_path = atlas.spawn_path(int(dream_context.get("spawn_anchor", 0)))
	_here_key = DreamRoomBuilder.key_of(_here_path)
	# Before the first advance, so the geometry is cut knowing this room will
	# never arm. See DreamRoomBuilder.waking_key.
	rooms.waking_key = _here_key
	# SAME CONTAINER NAME THE CHAIN USES. DreamMazeBuilder.build_geometry puts
	# every wall, floor and lintel under a node called ModuleArchitecture, and
	# harnesses, tests and the walk tool all reach for it by that name to
	# separate the building from the props. Parenting the pocket's rooms
	# straight onto the root would have hidden the architecture from every one
	# of them -- a difference with no upside, found by a check that asked
	# whether opaque architecture existed at all and was told no.
	_architecture = Node3D.new()
	_architecture.name = "ModuleArchitecture"
	add_child(_architecture)
	rooms.advance(_architecture, _here_path)
	if rooms.room_at_key(_here_key).is_empty():
		push_error("dream fractal could not place the waking room")
		plan = {"defects": ["fractal spawn unplaceable"]}
		return false
	# In place from here on: the pursuer takes this dictionary by reference
	# once and nothing ever re-hands it over.
	plan = {}
	rooms.write_plan(plan, _here_key)
	_sync_parkour()
	_sync_membranes()
	return true


## Roll the pocket when the body crosses into a different room. The pocket is
## short-term memory, so this is also the moment rooms behind are forgotten and
## the space they held is reclaimed.
## The weekday the dream lends: the campaign's today, or yesterday before six in the morning (the day just lived).
func _day_just_lived() -> String:
	return str(_day_just_lived_info().get("day", "mon"))

func _day_just_lived_info() -> Dictionary:
	var clock := CampaignClock.new()
	var info: Dictionary = clock.day_info()
	if not bool(info.get("valid", false)):
		return info
	if float(info.get("minute_of_day", 720.0)) < 360.0:
		# Read the preceding campaign minute through its existing projection.
		# The annual loop's weekday jump is not a seven-day subtraction.
		var previous := clock.day_info_at(clock.elapsed_minutes() - float(info.minute_of_day) - 1.0)
		if bool(previous.get("valid", false)):
			return previous
		# Before any preceding campaign day exists, use the actual available day.
		# Do not invent a weekday whose date/monthly/chance facts disagree.
	return info


## One step of the lava clock. True when the floor has woken the body: the hypnic jerk, the director's `fall`.
func _parkour_step(delta: float) -> bool:
	_ensure_body_trail()
	if parkour != null and hazards != null:
		parkour.run_clock = hazards.elapsed_s
	if parkour == null or not parkour.tick(player, delta):
		return false
	last_outcome_requested = "fall"
	_commit_outcome("fall")
	return true


func _sync_parkour() -> void:
	if parkour == null:
		parkour = Parkour.new()
		add_child(parkour)
	parkour.sync(rooms, plan)


func _ensure_body_trail() -> void:
	if body_trail == null and player != null:
		body_trail = BodyTrail.new()
		body_trail.body = player
		add_child(body_trail)


func _sync_membranes() -> void:
	if membranes == null:
		membranes = ThresholdMembranes.new()
		add_child(membranes)
	membranes.sync(plan)
	_ensure_body_trail()


func _follow_player() -> void:
	if rooms == null or player == null or _here_key.is_empty():
		return
	var at := rooms.nav_room_at(player.position.x, player.position.z)
	if at.is_empty() or at == _here_key:
		return
	var moved := rooms.path_of(at)
	if moved.is_empty() and at != DreamRoomBuilder.key_of(PackedInt32Array()):
		return
	# The room owner translates movement into a data-authored spatial event.
	# The pursuer hears only that event name; neither class knows a Peter id,
	# and Mina's empty grammar makes this a no-op.
	var profile_event := rooms.apply_profile_transition(
			_architecture, _here_key, at)
	if not profile_event.is_empty() and pursuer != null:
		pursuer.notify_profile_event(str(profile_event.get("event", "")))
	_here_key = at
	_here_path = moved
	rooms.advance(_architecture, _here_path)
	rooms.write_plan(plan, _here_key)
	_sync_parkour()
	_sync_membranes()
	# Re-arm rather than re-setup: setup() would zero the run clock every
	# fairness number is measured against. See DreamHazardField.rearm.
	if hazards != null:
		hazards.rearm(plan, profile_hazards)
		_rebuild_hazard_growth()
		_rebuild_hazard_visuals()
	_rebuild_practicals()
	_collect_molten_materials()
	_carry_pursuer()


## THE TENANT IS NOT IN THE BUILDING. IT IS IN THE DREAM.
##
## The pocket is short-term memory, so a player who keeps walking forward will
## eventually have the room the Tenant was standing in forgotten out from under
## it. On the chain that could not happen — every module existed for the whole
## passage — and the consequence here is severe rather than cosmetic: a body
## outside every live room resolves to no room, and DreamPursuer takes an empty
## route as licence to walk a straight line to the player, through whatever
## architecture is in the way.
##
## So when the building forgets where it was, it is simply somewhere else: on
## the trail, behind the player, exactly where a pursuer_spawn would put it.
##
## THIS IS A MECHANIC AND IT WANTS AN OWNER RULING. Outrunning the building's
## memory now buys distance — push forward hard enough and the thing chasing
## you is put back behind you. It is bounded (the slot's run ceiling is 28 s
## for Mina, and _cap_fold closes the passage regardless), and it gives the
## player a reason to go ON rather than to backtrack, which is the direction
## the brief wants them pushed. But it is a real reprieve that the ring never
## offered, and it should be a decision rather than a side effect.
func _carry_pursuer() -> void:
	if pursuer == null or rooms == null or pursuer.is_captured:
		return
	if rooms.nav_room_at(pursuer.position.x, pursuer.position.z) != "":
		return
	var behind := rooms.pursuer_spawn(_here_key)
	if behind.is_empty():
		return
	# Position only. reset_run would zero the pursuit clock, and being
	# forgotten is not the same event as the run cap folding.
	pursuer.position = Vector3(behind[0], 0.0, behind[1])


func _build_world() -> void:
	var profile := _load_profile(str(dream_context.get("profile_id", "")))
	if profile.is_empty():
		push_warning("dream profile missing; boundary payload only")
		return
	var presentation_result := DreamIncarnationProfileScript.resolve(
			profile.get("presentation", null),
			str(dream_context.get("profile_id", "")),
			str(dream_context.get("case_id", "")))
	if not bool(presentation_result.get("ok", false)):
		push_error("dream presentation profile invalid: %s" %
				str(presentation_result.get("errors", [])))
		return
	profile_presentation = (presentation_result.get("bundle", {}) as Dictionary).duplicate(true)
	presentation_plates = DreamIncarnationPlateCacheScript.new()
	# INC-V2 loads only shipped active-case plates. A not-yet-ingested set is a
	# deliberate procedural fallback during the staged rollout, never a reason
	# to borrow another case's substance.
	presentation_plates.load_bundle(profile_presentation)
	var seed_hex := str(dream_context.get("seed_hex", ""))
	# A release print carries its slot by release order in its window (ruling
	# attach_dream_order_20261122); the profile's own slot is the default.
	var slot := int(profile.get("campaign_slot", 1))
	var dream_window: Variant = dream_context.get("window", {})
	if dream_window is Dictionary and (dream_window as Dictionary).has("campaign_slot"):
		slot = int((dream_window as Dictionary).campaign_slot)
	var catalog := DreamMazeBuilder.load_catalog()
	var constants: Dictionary = catalog.get("constants", {})
	# The allowlist has to be known before any geometry, on either path: only
	# an armed void gets its mouth cut, and the fractal's fairness clamp only
	# pays for hazards that can actually fire.
	profile_hazards = profile.get("hazards", {})
	profile_grammar = profile.get("maze", {}).duplicate(true)
	profile_truth = profile.get("truth", {}).duplicate(true)
	profile_subject = str((profile.get("pursuit", {}) as Dictionary).get("silhouette_resident", ""))
	# BEFORE ANY GEOMETRY ON EITHER PATH. The fractal stamps rooms as it
	# places them, inside _build_fractal, so a field created after that call
	# would miss the whole waking pocket and the player would open their eyes
	# in the one room the building had never heard of.
	exposure = DreamExposureField.new()
	_exposure_tex = exposure.make_texture()
	if not _build_fractal(seed_hex):
		return
	if not (plan.get("defects", ["unbuilt"]) as Array).is_empty():
		push_error("dream maze assembly defects: %s" % str(plan.defects))
		return
	_build_environment()
	var clear_ceiling := float(constants.get("clear_ceiling_m", 3.015))
	# THE RUN CEILING IS AUTHORED AND HAS NEVER BEEN READ. The catalog
	# carries campaign_run_ceilings_s [28, 38, 50, 62, 76, 90] and no
	# GDScript has ever consumed it, so every dream so far could run
	# forever. Slot 1 is Mina's 28 seconds.
	var ceilings: Array = constants.get("campaign_run_ceilings_s", [])
	run_cap_s = float(ceilings[slot - 1]) if slot >= 1 			and slot <= ceilings.size() else 0.0
	maze_built = true

	var spawn: Array = plan.spawn_player
	start_marker.position = Vector3(spawn[0], 0.0, spawn[1])
	# The dream body: the same controller, the same service lamp, already
	# lit at the threshold. The waking body was freed with its world; no
	# transform crosses the boundary.
	player = PlayerController.new()
	player.position = start_marker.position
	add_child(player)
	# The flashlight is the dream's one continuous decision (Bible): only this
	# body may switch it off. Awake the lamp is always on.
	player.lamp_switch_live = true
	player.set_lamp_enabled(true)
	_setup_channel_grammar()
	# The dream has no LightRig, so nothing would otherwise tell the beam's
	# screen mask that this world is lit at all and it would crush the ambient
	# to a fifth outside the beam -- switching the lamp ON would darken the
	# frame. See PlayerController.set_world_lift_floor().
	player.set_world_lift_floor(DREAM_LIFT_FLOOR)
	# THE SCREEN PLATE GOES. The gold answers the beam on the surface now, so
	# the carried mask is a second account of the same lamp -- and being an
	# oversized screen-space rect, it laid a flat lit rectangle across every
	# frame that followed the camera instead of the geometry. Owner spotted it;
	# a paired render with the overlay hidden confirmed it outright
	# (art/renders/dream_klimt/_nomask/). The SpotLight3D is untouched.
	player.set_beam_mask_enabled(false)
	_make_lamp_local()
	player.configure_dream_lamp_gutter(seed_hex, run_elapsed_s)
	player.jump_velocity = DREAM_JUMP_MPS
	player.mantle_enabled = true
	if parkour != null:
		var perch: Vector3 = parkour.spawn_on(_here_key)
		if perch.is_finite():
			player.position = perch

	pursuer = DreamPursuer.new()
	add_child(pursuer)
	# Before setup: setup reads spawn_pursuer and computes its first route.
	pursuer.rooms = rooms
	pursuer.setup(plan, profile.get("pursuit", {}), player, seed_hex)
	pursuer.captured.connect(_on_captured)
	pursuer.reach_height_m = TENANT_REACH_M

	# The hazards the CASE runs, not the ones the geometry offers. The
	# builder places every socket in the chain; the profile's allowlist
	# is what arms three of them for Mina.
	hazards = DreamHazardField.new()
	hazards.setup(plan, profile_hazards, player)
	hazards.hazard_contact.connect(_on_hazard_contact)
	fauna = DreamFaunaDirectorScript.new()
	add_child(fauna)
	fauna.setup(rooms, player, pursuer, exposure)
	capture_presentation_started.connect(fauna.freeze_for_capture)
	captions = DreamCaptionLayer.new()
	captions.name = "DreamCaptionLayer"
	add_child(captions)
	captions.listen_to(hazards)

	# THE NEAR ORISON MUST PHOTOGRAPH.  The later 2026-08-20 rendering ruling
	# supersedes the crushed-black proof: the service lamp still owns danger and
	# gold, but nearby plaster, floor edges and furniture have to establish the
	# violated apartment.  This bounded carried source reveals only the nearest
	# room fragment; it cannot light the far end of the hall or wake a hazard.
	_build_black_level()
	_build_practicals()
	_build_hazard_growth()
	_build_hazard_visuals()
	# PARTICLES ARE OFF. Owner: "there are still tons of light prisms, they
	# also seem to be the particles" -> "remove the particles for now".
	#
	# Both systems draw QuadMesh billboards with additive blending, and a
	# billboarded quad that fails to face the camera is a flat rectangle of
	# light sitting in world space -- which is exactly the artifact being
	# hunted. Left built but not spawned rather than deleted: the systems
	# themselves are sound and the jewel loop (canopy sheds -> rain falls ->
	# mosaic sets) is a design the world still wants back once the surface
	# is settled and they can be re-introduced one at a time against it.
	if PARTICLES_ENABLED:
		_build_motes()
		_build_jewel_rain()
	_collect_molten_materials()


## THE DARK DOES NOT DISARM HER BODY.
##
## Only hazards whose rules are already independent of the lamp receive this
## organic form. The conditional Vantry trunk keeps its conduit and blue arc;
## wrapping that mechanism in an always-live body would make the visible rule
## contradict the gameplay rule. All qualifying hazards are fused into one
## surface, so a room full of limbs is not a room full of submissions.
func _build_hazard_growth() -> void:
	_hazard_growth = DreamHazardGrowthScript.new()
	_hazard_growth.configure(hazards.hazards, plan)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/dream_lineage_gold.gdshader")
	material.set_shader_parameter("dark_glow", 0.55)
	material.set_shader_parameter("motion_gain", 1.0)
	material.set_shader_parameter("motion_hz", 0.13)
	# Keep tissue bodily even inside the beam.  At 0.34 the broad wall
	# membranes read as orange-gold stage flats; the target is wine anatomy
	# with gold restricted to the seams, veins and eyes the lamp finds.
	material.set_shader_parameter("organic_mix", 0.94)
	material.set_shader_parameter("tissue_cell_scale", 2.15)
	material.set_shader_parameter("tissue_fold_scale", 1.35)
	material.set_shader_parameter("tissue_transmission", 0.54)
	material.set_shader_parameter("wet_specular_gain", 1.15)
	material.set_shader_parameter("gold_vessel_width", 0.958)
	material.set_shader_parameter("encounter_lifecycle_stage",
			DreamOrganelleLifecycle.bounded_run_stage(run_elapsed_s, run_cap_s))
	material.set_shader_parameter("phase_stage_thresholds",
			Vector4(0.10, 0.34, 0.48, 0.78))
	material.set_shader_parameter("phase_gold_thresholds", Vector2(0.70, 0.92))
	material.set_shader_parameter("phase_warp_max_uv", 0.085)
	material.set_shader_parameter("phase_gold_afterglow", 0.16)
	material.set_shader_parameter("eye_debug_view", clampi(OS.get_environment(
			"DREAM_EYE_DEBUG").to_int(), 0, 2))
	material.set_shader_parameter("breach_debug_view", clampi(
			OS.get_environment("DREAM_BREACH_DEBUG").to_int(), 0, 2))
	material.set_shader_parameter("phase_debug_view", clampi(
			OS.get_environment("DREAM_PHASE_DEBUG").to_int(), 0, 2))
	material.set_shader_parameter("portal_active", 0.0)
	material.set_shader_parameter("portal_phase_thresholds",
			Vector2(DreamViewPortalScript.PHASE_THRESHOLD_LOW,
			DreamViewPortalScript.PHASE_THRESHOLD_HIGH))
	material.set_shader_parameter("portal_debug_view", clampi(
			OS.get_environment("DREAM_PORTAL_DEBUG").to_int(), 0, 2))
	material.set_shader_parameter("motion_phase",
			float(absi(str(dream_context.get("seed_hex", "")).hash()) & 4095)
			/ 4095.0 * TAU)
	_hazard_growth.material_override = material
	_update_encounter_lifecycle()
	# The main camera sees every layer. The R6 camera excludes this one so the
	# surface sampling its feed can never appear inside that feed.
	_hazard_growth.layers = \
			DreamViewPortalScript.HAZARD_PRESENTATION_LAYER
	add_child(_hazard_growth)
	_cache_intrusion()
	_build_phase_reflected_light()
	_build_view_portal()


func _rebuild_hazard_growth() -> void:
	_free_view_portal()
	if _hazard_growth != null and is_instance_valid(_hazard_growth):
		_hazard_growth.free()
	_hazard_growth = null
	_build_hazard_growth()


func _free_view_portal() -> void:
	if _view_portal != null and is_instance_valid(_view_portal):
		_view_portal.free()
	_view_portal = null
	_view_portal_fault = {}


## R6: one Atlas/RoomBuilder-authored view into a room the bounded pocket has
## already built. The SubViewport shares this World3D; it cannot carry a room,
## collision, danger or navigation owner. The existing aperture remains the
## only presentation face and its real wall remains the only physical answer.
func _build_view_portal() -> void:
	_free_view_portal()
	if _hazard_growth == null or rooms == null \
			or OS.get_environment("DREAM_VIEW_PORTAL_OFF") == "1":
		return
	var breach: Dictionary = _hazard_growth.get_meta("breach_record", {})
	if breach.is_empty():
		return
	_view_portal_fault = rooms.view_fault(str(breach.get("module", "")))
	if _view_portal_fault.is_empty():
		return
	var material := _hazard_growth.material_override as ShaderMaterial
	if material == null:
		_view_portal_fault = {}
		return
	_view_portal = DreamViewPortalScript.new()
	add_child(_view_portal)
	_view_portal.call("configure", get_world_3d(), _view_portal_fault,
			breach, material, exposure)
	_hazard_growth.set_meta("view_portal_record", _view_portal_fault)
	_hazard_growth.set_meta("view_portal_owner",
			"DreamAtlas/DreamRoomBuilder")
	_hazard_growth.set_meta("view_portal_rendering",
			"shared_world_existing_room_v1")
	_hazard_growth.set_meta("view_portal_navigation",
			"none_authoritative_wall_intact")
	_hazard_growth.set_meta("view_portal_debug_views", PackedStringArray([
			"beauty", "portal_id", "recursion_depth"]))


## Pull the limb centerlines the growth just built. Rebuilt whenever the
## growth is -- every pocket change -- so the paths always describe the mesh
## that is actually on screen.
func _cache_intrusion() -> void:
	_intrusion_paths = []
	_intrusion_anchor = Vector3.ZERO
	_embrace_grace = 0.0
	if _hazard_growth == null:
		return
	var record: Dictionary = _hazard_growth.get_meta("intrusion_record", {})
	if record.is_empty():
		return
	_intrusion_anchor = record.get("anchor", Vector3.ZERO)
	_intrusion_paths = record.get("limbs", [])


## The one reach number, and the one proximity meaning. Runs every physics
## frame beside the hazard evaluation it deliberately is not part of.
func _update_intrusion(delta: float) -> void:
	if _intrusion_paths.is_empty() or exposure == null:
		return
	var retained := exposure.sample(_intrusion_anchor)
	var reach := smoothstep(INTRUSION_REACH_FIELD_LO,
			INTRUSION_REACH_FIELD_HI, retained)
	if absf(reach - _intrusion_reach) > 0.002:
		_intrusion_reach = reach
		if _hazard_growth != null:
			var material := _hazard_growth.material_override as ShaderMaterial
			if material != null:
				material.set_shader_parameter("intrusion_reach", reach)
	# The embrace half. Gated exactly as the hazard advance is: a parked
	# harness body (autonomous false) is never grabbed, and a world that has
	# already begun ending cannot begin ending again.
	if not autonomous or _embrace_active or _outcome_committed \
			or player == null or reach < EMBRACE_MIN_REACH:
		_embrace_grace = 0.0
		return
	if _player_touches_intrusion(reach):
		_embrace_grace += delta
		if _embrace_grace >= EMBRACE_GRACE_S:
			_begin_embrace()
	else:
		# Hard zero rather than decay: "sustained" means continuous, and a
		# player weaving between limbs is running, not staying.
		_embrace_grace = 0.0


## Player capsule against every GROWN limb segment. The same capsule numbers
## and segment mathematics DreamHazard uses for contact tubes, against only
## the fraction of each centerline the reach has made real -- the hair-fine
## filament beyond the front is visual and must stay harmless.
func _player_touches_intrusion(reach: float) -> bool:
	var p := player.global_position
	var body_a := p + Vector3.UP * 0.33
	var body_b := p + Vector3.UP * (1.524 - 0.33)
	var contact_r := EMBRACE_RADIUS_M
	var contact_r2 := contact_r * contact_r
	for path_variant in _intrusion_paths:
		var path := path_variant as PackedVector3Array
		if path.size() < 2:
			continue
		var grown_last := int(floor(reach * float(path.size() - 1)))
		for i in grown_last:
			if DreamHazard._segment_distance_squared(body_a, body_b,
					path[i], path[i + 1]) <= contact_r2:
				return true
	return false


func _update_view_portal() -> void:
	if _view_portal == null or not is_instance_valid(_view_portal) \
			or player == null:
		return
	_view_portal.call("update_view", player.camera)
	_push_portal_to_welds()


## EN-2 (owner direction 2026-08-21): the weld is the portal. R6's feed and
## the breach's frame go to every molten surface, so the Klimt's weld core
## shows the live other place while R6 is awake and the reflected-world
## stand-in when it sleeps. No second camera, no new space: the same bounded
## view the wound already shows, reached by the seam around it.
func _push_portal_to_welds() -> void:
	if _molten_materials.is_empty() or _view_portal == null:
		return
	var live := 0.0
	if bool(_view_portal.get_meta("last_visible", false)) \
			and bool(_view_portal.call("texture_is_bound")):
		var retained := float(_view_portal.get_meta("last_exposure", 0.0))
		live = smoothstep(DreamViewPortalScript.PHASE_THRESHOLD_LOW,
				DreamViewPortalScript.PHASE_THRESHOLD_HIGH, retained)
	if is_equal_approx(live, _portal_live_pushed) and live <= 0.0:
		return
	_portal_live_pushed = live
	var breach: Dictionary = _view_portal.get("breach")
	var center: Vector3 = breach.get("center", Vector3.ZERO)
	var side: Vector3 = (breach.get("side", Vector3.RIGHT) as Vector3).normalized()
	var normal: Vector3 = (breach.get("normal", Vector3.FORWARD) as Vector3).normalized()
	var up := normal.cross(side).normalized()
	if up.y < 0.0:
		up = -up
	var feed: Texture2D = _view_portal.get_texture()
	for material in _molten_materials:
		material.set_shader_parameter("portal_live", live)
		if live > 0.0:
			material.set_shader_parameter("portal_center", center)
			material.set_shader_parameter("portal_side", side)
			material.set_shader_parameter("portal_up", up)
			material.set_shader_parameter("portal_half_m", Vector2(
					float(breach.get("half_width_m", 0.64)),
					float(breach.get("half_height_m", 1.12))))
			if feed != null:
				material.set_shader_parameter("portal_view", feed)


## High exposure gives some light back, but it does not turn the gold into a
## light source and it does not borrow the inspection cone. One shadowless
## OmniLight3D sits just inside the same Atlas wall as the dominant wound. Its
## range cannot leave the local room composition, and its energy is a smooth
## function of the field value which also owns the material phase.
func _build_phase_reflected_light() -> void:
	if _phase_reflected_light != null \
			and is_instance_valid(_phase_reflected_light):
		_phase_reflected_light.free()
	_phase_reflected_light = null
	_phase_reflected_sample = Vector3.ZERO
	if _hazard_growth == null:
		return
	var breach: Dictionary = _hazard_growth.get_meta("breach_record", {})
	if breach.is_empty():
		return
	var centre: Vector3 = breach.get("center", Vector3.ZERO)
	var inward: Vector3 = breach.get("normal", Vector3.FORWARD)
	_phase_reflected_sample = centre
	_phase_reflected_light = OmniLight3D.new()
	_phase_reflected_light.name = "DreamReflectedGold"
	_phase_reflected_light.position = centre + inward * 0.34
	_phase_reflected_light.light_color = Color(1.0, 0.48, 0.10)
	_phase_reflected_light.light_energy = 0.0
	_phase_reflected_light.omni_range = PHASE_LIGHT_RANGE_M
	_phase_reflected_light.omni_attenuation = 1.85
	_phase_reflected_light.shadow_enabled = false
	_phase_reflected_light.set_meta("owner", "DreamExposureField")
	_phase_reflected_light.set_meta("thresholds", Vector2(
			PHASE_LIGHT_THRESHOLD_LOW, PHASE_LIGHT_THRESHOLD_HIGH))
	_phase_reflected_light.set_meta("max_energy", PHASE_LIGHT_MAX_ENERGY)
	_phase_reflected_light.set_meta("room_local", true)
	_phase_reflected_light.add_to_group("dream_reflected_gold")
	add_child(_phase_reflected_light)
	_update_phase_reflected_light()


func _update_phase_reflected_light() -> void:
	if _phase_reflected_light == null \
			or not is_instance_valid(_phase_reflected_light) or exposure == null:
		return
	var retained := exposure.sample(_phase_reflected_sample)
	var returned := smoothstep(PHASE_LIGHT_THRESHOLD_LOW,
			PHASE_LIGHT_THRESHOLD_HIGH, retained)
	_phase_reflected_light.light_energy = returned * PHASE_LIGHT_MAX_ENERGY


## The dream's own environment, because the world that owned one was freed.
##
## `building_root.gd` builds a WorldEnvironment for the WAKING Orison.
## `CampaignShell` frees that world outright when it swaps in this one, and
## `project.godot` sets no `default_environment` to fall back on — so until
## 2026-08-17 the production dream ran with no environment of any kind. No
## ambient, no tonemap. Lamp off was pure black; lamp on was a beam splash in
## a void.
##
## That contradicted a ruled requirement rather than merely looking poor.
## ORISON_MAZE_BRIEF §"THE LIGHT IS THE GAME": "The world remains readable
## enough to move with the light off: black level keeps the nearest floor
## silhouette ... 'Off' means navigation by sound and memory, not a black
## video file." It was a black video file, and
## `art/renders/dream_env_n7/before/02_hall_lamp_off.png` is what that looked
## like.
##
## It went unnoticed because the harness that photographed the dream built its
## own. `dream_pursuit_shot.gd` adds a WorldEnvironment plus OmniLight3Ds
## frankly named `RecedingOrientationControl` and
## `NearestFloorBlackLevelControl` before capturing, so N6's proof frames
## demonstrated navigable darkness in a scene no player enters.
##
## These are that harness's own environment numbers, adopted rather than
## re-invented. But the environment is only a third of what it was doing, and
## measuring that was the correction: ambient 0.18 of a near-navy on soot
## plaster is worth almost nothing on its own, and adding it alone left
## `02_hall_lamp_off` still black. The harness's readable darkness came mostly
## from its two OmniLight3D "controls", and those are what
## `_build_black_level()` and `_build_practicals()` below promote.
func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("05070d")
	# Ambient is the black level. It is what keeps the nearest floor a
	# silhouette rather than nothing, and it is deliberately COOL so the
	# carried tungsten lamp reads warm against it — the brief's soot black
	# and warm dirty service-lamp light.
	# PHOTOGRAPHIC BLACK. Owner rendering ruling 2026-08-20 supersedes the
	# 2026-08-17 crushed-black call: an establishing frame must remain mostly
	# recognisable Orison, not geometry that exists only in the debugger.  This
	# is a very low cool lift, not an orientation light and not a hazard reveal;
	# the carried lamp still owns the gold and the receding warm practical still
	# owns direction.
	#
	# Low enough that tissue afterglow and the warm source both remain distinct;
	# high enough that plaster, casings and furniture register before the beam.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("272330")
	environment.ambient_light_energy = 0.18
	environment.ambient_light_sky_contribution = 0.0
	# SKY CONTRIBUTION DEFAULTS TO 1.0, AND THAT IS WHY THE AMBIENT DID
	# NOTHING. With `AMBIENT_SOURCE_COLOR` Godot still blends the ambient
	# between `ambient_light_color` and the SKY by this ratio, and at the
	# default the colour is worth nothing at all — against a `BG_COLOR`
	# background there is no sky to take it from either, so the term
	# evaluated to zero.
	#
	# That is why raising `ambient_light_energy` appeared to do nothing when
	# this landed, and why the harness's own environment had never lifted the
	# black level in the first place. Both were setting a colour the renderer
	# was weighting at zero. Measured: the dream hall with the lamp off ran at
	# 95.3% of pixels at or below 3/255 with this line absent, which is pitch
	# black by any reading.
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	# HOLD DETAIL AT THE CORE (owner ruling). ACES with a low white point clips
	# early, so the middle of every molten pool went to flat white and the
	# ornament vanished exactly where the light was best. Raising the white
	# point compresses the highlights instead of clipping them: the pool stays
	# the brightest thing in frame and keeps its figure all the way through,
	# which is the whole point of gold having a pattern on it.
	# A MIDDLE, because 11.0 overcorrected. At 3.2 ACES clipped and every
	# molten pool went flat white; at 11.0 nothing clips but the whole lit
	# range is compressed into so narrow a band that the ORNAMENT flattens
	# too -- the pattern was still being drawn and could no longer be seen.
	# Trading a blown core for a flat one is not holding detail. 5.2 keeps the
	# highlight off the ceiling while leaving the leaf its contrast.
	environment.tonemap_white = 5.2
	# GLOW IS THE HALF OF THIS THAT SELLS THE GOLD. Leaf is metal, so the only
	# thing it does is throw the lamp back — and a specular highlight with no
	# bloom around it reads as a white pixel rather than as light off leaf.
	# The threshold sits above the ambient floor so the DARK stays dark: only
	# what the beam actually wakes is allowed to bloom.
	environment.glow_enabled = true
	environment.glow_intensity = 0.85
	environment.glow_strength = 1.05
	environment.glow_bloom = 0.22
	environment.glow_hdr_threshold = 0.90
	environment.glow_hdr_scale = 2.6
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# The near-field bloom is the shimmer; the wide one is the halo the whole
	# corridor gets when the beam finds a rich patch of ornament.
	environment.set("glow_levels/2", 0.9)
	environment.set("glow_levels/3", 0.7)
	environment.set("glow_levels/5", 0.45)
	# One restrained push, not a grade: the gold gains a little, the black
	# ground does not shift hue.
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.18
	environment.adjustment_contrast = 1.06
	var world_environment := WorldEnvironment.new()
	world_environment.name = "DreamEnvironment"
	world_environment.environment = environment
	add_child(world_environment)


## THE TRUNK YOU CAN SEE, AND THE ARC THAT REACHES FOR YOUR BEAM.
##
## Gate C's fairness contract wants three things from every hazard: a sound
## that precedes the danger, ONE VISIBLE CONFIRMATION UNDER THE SERVICE LAMP,
## and one reconstructable cause. The trunk had the first — `TRUNK HISS`,
## unconditional, measured — and neither of the others. It was an invisible
## point in an empty corridor that killed you if your lamp happened to be on.
## Its mechanism was proved (`DreamHazardTest` block D) and its *reason* was
## not visible to anybody.
##
## So the socket gets a conduit, which is the reconstructable cause — a real
## riser standing floor to ceiling where the catalog put the hazard — and the
## conduit gets an arc, which is the confirmation. §"EIGHT FIXED HAZARDS"
## words it exactly: "arc reaches toward the lit beam splash".
##
## WHEN IT REACHES IS DERIVED, NOT CHOSEN. The arc lives inside the socket's
## own authored `tell_radius`, so the sound and the sight describe the same
## neighbourhood and the pairing is legible: you hear the hiss whatever you
## do, and if your lamp is on you watch the arc reach. Turn the lamp off and
## it lets go. That is §"THE LIGHT IS THE GAME" made visible instead of
## merely lethal — light can activate the danger it reveals, and now you can
## see it happening rather than reconstructing it afterwards.
##
## It RAMPS with proximity and never strobes. The brief bans flashing outright
## and makes it non-negotiable, so the arc grows smoothly out of the conduit
## and brightens as it closes; nothing here blinks.
func _build_hazard_visuals() -> void:
	for hazard in hazards.hazards:
		if hazard.condition != "lamp_on":
			continue
		var conduit := MeshInstance3D.new()
		conduit.name = "DreamConduit_%s" % hazard.id
		var riser := BoxMesh.new()
		riser.size = Vector3(0.16, CLEAR_CEILING_M, 0.16)
		conduit.mesh = riser
		conduit.material_override = _dull_metal()
		conduit.position = Vector3(hazard.position.x,
				CLEAR_CEILING_M * 0.5, hazard.position.z)
		add_child(conduit)

		var arc := MeshInstance3D.new()
		arc.name = "DreamArc_%s" % hazard.id
		var spark := BoxMesh.new()
		# Built one metre long down -Z and scaled per frame, so the mesh is
		# authored once and only the transform moves.
		spark.size = Vector3(0.05, 0.05, 1.0)
		arc.mesh = spark
		arc.material_override = _arc_material()
		arc.visible = false
		add_child(arc)

		var glow := OmniLight3D.new()
		glow.name = "DreamArcGlow_%s" % hazard.id
		glow.light_color = Color("9fd4ff")
		glow.omni_range = 3.0
		glow.shadow_enabled = false
		glow.visible = false
		add_child(glow)

		_arcs.append({"hazard": hazard, "conduit": conduit,
				"arc": arc, "glow": glow})


## HazardField.rearm follows the bounded Atlas pocket. Its already-approved
## conduit/arc presentation must follow the same owner or a trunk reached after
## entry remains mechanically live but visually absent.
func _rebuild_hazard_visuals() -> void:
	for entry in _arcs:
		for key in ["conduit", "arc", "glow"]:
			var node := entry.get(key) as Node
			if node != null and is_instance_valid(node):
				node.free()
	_arcs.clear()
	_build_hazard_visuals()


func _dull_metal() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("1b1d22")
	material.roughness = 0.62
	material.metallic = 0.55
	return material


func _arc_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("cfe8ff")
	material.emission_enabled = true
	material.emission = Color("9fd4ff")
	material.emission_energy_multiplier = 1.5
	# The arc is not a surface anyone should be able to read a shadow off.
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


## Reach for the beam, or let go. Runs every physics frame beside the
## practical, and reads the same lamp the hazard's own condition reads so the
## picture can never disagree with the rule.
func _update_hazard_visuals() -> void:
	if _arcs.is_empty() or player == null:
		return
	var lamp_on: bool = player.has_method("lamp_is_enabled") \
			and bool(player.call("lamp_is_enabled"))
	for entry in _arcs:
		var hazard: DreamHazard = entry.hazard
		var arc: MeshInstance3D = entry.arc
		var glow: OmniLight3D = entry.glow
		var root_point := Vector3(hazard.position.x, ARC_Y, hazard.position.z)
		var to_player := _flat(player.global_position) - _flat(root_point)
		var distance := to_player.length()
		# Dead once it has fired: an arc still groping at a corpse is a
		# different scene than the one this is for.
		var live: bool = lamp_on and not hazard.contacted \
				and distance <= hazard.tell_radius and distance > 0.01
		if not live:
			arc.visible = false
			glow.visible = false
			continue
		# Nearer means longer and brighter, smoothly. At the tell edge it is a
		# twitch at the conduit; at the clearance it has crossed to the body.
		var closeness: float = clampf(
				1.0 - (distance - hazard.clearance_radius)
				/ maxf(0.01, hazard.tell_radius - hazard.clearance_radius),
				0.0, 1.0)
		# IT REACHES FOR THE SPLASH, NOT FOR THE EYE, and the difference is
		# the whole frame. Aiming the arc at the player points it straight
		# down the camera axis, where a 0.05 m emissive rod is seen end-on as
		# a blown-out blob that says nothing (the first attempt, and the first
		# render killed it). §"EIGHT FIXED HAZARDS" says "arc reaches toward
		# the lit beam splash" — the splash is on the floor and the wall in
		# front of the conduit, so the arc runs DOWN and OUT to meet it and is
		# read in profile, which is what an arc looks like.
		var reach: float = maxf(0.12, distance * closeness)
		var landing := root_point + to_player.normalized() * reach
		landing.y = SPLASH_Y
		arc.visible = true
		arc.global_position = (root_point + landing) * 0.5
		arc.look_at(landing)
		arc.scale = Vector3(1.0, 1.0, root_point.distance_to(landing))
		glow.visible = true
		glow.global_position = landing
		glow.light_energy = 0.18 + 0.55 * closeness


## What a broken board actually DOES.
##
## `DreamHazardField.advance_fixed()` returns an outcome only when the run
## should end, but it emits `hazard_contact` for every impact — its comment
## says "DreamMazeRoot decides what to do with it", and this is that decision.
## A hazard carrying `outcome ""` is not a hazard that does nothing; it is one
## whose consequence is not death.
##
## Mina's hollow runner is the only one so far. §"MINA'S FIRST RUN" gives it
## one lesson — *sprint is not always the answer* — and the hazard table gives
## it one behaviour: "running breaks it; walking crosses". Its profile already
## carried `condition: running` and `break_speed_mps: 3.8`, so the board
## already knew when to break. Nothing had ever said what breaking did.
##
## It does two things, both with mechanisms that already existed, because the
## brief bars the dream from adding bespoke controls:
##
##   1. `PlayerController.stagger()` — the boards give way, the sprint ends.
##      That is the whole lesson, paid immediately and physically.
##   2. The Tenant is handed the position. A board breaking under a running
##      body is the loudest thing in the passage, and `DreamPursuer` already
##      navigates to `last_known_position`; the pursuit contract has it moving
##      to the last known point and listening for movement. So the real cost
##      of sprinting is not the stumble, it is that the thing chasing you now
##      knows exactly where the noise came from.
##
## The run does not end, no outcome is committed, and the latch is untouched —
## a stagger cannot race a capture.
##
## LATER HAZARDS WILL NOT ALL WANT THIS. The eight-hazard table has two more
## non-terminal entries with different consequences: the counterweight passage
## is "impact/stagger, then pursuit", which is this; the fire-door return is
## "route closes; pursuit continues", which is not. When either lands it needs
## its own branch rather than inheriting the runner's.
func _on_hazard_contact(hazard_id: String, outcome: String) -> void:
	if outcome != DreamHazard.NONE:
		return
	if player == null or not is_instance_valid(player):
		return
	# Away from the board, along the way the body was already travelling, so
	# the stumble reads as the floor giving way underneath rather than as a
	# push from somewhere.
	var away := _flat(player.global_position - _hazard_position(hazard_id))
	if away.length() < 0.05:
		away = -_flat(player.global_transform.basis.z)
	player.stagger(away.normalized() * STUMBLE_PUSH_MPS)
	if pursuer != null and is_instance_valid(pursuer):
		pursuer.last_known_position = _flat(player.global_position)


func _hazard_position(hazard_id: String) -> Vector3:
	for hazard in hazards.hazards:
		if hazard.id == hazard_id:
			return hazard.position
	return player.global_position


## JEWELS FALLING OUT OF THE CANOPY.
##
## Owner direction: coloured jewels in gold settings that drip from the
## tendrils as particle rain and splatter into mosaic tiles on the ground.
##
## That closes a loop the world did not have before. The canopy and the walls
## carry stones in bezels; this is those stones coming loose; and the floor's
## mosaic carries jewel-coloured tiles clustered in splash fields, so what is
## underfoot is visibly what fell. The player is walking on the ceiling's
## shed ornament.
##
## Falling FAST is what separates this from the motes. Dust hangs; a dropped
## stone goes. They are also bigger, fewer and coloured rather than gold, so
## the two systems never read as one.
##
## Shaded, like the motes, because the ambient is disabled: a jewel outside the
## beam receives no light and is simply not there. You only ever see the rain
## you are lighting, which means the canopy is shedding constantly and you
## catch it in fragments.
func _build_jewel_rain() -> void:
	if player == null:
		return
	var rain := CPUParticles3D.new()
	rain.name = "DreamJewelRain"
	rain.amount = JEWEL_RAIN_COUNT
	rain.lifetime = 3.4
	rain.preprocess = 2.0
	rain.randomness = 1.0
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	# A wide, thin sheet at canopy height: they come off the ceiling, not out
	# of a point above the player's head.
	rain.emission_box_extents = Vector3(3.6, 0.12, 3.6)
	rain.position = Vector3(0.0, CLEAR_CEILING_M - 0.35, 0.0)
	rain.direction = Vector3(0.0, -1.0, 0.0)
	rain.spread = 6.0
	rain.gravity = Vector3(0.0, -2.6, 0.0)
	rain.initial_velocity_min = 0.15
	rain.initial_velocity_max = 0.55
	rain.scale_amount_min = 0.012
	rain.scale_amount_max = 0.034
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	rain.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	# Glass, not leaf: a hard little highlight and no metal at all.
	mat.metallic = 0.0
	mat.roughness = 0.12
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	rain.material_override = mat
	# The three stones the frieze actually uses, so the rain is the same
	# jewellery the walls are wearing.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.180, 0.404, 0.360))
	ramp.set_color(1, Color(0.451, 0.098, 0.106))
	ramp.add_point(0.5, Color(0.145, 0.216, 0.463))
	rain.color_ramp = ramp
	rain.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	player.add_child(rain)


## THE GOLD HAS TO KNOW WHERE THE LAMP IS.
##
## A fragment shader cannot see a light's position, and the molten term is
## entirely a function of it: gold only liquefies where the beam lands. There
## are three ways to tell it and this takes the plainest — cache every
## ShaderMaterial the builder made and push the lamp's world position and
## output into each one per frame.
##
## Registered global shader parameters would be tidier, but they live in
## project.godot and would be a project-wide edit for a dream-only effect. The
## cost here is a handful of materials times two setters, which is nothing
## against a frame this project has already proved is submission-bound.
func _collect_molten_materials() -> void:
	_molten_materials.clear()
	for node in find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		if geometry == null:
			continue
		var material := geometry.material_override as ShaderMaterial
		if material != null and not _molten_materials.has(material):
			_molten_materials.append(material)
			DreamIncarnationProfileScript.apply_to_material(material,
					profile_presentation,
					int(material.get_meta("dream_fauna_family_index", -1)))
			if presentation_plates != null:
				presentation_plates.apply_to_material(material,
						profile_presentation)
			# THE FIELD'S BINDING IS CONSTANT AND GOES IN HERE, not in
			# _update_molten. The texture object and the tile size never
			# change for the life of the passage -- only the bytes inside the
			# texture do, and those are pushed by the field's own upload. A
			# per-frame set_shader_parameter for an unchanging sampler is
			# thirty-odd redundant RenderingServer calls a frame on a frame
			# whose whole documented problem is submission count.
			material.set_shader_parameter("exposure_tex", _exposure_tex)
			material.set_shader_parameter("exposure_extent",
					DreamExposureField.EXTENT_M)
			material.set_shader_parameter("exposure_height",
					DreamExposureField.HEIGHT_M)

	# The optical texture is instantaneous; the existing exposure texture
	# remains the independent ecological history used by the same materials.
	if RenderingServer.get_current_rendering_method() == "forward_plus" and player != null:
		if not is_instance_valid(_optical_material_bridge):
			_optical_material_bridge = preload("res://scripts/lamp/lamp_optical_material_bridge.gd").new()
			_optical_material_bridge.name = "LampOpticalMaterials"
			add_child(_optical_material_bridge)
			_optical_material_bridge.setup(player)
		_optical_material_bridge.set_materials(_molten_materials)


## THE LAMP WRITING INTO THE BUILDING, at a fixed rate.
##
## `dt` is the interval that actually elapsed rather than the frame delta, so
## DreamExposureField's conversion rate stays denominated in seconds of dwell
## and does not silently change if EXPOSURE_HZ is retuned.
##
## Nothing here runs when the lamp is off: lamp_pose() reports zero energy for
## a dark lamp and add_lamp early-returns on it, which is the correct reading
## of the mechanic as well as the cheap one. In the dark she is simply herself
## and nothing is being uncovered.
func _update_exposure(delta: float) -> void:
	if exposure == null or player == null:
		return
	_exposure_due += delta
	var period := 1.0 / EXPOSURE_HZ
	if _exposure_due < period:
		return
	var dt := _exposure_due
	_exposure_due = 0.0
	var pose: Dictionary = player.lamp_pose()
	if not pose.is_empty():
		exposure.add_lamp(pose.origin, pose.dir, float(pose.range),
				cos(deg_to_rad(float(pose.angle_deg))), float(pose.energy),
				dt)
	# Unconditional, and NOT folded into the branch above. The field also
	# moves when the pocket does -- a room stamping its decay baseline or
	# being forgotten -- and those happen on threshold crossings with the lamp
	# possibly off. upload() is itself gated on the field's dirty flag, so
	# calling it every tick costs a boolean when nothing changed.
	exposure.upload(_exposure_tex)


func _update_molten() -> void:
	_update_phase_reflected_light()
	_update_view_portal()
	if _molten_materials.is_empty() or player == null:
		return
	# LC-6E belongs to the bounded case run, not to whether the service lamp is
	# presently open. Push it before the lamp-pose early return so darkness can
	# never freeze the incarnation in an obsolete life stage.
	var incarnation_stage := float(
			DreamIncarnationProfileScript.lifecycle_stage_at(
				run_elapsed_s, run_cap_s))
	for material in _molten_materials:
		material.set_shader_parameter("incarnation_lifecycle_stage",
				incarnation_stage)
	var pose: Dictionary = player.lamp_pose()
	if pose.is_empty():
		return
	# THE LAMP DOES NOT LIGHT THE GOLD, IT WAKES IT. Owner direction: "instead
	# of casting a light it makes the shaders animate and react."
	#
	# So what crosses this boundary is a POSE, not an illumination: where the
	# lamp is, which way it points, how wide and how far it reaches, and how
	# hard it is burning. The shader evaluates the cone itself and decides what
	# the surface does about it -- melts, ripples, reveals its ornament. That
	# removes the renderer's lighting from the question entirely, which is what
	# was producing flat per-face reflections and rectangular patches.
	#
	# The SpotLight3D stays, and stays doing exactly one job: casting the
	# Tenant's borrowed shadow. That is a ruled requirement (N3/N6 -- the
	# silhouette exists only as a shadow the lamp finds) and no shader can do
	# it. It is dim now, because it is no longer what lights the world.
	for material in _molten_materials:
		material.set_shader_parameter("incarnation_stillness",
				1.0 if player.velocity.length_squared() < 0.0025 else 0.0)
		material.set_shader_parameter("lamp_origin", pose.origin)
		material.set_shader_parameter("lamp_splash", pose.splash)
		material.set_shader_parameter("lamp_dir", pose.dir)
		material.set_shader_parameter("lamp_reach", pose.range)
		material.set_shader_parameter("lamp_cos_outer",
				cos(deg_to_rad(float(pose.angle_deg))))
		material.set_shader_parameter("lamp_energy", pose.energy)


## GOLD IN THE AIR, VISIBLE ONLY WHERE THE LAMP FINDS IT.
##
## The single cheapest thing that turns a lit pool into a lit VOLUME: without
## motes the beam is a bright patch on a wall, and with them it is a shaft of
## light you are standing inside. It is also the same idea as the walls —
## suspended leaf that does nothing until the lamp reaches it.
##
## SHADED, and that is the whole trick. The owner's ruling disabled ambient
## entirely (see _build_environment), so a shaded particle outside the beam
## receives no light at all and is simply black — "only visible in the beam"
## costs nothing and needs no cone test in a shader. Inside the cone the spot
## lights it like any other surface.
##
## CPUParticles3D, not GPU, and the reason is measured rather than taste:
## weather_fx.gd's header records that Compatibility "expands each particle
## into a costly submission", the rain proposal records that moving the same
## effect to GPUParticles3D "did not change the renderer's economics", and
## TASKS.md P8b specifically exempts particle counts from the project's
## otherwise-standing "raise every limit, the GPU is free" direction. So the
## count is deliberately small and the quads are tiny.
func _build_motes() -> void:
	if player == null:
		return
	var motes := CPUParticles3D.new()
	motes.name = "DreamMotes"
	motes.amount = MOTE_COUNT
	motes.lifetime = 9.0
	motes.preprocess = 6.0
	motes.randomness = 1.0
	motes.local_coords = false
	# A box around the body rather than a point: dust is already in the room,
	# it is not being emitted by the player.
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(3.2, 1.7, 3.2)
	motes.position = Vector3(0.0, 1.2, 0.0)
	# Barely moving. Real dust in still air falls slower than it drifts, and
	# anything faster than this reads immediately as snow.
	motes.gravity = Vector3(0.0, -0.012, 0.0)
	motes.initial_velocity_min = 0.01
	motes.initial_velocity_max = 0.055
	motes.damping_min = 0.02
	motes.damping_max = 0.08
	motes.scale_amount_min = 0.006
	motes.scale_amount_max = 0.018
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	motes.mesh = quad
	var mat := StandardMaterial3D.new()
	# Shaded: the lamp is what makes them exist. See the note above.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color(1.0, 0.86, 0.58)
	mat.metallic = 0.0
	mat.roughness = 0.55
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	# A mote is a speck of leaf, not a caster. Sixteen shadow slots are not
	# being spent on dust.
	mat.disable_receive_shadows = true
	motes.material_override = mat
	motes.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	player.add_child(motes)


## Pull the carried lamp down to a pool. See the constants above.
##
## The lamp keeps its own warm-up and pop: this changes the reach, never the
## switch, so N3's measured light contract is untouched.
func _make_lamp_local() -> void:
	if player == null or player.flashlight == null:
		return
	player.flashlight.spot_range = DREAM_LAMP_RANGE
	player.flashlight.spot_attenuation = DREAM_LAMP_ATTENUATION
	player.flashlight.spot_angle = DREAM_LAMP_ANGLE
	player.flashlight.spot_angle_attenuation = DREAM_LAMP_ANGLE_ATTENUATION
	# The instantaneous field observes this same energy. Native shadowing
	# retains the Tenant's borrowed silhouette while the shaders reveal tissue.
	player.flashlight.light_energy = DREAM_LAMP_SHADOW_ENERGY
	# The warm-up settles back to THIS, not to the waking lamp's output.
	player.set_lamp_base_energy(DREAM_LAMP_SHADOW_ENERGY)


## THE BLACK LEVEL. "The world remains readable enough to move with the light
## off: black level keeps the nearest floor silhouette" — and "nearest" is the
## whole specification. A uniform ambient bright enough to show the floor at
## your feet also shows the far end of a 19.30 m hall, which would hand the
## player the maze's extent for free and flatten exactly the claustrophobia
## the passage is for.
##
## So it is a lamp, not an ambient: dim, cool, shadowless, carried at ankle
## height, falling off within the room you are standing in. Cool because the
## service lamp is the only warm source the player owns and the two must never
## be confused — this one cannot be switched, cannot be aimed, and reveals
## nothing but where the floor stops.
##
## It does NOT make darkness safe, and cannot: `DreamPursuer` acquires on
## `lamp_is_enabled()`, the player's own service lamp, so nothing here feeds
## acquisition. N3's measured contract is untouched, which `DreamPursuitTest`
## re-proves at 39/39.
func _build_black_level() -> void:
	var floor_level := OmniLight3D.new()
	floor_level.name = "DreamBlackLevel"
	floor_level.position = Vector3(0.0, 0.28, 0.0)
	floor_level.light_color = Color("35415c")
	# Tuned against the frame, not inherited. The harness's control sat at
	# 0.48 over a 9.0 m range, but it was one of three sources lighting a
	# staged wall 1.8 m away; carried by the body against a 0.15-0.20 albedo
	# graybox it produced a frame indistinguishable from the black one it was
	# meant to replace. Brighter and SHORTER: the range is what keeps this
	# honest, because a 9 m falloff lights the far end of a 19.30 m hall and
	# hands over the room the player is supposed to be listening to.
	floor_level.light_energy = 1.45
	floor_level.omni_range = 5.0
	# A scarce shadow slot spent on a light whose entire job is to stop the
	# floor being nothing would be spent to hide the floor again.
	floor_level.shadow_enabled = false
	# Parented to the body, so it is carried rather than placed. The player
	# never outruns their own black level.
	player.add_child(floor_level)


## THE RECEDING PRACTICAL. "A warm 4B practical appears one connector ahead. It
## never slides away in view; the lit fixture changes only while a wall or
## closing door occludes it."
##
## Read carefully that is not one moving light. A light that slides ahead of
## the player is the thing the sentence forbids. It is a series of FIXTURES,
## one per module, of which exactly one is ever burning — and the handover from
## one to the next may only happen while the player cannot see it happen.
##
## So: build one at every module in the chain, light the one a module ahead,
## and defer every handover until the burning fixture is actually occluded.
## `_update_practical()` does the deferring, and will hold a stale fixture lit
## indefinitely rather than switch in view, which is the correct failure.
func _build_practicals() -> void:
	# ONE CONNECTOR AHEAD, and the position comes from the CONNECTOR.
	#
	# The first attempt put each fixture at its module's centre, which is this
	# project's most-repeated defect written fresh: a position taken from
	# something convenient instead of from the surface it has to meet. D01 is
	# 19.30 m long, so its centre stood 11.12 m from the doorway the player
	# looks through — beyond the fixture's own 9.5 m range. It lit correctly
	# and could not be seen, which is the worst way for a light to be wrong.
	#
	# `plan.doors[i]` is the aperture between module i and module i+1, indexed
	# by chain position. The fixture belongs just through it: aperture centre,
	# stepped into the room beyond, so it reads from the near side as a warm
	# room you have not reached.
	# The room beyond is found BY NAME, not by chain position. `plan.doors[i]
	# .to` already says which room the opening leads to, and taking
	# `plan.modules[i + 1]` instead only worked because the chain guaranteed
	# door i joined module i to module i+1. The fractal has no such ordering
	# -- the doors of one room lead in four directions at once -- and the
	# index form would read a neighbour's rect for a door that has nothing to
	# do with it, or run off the end of the array. The lookup below is
	# identical on the chain and correct on the pocket.
	for i in plan.doors.size():
		var aperture: Array = plan.doors[i].aperture
		var mouth := Vector3(
				(float(aperture[0]) + float(aperture[2])) * 0.5, PRACTICAL_Y,
				(float(aperture[1]) + float(aperture[3])) * 0.5)
		var beyond := _rect_of(str(plan.doors[i].to))
		if beyond.is_empty():
			continue
		var inward := Vector3(
				(float(beyond[0]) + float(beyond[2])) * 0.5, PRACTICAL_Y,
				(float(beyond[1]) + float(beyond[3])) * 0.5) - mouth
		inward.y = 0.0
		if inward.length() > 0.01:
			inward = inward.normalized()
		var practical := OmniLight3D.new()
		practical.name = "DreamPractical_%02d_%s" % [i, str(plan.doors[i].to)]
		practical.position = mouth + inward * PRACTICAL_SETBACK_M
		practical.light_color = Color("ffb867")
		practical.light_energy = 1.35
		practical.omni_range = 8.5
		practical.shadow_enabled = false
		practical.visible = false
		add_child(practical)
		_practicals.append(practical)


## One room's clear footprint by name, or empty if the plan has no such room.
## Empty is a real answer in the fractal: a door can lead to a room that has
## since been freed from the pocket.
func _rect_of(id: String) -> Array:
	for entry in plan.get("modules", []):
		if str(entry.id) == id:
			return entry.rect
	return []


## The index in `_practicals` of the first fixture standing beyond a door out
## of `id`, or -1 when that room has none. Practicals are built in plan.doors
## order, so the two lists index alike.
func _first_door_from(id: String) -> int:
	for i in plan.get("doors", []).size():
		if str(plan.doors[i].from) == id:
			return i
	return -1


## The pocket moved, so the fixtures beyond its doors have to move with it.
## Rebuilt wholesale rather than diffed: a room is a handful of doors and this
## happens on a threshold crossing, not per frame. The lit index is dropped so
## _update_practical picks again from the room the body is now in.
func _rebuild_practicals() -> void:
	for practical in _practicals:
		if is_instance_valid(practical):
			practical.queue_free()
	_practicals.clear()
	_lit_practical = -1
	_build_practicals()


## Which module the body is standing in, or -1 outside them all.
func _module_index_at(p: Vector3) -> int:
	for i in plan.modules.size():
		var rect: Array = plan.modules[i].rect
		if p.x >= float(rect[0]) and p.x <= float(rect[2]) \
				and p.z >= float(rect[1]) and p.z <= float(rect[3]):
			return i
	return -1


## Nothing may be seen to change. A handover waits for a wall.
func _update_practical() -> void:
	if _practicals.is_empty() or player == null:
		return
	var wanted := -1
	# THE LIGHT PICKS A DOOR. The chain could say "practical i stands beyond
	# door i, so your module index is your fixture" because there was one way
	# on. A room offers two to four, so the fixture is the first door out of
	# the room the body is actually in -- which turns the guiding light from a
	# corridor marker into a LURE. It is still exactly one, it is still beyond
	# an opening the player has not reached, and now it is also an opinion
	# about which way to go, in a building that will not confirm it.
	wanted = _first_door_from(_here_key)
	if wanted < 0 or wanted >= _practicals.size():
		return
	if wanted == _lit_practical:
		return
	# The first one is free: nothing is burning yet, so nothing can be seen to
	# stop burning.
	if _lit_practical >= 0 and _practical_is_visible(_lit_practical):
		return
	if _lit_practical >= 0:
		_practicals[_lit_practical].visible = false
	_practicals[wanted].visible = true
	_lit_practical = wanted


## Line of sight from the eye to the fixture, against the maze's real opaque
## collision — the same bodies that block the Tenant's acquisition.
func _practical_is_visible(index: int) -> bool:
	var camera: Camera3D = player.camera
	if camera == null:
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
			camera.global_position, _practicals[index].global_position)
	query.exclude = [player.get_rid()]
	# Empty result means nothing stood in the way: the fixture is in view and
	# the handover has to wait.
	return space.intersect_ray(query).is_empty()


func _physics_process(delta: float) -> void:
	if maze_built:
		_update_encounter_lifecycle()
		player.set_lamp_gutter_clock(run_elapsed_s)
		# BEFORE anything reads the plan this frame. Crossing a threshold
		# rebuilds the pocket, and the practicals, hazards and molten
		# materials all key off rooms that may have just been forgotten.
		_follow_player()
		_update_practical()
		_update_hazard_visuals()
		_update_exposure(delta)
		_update_intrusion(delta)
		_update_molten()
	if not autonomous or _outcome_committed:
		return
	advance_profile_grammar(delta, player.lamp_is_enabled(),
			player.lamp_delivered_multiplier())
	if pursuer != null and not pursuer.is_captured:
		pursuer.advance_fixed(delta)
	if _embrace_active or _outcome_committed:
		return
	if _parkour_step(delta):
		return
	if hazards != null:
		var hit := hazards.advance_fixed(delta)
		if hit != DreamHazard.NONE:
			_commit_outcome(hit)
			return
	run_elapsed_s += delta
	if run_ceiling_folds and run_cap_s > 0.0 and run_elapsed_s >= run_cap_s:
		_cap_fold()


## LC-6F: one classifier, borrowing the passage clock, shared by the Tenant,
## hazards and their already-batched material. It owns no gameplay decision.
func _update_encounter_lifecycle() -> void:
	var stage := DreamOrganelleLifecycle.bounded_run_stage(
			run_elapsed_s, run_cap_s)
	_apply_encounter_lifecycle(stage)


## Separated so visual proof can hold every other run-clock consumer fixed and
## vary only this classified presentation. Production calls it only through
## `_update_encounter_lifecycle()` above.
func _apply_encounter_lifecycle(stage: int) -> void:
	if pursuer != null:
		pursuer.lifecycle_stage = stage
	if hazards != null:
		hazards.lifecycle_stage = stage
		for hazard in hazards.hazards:
			hazard.lifecycle_stage = stage
	if _hazard_growth != null and is_instance_valid(_hazard_growth):
		_hazard_growth.set_meta("lifecycle_stage", stage)
		_hazard_growth.set_meta("lifecycle_stage_name",
				DreamOrganelleLifecycle.stage_name(stage))
		var material := _hazard_growth.material_override as ShaderMaterial
		if material != null:
			material.set_shader_parameter("encounter_lifecycle_stage", stage)


func _setup_channel_grammar() -> void:
	_channel_was_open = false
	_channel_sustain_s = 0.0
	_channel_echo_due.clear()
	_channel_echo_ordinal = 0
	if not str(profile_grammar.get("channel_echo_event", "")).is_empty():
		_channel_was_open = true
		_channel_echo_due.append(float(profile_grammar.get("echo_delay_s", 0.0)))


## Deterministic public step for the focused harness. Production calls it once
## per autonomous physics frame; the root owns time, never door records.
func advance_profile_grammar(delta: float, channel_open: bool,
		delivered_energy: float = 1.0) -> void:
	if rooms == null or str(profile_grammar.get("channel_echo_event", "")).is_empty():
		return
	if channel_open and not _channel_was_open:
		_channel_echo_due.append(float(profile_grammar.get("echo_delay_s", 0.0)))
	if not channel_open:
		_channel_sustain_s = 0.0
	elif _channel_was_open:
		# Edges remain boolean; only sustained settling accrues in delivered-light
		# seconds so the unreliable lamp cannot counterfeit a Juno partition.
		_channel_sustain_s += delta * clampf(delivered_energy, 0.0, 1.0)
	_channel_was_open = channel_open
	for i in range(_channel_echo_due.size() - 1, -1, -1):
		_channel_echo_due[i] -= delta
		if _channel_echo_due[i] > 0.0:
			continue
		_channel_echo_due.remove_at(i)
		_channel_echo_ordinal += 1
		var pursuer_key := rooms.nav_room_at(pursuer.position.x, pursuer.position.z) \
				if pursuer != null else ""
		var event := rooms.congeal_channel_partition(_architecture, _here_key,
				player.position, pursuer_key, _channel_echo_ordinal)
		if not event.is_empty():
			_refresh_profile_topology()
			if pursuer != null:
				pursuer.notify_profile_event(str(event.get("event", "")))
	var settle := float(profile_grammar.get("settle_after_s", 0.0))
	if channel_open and settle > 0.0 and _channel_sustain_s >= settle:
		_channel_sustain_s -= settle
		if not rooms.release_oldest_channel_partition().is_empty():
			_refresh_profile_topology()


func _refresh_profile_topology() -> void:
	rooms.advance(_architecture, _here_path)
	rooms.write_plan(plan, _here_key)
	_sync_parkour()
	_sync_membranes()
	if hazards != null:
		hazards.rearm(plan, profile_hazards)
		_rebuild_hazard_growth()
		_rebuild_hazard_visuals()
	_rebuild_practicals()
	_collect_molten_materials()


## THE CAP CLOSES THE RUN BY TOPOLOGY, NOT BY CHEATING. When the slot's
## ceiling expires the Tenant is re-placed onto the chain waypoint AHEAD
## of the player, so the shorter converging route finishes the passage --
## the brief's own words: "the topology closes the distance; rubber-
## banding does not". It does NOT teleport the Tenant behind the camera,
## invent geometry, or touch the seeded pursuit numbers: reset_run zeroes
## the clock and preserves run_parameters() exactly.
##
## This is deliberately NOT the D09 terminal fold, which belongs to the
## final campaign slot and to a ring Mina's chain does not reach.
func _cap_fold() -> void:
	if pursuer == null or player == null or _outcome_committed:
		return
	# NO TERMINAL MODULE TO FOLD TOWARD. The chain could name D05 as the far
	# end of a route that had one; a building that does not close has no last
	# room, so the fold instead brings the Tenant to the doorway the body came
	# in through -- behind them, in the room they are standing in. That is
	# still topology closing the distance rather than rubber-banding: it is a
	# real place, reachable by a real route, and it is the one place the
	# player cannot already be looking at.
	var behind := rooms.entry_waypoint(_here_key) if rooms != null \
			else Vector3.ZERO
	pursuer.reset_run(_flat(behind))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Every ending goes through one door. Capture, fall and contact are all
## dream outcomes and none of them is a failure state; the committed
## transaction owner decides what follows and this world only reports it.
func _commit_outcome(outcome: String) -> bool:
	if _outcome_committed:
		return false
	var shell := get_tree().get_first_node_in_group("campaign_shell")
	if shell is CampaignShell and (shell as CampaignShell).is_ancestor_of(self):
		if (shell as CampaignShell).dream_director.end_dream(outcome):
			_outcome_committed = true
			# Nothing may step into the frame between the durable commit
			# and CampaignShell's deferred free of this world.
			autonomous = false
			return true
		return false
	push_warning("%s with no campaign shell; outcome not committed" % outcome)
	return false


func _on_captured() -> void:
	_begin_embrace()


## The Tenant never lunges into frame. The existing camera becomes enclosed by
## one presentation shell while the real lamp remains in its chosen state and
## every existing eye closes. No outcome vocabulary or waking boundary moves.
func _begin_embrace() -> bool:
	if _embrace_active or _outcome_committed or player == null:
		return false
	var growth_material := _hazard_growth.material_override as ShaderMaterial \
			if _hazard_growth != null else null
	_embrace = DreamEmbraceScript.new()
	_embrace.name = "DreamEmbrace"
	add_child(_embrace)
	if not _embrace.begin(player, growth_material,
			str(dream_context.get("case_id", ""))):
		_embrace.free()
		_embrace = null
		return false
	_embrace_active = true
	autonomous = false
	_embrace.completed.connect(_finish_embrace, CONNECT_ONE_SHOT)
	capture_presentation_started.emit()
	return true


func _finish_embrace() -> void:
	if not _embrace_active or _outcome_committed:
		return
	_embrace_active = false
	capture_presentation_finished.emit()
	_commit_outcome("capture")


func _load_profile(profile_id: String) -> Dictionary:
	if profile_id.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(PROFILES_PATH))
	if parsed is not Dictionary:
		return {}
	var profiles: Dictionary = (parsed as Dictionary).get("profiles", {})
	var profile: Variant = profiles.get(profile_id, {})
	return profile if profile is Dictionary else {}
