extends Node3D
## Flip-tile face: held in-between detents, spring motion, sweep order, clicks
## that scale with the change, and the grey reaction strips. Drives the real
## display on the native companion; headless, no rendering judgement.
const Mechanism := preload("res://scripts/device/companion_mechanism.gd")
const Tiles := preload("res://scripts/device/companion_tile_display.gd")
const NEW_CLIPS := ["happy_arch", "heart_eyes", "suspicious_squint", "radial_shock", "spiral_dizzy", "drowsy_drift", "polite_sweat"]
var checks: Array[Dictionary] = []
var failures: Array[String] = []
var face: Node3D
var _done := false

func check(ok: bool, label: String) -> void:
	checks.append({"name":label, "passed":ok})
	if not ok: failures.append(label); push_error(label)

func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func():
		if not _done: check(false, "flip face test deadline"); _finish())
	_run.call_deferred()

func _zeros() -> PackedByteArray:
	var levels := PackedByteArray()
	levels.resize(Tiles.WIDTH * Tiles.HEIGHT)
	return levels

func _at(index: int, angle: float) -> bool:
	return absf(face.angles[index] - angle) < .000001

## Steps the display by hand until it rests; returns the seconds it took.
func _settle(rate: float, limit := 6.0) -> float:
	var time := 0.0
	while not face.settled() and time < limit:
		face._process(1.0 / rate)
		time += 1.0 / rate
	return time

func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	var rig: Node3D = Mechanism.new()
	add_child(rig)
	check(rig.build(), "native companion binds its flip display")
	if not failures.is_empty(): _finish(); return
	rig.set_process(false)
	face = rig.display
	face.set_process(false)
	var size: int = Tiles.WIDTH * Tiles.HEIGHT

	# Two-colour images are unchanged: bits become the end detents and rest on them.
	for expression: String in ["content", "speaking", "sleeping", "sympathetic", "grinning", "conspiratorial", "thoughtful", "worried", "listening"]:
		var bits: PackedByteArray = Tiles.expression_pixels(expression, .5)
		face.set_expression(expression, .5, true)
		var exact := true
		for index in size:
			if face.target[index] != (4 if bits[index] else 0) or not _at(index, 0.0 if bits[index] else PI): exact = false; break
		check(exact, "two-colour expression rests exactly on the old stops: " + expression)
	check(not face.set_pixels(PackedByteArray([1, 0])) and not face.set_levels(PackedByteArray([2])), "malformed images are refused")
	var wrong := PackedByteArray(); wrong.resize(size); wrong[7] = 5
	var before: PackedByteArray = face.target.duplicate()
	check(not face.set_levels(wrong) and face.target == before, "a level beyond the light detent is refused atomically")
	check(not face.set_levels(before, false, "diagonal") and face.target == before, "an unknown sweep is refused")
	var blank_rows: Array[String] = []
	for row in Tiles.HEIGHT: blank_rows.append(".".repeat(Tiles.WIDTH))
	check(Tiles.parse_rows(blank_rows).size() == size, "detent glyph rows parse")
	blank_rows[3] = "x" + ".".repeat(Tiles.WIDTH - 1)
	check(Tiles.parse_rows(blank_rows).is_empty(), "an unknown glyph refuses the whole image")

	# Held levels: every detent is reached exactly at every frame rate.
	var ramp := PackedByteArray(); ramp.resize(size)
	for index in size: ramp[index] = (index % Tiles.WIDTH + index / Tiles.WIDTH) % 5
	for rate in [30.0, 60.0, 144.0]:
		face.set_levels(_zeros(), true)
		face.set_levels(ramp)
		var peak_active := 0
		var peak_writes := 0
		var time := 0.0
		while not face.settled() and time < 6.0:
			var writes: int = face.transform_writes
			face._process(1.0 / rate)
			time += 1.0 / rate
			peak_active = maxi(peak_active, face._active.size())
			peak_writes = maxi(peak_writes, face.transform_writes - writes)
		check(face.settled(), "level ramp settles at %d Hz" % rate)
		var held := true
		for index in size:
			if not _at(index, Tiles.DETENTS[ramp[index]]): held = false; break
		check(held, "every tile rests exactly on its level's detent at %d Hz" % rate)
		check(peak_active <= 32 and peak_writes <= 64, "work budget unchanged while moving at %d Hz (%d active, %d writes)" % [rate, peak_active, peak_writes])
	var at_rest: int = face.transform_writes
	for tick in 60: face._process(1.0 / 60.0)
	check(face.transform_writes == at_rest and face.settled(), "held levels need no resting writes or solver")

	# Spring: one flip overshoots its detent, flutters back and is captured.
	var lone := PackedByteArray(); lone.resize(size)
	face.set_levels(lone, true)
	face.peak_overshoot = 0.0
	var clicks: int = face.clicks_played
	lone[5 * Tiles.WIDTH + 15] = 4
	face.set_levels(lone)
	var index := 5 * Tiles.WIDTH + 15
	var crossings := 0
	var side := signf(face.angles[index])
	var time := 0.0
	while not face.settled() and time < 2.0:
		face._process(1.0 / 144.0)
		time += 1.0 / 144.0
		var now := signf(face.angles[index])
		if now != 0.0 and now != side: crossings += 1; side = now
	check(face.settled() and _at(index, 0.0), "a single flip is captured exactly on its detent")
	check(rad_to_deg(face.peak_overshoot) > 12.0 and rad_to_deg(face.peak_overshoot) < 45.0, "the flip overshoots its detent by %.1f degrees" % rad_to_deg(face.peak_overshoot))
	check(crossings >= 1, "the tile swings through its detent before it settles (%d crossings)" % crossings)
	check(time < .35, "a single flip settles in %.0f ms" % (time * 1000.0))
	check(face.clicks_played - clicks == 1, "one tile gives one quiet tick (%d)" % (face.clicks_played - clicks))
	var single_settle := {}
	for rate in [30.0, 60.0, 144.0]:
		lone[index] = 0; face.set_levels(lone, true)
		lone[index] = 4; face.set_levels(lone)
		single_settle[rate] = _settle(rate)
	check(absf(single_settle[30.0] - single_settle[144.0]) <= 1.0 / 30.0 + .001, "spring timing does not depend on frame rate")

	# A tile given a new detent mid-swing keeps going and lands on the new one.
	lone[index] = 0; face.set_levels(lone, true)
	lone[index] = 4; face.set_levels(lone)
	for tick in 4: face._process(1.0 / 60.0)
	lone[index] = 2; face.set_levels(lone)
	_settle(60.0)
	check(_at(index, Tiles.DETENTS[2]), "retargeted tile lands on its new detent")

	# Sweep order: left to right by column, or outward from the centre.
	var full := PackedByteArray(); full.resize(size); full.fill(4)
	for sweep: String in ["left", "centre"]:
		face.set_levels(_zeros(), true)
		var clicks_before: int = face.clicks_played
		face.set_levels(full, false, sweep)
		var waiting: Array = face._waiting.duplicate()
		var order: Array[int] = []
		var start_time: Dictionary = {}
		var clock := 0.0
		while not face.settled() and clock < 8.0:
			var pending: Dictionary = {}
			for item: int in face._waiting: pending[item] = true
			face._process(1.0 / 60.0)
			clock += 1.0 / 60.0
			for item: int in waiting:
				if pending.has(item) and not face._waiting.has(item): order.append(item); start_time[item] = clock
		var ranks: Array[float] = []
		for item in order: ranks.append(float(item % Tiles.WIDTH) if sweep == "left" else floorf(absf(item % Tiles.WIDTH - 15.5)))
		var monotonic := true
		for k in range(1, ranks.size()):
			if ranks[k] < ranks[k - 1]: monotonic = false; break
		check(order.size() == size and monotonic, "a full change starts as a %s sweep" % sweep)
		check(face.clicks_played - clicks_before >= 12, "a full-face change chatters (%d clicks)" % (face.clicks_played - clicks_before))
	# The stagger itself: each column may start 4 ms after the one before it.
	var bar := _zeros()
	face.set_levels(bar, true)
	for column in Tiles.WIDTH: bar[5 * Tiles.WIDTH + column] = 4
	face.set_levels(bar)
	var spaced := true
	for column in Tiles.WIDTH:
		if absf(face._release[5 * Tiles.WIDTH + column] - face._release[5 * Tiles.WIDTH] - column * Tiles.COLUMN_STAGGER) > .000001: spaced = false
	check(spaced, "columns are released 4 ms apart")
	_settle(60.0)
	face.set_levels(_zeros(), true)
	bar = _zeros()
	for column in [20, 21]: bar[5 * Tiles.WIDTH + column] = 4
	face.set_levels(bar)
	check(absf(face._release[5 * Tiles.WIDTH + 20] - face._release[5 * Tiles.WIDTH + 21] + Tiles.COLUMN_STAGGER) < .000001 and face._release[5 * Tiles.WIDTH + 20] == face._now,
		"a small change starts at once from its own first column")
	_settle(60.0)

	# Reaction strips: the seven grey strips load beside the seven old ones.
	var player: Node = rig.reaction_player
	check(player.clips.size() == 14, "fourteen reaction strips load")
	for id: String in NEW_CLIPS:
		var grey := false
		for frame: Dictionary in player.clips.get(id, {"frames":[]}).frames:
			for level in frame.pixels: grey = grey or (level > 0 and level < 4)
		check(player.clips.has(id) and grey, "grey strip loads with in-between detents: " + id)
	for id: String in ["happy_arch", "heart_eyes", "radial_shock"]:
		check(player.clips.get(id, {}).get("sweep") == "centre", "bloom strip sweeps from the centre: " + id)
	# Clips hold only after the tiles settle.
	face.set_expression("content", 0.0, true)
	rig._reaction_clock = 1000.0
	check(player.request("radial_shock"), "shock strip starts")
	player.set_process(false)
	for tick in 3:
		face._process(1.0 / 60.0)
		player._process(1.0)
	check(not face.settled() and player.frame == 0, "a strip does not advance while its tiles still move")
	_settle(60.0)
	check(face.target == player.clips.radial_shock.frames[0].pixels, "the first frame's held image is the authored one")
	player._process(.001)
	check(player.frame == 0, "the strip then holds the settled frame for its authored time")
	player._process(1.0)
	check(player.frame == 1, "and moves on after the hold")
	player.cancel(false)
	_finish()

func _finish() -> void:
	if _done: return
	_done = true
	var out := OS.get_environment("SHOT_DIR")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		FileAccess.open(out.path_join("flip_face_test.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT", "scope":"Display and reaction-player logic driven by hand-stepped ticks", "checks":checks, "failures":failures}, "\t"))
	print("COMPANION FLIP FACE: ", checks.size(), " checks; ", failures.size(), " failures")
	for failure in failures: print("FAIL: ", failure)
	get_tree().quit(0 if failures.is_empty() else 1)
