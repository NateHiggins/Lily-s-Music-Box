extends Node
## Showcase-only controller. All authored positions are relative to the Harukiya
## source frame, which follows the registered front-door threshold.
signal bar_entered

const Hose := preload("res://scripts/player/first_person_hose_arm.gd")
const RubberStreet := preload("res://showcase/rubber_street.gd")
const FRONTAGE := Rect2(-11.5, 13.0, 24.0, 15.32)
const STAIR := Rect2(4.52, 28.32, 1.15, 6.55)
const FALL_SECONDS := 1.56
const REBOUND_SECONDS := 2.42
enum Phase { IDLE, FALL, REBOUND, WALK, ENTERED }

var phase := Phase.IDLE
var player: PlayerController
var bar: Node3D
var door: DoorProp
var origin: Vector3
var landing: Vector3
var fall_pitch: float
var fall_yaw: float
var elapsed := 0.0
var patch: MeshInstance3D
var hands: Array[Node3D] = []
var hand_mount: Node3D
var hud: CanvasLayer
var hint: Label
var zoom := false

func start(world: OrisonV2RuntimeRoot, body: PlayerController) -> void:
	player = body
	bar = world.bar_region
	door = world.bar_region.doors["F01_BAR_RED_DOOR"]
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.camera.make_current()
	origin = player.global_position
	var local_x := clampf(bar.to_local(origin).x, 0.8, 6.8)
	landing = bar.to_global(Vector3(local_x, -0.09, 19.35))
	fall_yaw = player.rotation.y
	fall_pitch = player.camera.rotation.x
	process_physics_priority = 20
	_make_hud()
	_build_hands()
	patch = RubberStreet.new()
	add_child(patch)
	patch.global_position = landing
	_light_street()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	phase = Phase.FALL
	hint.text = "THE ORISON   /   STREET LEVEL"

func _physics_process(delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.ENTERED or not is_instance_valid(player):
		return
	elapsed += delta
	if phase == Phase.FALL:
		var t := minf(elapsed / FALL_SECONDS, 1.0)
		var point := origin.lerp(landing, smoothstep(0.0, 0.9, t))
		point.y = lerpf(origin.y, landing.y + 0.86, t * t) + 1.15 * sin(PI * t)
		player.global_position = point
		player.rotation.y = lerp_angle(fall_yaw, bar.global_rotation.y + PI, smoothstep(0.0, 0.72, t))
		player.camera.rotation.x = lerpf(fall_pitch, -1.02, smoothstep(0.0, 0.70, t))
		var swell := smoothstep(0.40, 0.97, t)
		patch.set_blend_shape_value(0, swell)
		_pose_hands(t, 0.0, 1.0)
		if t >= 1.0:
			phase = Phase.REBOUND
			elapsed = 0.0
	elif phase == Phase.REBOUND:
		_bounce(delta)
	else:
		_walk(delta)

func _bounce(_delta: float) -> void:
	# The surface catches, dishes, then rebounds with the player. The raised
	# lip keeps the trough visible above the native road's collision datum.
	var catch := minf(elapsed / 0.19, 1.0)
	var lift := 0.86 * (1.0 - sin(catch * PI * 0.5))
	var rim := sin(catch * PI * 0.5)
	var oscillation := 0.0
	if elapsed >= 0.19:
		var t := elapsed - 0.19
		var decay := exp(-2.05 * t)
		oscillation = sin(7.5 * t)
		lift = absf(oscillation) * 2.80 * decay
		rim = pow(maxf(cos(7.5 * t), 0.0), 3.0) * decay
	patch.set_blend_shape_value(0, minf(lift / 0.86, 1.0) * exp(-1.5 * elapsed))
	patch.set_blend_shape_value(1, rim)
	player.global_position = landing + Vector3.UP * (0.045 + lift)
	player.camera.rotation.x = lerpf(-1.02, -0.03, smoothstep(0.40, 1.9, elapsed)) - rim * 0.15
	player.camera.rotation.z = oscillation * 0.065 * exp(-1.65 * elapsed)
	_pose_hands(1.0, oscillation, 1.0 - smoothstep(1.3, REBOUND_SECONDS, elapsed))
	if elapsed < REBOUND_SECONDS:
		return
	player.camera.rotation.z = 0.0
	player.global_position = landing + Vector3.UP * 0.18
	player.reset_physics_interpolation()
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	hand_mount.queue_free()
	patch.set_blend_shape_value(0, 0.0)
	patch.set_blend_shape_value(1, 0.0)
	phase = Phase.WALK
	hint.text = "HARUKIYA   /   Cross to the neon stair"

func _walk(delta: float) -> void:
	var local := bar.to_local(player.global_position)
	var before := local
	if local.z > STAIR.position.y and local.x >= STAIR.position.x - 0.10 and local.x <= STAIR.end.x + 0.10:
		local.x = clampf(local.x, STAIR.position.x, STAIR.end.x)
		local.z = minf(local.z, STAIR.end.y)
	else:
		local.x = clampf(local.x, FRONTAGE.position.x, FRONTAGE.end.x)
		local.z = clampf(local.z, FRONTAGE.position.y, FRONTAGE.end.y)
	if local.y < -3.55:
		local = Vector3(5.1, 0.15, 27.9)
	if local != before:
		player.global_position = bar.to_global(local)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look_rate(Input.get_vector("look_left","look_right","look_up","look_down"), delta)
	player.camera.fov = lerpf(player.camera.fov, 35.0 if zoom else 76.0, 1.0 - exp(-12.0 * delta))
	var near := _near_leaf()
	if near:
		hint.text = "HARUKIYA   /   E or click to enter the red door"
		var forward := -player.global_basis.z
		var toward := door.global_position - player.global_position
		if Input.is_action_pressed("move_forward") and toward.length() < 1.20 and forward.dot(toward.normalized()) > 0.25:
			_enter()
	elif local.z >= 27.8:
		hint.text = "HARUKIYA   /   Down the neon stair. Turn left at the red door."
	else:
		hint.text = "HARUKIYA   /   Cross to the neon stair     •     WASD move     •     Hold right mouse to look closer"
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		hint.text = "Click to resume   /   Esc releases the mouse"

func _input(event: InputEvent) -> void:
	if phase != Phase.WALK:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look(event.screen_relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			zoom = false
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_E and _near_leaf():
			_enter()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			zoom = event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif _near_leaf():
				_enter()
		get_viewport().set_input_as_handled()

func _near_leaf() -> bool:
	return player.global_position.distance_to(door.global_position) < 1.55 and bar.to_local(player.global_position).y < -1.9

func _enter() -> void:
	if phase != Phase.WALK:
		return
	phase = Phase.ENTERED
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.camera.fov = 68.0
	door.request_passage(player)
	hud.hide()
	bar_entered.emit()

func _light_street() -> void:
	# Local practical spill, confined to the carriageway and stair. The sky,
	# weather owner, exposure and the distant city all keep their chosen look.
	_light_pool("MarqueeSpill", landing + Vector3(-4.0, 2.25, 1.8),
			landing + Vector3(0.15, 0.0, 0.0), Color(0.28, 0.90, 1.0), 10.0, 13.5, 56.0)
	_light_pool("StreetLampRake", landing + Vector3(3.4, 3.7, -2.4),
			landing + Vector3(-0.20, 0.0, 0.4), Color(1.0, 0.61, 0.30), 7.5, 12.0, 50.0)
	_light_pool("HarukiyaStairSpill", bar.to_global(Vector3(5.8, 3.6, 31.9)),
			bar.to_global(Vector3(5.1, -0.4, 27.4)), Color(1.0, 0.43, 0.27), 8.0, 14.0, 57.0)

func _light_pool(id: String, at: Vector3, target: Vector3, tint: Color, energy: float, reach: float, angle: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.name = id
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.spot_attenuation = 0.65
	lamp.spot_angle_attenuation = 0.9
	lamp.spot_angle = angle
	lamp.spot_range = reach
	lamp.shadow_enabled = false
	add_child(lamp)
	lamp.global_position = at
	lamp.look_at(target, Vector3.UP)

func _make_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 60
	add_child(hud)
	var margin := MarginContainer.new()
	hud.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_left = 16
	margin.offset_right = -16
	margin.offset_top = -60
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_constant_override("outline_size", 5)
	margin.add_child(hint)

func _build_hands() -> void:
	hand_mount = Node3D.new()
	player.camera.add_child(hand_mount)
	for side: int in [-1, 1]:
		var shoulder := Node3D.new()
		hand_mount.add_child(shoulder)
		var arm := Hose.new()
		shoulder.add_child(arm)
		if arm.bind(player):
			arm.set_process(false)
			arm.visible = true
			shoulder.scale.x = -float(side)
			hands.append(arm)

func _pose_hands(fall: float, spring: float, weight: float) -> void:
	for i in hands.size():
		var arm = hands[i]
		var side := -1.0 if i == 0 else 1.0
		var beat := fall * 7.0 + elapsed * 2.5 + float(i) * 0.65
		var wrist := Vector3(side * (0.27 + 0.085 * cos(beat)), -0.10 + 0.12 * sin(beat) + spring * 0.16, -0.53 - 0.14 * fall)
		arm._target = player.camera.to_global(wrist)
		arm.reach = smoothstep(0.0, 0.35, fall) * weight
		arm.curl = 0.15 + 0.3 * (1.0 - spring)
		arm.clock += get_physics_process_delta_time()
		arm._drawing_seconds = maxf(get_physics_process_delta_time(), 0.001)
		arm._pose()

func _exit_tree() -> void:
	if is_instance_valid(hand_mount) and not hand_mount.is_queued_for_deletion():
		hand_mount.queue_free()
