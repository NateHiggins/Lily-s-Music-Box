extends Node3D
## DREAM ASSIST in both states (Lily's ruling access_dream_assist_20261201: "Yes, as one switch"). Off, every factor
## is 1.0 and the parkour floor, the pursuer, the hazards and the boiler steam behave as authored. On, the same
## objects are slower, more forgiving and warn sooner, by the factors in scripts/dream/dream_assist.gd. The floor is
## timed through the parkour's own tick on a real floor collider; the pursuer, hazard and steam through their own
## owners. Headless. Writes the dream programmes' schema-2 contract to $DREAM_RECEIPT_DIR.

const Parkour := preload("res://scripts/dream/dream_parkour.gd")
const DreamAssist := preload("res://scripts/dream/dream_assist.gd")
const STEP := 1.0 / 60.0

var checks := 0
var failures: Array[String] = []
var receipt := preload("res://tests/dream_contract_receipt.gd").new()
var _kept_setting: Variant = null


func check(ok: bool, text: String) -> void:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + text)
	if not ok:
		failures.append(text)


func _ready() -> void:
	receipt.begin("res://tests/dream_assist_test.gd", "res://tests/DreamAssistTest.tscn")
	_kept_setting = GameBoot.settings.get(DreamAssist.SETTING_KEY, null)
	check(GameBoot.settings.has(DreamAssist.SETTING_KEY) and not bool(GameBoot.settings[DreamAssist.SETTING_KEY]),
			"DREAM ASSIST is a setting, and off unless the player turns it on")

	var off := await _measure(false)
	var on := await _measure(true)

	# Off: exactly as authored.
	check(off.factors == [1.0, 1.0, 1.0, 1.0], "off, every factor is 1.0 (%s)" % str(off.factors))
	check(absf(off.wake_s - Parkour.GRACE_S) <= 0.05, "off, the floor wakes the body after the authored grace (%.3f s of %.2f)" % [off.wake_s, Parkour.GRACE_S])
	check(is_equal_approx(off.lit, 6.35) and is_equal_approx(off.dark, 3.35), "off, the pursuer keeps its speeds (%.2f, %.2f)" % [off.lit, off.dark])
	check(is_equal_approx(off.tell_radius, 5.5) and is_equal_approx(off.warning, 0.9), "off, a hazard tells at its authored reach and warning (%.2f m, %.2f s)" % [off.tell_radius, off.warning])
	check(is_equal_approx(off.tell_s, Parkour.BEAT_TELL_S) and off.steam_early == 0.0, "off, the boiler steam builds over its authored tell (%.2f s)" % off.tell_s)

	# On: slower, longer, sooner; and only that.
	check(on.wake_s >= off.wake_s * 1.8 and absf(on.wake_s - Parkour.GRACE_S * DreamAssist.FLOOR_GRACE) <= 0.05,
			"on, the floor gives longer before it wakes the body (%.3f s against %.3f)" % [on.wake_s, off.wake_s])
	check(is_equal_approx(on.lit, off.lit * DreamAssist.PURSUER_SPEED) and is_equal_approx(on.dark, off.dark * DreamAssist.PURSUER_SPEED)
			and on.lit < off.lit and on.dark < off.dark, "on, the pursuer is slower, lit and dark (%.2f, %.2f)" % [on.lit, on.dark])
	check(on.tell_radius > off.tell_radius and on.warning > off.warning
			and is_equal_approx(on.tell_radius, 5.5 * DreamAssist.TELL_REACH) and is_equal_approx(on.warning, 0.9 * DreamAssist.TELL_LEAD),
			"on, a hazard's tell begins farther off and warns longer (%.2f m, %.2f s)" % [on.tell_radius, on.warning])
	check(on.record_unchanged and off.record_unchanged, "the hazard's record is never rewritten, so rooms built from it do not change")
	check(on.tell_s > off.tell_s and on.steam_early > 0.0, "on, the boiler steam starts building earlier before its live window (%.2f s)" % on.tell_s)
	check(on.tell_started_at > off.tell_started_at, "on, an approaching body is told sooner by a live hazard (%.2f m against %.2f m)" % [on.tell_started_at, off.tell_started_at])

	GameBoot.settings[DreamAssist.SETTING_KEY] = _kept_setting if _kept_setting != null else false
	for problem: String in receipt.finish("dream_assist", "res://tests/dream_assist_test.gd", "res://tests/DreamAssistTest.tscn",
			"DREAM ASSIST off and on: parkour floor grace by its own tick on a real floor, pursuer step speed, hazard tell reach and warning, boiler steam lead. Isolated objects; no play, art or performance acceptance.",
			checks, failures):
		failures.append(problem)
	print("[DREAM ASSIST] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _measure(assist: bool) -> Dictionary:
	GameBoot.settings[DreamAssist.SETTING_KEY] = assist
	var out := {"factors": [DreamAssist.pursuer_speed(), DreamAssist.floor_grace(), DreamAssist.tell_reach(), DreamAssist.tell_lead()]}
	out.wake_s = await _floor_wake()
	var pursuer := DreamPursuer.new()
	out.lit = pursuer.step_speed(true)
	out.dark = pursuer.step_speed(false)
	pursuer.free()
	var record := {"id": "assist_probe", "kind": "conditional", "position": [0.0, 0.0], "clearance_radius_m": 0.35,
		"tell_radius_m": 5.5, "minimum_warning_s": 0.9, "band_m": [0.0, 2.2]}
	var authored := record.duplicate(true)
	var hazard := DreamHazard.new()
	hazard.configure(record, {"outcome": "contact"})
	out.tell_radius = hazard.tell_radius
	out.warning = hazard.minimum_warning_s
	out.record_unchanged = record == authored
	# Walk a body straight in and note how far off the tell starts.
	out.tell_started_at = -1.0
	var elapsed := 0.0
	for i in 200:
		var distance := 9.0 - 0.05 * i
		elapsed += STEP
		hazard.evaluate(Vector3(distance, 0.0, 0.0), true, 1.2, elapsed)
		if hazard.tell_started_s >= 0.0:
			out.tell_started_at = distance
			break
	out.tell_s = Parkour.tell_s()
	# 2.0 s before the live window of a (5 s, 1.2 s) beat: before the authored 1.5 s tell, inside a longer one.
	out.steam_early = Parkour.steam_amount(5.0 - 1.2 - 2.0, Vector2(5.0, 1.2))
	return out


## The parkour's own floor clock: a body standing on a floor collider, ticked each physics step until it wakes.
func _floor_wake() -> float:
	var floor_body := StaticBody3D.new()
	floor_body.name = "FloorAssistProbe"
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(6.0, 0.2, 6.0)
	floor_shape.shape = slab
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.1, 0.0)
	add_child(floor_body)
	var body := CharacterBody3D.new()
	var body_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	body_shape.shape = capsule
	body_shape.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(body_shape)
	body.position = Vector3(0.0, 0.02, 0.0)
	add_child(body)
	var parkour: Node3D = Parkour.new()
	add_child(parkour)
	for i in 4:
		body.velocity = Vector3.DOWN
		body.move_and_slide()
		await get_tree().physics_frame
	var elapsed := 0.0
	var woke := -1.0
	for i in 240:
		body.velocity = Vector3.DOWN
		body.move_and_slide()
		elapsed += STEP
		if parkour.tick(body, STEP):
			woke = elapsed
			break
		await get_tree().physics_frame
	parkour.queue_free()
	body.queue_free()
	floor_body.queue_free()
	await get_tree().process_frame
	return woke
