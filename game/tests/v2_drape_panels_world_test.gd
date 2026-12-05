extends Node
## Installed-world proof for drapes that draw one panel at a time (slice D).
## Real grab, mouse motion and release on each 4B panel, then every window in
## the building restored from a save written before panels drew apart.
const Treatment := preload("res://scripts/building/orison_v2_window_treatment.gd")
var failures: Array[String] = []
var checks := 0
var released: Array = []

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
	print("DRAPE PANELS CHECK: ", label, " = ", ok)

func _click(player: PlayerController) -> void:
	var click := InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true
	player._unhandled_input(click)

func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var selector := preload("res://scripts/building/building_root_selector.gd")
	selector.reset_for_tests("v2")
	var world := (load(selector.scene_path()) as PackedScene).instantiate() as OrisonV2RuntimeRoot
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not world.startup_failed and world.player != null, "composed V2 starts")
	if world.startup_failed or world.player == null:
		world.free();get_tree().quit(1);return
	var player: PlayerController = world.player
	player.set_physics_process(false)
	player.call_locked = false
	player.set_mouse_released(false)
	var shot_dir := OS.get_environment("SHOT_DIR")
	var treatments: Array[Node] = []
	for node: Node in get_tree().get_nodes_in_group("v2_window_treatments"):
		if world.is_ancestor_of(node) and node.get_script() == Treatment: treatments.append(node)
	check(treatments.size() > 6, "the building's window treatments are installed: %d" % treatments.size())
	var draped := 0
	for treatment: Node in treatments:
		if treatment.get_meta("unit", "") != "4B" or treatment._panels == null: continue
		draped += 1
		treatment.control_released.connect(func(id: String, before: float, after: float): released.append([treatment, id, before, after]))
		var label := str(treatment.get_parent().name)
		for side in 2:
			var id: String = Treatment.PANEL_CONTROLS[side]
			var other: String = Treatment.PANEL_CONTROLS[1 - side]
			treatment.restore_settings({"raise": treatment.raised, "tilt_degrees": treatment.tilt_degrees,
					"curtain_left": .3, "curtain_right": .3})
			var area: Node3D = treatment.get_node(Treatment.CONTROL_NAMES[id])
			var target := area.global_position
			player.global_position = target + treatment.global_basis.z.normalized() * .75 + Vector3.DOWN * player.camera.position.y
			player.camera.look_at(target)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var grip: Dictionary = player._grab.find_target()
			check(grip.get("owner") == treatment and grip.get("part") == area, "%s %s resolves to its own grip" % [label, id])
			if grip.get("part") != area: continue
			var before: float = treatment.get(id)
			var still: float = treatment.get(other)
			released.clear()
			_click(player)
			check(player._grab.active() and is_equal_approx(treatment.get(id), before), "%s %s acquisition leaves the cloth where it hung" % [label, id])
			var moved := false
			for direction: Vector2 in [Vector2(10, 0), Vector2(-10, 0), Vector2(0, 10), Vector2(0, -10)]:
				for i in 6:
					var motion := InputEventMouseMotion.new();motion.relative = direction
					player._unhandled_input(motion)
				if not is_equal_approx(treatment.get(id), before):
					moved = true
					break
			var after: float = treatment.get(id)
			_click(player)
			check(not player._grab.active(), "%s %s next click releases" % [label, id])
			check(moved and absf(after - before) > .05, "%s %s mouse motion draws its panel %.3f -> %.3f" % [label, id, before, after])
			check(is_equal_approx(treatment.get(other), still), "%s %s leaves the other panel at %.3f" % [label, other, still])
			check(released.size() == 1 and released[0][1] == id and is_equal_approx(released[0][3], after),
					"%s %s release reports its own panel" % [label, id])
			var saved: Dictionary = treatment.settings_snapshot()
			check(Treatment.valid_settings(saved) and saved.size() == 4 and is_equal_approx(saved[id], after)
					and is_equal_approx(saved[other], still), "%s saves each panel's own draw" % label)
		# Drawn shut, the panels overlap at the middle. Aimed just inside the
		# meeting line, each half answers for its own panel and no other.
		treatment.restore_settings({"raise": treatment.raised, "tilt_degrees": treatment.tilt_degrees,
				"curtain_left": 0.0, "curtain_right": 0.0})
		for side in 2:
			var id: String = Treatment.PANEL_CONTROLS[side]
			var area: Node3D = treatment.get_node(Treatment.CONTROL_NAMES[id])
			check(area.position.x * (side * 2 - 1) >= Treatment.PANEL_GRIP_WIDTH * .5 - .0001,
					"%s %s grip stays on its own half when shut (x %.3f)" % [label, id, area.position.x])
			var target: Vector3 = (treatment as Node3D).to_global(Vector3((side * 2 - 1) * .02, area.position.y, area.position.z))
			player.global_position = target + treatment.global_basis.z.normalized() * .75 + Vector3.DOWN * player.camera.position.y
			player.camera.look_at(target)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var grip: Dictionary = player._grab.find_target()
			check(grip.get("owner") == treatment and grip.get("part") == area,
					"%s shut: aimed just inside the meeting line on the %s half, %s answers" % [label, ["left", "right"][side], id])
			if not shot_dir.is_empty() and draped == 1 and grip.get("part") == area:
				# Take it and draw it a little, so the frame shows which panel answered.
				var before: float = treatment.get(id)
				_click(player)
				for sign_x: float in [-1.0, 1.0]:
					for i in 30:
						if not player._grab.active() or treatment.get(id) > before + .25: break
						var motion := InputEventMouseMotion.new();motion.relative = Vector2(8.0 * sign_x, 0)
						player._unhandled_input(motion)
						await get_tree().physics_frame
					if treatment.get(id) > before + .02: break
				check(treatment.get(id) > before + .02 and is_equal_approx(treatment.get(Treatment.PANEL_CONTROLS[1 - side]), 0.0),
						"%s shut: the %s half's hand draws %s alone (%.3f)" % [label, ["left", "right"][side], id, treatment.get(id)])
				for i in 4: await get_tree().process_frame
				DirAccess.make_dir_recursive_absolute(shot_dir)
				get_viewport().get_texture().get_image().save_png(shot_dir.path_join("4b_shut_%s_half.png" % ["left", "right"][side]))
				if player._grab.active(): _click(player)
				treatment.restore_settings({"raise": treatment.raised, "tilt_degrees": treatment.tilt_degrees,
						"curtain_left": 0.0, "curtain_right": 0.0})
		if not shot_dir.is_empty() and draped == 1:
			treatment.restore_settings({"raise": 0.0, "tilt_degrees": 20.0, "curtain_left": .9, "curtain_right": .15})
			player.global_position = treatment.global_position + treatment.global_basis.z.normalized() * 2.0 + Vector3.DOWN * 1.2
			player.camera.look_at(treatment.global_position + Vector3.DOWN * .7)
			for i in 4: await get_tree().process_frame
			DirAccess.make_dir_recursive_absolute(shot_dir)
			get_viewport().get_texture().get_image().save_png(shot_dir.path_join("4b_panels_apart.png"))
	check(draped >= 4, "4B draped windows exercised: %d" % draped)
	var household: Node = get_tree().get_first_node_in_group("v2_household_state")
	check(household != null, "household owner bound")
	if household != null:
		var current: Dictionary = household.snapshot()
		check(household.validate(current, household._kinds), "per-panel household snapshot validates")
		# A save from before 2026-12-03: one curtain_open per window.
		var legacy: Dictionary = current.duplicate(true)
		var expected := {}
		var index := 0
		for identity: String in legacy.records:
			var record: Dictionary = legacy.records[identity]
			if record.kind != "blind": continue
			var draw := float(index % 5) * .25
			index += 1
			record.value = {"raise": record.value.raise, "tilt_degrees": record.value.tilt_degrees, "curtain_open": draw}
			expected[identity] = draw
		check(expected.size() == treatments.size(), "every window has a blind record: %d of %d" % [expected.size(), treatments.size()])
		check(household.validate(legacy, household._kinds), "legacy single-draw household save validates")
		household._restore(legacy)
		var restored := 0
		for identity: String in expected:
			var actor: Node = household._subjects[identity].get_node_or_null("WindowTreatment") if household._subjects[identity].get_script() != Treatment else household._subjects[identity]
			if actor == null: continue
			if is_equal_approx(actor.curtain_left, expected[identity]) and is_equal_approx(actor.curtain_right, expected[identity]):
				restored += 1
			else:
				check(false, "legacy draw %.2f opens both panels of %s (left %.3f right %.3f)" % [expected[identity], identity, actor.curtain_left, actor.curtain_right])
		check(restored == expected.size(), "legacy saves restore both panels of every window: %d of %d" % [restored, expected.size()])
		var next: Dictionary = household.snapshot()
		var upgraded := true
		for identity: String in expected:
			upgraded = upgraded and next.records[identity].value.size() == 4
		check(upgraded and household.validate(next, household._kinds), "the next save writes the per-panel form")
	world.shutdown_for_tests();world.free()
	await get_tree().process_frame
	print("V2 DRAPE PANELS WORLD: ", "PASS" if failures.is_empty() else "FAIL", "; ", checks, " checks; ", failures.size(), " failures")
	get_tree().quit(0 if failures.is_empty() else 1)
