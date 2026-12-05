extends Node
## Lily, 2026-12-05 (order w9524f26d5299): "yes i like the wipe with the hand animated
## and user controlled". This witnesses the wipe through the player's own input only.
##
## The prologue boots in its mirror_condensation beat. The fog must stay put with no
## clock to clear it. A real primary click on the glass grabs it, real mouse motion
## drags the hand, and a second click lets go. The hose-arm glove must be drawn on the
## held point, the streak must follow it, and the reveal may follow only once enough of
## the glass is wiped. Afterwards the grip must be gone, so the cabinet's own leaf takes
## the next grab. Every section must reach its end or the run fails.
##
## Nothing here writes the mask, calls the descriptor's writer or advances the director.
const State := preload("res://scripts/game/prologue_state.gd")
const CABINET := "F04_4B_MIRROR_01"
## Seconds the fogged glass is watched untouched; the removed timer cleared it by 10.
const UNTOUCHED := 14.0
const DEADLINE_MS := 295000
## The glove is drawn on the held hand, and the hand on the glass: its palm within
## this distance of the pane's near face (PROUD plus a few millimetres).
const GLOVE_TOLERANCE := 0.008
const GLOVE_GLASS_GAP := 0.010
const SECTIONS := ["booted", "offered", "untouched_stays_fogged", "first_stroke", "second_stroke", "revealed", "grip_retired"]

var checks := {}
var report := {}
var sections := {}
var out := ""
var shell: CampaignShell
var world: OrisonV2RuntimeRoot
var player: Node
var director: Node
var cabinet: MedicineCabinetProp
var wipe: Node
var arm: Node3D
var _frame := 0
var _glove_gap_max := 0.0


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("PrologueMirrorWipeTest needs a windowed SHOT_DIR")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.make_dir_recursive_absolute(out.path_join("clip"))
	GameBoot.settings.weather_network_enabled = false
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	CampaignTime.set_frozen_for_tests(true)
	RealityState.save_path = out.path_join("wipe_save.json")
	RealityState.persistence_enabled = true
	RealityState.reset_campaign_for_tests()
	RealityState.data.prologue = _state_at("mirror_condensation")
	checks.seeded = State.valid(RealityState.data.prologue) and RealityState.save_game()
	if checks.seeded and await _boot():
		sections.booted = true
		await _witness()
	await _drop_shell()
	_finish()


func _witness() -> void:
	await _stand_at_mirror()
	# 1. The glass is offered once the drawn body stands behind the fog.
	checks.offered = await _wait(func() -> bool: return wipe.offered(), 12000)
	report.offered_at_phase_age = float(director._phase_age)
	if not checks.offered:
		return
	sections.offered = true
	report.grip_gap_m = absf(float(wipe.grip_plane) - float(wipe.hand.position.z))
	await _shot("1_fogged")
	# 2. No clock clears it: watched and untouched, it stays fogged.
	var until := Time.get_ticks_msec() + int(UNTOUCHED * 1000.0)
	var film_peak := 0.0
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		film_peak = maxf(film_peak, _film().y)
	report.untouched_film_peak = film_peak
	report.untouched_phase_age = float(director._phase_age)
	checks.untouched_still_condensation = director.state.phase == "mirror_condensation"
	checks.untouched_film_still = film_peak == 0.0 and _film().x == 1.0
	checks.untouched_nothing_wiped = wipe.coverage() == 0.0 and wipe.strokes == 0
	checks.untouched_body_behind_fog = world.player_avatar.visible
	if not (checks.untouched_still_condensation and checks.untouched_film_still and checks.untouched_nothing_wiped):
		return
	sections.untouched_stays_fogged = true
	# 3. First stroke: grab at the screen-left end of a band, wipe across and back, let go.
	# Pane-local x may run mirrored to the screen; start from whichever end is on the left.
	var left := -1.0 if _screen_x(-0.18) < _screen_x(0.18) else 1.0
	report.screen_left_local_x = left
	# Legs are screen pixels of mouse travel; the glass edge stops the hand.
	var first: Dictionary = await _stroke("first", Vector2(left * 0.18, 0.16), [Vector2(420, 0), Vector2(-420, 0)], true)
	if first.is_empty():
		return
	sections.first_stroke = true
	checks.first_stroke_not_complete = not wipe.complete() and director.state.phase == "mirror_condensation"
	# Between strokes the feathered rim fogs over again; palm-cleared glass does not.
	var fringe_before := _fringe()
	var coverage_rested: float = wipe.coverage()
	await get_tree().create_timer(2.5).timeout
	report.fringe_before = fringe_before
	report.fringe_after = _fringe()
	checks.rim_fogs_back = report.fringe_after < fringe_before
	checks.creep_keeps_cleared = wipe.coverage() == coverage_rested
	# 4. Later strokes: new grabs on lower bands until enough is clear (bounded).
	var rows := [0.04, -0.08, -0.20, 0.24]
	var taken := 0
	for row: float in rows:
		if wipe.complete():
			break
		var later: Dictionary = await _stroke("row_%d" % taken, Vector2(left * 0.18, row),
				[Vector2(450, 0), Vector2(0, 60), Vector2(-450, 0)], false)
		if later.is_empty():
			return
		taken += 1
	report.later_strokes = taken
	report.coverage_after = wipe.coverage()
	report.glove_gap_max_m = _glove_gap_max
	checks.wiped_enough = wipe.complete()
	# Water pushed off the rims ran down the glass as drips.
	report.drip_pixels = _drip_pixels()
	checks.drips_ran = report.drip_pixels >= 4
	if taken >= 1 and checks.wiped_enough:
		sections.second_stroke = true
	# 5. The rest of the film thins and the reveal follows; the order is the director's.
	checks.reveal_follows = await _wait(func() -> bool: return director.state.phase == "protagonist_reveal", 6000)
	if not checks.reveal_follows:
		return
	await get_tree().create_timer(0.5).timeout
	await _shot("4_revealed")
	checks.revealed_synchronized = world.player_avatar.visible and world.player_avatar.reflected \
			and world.mirror_renderer.active_mirror() == cabinet
	sections.revealed = true
	# 6. The grip is closed: the same aim now reaches the cabinet's leaf.
	checks.grip_closed = not is_instance_valid(wipe) or not wipe.offered()
	player.camera.look_at(cabinet.mirror_center() + cabinet.mirror_normal() * 0.02)
	await get_tree().physics_frame
	var aimed: Dictionary = player._grab.find_target()
	report.after_reveal_owner = str(aimed.get("owner"))
	checks.cabinet_takes_next_grab = aimed.get("owner") == cabinet
	if checks.grip_closed and checks.cabinet_takes_next_grab:
		sections.grip_retired = true


## One real grab, a sequence of mouse drags across the glass, and a real release.
func _stroke(label: String, start: Vector2, legs: Array, capture: bool) -> Dictionary:
	var aim: Vector3 = wipe.to_global(Vector3(start.x, start.y, 0.0))
	player.camera.look_at(aim)
	await get_tree().physics_frame
	player.camera.look_at(aim)
	var aimed: Dictionary = player._grab.find_target()
	checks[label + "_ray_selects_glass"] = aimed.get("owner") == wipe and aimed.get("part") == wipe.hand
	if not checks[label + "_ray_selects_glass"]:
		report[label + "_hit"] = str(player._grab.last_hit)
		return {}
	var strokes_before: int = wipe.strokes
	var coverage_before: float = wipe.coverage()
	_click()
	checks[label + "_click_grabs"] = player._grab.active() and player._grab.target.get("part") == wipe.hand \
			and wipe.holding() and wipe.strokes == strokes_before + 1
	if not checks[label + "_click_grabs"]:
		return {}
	var glove_frames := 0
	var glove_on_hand := 0
	var streak_under_hand := 0
	var moved := 0
	for leg: Vector2 in legs:
		var count := ceili(leg.length() / 9.0)
		for step in count:
			var before: Vector3 = wipe.hand.position
			var motion := InputEventMouseMotion.new()
			motion.relative = leg / float(count)
			motion.screen_relative = motion.relative
			player._unhandled_input(motion)
			await get_tree().process_frame
			if not wipe.holding():
				break
			if not wipe.hand.position.is_equal_approx(before):
				moved += 1
			# The glove is drawn where the hand holds the glass.
			if arm.visible and float(arm.get("reach")) > 0.5:
				glove_frames += 1
				var target: Vector3 = arm.get("_target")
				# The arm draws from the contact it read this frame, before or after the
				# drag moved the hand: on the hand's path across the step.
				var path_from: Vector3 = wipe.to_global(before)
				var on_path := Geometry3D.get_closest_point_to_segment(target, path_from, wipe.hand.global_position)
				if target.distance_to(on_path) < GLOVE_TOLERANCE:
					glove_on_hand += 1
				_glove_gap_max = maxf(_glove_gap_max, _glove_gap(target))
			if _cleared_at(wipe.hand.position):
				streak_under_hand += 1
			if capture and _frame < 60 and step % 2 == 0:
				await _clip_frame()
			if capture and leg == legs[0] and step == 20:
				await _shot("2_wiping_hand")
	var held_through: bool = wipe.holding()
	_click()
	await get_tree().physics_frame
	var result := {"moved": moved, "glove_frames": glove_frames, "glove_on_hand": glove_on_hand,
		"streak_under_hand": streak_under_hand, "coverage_before": coverage_before, "coverage_after": wipe.coverage(),
		"travel_m": wipe.travel}
	report[label] = result
	checks[label + "_held_through"] = held_through
	checks[label + "_hand_moved"] = moved >= 60
	checks[label + "_glove_drawn_on_hand"] = glove_frames >= 40 and glove_on_hand >= glove_frames - 4
	checks[label + "_glove_on_glass"] = _glove_gap_max <= GLOVE_GLASS_GAP
	checks[label + "_streak_follows_hand"] = streak_under_hand >= moved - 2
	checks[label + "_cleared_more"] = wipe.coverage() > coverage_before + 0.08
	checks[label + "_second_click_releases"] = not player._grab.active() and not wipe.holding()
	if capture:
		await get_tree().create_timer(0.3).timeout
		await _shot("3_after_first_stroke")
	for key: String in [label + "_held_through", label + "_hand_moved", label + "_glove_drawn_on_hand", label + "_glove_on_glass",
			label + "_streak_follows_hand", label + "_cleared_more", label + "_second_click_releases"]:
		if not checks[key]:
			return {}
	return result


## The glove's palm, measured from the glass along its normal. The hand rides PROUD in
## front of the glass; the grip (where the ray lands) stands further out, in front of
## the leaf's own target, and must not carry the glove off the pane.
func _glove_gap(target: Vector3) -> float:
	var local: Vector3 = wipe.to_local(target)
	var front := signf(float(wipe.hand.position.z) - float(wipe.pane.mesh.get_aabb().get_center().z))
	return ((local.z - float(wipe.hand.position.z)) * front + wipe.PROUD) * wipe.global_basis.get_scale().z


## Feathered rim pixels: touched by a palm but not cleared.
func _fringe() -> int:
	var count := 0
	for y in wipe.MASK.y:
		for x in wipe.MASK.x:
			var r: float = wipe.image.get_pixel(x, y).r
			if r > 0.0 and r < 0.5:
				count += 1
	return count


func _drip_pixels() -> int:
	var count := 0
	for y in wipe.MASK.y:
		for x in wipe.MASK.x:
			if wipe.image.get_pixel(x, y).g >= 0.5:
				count += 1
	return count


func _screen_x(local_x: float) -> float:
	return player.camera.unproject_position(wipe.to_global(Vector3(local_x, 0.0, 0.0))).x


func _cleared_at(local: Vector3) -> bool:
	var uv := Vector2(local.x / wipe.glass.x + 0.5, local.y / wipe.glass.y + 0.5)
	var pixel := Vector2i(clampi(int(uv.x * wipe.MASK.x), 0, wipe.MASK.x - 1), clampi(int(uv.y * wipe.MASK.y), 0, wipe.MASK.y - 1))
	return wipe.image.get_pixelv(pixel).r >= 0.5


func _click() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	player._unhandled_input(click)


func _film() -> Vector2:
	return cabinet.mirror_surface().get_meta("prologue_mirror_film", Vector2(-1, 0))


func _stand_at_mirror() -> void:
	# standing_point() is at eye height; the feet keep her own floor.
	var stand := cabinet.standing_point()
	world.player.global_position = Vector3(stand.x, world.player.global_position.y, stand.z)
	world.player.velocity = Vector3.ZERO
	world.player.face_world_point(cabinet.mirror_center())
	await get_tree().create_timer(1.5).timeout


func _state_at(phase: String) -> Dictionary:
	var built := State.initial()
	for at: String in State.PHASES:
		if at == phase:
			break
		for event: String in State.GATES.get(at, []):
			built = State.observe(built, event)
		if at == "companion_crossing":
			built = State.applied(built, "companion_materialized")
		built = State.advance(built, State.PHASES[State.PHASES.find(at) + 1])
	return built


func _boot() -> bool:
	shell = (load("res://scenes/campaign/CampaignShell.tscn") as PackedScene).instantiate() as CampaignShell
	get_tree().root.add_child(shell)
	get_tree().current_scene = shell
	var ok: bool = await _wait(func() -> bool:
		var active := shell.active_world as OrisonV2RuntimeRoot
		if shell.active_kind != "waking" or active == null:
			return false
		if active.startup_failed:
			return true
		return active.startup_ms > 0.0 and not shell.owns_opening_veil(active) \
				and is_instance_valid(active.prologue_director))
	world = shell.active_world as OrisonV2RuntimeRoot
	checks.world_ready = ok and world != null and not world.startup_failed
	if world != null and world.startup_failed:
		report.failure = world.startup_failure_reason
	if not checks.world_ready:
		return false
	for tick in 3:
		await get_tree().physics_frame
	player = world.player
	director = world.prologue_director
	cabinet = world.adapter.resolve(CABINET) as MedicineCabinetProp
	wipe = director.get("mirror_wipe")
	arm = player.camera.get_node_or_null("FirstPersonHoseArm") as Node3D
	checks.owners = cabinet != null and director.mirror == cabinet and is_instance_valid(wipe) and arm != null \
			and director.state.phase == "mirror_condensation"
	return checks.owners


func _drop_shell() -> void:
	if shell == null:
		return
	RealityState.flush_background_saves()
	var active := shell.active_world as OrisonV2RuntimeRoot
	if active != null:
		active.shutdown_for_tests()
	shell.teardown_active_world()
	shell.queue_free()
	shell = null
	for tick in 4:
		await get_tree().process_frame


func _wait(done: Callable, limit_ms: int = DEADLINE_MS) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if done.call():
			return true
	return false


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name_ + ".png"))


func _clip_frame() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("clip/frame_%03d.png" % _frame))
	_frame += 1


func _finish() -> void:
	RealityState.persistence_enabled = false
	for name_: String in SECTIONS:
		checks["section_" + name_] = bool(sections.get(name_, false))
	var file := FileAccess.open(out.path_join("prologue_mirror_wipe.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"evidence_class": "INERT", "checks": checks, "sections": sections, "report": report}, "\t", false))
		file.close()
	for label: String in checks:
		print("PROLOGUE MIRROR WIPE: ", label, " = ", checks[label])
	print(JSON.stringify(report))
	var passed := file != null and not checks.is_empty() and not checks.values().has(false)
	print("PROLOGUE MIRROR WIPE RESULT ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
