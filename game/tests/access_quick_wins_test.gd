extends Node
## Accessibility quick wins (order wfa0fc11f34a2; audit gaps G1, G2, G4, G5 and
## part of G6). Every claim is exercised through the real input path or the
## real owner: joypad and key events go through Input.parse_input_event, and
## each flicker's off path is sampled against the expression it replaced.
## Settings changed here are restored and re-saved before the test exits.

const AccessibilityCopyText := preload("res://scripts/ui/accessibility_copy.gd")
const LampState := preload("res://scripts/lamp/lamp_optical_state.gd")
const GasFitting := preload("res://scripts/props/orison_v2_gas_fitting.gd")
const Fixture := preload("res://scripts/props/light_fixture_prop.gd")
const SKY := preload("res://scripts/game/prologue_temporal_sky.gd")
const STINGER := preload("res://scripts/game/prologue_tardi_stinger.gd")


## The temporal sky's own skip handler, with its world-bound seek and cancel
## recorded instead of run.
class SkyProbe extends "res://scripts/game/prologue_temporal_sky.gd":
	var sought := -1.0
	var cancelled := false
	func seek(seconds: float) -> void:
		sought = seconds
	func cancel() -> void:
		cancelled = true


## The intrusion's own light act, with its nearby-light search replaced by
## one fixture the test watches.
class IntrusionProbe extends Intrusions:
	var fixtures: Array = []
	func _nearby_lights(_limit: int) -> Array:
		return fixtures


class ProbeFixture extends Node3D:
	var light: OmniLight3D


class StingerScope extends Node:
	var finished := 0
	var cancelled := 0
	func finish_cutaway(_accepted: bool) -> void:
		finished += 1
	func cancel() -> void:
		cancelled += 1


var failures := 0
var _saved: Dictionary


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	get_tree().root.size = Vector2i(1280, 720)
	RealityState.persistence_enabled = false
	_saved = GameBoot.settings.duplicate(true)
	get_tree().create_timer(150).timeout.connect(func():
		push_error("access quick wins test exceeded its time"); _finish())
	await _engine_ui_actions()
	await _title_on_a_pad()
	await _title_comfort_controls()
	await _prologue_skips_on_a_pad()
	await _run_toggle_and_mouse_invert()
	_flicker_gates()
	await _phone_glitch_gate()
	await _intrusion_stutter_gate()
	_neon_dip_gate()
	_finish()


func _finish() -> void:
	GameBoot.settings = _saved
	GameBoot.save_settings()
	print("ACCESS QUICK WINS: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)


func _engine_ui_actions() -> void:
	var accept_pad := false
	for event in InputMap.action_get_events(&"ui_accept"):
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
			accept_pad = true
	var cancel_pad := false
	for event in InputMap.action_get_events(&"ui_cancel"):
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
			cancel_pad = true
	check(accept_pad, "ui_accept carries the controller's A")
	check(cancel_pad, "ui_cancel carries the controller's B")
	var keys_kept := false
	for event in InputMap.action_get_events(&"ui_accept"):
		if event is InputEventKey:
			keys_kept = true
	check(keys_kept, "ui_accept keeps its keyboard events")
	await _frames(1)


func _title_on_a_pad() -> void:
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(screen)
	await _frames(3)
	screen._services_button.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(screen._settings_layer.visible, "a pad's A on BUILDING SERVICES opens the title's settings")
	var before: bool = screen._reduce_flashing.button_pressed
	screen._reduce_flashing.grab_focus()
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(screen._reduce_flashing.button_pressed != before, "a pad's A toggles REDUCE FLASHING on the title")
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(not screen._settings_layer.visible and screen._services_button.has_focus(),
			"a pad's B backs out of the title's settings to its launcher")
	check(bool(GameBoot.settings.reduce_flashing) == bool(_saved.reduce_flashing),
			"backing out does not commit the toggle")
	screen.queue_free()
	await _frames(2)


func _title_comfort_controls() -> void:
	var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(screen)
	await _frames(3)
	check(screen._reduce_flashing.text == AccessibilityCopyText.REDUCE_FLASHING_LABEL
			and screen._reduce_roll.text == AccessibilityCopyText.REDUCE_ROLL_LABEL
			and screen._run_toggle.text == AccessibilityCopyText.RUN_TOGGLE_LABEL,
			"the title shows REDUCE FLASHING, REDUCE CAMERA MOTION and TAP TO RUN in the shared copy")
	check(screen._look_sensitivity is HSlider and screen._mouse_invert_y is CheckBox,
			"the title shows mouse sensitivity and mouse invert")
	GameBoot.settings.reduce_flashing = true
	GameBoot.settings.reduce_camera_roll = true
	GameBoot.settings.run_toggle = false
	GameBoot.settings.mouse_invert_y = true
	GameBoot.settings.look_sensitivity = 1.35
	screen._open_settings()
	check(screen._reduce_flashing.button_pressed and screen._reduce_roll.button_pressed
			and not screen._run_toggle.button_pressed and screen._mouse_invert_y.button_pressed
			and is_equal_approx(screen._look_sensitivity.value, 1.35),
			"the title's controls open on GameBoot's values")
	screen._reduce_flashing.button_pressed = false
	screen._reduce_roll.button_pressed = false
	screen._run_toggle.button_pressed = true
	screen._mouse_invert_y.button_pressed = false
	screen._look_sensitivity.value = 0.6
	screen._save_settings()
	var saved := ConfigFile.new()
	var loaded := saved.load(GameBoot.SETTINGS_PATH) == OK
	check(not GameBoot.settings.reduce_flashing and not GameBoot.settings.reduce_camera_roll
			and GameBoot.settings.run_toggle and not GameBoot.settings.mouse_invert_y
			and is_equal_approx(GameBoot.settings.look_sensitivity, 0.6),
			"APPLY writes the title's comfort controls to GameBoot")
	check(loaded and bool(saved.get_value("display", "run_toggle", false))
			and is_equal_approx(float(saved.get_value("display", "look_sensitivity", 0.0)), 0.6),
			"APPLY persists them through GameBoot.save_settings")
	screen.queue_free()
	GameBoot.settings = _saved.duplicate(true)
	await _frames(2)


func _prologue_skips_on_a_pad() -> void:
	var sky := SkyProbe.new()
	add_child(sky)
	sky.active = true
	sky.set_process_unhandled_input(true)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(sky.was_skipped and is_equal_approx(sky.sought, SKY.DURATION),
			"a pad's A skips the temporal sky to its end")
	sky.sought = -1.0
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(sky.cancelled, "a pad's B cancels the temporal sky")
	sky.active = false
	sky.queue_free()
	var stinger := STINGER.new()
	var scope := StingerScope.new()
	add_child(scope)
	add_child(stinger)
	var accepted := [0]
	stinger.scope = scope
	stinger._done = func(_value: bool) -> bool:
		accepted[0] += 1
		return true
	stinger.active = true
	stinger.set_process_unhandled_input(true)
	stinger.set_process(false)
	await _tap(_pad(JOY_BUTTON_A, true), _pad(JOY_BUTTON_A, false))
	check(accepted[0] == 1 and scope.finished == 1, "a pad's A accepts the stinger's cutaway")
	await _tap(_pad(JOY_BUTTON_B, true), _pad(JOY_BUTTON_B, false))
	check(scope.cancelled == 1, "a pad's B cancels the stinger")
	stinger.active = false
	stinger.queue_free()
	scope.queue_free()
	await _frames(2)


func _run_toggle_and_mouse_invert() -> void:
	var player := PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	await _frames(2)
	GameBoot.settings.run_toggle = false
	await _tap(_key(KEY_SHIFT, true), _frames_only())
	check(player.running_wanted(), "by default run is held: held Shift runs")
	Input.parse_input_event(_key(KEY_SHIFT, false))
	await _frames(2)
	check(not player.running_wanted(), "by default releasing Shift stops running")
	GameBoot.settings.run_toggle = true
	await _tap(_key(KEY_SHIFT, true), _key(KEY_SHIFT, false))
	check(player.running_wanted(), "with TAP TO RUN a released tap keeps running")
	player._update_run_latch(Vector3(0.0, 0.0, -1.0), 0.5)
	check(player.running_wanted(), "moving keeps the run latched")
	await _tap(_key(KEY_SHIFT, true), _key(KEY_SHIFT, false))
	check(not player.running_wanted(), "a second tap stops running")
	await _tap(_key(KEY_SHIFT, true), _key(KEY_SHIFT, false))
	player._update_run_latch(Vector3.ZERO, player.RUN_LATCH_RELEASE + 0.01)
	check(not player.running_wanted(), "standing still lets the latch go")
	GameBoot.settings.run_toggle = false
	GameBoot.settings.mouse_invert_y = false
	player.camera.rotation.x = 0.0
	player.apply_look(Vector2(0.0, 20.0))
	var plain := player.camera.rotation.x
	GameBoot.settings.mouse_invert_y = true
	player.camera.rotation.x = 0.0
	player.apply_look(Vector2(0.0, 20.0))
	var inverted := player.camera.rotation.x
	check(plain < 0.0 and is_equal_approx(inverted, -plain),
			"INVERT MOUSE LOOK Y mirrors the vertical look exactly")
	GameBoot.settings.mouse_invert_y = false
	player.queue_free()
	await _frames(2)


func _flicker_gates() -> void:
	# Gas mantle: off is the original expression to the bit; on is slow.
	var off_exact := true
	var on_slow := true
	for i in 400:
		var t := 0.013 * i + 3.1
		var phase := 0.39
		var original := 0.2 * sin(t * 9.3 + phase) + 0.12 * sin(t * 23.1 + phase * 2.3) + 0.08 * sin(t * 41.0)
		if GasFitting.flame_breath(t, phase, true, false) != original:
			off_exact = false
		var intact := 0.03 * sin(t * 0.9 + phase) + 0.015 * sin(t * 6.7 + phase * 1.7)
		if GasFitting.flame_breath(t, phase, false, false) != intact \
				or GasFitting.flame_breath(t, phase, false, true) != intact:
			off_exact = false
		var step := absf(GasFitting.flame_breath(t + 0.013, phase, true, true)
				- GasFitting.flame_breath(t, phase, true, true))
		if step > 0.003:
			on_slow = false
	check(off_exact, "gas mantle: with the switch off the flame is exactly as before")
	check(on_slow, "gas mantle: REDUCE FLASHING makes the guttering a slow sag")
	# Faulty exterior fixture.
	off_exact = true
	on_slow = true
	for i in 1900:
		var cycle := 0.01 * i
		var original := 0.0
		if cycle > 12.8 and cycle < 14.4:
			original = (1.0 if sin(cycle * 47.0) * sin(cycle * 19.0) >= 0.30 else 0.0) * 0.72
		elif cycle >= 14.4 and cycle < 17.8:
			original = 0.94 + sin(cycle * 8.0) * 0.035
		if Fixture.exterior_fault_value(cycle, false) != original:
			off_exact = false
		if cycle > 12.81 and cycle < 14.39 and absf(Fixture.exterior_fault_value(cycle + 0.01, true)
				- Fixture.exterior_fault_value(cycle, true)) > 0.02:
			on_slow = false
	check(off_exact, "faulty fixture: with the switch off the sputter is exactly as before")
	check(on_slow, "faulty fixture: REDUCE FLASHING makes the sputter one slow swell")
	# Carried-lamp contact chatter.
	var lamp := LampState.new()
	lamp.contact_event_total_s = 0.5
	GameBoot.settings.reduce_flashing = false
	off_exact = true
	for i in 50:
		lamp.simulation_time_s = 4.0 + 0.01 * i
		lamp.contact_event_remaining_s = 0.5 - 0.01 * i
		var phase := lamp.simulation_time_s * 9.0
		var original := clampf(0.55 + 0.25 * sin(phase * TAU) + 0.20 * sin(phase * 1.7 * TAU + 0.8), 0.0, 1.0)
		if lamp._contact_envelope() != original:
			off_exact = false
	check(off_exact, "lamp chatter: with the switch off the 9 Hz chatter is exactly as before")
	GameBoot.settings.reduce_flashing = true
	var rises := 0
	var falls := 0
	var previous := -1.0
	for i in 50:
		lamp.contact_event_remaining_s = 0.5 - 0.01 * i
		var value: float = lamp._contact_envelope()
		if previous >= 0.0:
			if value > previous + 1e-6: rises += 1
			elif value < previous - 1e-6: falls += 1
		previous = value
	check(rises > 0 and falls > 0 and _one_turn(lamp), "lamp chatter: REDUCE FLASHING draws one slow dip")
	GameBoot.settings.reduce_flashing = bool(_saved.reduce_flashing)


func _one_turn(lamp) -> bool:
	# The dip rises once and falls once: no second lobe.
	var turns := 0
	var direction := 0
	var previous: float = -1.0
	for i in 50:
		lamp.contact_event_remaining_s = 0.5 - 0.01 * i
		var value: float = lamp._contact_envelope()
		if previous >= 0.0:
			var now := 1 if value > previous else (-1 if value < previous else direction)
			if direction != 0 and now != direction:
				turns += 1
			direction = now
		previous = value
	return turns == 1


func _phone_glitch_gate() -> void:
	var phone := Phone3D.new()
	add_child(phone)
	await _frames(4)
	GameBoot.settings.reduce_flashing = false
	await _frames(2)
	var off_quiet = phone.screen_material.get_shader_parameter("quiet")
	GameBoot.settings.reduce_flashing = true
	await _frames(2)
	var on_quiet = phone.screen_material.get_shader_parameter("quiet")
	check(is_equal_approx(float(off_quiet), 0.0), "phone: with the switch off the screen shader is unquieted")
	check(is_equal_approx(float(on_quiet), 1.0), "phone: REDUCE FLASHING quiets the tear and mains flicker")
	GameBoot.settings.reduce_flashing = bool(_saved.reduce_flashing)
	phone.queue_free()
	await _frames(2)


func _intrusion_stutter_gate() -> void:
	var dips := {}
	var worst_step := {}
	for quiet in [false, true]:
		GameBoot.settings.reduce_flashing = quiet
		var probe := IntrusionProbe.new()
		add_child(probe)
		var fixture := ProbeFixture.new()
		fixture.light = OmniLight3D.new()
		fixture.light.light_energy = 2.0
		fixture.add_child(fixture.light)
		add_child(fixture)
		probe.fixtures = [fixture]
		probe._light_flicker("stutter")
		var low := false
		var count := 0
		var previous := 2.0
		var step := 0.0
		var started := Time.get_ticks_msec()
		while Time.get_ticks_msec() - started < 1800:
			await get_tree().process_frame
			var energy: float = fixture.light.light_energy
			step = maxf(step, absf(energy - previous) / maxf(get_process_delta_time(), 0.001))
			previous = energy
			if energy < 0.5 and not low:
				count += 1
			low = energy < 0.5
		dips[quiet] = count
		worst_step[quiet] = step
		probe._light_holds.clear()
		probe.queue_free()
		fixture.queue_free()
		await _frames(2)
	print("  stutter dips off=", dips[false], " on=", dips[true],
			" worst rate off=", worst_step[false], " on=", worst_step[true])
	check(dips[false] >= 4, "intrusion stutter: with the switch off it still stutters to dark several times")
	check(dips[true] == 1, "intrusion stutter: REDUCE FLASHING makes it one dip")
	check(worst_step[true] < 5.0, "intrusion stutter: the dip moves slowly (under 5 energy a second)")
	GameBoot.settings.reduce_flashing = bool(_saved.reduce_flashing)


func _neon_dip_gate() -> void:
	const Neon := preload("res://scripts/props/neon_sign_prop.gd")
	var smooth := true
	for i in 120:
		var a := Neon.quiet_dip(0.01 * i)
		var b := Neon.quiet_dip(0.01 * (i + 1))
		if absf(b - a) > 0.02:
			smooth = false
	check(smooth and is_equal_approx(Neon.quiet_dip(0.0), 1.0)
			and is_equal_approx(Neon.quiet_dip(Neon.QUIET_DIP_SECONDS), 1.0)
			and Neon.quiet_dip(Neon.QUIET_DIP_SECONDS * 0.5) < 0.4,
			"neon: REDUCE FLASHING replaces a dropped letter with one smooth 1.2 s sag")


func _frames_only() -> InputEvent:
	return null


func _tap(down: InputEvent, up: InputEvent) -> void:
	Input.parse_input_event(down)
	await _frames(2)
	if up != null:
		Input.parse_input_event(up)
		await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _pad(button: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event
