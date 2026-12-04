class_name ServiceSetCarrier
extends Node3D
## First-person carrier for the no-screen Vantry service set.  The instrument
## renders in an isolated held-object pass, while its lamp publishes a camera-
## space transform to the real-world light owned by PlayerController.
## The carried emitter sits beside/below the eye; the player fits its final
## pose against nearby scene geometry and the viewed working distance.

const CARRY_POS := Vector3(0.145, -0.055, -0.330)
const CARRY_ROT := Vector3(-3.0, -4.0, 2.0)
const CARRIED_LIGHT_ORIGIN := preload("res://scripts/lamp/carried_lamp_pose.gd").ORIGIN
var reading := false
var reading_distance := .305
const READING_NEAR := .260
const READING_FAR := .390
var _read_blend := 0.0
const REF_ASPECT := 16.0 / 9.0

var device: ServiceSetProp
var beam_xform := Transform3D()
var beam_aim := Vector2.ZERO
var beam_valid := false

var _player: PlayerController
var _pass_view: SubViewport
var _pass_cam: Camera3D
var _pass_src: Camera3D
var _presentation_layer: CanvasLayer
var _capture_hidden := false
var _message_line: Label
var _device_rect: TextureRect
var _life := 0.0
var _bob := 0.0
var _sway := Vector2.ZERO
var _proof_pose := 0
var _sleep_onset := 0.0
var _service_round: Node
var _pass_reading := false
var _hand: RefCounted
## The set's own wireless knobs (service_set_wireless.gd), where the
## presentation seats them; the companion does. Null on the plain set.
var wireless = null
var profile_callbacks := false
var callback_records: Array[Dictionary] = []
var setup_records: Array[Dictionary] = []


func setup(player: PlayerController, camera: Camera3D,
		work_orders: WorkOrders) -> void:
	_player = player
	camera.add_child(self)
	device = ServiceSetProp.new()
	device.name = "VantryServiceSet"
	device.bind_work_orders(work_orders)
	var asset_started := Time.get_ticks_usec()
	_build_overlay_pass(camera)
	setup_records.append({"stage":"asset_and_presentation_bind", "start_usec":asset_started, "end_usec":Time.get_ticks_usec()})
	var hand_started := Time.get_ticks_usec()
	_hand=preload("res://scripts/device/service_set_hand.gd").new(self)
	setup_records.append({"stage":"target_shapes", "start_usec":hand_started, "end_usec":Time.get_ticks_usec()})
	player.set_physical_display_enabled(true)
	if player.telegram_hud != null:
		player.telegram_hud.card_presented.connect(func(_serial: int, card: Dictionary):
			print_telegram_card(card))
	set_process(true)


## Review preference for this carrier's lifetime. Keep the live lamp, radio
## and printer running while removing only their held-object presentation.
func set_capture_hidden(hidden: bool) -> void:
	_capture_hidden = hidden
	if _presentation_layer:
		_presentation_layer.visible = not hidden


func is_capture_hidden() -> bool:
	return _capture_hidden


func set_lamp_enabled(on: bool) -> void:
	if device:
		device.set_lamp_enabled(on)

func set_lamp_optical_output(color: Color, emission: float) -> void:
	if device:
		device.set_lamp_optical_output(color,emission)


func lamp_is_enabled() -> bool:
	return device != null and device.lamp_enabled


func toggle_radio_power() -> void:
	if _service_round and _service_round.has_method("has_incoming_call") \
			and bool(_service_round.call("has_incoming_call")):
		if device and not device.radio_powered:
			device.set_radio_powered(true)
			return
		_service_round.call("answer_incoming_call")
		return
	if device:
		device.toggle_radio_power()


func bind_service_round(owner: Node) -> void:
	_service_round = owner
	if _service_round and _service_round.has_signal("incoming_call_changed"):
		_service_round.connect("incoming_call_changed", _on_incoming_call_changed)
	_on_incoming_call_changed(_service_round != null \
			and _service_round.has_method("has_incoming_call") \
			and bool(_service_round.call("has_incoming_call")))


func _on_incoming_call_changed(waiting: bool) -> void:
	if device:
		device.set_incoming_call(waiting)


func set_radio_powered(on: bool) -> void:
	if device:
		device.set_radio_powered(on)


func radio_is_powered() -> bool:
	return device != null and device.radio_powered


func print_telegram_card(message: Variant,raised_copy:=false) -> bool:
	return device != null and device.print_telegram_card(message,raised_copy)


## Proof-only turntable poses. Production always leaves this at zero.
func set_proof_pose(side: int) -> void:
	_proof_pose = clampi(side, 0, 2)


func apply_look(relative: Vector2) -> void:
	var drag := lerpf(1.0, 1.55, _sleep_onset)
	_sway.x = clampf(_sway.x - relative.x * 0.018 * drag, -7.5, 7.5)
	_sway.y = clampf(_sway.y - relative.y * 0.014 * drag, -5.0, 5.0)


func set_sleep_onset_progress(value: float) -> void:
	_sleep_onset = clampf(value, 0.0, 1.0)


func _build_overlay_pass(camera: Camera3D) -> void:
	_pass_src = camera
	var size := get_viewport().get_visible_rect().size
	_pass_view = SubViewport.new()
	_pass_view.name = "ServiceSetPass"
	_pass_view.size = RenderScale.pixels(get_viewport(), Vector2(size.x / 3.0, size.y))
	_pass_view.transparent_bg = true
	_pass_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pass_view.handle_input_locally = false
	_pass_view.world_3d = World3D.new()
	add_child(_pass_view)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("4a3528")
	# The 28-R's black lacquer and phenolic need enough broad reflection to
	# separate plates before the two photographic keys describe their edges.
	environment.ambient_light_energy = 0.80
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_pass_view.add_child(world_environment)

	_pass_cam = Camera3D.new()
	_pass_cam.name = "ServiceSetCamera"
	_pass_cam.cull_mask = 1 << (ServiceSetProp.DEVICE_LAYER - 1)
	_pass_cam.current = true
	_pass_cam.near = 0.02
	_pass_cam.fov = camera.fov
	_pass_view.add_child(_pass_cam)
	_pass_view.add_child(device)

	var key := OmniLight3D.new()
	key.light_color = Color("ffd3a1")
	key.light_energy = 0.35
	key.omni_range = 1.1
	key.shadow_enabled = false
	key.light_cull_mask = 1 << (ServiceSetProp.DEVICE_LAYER - 1)
	key.layers = key.light_cull_mask
	key.position = Vector3(-0.18, 0.22, -0.06)
	_pass_view.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = Color("8191a0")
	rim.light_energy = 0.12
	rim.omni_range = 0.9
	rim.shadow_enabled = false
	rim.light_cull_mask = 1 << (ServiceSetProp.DEVICE_LAYER - 1)
	rim.layers = rim.light_cull_mask
	rim.position = Vector3(0.24, -0.12, -0.02)
	_pass_view.add_child(rim)
	var softbox := DirectionalLight3D.new()
	softbox.name = "InstrumentBroadReflection"
	softbox.light_color = Color("fff2db")
	softbox.light_energy = 0.55
	softbox.rotation_degrees = Vector3(-18,-22,0)
	softbox.light_cull_mask = 1 << (ServiceSetProp.DEVICE_LAYER - 1)
	softbox.layers = softbox.light_cull_mask
	softbox.shadow_enabled = false
	_pass_view.add_child(softbox)

	_presentation_layer = CanvasLayer.new()
	_presentation_layer.name = "ServiceSetPresentation"
	_presentation_layer.layer = 8
	_presentation_layer.visible = not _capture_hidden
	add_child(_presentation_layer)
	var rect := TextureRect.new()
	_device_rect = rect
	rect.visible = false
	rect.texture = _pass_view.get_texture()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.anchor_left = 2.0 / 3.0
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_presentation_layer.add_child(rect)
	_message_line = Label.new()
	_message_line.name = "ServiceWireTopLine"
	_message_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_message_line.add_theme_font_size_override("font_size",18)
	_message_line.add_theme_color_override("font_color",Color("e6dfc5"))
	_message_line.add_theme_color_override("font_shadow_color",Color.BLACK)
	_message_line.add_theme_constant_override("shadow_offset_x",1)
	_message_line.add_theme_constant_override("shadow_offset_y",2)
	_message_line.clip_text = true
	_presentation_layer.add_child(_message_line)
	_message_line.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_message_line.offset_left = -minf(size.x-32,540)
	_message_line.offset_right = -16
	_message_line.offset_top = -38
	_message_line.offset_bottom = -12
	get_viewport().size_changed.connect(_resize_pass)


func _resize_pass() -> void:
	if _pass_view == null:
		return
	var size := get_viewport().get_visible_rect().size
	var fraction:=.40 if reading else 1./3.
	_pass_view.size = RenderScale.pixels(get_viewport(), Vector2(size.x*fraction, size.y))
	_device_rect.anchor_left=1.-fraction
	_pass_reading=reading
	if _message_line: _message_line.offset_left=-minf(size.x-32,540)


func _aspect_shift() -> float:
	var size := get_viewport().get_visible_rect().size
	if size.y <= 0.0:
		return 1.0
	return (size.x / size.y) / REF_ASPECT


func reading_limits() -> Vector2:
	return Vector2(READING_NEAR, READING_FAR)

func hand_is_enabled() -> bool:
	return is_instance_valid(_player) and _player.inspecting() and _player.inspect_owner == self and reading and not _capture_hidden

func hand_camera() -> Camera3D:
	return _pass_cam

func hand_begin() -> bool:
	return true

func hand_end() -> void:
	pass

func adjust_reading_distance(amount: float) -> void:
	var limits := reading_limits()
	reading_distance = clampf(reading_distance + amount, limits.x, limits.y)
	device.teletype.set_focus_position(inverse_lerp(limits.y, limits.x, reading_distance))

func can_inspect_controls() -> bool:
	return reading and not _capture_hidden and _proof_pose==0

func inspection_view() -> Dictionary:
	return {"from":_player.camera.global_position,"at":_player.camera.global_position-_player.camera.global_basis.z}

func find_manipulation_target() -> Dictionary:
	return _hand.find_target() if _hand!=null else {}

func _process(delta: float) -> void:
	var started := Time.get_ticks_usec() if profile_callbacks else 0
	_advance_presentation(delta)
	if profile_callbacks:
		callback_records.append({"process_frame":Engine.get_process_frames(), "start_usec":started, "end_usec":Time.get_ticks_usec()})
		if callback_records.size() > 4096: callback_records.pop_front()

func _advance_presentation(delta: float) -> void:
	if device == null:
		return
	if _pass_reading!=reading:_resize_pass()
	_device_rect.visible = true
	_message_line.visible = false
	_message_line.text = device.teletype.ink.text.get_slice("\n",0)
	_pass_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _device_rect.visible and not _capture_hidden else SubViewport.UPDATE_DISABLED
	var hint := _player._prompt.text if is_instance_valid(_player) else ""
	var notebook := get_tree().get_first_node_in_group("caretaker_notebook")
	if notebook!=null:
		var care_hint: String = notebook.action_hint()
		if not care_hint.is_empty(): hint += "\n"+care_hint
	device.teletype.set_action_hint(hint)
	device.teletype.set_controls(device.radio_powered,device.lamp_enabled,device.order_open or device.incoming_call)
	_life += delta
	var speed := Vector3(_player.velocity.x, 0.0,
			_player.velocity.z).length() if _player else 0.0
	_bob += delta * (2.1 + speed * 2.2)
	# During gradual onset the weight in the player's hand answers late. The
	# lamp is still controllable and truthful; only its physical recovery drags.
	var sway_recovery := lerpf(5.0, 1.65, _sleep_onset)
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, delta * sway_recovery))
	if _pass_cam and _pass_src:
		_pass_cam.fov = _pass_src.fov

	# This camera renders only the right third; keep the complete instrument inside it.
	var aspect := float(_pass_view.size.x)/maxf(1.0,_pass_view.size.y)
	var width: float=.125 if reading else .185
	var pose := Vector3(0,-.028 if reading else -.145,-(.065+width/(tan(deg_to_rad(_pass_cam.fov*.5))*aspect))*(reading_distance/.305 if reading else 1.))
	var rotation := Vector3(-1.,-3.,0.) if reading else Vector3(-5.,-6.,-3.)
	var scale := Vector3.ONE
	if _proof_pose > 0:
		pose = Vector3(0, -0.01, -0.43)
		rotation = Vector3(0, 180.0 if _proof_pose == 1 else 0.0, 0)
		scale = Vector3.ONE * 1.05
	elif not reading:
		var stride := 0.0018 + speed * 0.0023
		pose += Vector3(sin(_bob * 1.6) * stride,
				sin(_bob * 3.2) * stride * 0.75,
				sin(_life * 0.57) * 0.0008)
		rotation += Vector3(sin(_life * 0.83) * 0.34 + _sway.y,
				sin(_life * 0.61) * 0.42 + _sway.x,
				sin(_life * 0.47) * 0.44)
	device.position = pose
	device.rotation_degrees = rotation
	device.scale = scale

	beam_xform = Transform3D(Basis.IDENTITY, CARRIED_LIGHT_ORIGIN)
	beam_valid = true
	beam_aim = Vector2.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo(): return
	if _player == null or _player.call_locked or _player.mouse_released or get_tree().paused:
		return
	if not _player.camera.is_current(): return
	if not _player.pointer_captured() and not _player.inspecting(): return
	if reading and event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			adjust_reading_distance(-.012 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .012)
			get_viewport().set_input_as_handled()
			return
	if reading and event.is_action_pressed("teletype_closer") and not event is InputEventJoypadMotion:
		adjust_reading_distance(-.012)
		get_viewport().set_input_as_handled()
		return
	if reading and event.is_action_pressed("teletype_farther") and not event is InputEventJoypadMotion:
		adjust_reading_distance(.012)
		get_viewport().set_input_as_handled()
		return
	if reading and event.is_action_pressed("teletype_service"):
		device.teletype.toggle_service_cover()
		get_viewport().set_input_as_handled()
		return
	# A held part's depth gesture shares D-pad down (step M3); it owns the press.
	if event.is_action_pressed("teletype_read") and not _player.grab_gesture_owns(event):
		if _player.inspecting() and _player.inspect_owner==self:_player.end_inspection()
		reading=not reading
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("teletype_next") and (reading or not event is InputEventJoypadButton):
		if event is InputEventKey and event.shift_pressed: device.teletype.browse_report(1)
		else: device.teletype.turn_page(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("teletype_previous") and (reading or not event is InputEventJoypadButton):
		if event is InputEventKey and event.shift_pressed: device.teletype.browse_report(-1)
		else: device.teletype.turn_page(-1)
		get_viewport().set_input_as_handled()
