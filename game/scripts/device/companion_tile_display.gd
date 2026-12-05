extends Node3D
## Physical two-colour squares on vertical spindles, each held in one of five
## magnetic detents. The in-between detents turn the light face partly away, so
## the existing lights and the real tile geometry show less of it: grey without
## a shader. Two native mesh batches; no viewport, glow, texture animation,
## resting solver or per-pixel Node3D hierarchy. Tiles at rest cost nothing.
const WIDTH := 32
const HEIGHT := 12
const DATA := "res://data/device/service_companion_v2.json"
## Row glyphs by level: "." dark and "#" light stay as before.
const GLYPHS := ".-+*#"
const FULL := 4
## Detent per level, radians turned from the light face. Levels 1-3 leave about
## a quarter, half and three quarters of the light face's width facing the
## viewer (cos 75, 60, 45 degrees), on the spindle's 15-degree detent grid.
const DETENTS: Array[float] = [PI, 1.3089969389957472, 1.0471975511965976, 0.7853981633974483, 0.0]
## Spindle spring: underdamped, so a flip overshoots, flutters once and is
## taken by the detent magnet once its swing falls inside CAPTURE.
const SPRING_RATE := 40.0
const SPRING_DAMPING := .5
const CAPTURE := .05
## Changed tiles start as a sweep, this many seconds apart per column.
const COLUMN_STAGGER := .004
const CLICK_VOICES := 3
var failures: Array[String] = []
var dark: MultiMeshInstance3D
var light: MultiMeshInstance3D
var target := PackedByteArray()
var angles := PackedFloat32Array()
var _homes: Array[Vector3] = []
var _waiting: Array[int] = []
var _active: Array[int] = []
var _enqueued: Dictionary = {}
var _release := PackedFloat64Array()
var _offset := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _age := PackedFloat32Array()
var _now := 0.0
var _credit := 0.0
var _last_expression := ""
var _last_mouth := -1
var _last_blink:=false
var _last_gaze:=0
var transform_writes := 0
var peak_overshoot := 0.0
var clicks_played := 0
var illustration_active := false
var _clicks: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _change_size := 0
var _random := RandomNumberGenerator.new()

func build(model: Node3D) -> bool:
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var data: Dictionary = document.flip_display
	if int(data.columns) != WIDTH or int(data.rows) != HEIGHT:
		failures.append("Flip display resolution differs from native source")
		return false
	var center: Array = data.center
	var pitch := float(data.pitch)
	if pitch <= 0.0: return false
	var source_dark := model.find_child(str(data.dark_mesh), true, false) as MeshInstance3D
	var source_light := model.find_child(str(data.light_mesh), true, false) as MeshInstance3D
	if source_dark == null or source_light == null: return false
	dark = _batch(source_dark)
	light = _batch(source_light)
	source_dark.hide()
	source_light.hide()
	target.resize(WIDTH * HEIGHT)
	angles.resize(WIDTH * HEIGHT)
	angles.fill(PI)
	_release.resize(WIDTH * HEIGHT)
	_offset.resize(WIDTH * HEIGHT)
	_speed.resize(WIDTH * HEIGHT)
	_age.resize(WIDTH * HEIGHT)
	for row in HEIGHT:
		for column in WIDTH:
			var point := Vector3(float(center[0]) + (column - (WIDTH - 1) * .5) * pitch,
				float(center[1]) + ((HEIGHT - 1) * .5 - row) * pitch, float(center[2]))
			_homes.append(to_local(model.to_global(point)))
			_pose(row * WIDTH + column)
	_random.seed = 4180
	for voice in CLICK_VOICES:
		var click := AudioStreamPlayer3D.new()
		click.stream = PropAudio.get_stream("tick")
		click.volume_db = -37.0
		click.max_distance = 2.0
		click.bus = "State"
		add_child(click)
		_clicks.append(click)
	set_process(false)
	return true

func _batch(source: MeshInstance3D) -> MultiMeshInstance3D:
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = MultiMesh.new()
	draw.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	draw.multimesh.mesh = source.mesh
	draw.multimesh.instance_count = WIDTH * HEIGHT
	draw.material_override = source.get_active_material(0)
	draw.layers = source.layers
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)
	return draw

## Two-colour image, 0 dark and 1 light, as before.
func set_pixels(pixels: PackedByteArray, instant := false, sweep := "left") -> bool:
	if pixels.size() != WIDTH * HEIGHT: return false
	for value in pixels:
		if value > 1: return false
	var levels := PackedByteArray()
	levels.resize(pixels.size())
	for index in pixels.size(): levels[index] = FULL if pixels[index] != 0 else 0
	return _show(levels, instant, sweep)

## Held image with in-between detents, 0 dark to 4 light.
func set_levels(levels: PackedByteArray, instant := false, sweep := "left") -> bool:
	if levels.size() != WIDTH * HEIGHT: return false
	for value in levels:
		if value > FULL: return false
	return _show(levels, instant, sweep)

func _show(levels: PackedByteArray, instant: bool, sweep: String) -> bool:
	if sweep not in ["left", "centre"]: return false
	_last_expression = ""
	illustration_active = true
	var was_still := settled()
	if was_still: _now = 0.0
	var changed: Array[int] = []
	for index in levels.size():
		if levels[index] == target[index] and not instant: continue
		target[index] = levels[index]
		if instant:
			angles[index] = DETENTS[levels[index]]
			_pose(index)
		elif _enqueued.has(index):
			if _active.has(index): _retarget(index)
		else:
			changed.append(index)
	if instant:
		_waiting.clear()
		_active.clear()
		_enqueued.clear()
	elif not changed.is_empty():
		# A sweep, not index order: by column from the left, or out from the centre.
		var rank := func(index: int) -> int:
			var column := index % WIDTH
			return column if sweep == "left" else floori(absf(column - (WIDTH - 1) * .5))
		changed.sort_custom(func(a: int, b: int) -> bool:
			return rank.call(a) < rank.call(b) or (rank.call(a) == rank.call(b) and a < b))
		var first: int = rank.call(changed[0])
		for index in changed:
			_release[index] = _now + (rank.call(index) - first) * COLUMN_STAGGER
			_waiting.append(index)
			_enqueued[index] = true
		_change_size = changed.size() if was_still else _change_size + changed.size()
	set_process(not _waiting.is_empty() or not _active.is_empty())
	return true

func set_expression(expression: String, openness := 0.0, instant := false, blink:=false,gaze:=0) -> void:
	var mouth := clampi(int(round(openness * 4.0)), 0, 4)
	gaze=clampi(gaze,-1,1)
	if expression == _last_expression and mouth == _last_mouth and blink==_last_blink and gaze==_last_gaze and not instant: return
	var pixels := expression_pixels(expression, mouth / 4.0,blink,gaze)
	set_pixels(pixels, instant)
	illustration_active = false
	_last_expression = expression
	_last_mouth = mouth
	_last_blink=blink;_last_gaze=gaze

static func expression_pixels(expression: String, openness := 0.0,blink:=false,gaze:=0) -> PackedByteArray:
	var pixels := PackedByteArray()
	pixels.resize(WIDTH * HEIGHT)
	for row in HEIGHT:
		for column in WIDTH:
			# Enlarge the authored expression inside its existing brass bezel.
			# Pixel centres stay symmetric, including the one-tile gaze shift.
			var face_x := roundi(15.5 + (column - 15.5) / 1.46)
			var face_y := roundi(6.0 + (row - 6.0) / 1.22)
			var eye_column:=face_x-clampi(gaze,-1,1)
			var eye := eye_column in [10, 11, 20, 21] and face_y in [3, 4]
			var mouth := false
			if expression == "sleeping":
				eye = face_y == 4 and (face_x in [9, 10, 11, 20, 21, 22])
				mouth = face_y == 9 and face_x in [14, 15, 16, 17]
			elif expression == "speaking" and openness > .2:
				var ellipse := pow((face_x - 15.5) / 5.5, 2.0) + pow((face_y - 8.5) / (1.0 + openness), 2.0)
				mouth = ellipse >= .45 and ellipse <= 1.3
			elif expression == "sympathetic":
				eye = (face_y == 4 and eye_column in [9,10,11,20,21,22]) or (face_y in [5,6] and eye_column in [9,22])
				mouth = (face_y == 8 and face_x in [14,15,16,17]) or (face_y == 9 and face_x in [12,13,18,19])
			elif expression == "grinning":
				eye = (face_y == 3 and eye_column in [10,11,20,21]) or (face_y == 4 and eye_column in [9,12,19,22])
				mouth = (face_y in [7,10] and face_x >= 11 and face_x <= 20) or (face_y in [8,9] and face_x in [10,21])
			elif expression == "conspiratorial":
				eye = (face_y in [3,5] and ((eye_column>=8 and eye_column<=12) or (eye_column>=19 and eye_column<=23))) or (face_y==4 and eye_column in [8,11,12,19,22,23])
				mouth = face_y == 9 and face_x >= 14 and face_x <= 19
			elif expression == "thoughtful":
				eye = (face_y==3 and eye_column in [9,10,11,20,21,22]) or (face_y==4 and eye_column in [9,20])
				mouth = (face_y==8 and face_x in [14,15,16,17]) or (face_y==9 and face_x in [13,18]) or (face_y==10 and face_x in [22,23,24])
			elif expression == "worried":
				mouth = (face_y == 8 and face_x >= 12 and face_x <= 19) or (face_y == 9 and face_x in [10, 11, 20, 21]) or (face_y == 10 and face_x in [9, 22])
			elif expression in ["listening", "speaking"]:
				mouth = face_y == 8 and face_x >= 12 and face_x <= 19
			else:
				mouth = (face_y == 8 and face_x in [9, 22]) or (face_y == 9 and face_x in [10, 11, 20, 21]) or (face_y == 10 and face_x >= 12 and face_x <= 19)
			if blink:eye=face_y==4 and eye_column in [9,10,11,20,21,22]
			if openness>.2 and expression in ["sympathetic","grinning","conspiratorial","thoughtful"]:
				var ellipse:=pow((face_x-15.5)/4.5,2.0)+pow((face_y-8.5)/(1.0+openness),2.0)
				mouth=ellipse>=.5 and ellipse<=1.25
			pixels[row * WIDTH + column] = 1 if eye or mouth else 0
	return pixels

## Rows of GLYPHS to levels; empty when any row or glyph is malformed.
static func parse_rows(rows: Array) -> PackedByteArray:
	var levels := PackedByteArray()
	if rows.size() != HEIGHT: return PackedByteArray()
	for row: Variant in rows:
		if row is not String or row.length() != WIDTH: return PackedByteArray()
		for glyph: String in row:
			var level := GLYPHS.find(glyph)
			if level < 0: return PackedByteArray()
			levels.append(level)
	return levels

func show_illustration(rows: Array[String], instant := false) -> bool:
	var levels := parse_rows(rows)
	return not levels.is_empty() and set_levels(levels, instant)

func _process(delta: float) -> void:
	delta = maxf(0.0, delta)
	_now += delta
	_credit = minf(24.0, _credit + delta * 240.0)
	var start_count := mini(maxi(0, 32 - _active.size()), mini(16, mini(int(_credit), _waiting.size())))
	var started := 0
	while started < start_count and _release[_waiting[0]] <= _now + .000001:
		var index: int = _waiting.pop_front()
		_offset[index] = angles[index] - DETENTS[target[index]]
		_speed[index] = 0.0
		_age[index] = 0.0
		_active.append(index)
		_credit -= 1.0
		started += 1
	var captured := 0
	for slot in range(_active.size() - 1, -1, -1):
		var index := _active[slot]
		_age[index] += delta
		var swing := _swing(index, _age[index])
		var wanted: float = DETENTS[target[index]]
		if swing.y <= CAPTURE:
			# The detent magnet takes the tile; it now rests and costs nothing.
			angles[index] = wanted
			_active.remove_at(slot)
			_enqueued.erase(index)
			captured += 1
		else:
			angles[index] = wanted + swing.x
			if signf(swing.x) == -signf(_offset[index]): peak_overshoot = maxf(peak_overshoot, absf(swing.x))
		_pose(index)
	_click(started, captured)
	set_process(not _waiting.is_empty() or not _active.is_empty())

## Closed-form damped spring from the tile's last start: x = offset from its
## detent, y = remaining swing envelope. Frame-rate independent.
func _swing(index: int, time: float) -> Vector2:
	var decay := SPRING_DAMPING * SPRING_RATE
	var ring := SPRING_RATE * sqrt(1.0 - SPRING_DAMPING * SPRING_DAMPING)
	var a := _offset[index]
	var b := (_speed[index] + decay * a) / ring
	var fade := exp(-decay * time)
	return Vector2(fade * (a * cos(ring * time) + b * sin(ring * time)), fade * sqrt(a * a + b * b))

## A moving tile given a new detent keeps its angle and speed.
func _retarget(index: int) -> void:
	var decay := SPRING_DAMPING * SPRING_RATE
	var ring := SPRING_RATE * sqrt(1.0 - SPRING_DAMPING * SPRING_DAMPING)
	var time := _age[index]
	var a := _offset[index]
	var b := (_speed[index] + decay * a) / ring
	var fade := exp(-decay * time)
	var speed := fade * ((b * ring - decay * a) * cos(ring * time) - (decay * b + a * ring) * sin(ring * time))
	_offset[index] = angles[index] - DETENTS[target[index]]
	_speed[index] = speed
	_age[index] = 0.0

## Clicks scale with how much moves: a lone tile gives one quiet tick; a big
## change starts a voice most frames and lets the detents chatter as they catch.
func _click(started: int, captured: int) -> void:
	if _clicks.is_empty(): return
	var catches := captured if _change_size >= 8 else 0
	if started + catches == 0: return
	if started == 0 and _random.randf() < .45: return
	var voice := _clicks[_next_voice]
	_next_voice = (_next_voice + 1) % _clicks.size()
	var crowd := clampf(log(float(started + catches)) / log(2.0) / 4.0, 0.0, 1.0)
	voice.volume_db = -37.0 + 5.0 * crowd - (3.0 if started == 0 else 0.0)
	voice.pitch_scale = 1.0 if _change_size <= 1 else _random.randf_range(.88, 1.2)
	voice.play(_random.randf_range(0.0, .004) if _change_size >= 8 else 0.0)
	clicks_played += 1

func settled() -> bool:
	return _waiting.is_empty() and _active.is_empty()

func _pose(index: int) -> void:
	var pose := Transform3D(Basis(Vector3.UP, angles[index]), _homes[index])
	dark.multimesh.set_instance_transform(index, pose)
	light.multimesh.set_instance_transform(index, pose)
	transform_writes += 2
