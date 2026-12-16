extends Node3D
## A single instanced draw, locked to the city after launch. The five-point
## silhouette, flowers and comet trains are built from different trajectories.
const SPARK = preload("res://showcase/v4/prize_spark.gdshader")
const GOLD := Color("ffb13b")
const WHITE := Color("fff7be")
const CORAL := Color("ff4365")
const MINT := Color("4affd3")
const BLUE := Color("5a96ff")
const PINK := Color("ff54c4")
const PATTERNS = ["star", "bloom", "comet"]
const BURST := 1
const RISE := 2
const COMET := 3

var kind := ""
var _eye: Camera3D
var _paint := ShaderMaterial.new()
var _cloud := []
var _basis := Basis.IDENTITY
var _radius := 1.
var _age := 0.
var _end := 0.


# Share the chosen point in the real city. The second camera must never
# run its own raycast or consume a prize from the guest's collection.
func _message() -> PackedByteArray:
	var packet = PackedByteArray()
	packet.resize(10)
	packet[1] = 0x61 + PATTERNS.find(kind)
	for axis in 3:
		var cm = roundi(global_position[axis] * 100.)
		if absi(cm) > 32767:
			return PackedByteArray()
		packet.encode_s16(2 + 2 * axis, cm)
	var view = -_basis.z
	var yaw = posmod(roundi(atan2(view.x, view.z) * 64. / TAU), 64)
	var lift = clampi(roundi((asin(view.y) - .15) / .086), 0, 15)
	packet.encode_u16(8, yaw << 10 | lift << 6 | clampi(roundi(_radius * 5.), 1, 61))
	return packet


func watch(demo, event: PackedByteArray, delay: float) -> void:
	var centre = Vector3.ZERO
	for axis in 3:
		centre[axis] = event.decode_s16(5 + axis * 2) * .01
	var shape := event.decode_u16(11)
	_radius = (shape & 63) * .2
	var yaw = (shape >> 10) * TAU / 64.
	var pitch = ((shape >> 6) & 15) * .086 + .15
	var facing = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var right = facing.cross(Vector3.UP).normalized()
	var range_m = centre.distance_to(demo.player.camera.global_position)
	_age = delay + event.decode_u16(13) * .001
	if _age >= .65 or _radius < .2 or _radius > 12.21 or range_m > 104. or (
			range_m < maxf(3., _radius * 1.6)):
		queue_free()
		return
	_basis = Basis(right, right.cross(facing), -facing)
	_begin(demo, PATTERNS[event[4] - 0x61], true)
	global_position = centre
	_draw_sky()


func launch(demo, choice: String) -> void:
	_begin(demo, choice, false)


func _begin(demo, choice: String, guest: bool) -> void:
	if not get_parent():
		demo.add_child(self)
	if choice not in PATTERNS or not is_inside_tree():
		queue_free()
		return
	name = "MidwaySky_" + choice
	kind = choice
	top_level = true
	_eye = demo.get_viewport().get_camera_3d()
	# The same four notes as the town bells. Each sky pattern plays its own phrase.
	var cues = {
		"star": [[.81, 0], [1.04, 2], [1.92, 3]],
		"bloom": [[.79, 1], [1.32, 3], [2.06, 2], [2.29, 3]],
		"comet": [[1.14, 0], [1.76, 1], [2.38, 2], [2.56, 3]]
	}
	for cue in cues[kind]:
		var note := AudioStreamPlayer.new()
		note.stream = demo.bells[cue[1]].stream
		note.bus = demo.bells[cue[1]].bus
		note.volume_db = -23. if guest else -14.
		add_child(note)
		create_tween().tween_callback(note.play).set_delay(maxf(0., cue[0] - _age))
	# Ask physics for a clear patch of sky once. The view can turn freely
	# from then on. An upper storey can still hide the show from another street.
	set_process(false)
	set_physics_process(not guest)


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	if not is_instance_valid(_eye):
		queue_free()
		return
	_place()
	var demo = get_parent()
	if "stand" in demo and demo.stand.dedicated:
		demo.stand.jam.offer_sky(_message())
	_draw_sky()


func _draw_sky():
	match kind:
		"star":
			_star()
		"bloom":
			_bloom()
		"comet":
			_comets()
	_publish()
	_paint.set_shader_parameter("age", _age)
	set_process(true)


func _place() -> void:
	var forward := -_eye.global_basis.z
	var pitch := asin(clampf(forward.y, -1., 1.))
	var level := Vector3(forward.x, 0, forward.z)
	if level.length_squared() < .001:
		level = Vector3.UP.cross(_eye.global_basis.x)
	level = level.normalized()
	var wanted := clampf(pitch * .73 + .32, .17, 1.37)
	var facing := level
	var best := -INF
	var range_m := 42.
	var eye := _eye.global_position
	var space := get_world_3d().direct_space_state
	for turn in [0., .28, -.28, .53, -.53]:
		var ground := level.rotated(Vector3.UP, turn)
		for lift in [0., .20]:
			var angle := minf(wanted + lift, 1.43)
			var ray := ground * cos(angle) + Vector3.UP * sin(angle)
			var test := PhysicsRayQueryParameters3D.create(eye, eye + ray * 50.)
			var hit := space.intersect_ray(test)
			var metres := eye.distance_to(hit.position) if hit else 50.
			var score: float = metres - 20. * absf(turn) - 36. * lift
			if score > best:
				best = score
				facing = ray
				range_m = maxf(.75, metres * .83)
		if best >= 50.:
			break
	global_transform = Transform3D(Basis.IDENTITY, eye + facing * range_m)
	var right := facing.cross(Vector3.UP).normalized()
	_basis = Basis(right, right.cross(facing), -facing)
	_radius = range_m * .29


func _dot(start, delta, colour, at, life, diameter, path = BURST):
	var source = _basis * start * _radius
	var flight = _basis * delta * _radius
	var frame = Transform3D(Basis.from_scale(Vector3(diameter * _radius, life, path)), source)
	var timing = Color(flight.x, flight.y, flight.z, at)
	_cloud.append([frame, colour.srgb_to_linear(), timing])
	_end = maxf(_end, at + life)


func _publish():
	var batch := MultiMesh.new()
	batch.mesh = QuadMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = _cloud.size()
	for i in batch.instance_count:
		var dot: Array = _cloud[i]
		batch.set_instance_transform(i, dot[0])
		batch.set_instance_color(i, dot[1])
		batch.set_instance_custom_data(i, dot[2])
	batch.custom_aabb = AABB(Vector3.ONE * -2.5 * _radius, Vector3.ONE * 5. * _radius)
	_cloud.clear()
	_paint.shader = SPARK
	_paint.set_shader_parameter("fall", .48 * _radius)
	var sky := MultiMeshInstance3D.new()
	sky.multimesh = batch
	sky.material_override = _paint
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _end:
		queue_free()
		return
	_paint.set_shader_parameter("age", _age)


func _shell(where: Vector3, at: float, colour: Color):
	var tail := Vector3(-where.x * .26, -1.42, .18)
	for i in 24:
		var spin := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * float(i) * .002
		_dot(
			where + tail + spin,
			-tail,
			WHITE if i == 0 else colour,
			at - .78 + i * .012,
			.84 - i * .008,
			.131 if i == 0 else .067 - .0019 * i,
			RISE
		)


func _ray(angle: float, length_m: float, depth = 0.) -> Vector3:
	return Vector3(sin(angle) * length_m, cos(angle) * length_m, depth)


func _star():
	var core := Vector3.ZERO
	_shell(core, .81, GOLD)
	# A solid five-point outline hangs for a moment before the gold falls.
	for i in 10:
		var a := _ray(i * PI / 5., 1. if i % 2 == 0 else .43)
		var b := _ray((i + 1) * PI / 5., .43 if i % 2 == 0 else 1.)
		for j in 12:
			var direction := a.lerp(b, j / 12.)
			_dot(
				core, direction, WHITE if j == 0 else GOLD, .81, 2.32, .132 if j == 0 else .084
			)
			_dot(core, direction * .71, MINT, 1.04, 1.91, .067)
		for j in 10:
			_dot(core, a * (.20 + .071 * j), GOLD, .84 + .012 * j, 1.12, .044)
	for i in 25:
		_dot(core, _ray(i * TAU / 25., .26), CORAL, 1.25, 1.49, .092)
	for i in 5:
		var p := _ray(i * TAU / 5., .79)
		p.y -= .093
		_flower(p, 1.92 + .046 * i, .25, 10, WHITE, GOLD)


func _flower(centre, at, span, count, tint, edge):
	for i in count:
		var a = TAU * i / count
		var radial = span * (.90 + .10 * cos(a * 5.))
		var path = _ray(a, radial, .27 * span * sin(i * 2.4))
		var life = 1. + .96 * span + .24 * sin(i * 1.32)
		for j in 4:
			_dot(
				centre,
				path * (1. - .087 * j),
				edge if j == 0 else tint,
				at + .025 * j,
				life,
				.123 if j == 0 else .088 - .013 * j
			)


func _bloom():
	for i in 3:
		var site := Vector3((i - 1) * .57, .21 if i == 1 else -.27, 0.)
		var time: float = [.79, 1.32, 2.06][i]
		var tint: Color = [CORAL, PINK, BLUE][i]
		var edge: Color = [GOLD, WHITE, MINT][i]
		var spread := .91 if i == 1 else .53
		_shell(site, time, edge)
		_flower(site, time, spread, 35 if i == 1 else 20, tint, edge)
		_flower(site, time + .23, spread * .52, 15, edge, tint)
		for k in 22:
			var ray := _ray(k * TAU / 22., spread * .76)
			_dot(site, ray, tint, time + .07, 2.1, .086)


func _comets():
	# The three trains cross at different heights. Each sheds a contrasting
	# chain of little flowers as the next one rises.
	for i in 3:
		var tint: Color = [MINT, PINK, GOLD][i]
		var sign_x := -1. if i == 1 else 1.
		var start := Vector3(-sign_x * 1.16, -.94 + i * .27, .09 * i)
		var finish := Vector3(sign_x * (.8 - .24 * i), -.3 + i * .32, -.19 * i)
		var path := finish - start
		for j in 40:
			var jitter := Vector3(0, sin(j * 2.7), cos(j * 2.7)) * (.0022 * j)
			_dot(
				start + jitter,
				path,
				WHITE if j < 4 else tint,
				i * .62 + j * .013,
				1.18,
				.165 if j < 3 else .132 - j * .0025,
				COMET
			)
		_flower(finish, 1.14 + .62 * i, .36 + i * .14, 19, tint, WHITE)
		for j in 4:
			var t := .22 + j * .15
			var above := Vector3.UP * sin(PI * t) * .6
			_flower(start + path * t + above, i * .62 + t * 1.18, .10, 6, GOLD, tint)
