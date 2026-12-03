extends Node
signal world_handoff_finished
## Foreground flight is a presentation cheat, never a second device or action owner.
## The same rig remains in the world for mirrors, its lamp and physical controls.
const DEVICE_MASK := 1 << (ServiceSetProp.DEVICE_LAYER - 1)
const TRAVEL_DEPTH := .56
const TRAVEL_LIMIT := Vector3(.034, .048, .14)
var carrier: Node3D
var camera: Camera3D
var view: SubViewport
var view_camera: Camera3D
var layer: CanvasLayer
var image: TextureRect
var stock_bounds := AABB()
var safe_rect := Rect2()
var reading_bounds := AABB()
var composite_enabled := true
var present_reading := false
var density_blend := 0.0
var density_bounds := AABB()
var _world_handoff:=false
var _handoff_from:=Transform3D.IDENTITY
var _handoff_age:=0.0

func begin_world_handoff(pose:Transform3D) -> void:
	_handoff_from=pose;_handoff_age=0;_world_handoff=true

func cancel_world_handoff() -> void:
	_world_handoff=false
var _has_reading_bounds := false
var _main_mask := 0
var _last_basis := Basis.IDENTITY
var _lean := Vector3.ZERO
var _lean_velocity := Vector3.ZERO
var _drift := Vector2.ZERO
var _drift_velocity := Vector2.ZERO
var _flight_clock := 0.0
## Settled at rest: the wander, drift and lean are held exactly, so the carried
## set and its lamp do not move while the player stands still (Lily,
## carried_lamp_idle_20261130). A moving lamp costs a shadow re-render a frame.
var at_rest := false
const REST_SPEED := .05
const REST_TURN := .02
const REST_SETTLED := .0001
var _visit_sample_left := 0.0
var _visit_motion := 1.0
var _travel_error := Vector3.ZERO
var _travel_speed := Vector3.ZERO
var _last_player_velocity := Vector3.ZERO
var _last_draw_process_frame := -1
var _size := Vector2i.ZERO
var _environment: Environment
var _shoulder_sphere := SphereShape3D.new()
var _shoulder_center := Vector3.INF
var _shoulder_frame := -1
var _shoulder_turn := 0.0
## Close-wall back-off: 1.0 is his ordinary station; he pulls in at once and
## eases back out at WALL_RECOVERY per second once the wall is gone.
const WALL_CLEARANCE := .03
const WALL_MIN_SCALE := .25
const WALL_RECOVERY := 1.5
var _wall_scale := 1.0
var _wall_probe := SphereShape3D.new()
var _wall_query := PhysicsShapeQueryParameters3D.new()

func focus_density_plate(film: MeshInstance3D) -> void:
	var to_rig: Transform3D = carrier.rig.global_transform.affine_inverse() * film.global_transform
	density_bounds = (to_rig * film.get_aabb()).grow(0.02)

func setup(owner_carrier: Node3D, source_camera: Camera3D) -> void:
	carrier = owner_carrier; camera = source_camera
	_main_mask = camera.cull_mask
	camera.cull_mask &= ~DEVICE_MASK
	_last_basis = camera.global_basis
	# Bound every open/closed part once, rather than rescanning furniture or
	# changing the manufactured model's scale as the player turns.
	var rig: Node3D = carrier.rig
	var saved: float = rig.keyboard_open
	for opening: float in [0.0, 1.0]:
		rig.keyboard_open = opening; rig._apply_keyboard()
		for draw: GeometryInstance3D in rig.find_children("*", "GeometryInstance3D", true, false):
			if not draw.is_visible_in_tree() or draw is Label3D: continue
			var is_reading_stock: bool = opening > .99 and (draw == carrier.device.teletype._paper or str(draw.name) == "CompanionKeyboard__CompanionSteel")
			var box: AABB = draw.get_aabb()
			var into_rig: Transform3D = rig.global_transform.affine_inverse() * draw.global_transform
			for corner in 8:
				var point := into_rig * box.get_endpoint(corner)
				stock_bounds = stock_bounds.expand(point)
				if is_reading_stock:
					if not _has_reading_bounds:
						reading_bounds = AABB(point, Vector3.ZERO); _has_reading_bounds = true
					else: reading_bounds = reading_bounds.expand(point)
	rig.keyboard_open = saved; rig._apply_keyboard()
	if rig.temporal_register != null:
		stock_bounds = stock_bounds.merge(rig.temporal_register.envelope_in_rig())
	_shoulder_sphere.radius=stock_bounds.size.length()*.5*carrier.PRESENTATION_SCALE+.01
	_wall_probe.radius=.04
	_wall_query.shape=_wall_probe
	_wall_query.collision_mask=1
	_wall_query.collide_with_areas=false
	_wall_query.exclude=[carrier._player.get_rid()]
	view = SubViewport.new(); view.name = "CompanionForeground"
	view.transparent_bg = true
	view.handle_input_locally = false
	view.world_3d = carrier.get_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	view_camera = Camera3D.new(); view_camera.name = "CompanionFrameCamera"
	view_camera.cull_mask = DEVICE_MASK
	view_camera.current = true
	view_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	# No second world, rig, physical query, shadow light or sky render.
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_CLEAR_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(.55, .62, .58)
	_environment.ambient_light_energy = .8
	view_camera.environment = _environment
	view.add_child(view_camera)
	# One shadowless photographic fill makes manufactured metal readable even
	# when the room is dark. It illuminates only the instrument layer, owns no
	# gameplay lamp state and cannot light scenery or become a second sun.
	var fill := OmniLight3D.new()
	fill.name = "InstrumentFill"
	fill.light_cull_mask = DEVICE_MASK
	fill.layers = DEVICE_MASK
	fill.light_color = Color(.88, .94, .88)
	fill.light_energy = 3.0
	fill.omni_range = 1.8
	fill.shadow_enabled = false
	fill.light_indirect_energy = 0.0
	fill.light_volumetric_fog_energy = 0.0
	fill.position = Vector3(-.12, .25, .08)
	view_camera.add_child(fill)
	layer = CanvasLayer.new(); layer.name = "CompanionFraming"; layer.layer = 7
	add_child(layer)
	image = TextureRect.new(); image.name = "PhysicalCompanion"
	image.texture = view.get_texture()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	layer.add_child(image)
	advance(0.0, false)
	RenderingServer.frame_pre_draw.connect(_before_draw)

func _before_draw() -> void:
	# Manual preparation draws can repeat inside one simulation frame. Keep
	# projection/privacy current on every draw without replaying flight time.
	var frame := Engine.get_process_frames()
	var delta := 0.0
	if frame != _last_draw_process_frame:
		delta = get_process_delta_time()
		_last_draw_process_frame = frame
	advance(delta, present_reading)

func advance(delta: float, reading: bool) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(carrier): return
	if get_tree().paused and (_world_handoff or carrier.story_pose_active()):return
	var visible_now: bool = not carrier.is_capture_hidden() and camera.is_current()
	layer.visible = visible_now and composite_enabled
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible_now and composite_enabled else SubViewport.UPDATE_DISABLED
	# The authored arrival briefly uses ordinary world depth, retaining the
	# exact native layers. Normal accompaniment has one foreground owner.
	if carrier.story_world_active():
		camera.cull_mask|=DEVICE_MASK
		layer.visible=false;view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if not _world_handoff:return
	else:camera.cull_mask &= ~DEVICE_MASK
	if not visible_now: return
	var size := camera.get_viewport().get_visible_rect().size
	if size.x < 2.0 or size.y < 2.0: return
	# Reserve the centre/reticle and leftward view even while reading. The
	# transition never sweeps the bot across that protected view corridor.
	safe_rect = Rect2(Vector2(.67, .03), Vector2(.32, .94)) if reading else Rect2(Vector2(.70, .12), Vector2(.29, .83))
	# Slide the existing optical pass into eyeline without resizing its render target every frame.
	density_blend = move_toward(density_blend, 1.0 if carrier.density_active else 0.0, 3.0 * delta)
	safe_rect.position = safe_rect.position.lerp(Vector2(0.5, 0.5) - safe_rect.size * 0.5, smoothstep(0.0, 1.0, density_blend))
	var pixels := Rect2(safe_rect.position * size, safe_rect.size * size)
	image.position = pixels.position; image.size = pixels.size
	var wanted_size := RenderScale.pixels(camera.get_viewport(), pixels.size)
	if wanted_size != _size:
		_size = wanted_size; view.size = _size
	# The crop and physical fit share a projection. During book zoom, retain
	# the entry projection so fitting cannot drive the native lamp behind the spread.
	var framing_fov: float = carrier._player.companion_framing_fov()
	var half_height := tan(deg_to_rad(framing_fov) * .5) * camera.near
	var aspect := size.x / size.y
	if camera.keep_aspect == Camera3D.KEEP_WIDTH: half_height /= aspect
	var center := safe_rect.get_center()
	view_camera.set_frustum(2.0 * half_height * safe_rect.size.y,
		Vector2((center.x * 2.0 - 1.0) * half_height * aspect,
		(1.0 - center.y * 2.0) * half_height), camera.near, camera.far)
	view_camera.global_transform = camera.global_transform
	# Flight path is expression: a small machine hunts for a station, then
	# banks against its own drift to recover upright. This remains bounded in
	# screen space; no scenery scan or expensive simulated rotor physics.
	var dt := clampf(delta, 0.0, .1)
	var intensity: float = carrier.motion.motion_intensity
	if bool(GameBoot.settings.get("reduce_camera_roll", false)): intensity *= .15
	var held: bool = carrier.motion.stationary_for_hand or (carrier.session != null and (carrier.session.typing or carrier.session.opening))
	# The player is still: no walking and no look. The machine finishes the
	# station it was easing to and then holds it, instead of hunting a new one.
	var still: bool = delta > 0.0 and carrier._player.velocity.length() < REST_SPEED \
		and (_last_basis.inverse() * camera.global_basis).get_rotation_quaternion().get_angle() < REST_TURN * delta
	if not still:
		_flight_clock += dt
		if delta > 0.0: at_rest = false
	_visit_sample_left -= dt
	if _visit_sample_left <= 0.0 and carrier.session != null:
		_visit_sample_left = .5
		_visit_motion = carrier.session.flight_steadiness()
	if not reading: intensity *= _visit_motion
	var station := floorf(_flight_clock / 1.9)
	var wander := Vector2(sin(station * 2.39996), sin(station * 1.618 + .7))
	# Ease the instrument onto its reading mark while live type is striking.
	# Normal travel springs still react to starts and stops.
	var settling_copy: bool = carrier.device.teletype.printing and carrier.device.radio_powered
	var target_drift := wander * Vector2(.017, .030) * intensity
	if reading: target_drift *= .12
	elif settling_copy: target_drift *= .45
	if held: target_drift = Vector2.ZERO
	# Exact critically damped station correction, stable across render rates.
	var omega := 5.0 if reading else 2.8
	var error := _drift - target_drift
	var impulse := _drift_velocity + error * omega
	var decay := exp(-omega * dt)
	_drift = target_drift + (error + impulse * dt) * decay
	_drift_velocity = (_drift_velocity - impulse * omega * dt) * decay
	var turn := _last_basis.inverse() * camera.global_basis
	var turning := turn.get_euler() / maxf(delta, .001)
	_last_basis = camera.global_basis
	var travel: bool = not reading and not carrier.reading and not held and not _world_handoff \
		and not carrier.story_pose_active() and not carrier.story_world_active()
	var player_velocity: Vector3 = carrier._player.velocity
	var travel_drive := Vector3.ZERO
	if travel and intensity > 0.0:
		# Player acceleration knocks the companion off station. A hard turn
		# drives it to the opposite side before the correction overshoots.
		var kick := camera.global_basis.inverse() * (player_velocity - _last_player_velocity)
		_travel_speed += kick.clamp(Vector3.ONE * -5., Vector3.ONE * 5.) * Vector3(-.14, .13, -.36) * intensity
		travel_drive = Vector3(clampf(turning.y * .022, -.045, .045),
			clampf(-turning.x * .022, -.06, .06), 0.) * intensity
	else:
		_travel_error = Vector3.ZERO; _travel_speed = Vector3.ZERO
	_last_player_velocity = player_velocity
	var desired := Vector3(clampf(-carrier._player.velocity.length() * .018 - _drift_velocity.y * 3.0, -.13, .10),
		clampf(turning.y * .035, -.13, .13), clampf(-turning.y * .055 - _drift_velocity.x * 7.0, -.22, .22)) * intensity
	if reading: desired *= .12
	if travel:
		desired.x += clampf(-_travel_speed.z * .75, -.19, .19)
		desired.z += clampf(-_travel_speed.x * 1.35, -.32, .32)
	if settling_copy: desired *= .50
	var face: Node = carrier.rig.reaction_player
	if reading and face != null and face.current == "good_side" and not carrier.story_pose_active():
		# The eyes look first. The chassis follows, then rights itself for the tag.
		if face.frame in [1, 2]: desired.z += .075 * intensity
	desired += carrier.story_attitude * intensity
	if held: desired = Vector3.ZERO
	# Slightly underdamped attitude correction sells effort without jitter.
	var steps := maxi(1, int(ceil(dt * 120.0)))
	var step := dt / steps
	for index in steps:
		if travel:
			_travel_speed += ((travel_drive - _travel_error) * 44. - _travel_speed * 4.5) * step
			_travel_error = (_travel_error + _travel_speed * step).clamp(-TRAVEL_LIMIT, TRAVEL_LIMIT)
		_lean_velocity += ((desired - _lean) * 80.0 - _lean_velocity * 11.0) * step
		_lean += _lean_velocity * step
	if held:
		_drift = Vector2.ZERO; _drift_velocity = Vector2.ZERO
		_lean = Vector3.ZERO; _lean_velocity = Vector3.ZERO
	if still and (_drift - target_drift).length() < REST_SETTLED and _drift_velocity.length() < REST_SETTLED \
			and (_lean - desired).length() < REST_SETTLED and _lean_velocity.length() < REST_SETTLED:
		# Within a tenth of a millimetre of the station: hold it exactly. The
		# springs would otherwise approach it forever, a hair a frame.
		_drift = target_drift; _drift_velocity = Vector2.ZERO
		_lean = desired; _lean_velocity = Vector3.ZERO
		at_rest = true
	var slope := half_height / camera.near
	var toward_reader := Vector3(-(center.x * 2.0 - 1.0) * slope * aspect,
		-(1.0 - center.y * 2.0) * slope, 1.0)
	var relative_basis := Basis.looking_at(toward_reader, Vector3.UP, true) * Basis.from_euler(_lean)
	# Pad the fitted manufactured hull to contain the bounded flight lean.
	# Reading frames the useful paper and tray; projecting every rotor and
	# corner protector would shrink the copy to an unreadable postage stamp.
	# Peripheral machinery may leave the cropped frame, never enter the view.
	var source := reading_bounds if reading and _has_reading_bounds else stock_bounds
	if reading and carrier.rig.temporal_register != null and carrier.rig.temporal_register.opening > 0:
		source = source.merge(carrier.rig.temporal_register.envelope_in_rig())
	if density_blend > 0.0:
		source = AABB(source.position.lerp(density_bounds.position, density_blend), source.size.lerp(density_bounds.size, density_blend))
	var fitted := AABB(source.position * carrier.PRESENTATION_SCALE, source.size * carrier.PRESENTATION_SCALE)
	var rotated := AABB(relative_basis * fitted.get_endpoint(0), Vector3.ZERO)
	for corner in range(1, 8): rotated = rotated.expand(relative_basis * fitted.get_endpoint(corner))
	# Carried margin was 1.4; Lily asked for him closer still once the tray left
	# his hull (ruling vantry_compact_size_20261127).
	var extents := rotated.size * (1.04 if reading else 1.15)
	var depth := maxf(extents.y / (2.0 * slope * safe_rect.size.y),
		extents.x / (2.0 * slope * aspect * safe_rect.size.x)) + extents.z * .5
	depth = maxf(depth, lerpf(.18, maxf(.072, camera.near * 1.4), density_blend))
	if reading: depth *= clampf(carrier.reading_distance / .22, .82, 1.45)
	depth *= carrier.story_depth_scale
	if travel:
		depth *= lerpf(TRAVEL_DEPTH * (1. + _travel_error.z), 1.0, density_blend)
		center += Vector2(_travel_error.x, _travel_error.y) * (1.0 - density_blend)
	center += _drift
	center += carrier.story_nudge * intensity
	var origin := Vector3((center.x * 2.0 - 1.0) * depth * slope * aspect,
		(1.0 - center.y * 2.0) * depth * slope, -depth)
	var world_center:=camera.to_global(origin)
	var grab: RefCounted = carrier._player._grab
	# A moving hand contact can cross the foreground station even though the
	# centre reticle is clear. Yield the real casing through the same swept
	# shoulder path used for reading; keep its pick mesh and blockers active.
	# The instrument's own controls must retain their stationary hand pose.
	var valid_hand: bool = grab != null and grab.active() and is_instance_valid(grab.target.get("owner")) and is_instance_valid(grab.target.get("part"))
	var own_hand: bool = valid_hand and grab.target.owner == carrier
	var working_hand: bool = valid_hand and not own_hand
	var protected: bool = carrier._player.protected_input_active()
	var resident_dialogue := false
	if protected and not get_tree().paused:
		var director := get_tree().get_first_node_in_group("resident_conversations") as ResidentConversations
		resident_dialogue = director != null and director.owns_dialogue_input(carrier._player)
	var shoulder_permitted: bool = (not protected or resident_dialogue) and not _world_handoff \
		and not carrier.story_pose_active() and not carrier.story_world_active() \
		and not (carrier.session != null and (carrier.session.typing or carrier.session.opening))
	var shoulder_reading: bool = shoulder_permitted and (resident_dialogue or is_instance_valid(carrier.inspected_readable_stock()) or working_hand)
	if not shoulder_permitted:
		# A successor owns presentation now; never resume a stale shoulder path
		# over its authored arrival, typing pose or protected conversation.
		_shoulder_center = Vector3.INF
		_shoulder_turn = 0.0
	if shoulder_reading or _shoulder_center.is_finite():
		var native_center: Vector3=carrier.rig.to_global(stock_bounds.get_center())
		world_center = _shoulder_center if own_hand else _advance_reading_shoulder(shoulder_reading,world_center,native_center,dt)
		if _shoulder_center.is_finite():
			var toward_pages:=Basis(Vector3.UP,PI)
			relative_basis=relative_basis.slerp(toward_pages,_shoulder_turn)
			fitted=AABB(stock_bounds.position*carrier.PRESENTATION_SCALE,
				stock_bounds.size*carrier.PRESENTATION_SCALE)
	# Lily's ruling teletype_close_wall_lamp_20261130: he backs off a close wall
	# so his lamp stays on the player's side. Pull the station toward the eye
	# and scale him by the same ratio, so the framed picture is unchanged.
	var wall_target := 1.0
	if not _shoulder_center.is_finite() and not _world_handoff and not held \
			and not carrier.story_pose_active() and not carrier.story_world_active():
		wall_target = _wall_room(world_center)
	_wall_scale = wall_target if wall_target < _wall_scale else move_toward(_wall_scale, wall_target, dt * WALL_RECOVERY)
	var eye := camera.global_position
	world_center = eye + (world_center - eye) * _wall_scale
	carrier.motion.global_transform = Transform3D(camera.global_basis,
		world_center - camera.global_basis * (relative_basis * fitted.get_center() * _wall_scale))
	if _world_handoff:carrier.rig.position=Vector3.ZERO
	carrier.rig.basis = relative_basis.scaled(Vector3.ONE * carrier.PRESENTATION_SCALE * _wall_scale)
	carrier.motion.velocity = Vector3.ZERO
	carrier.motion.screen_settled = true
	if _world_handoff:
		_handoff_age+=dt
		var fraction:=smoothstep(0.0,1.2,_handoff_age)
		carrier.rig.global_transform=_handoff_from.interpolate_with(carrier.rig.global_transform,fraction)
		layer.visible=false;view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if fraction>=1:
			_world_handoff=false
			world_handoff_finished.emit()
			layer.visible=visible_now and composite_enabled
			view.render_target_update_mode=SubViewport.UPDATE_ALWAYS if layer.visible else SubViewport.UPDATE_DISABLED
	carrier.rig.propulsion = clampf(.5 + carrier._player.velocity.length() * .13 + turning.length() * .04 + _drift_velocity.length() * 14.0 + _lean_velocity.length() * .12 + _travel_speed.length() * .65, .5, 1.6)
	# The real optical aperture follows the visible manufactured pose.
	carrier.beam_valid = true

## The fraction of his station that is clear of world geometry, measured from
## the eye past the front of his hull; 1.0 when nothing is that close.
func _wall_room(center: Vector3) -> float:
	var eye := camera.global_position
	var reach := center - eye
	var distance := reach.length()
	if distance < .001: return 1.0
	var front := distance + _shoulder_sphere.radius
	_wall_query.transform = Transform3D(Basis.IDENTITY, eye)
	_wall_query.motion = reach / distance * front
	var fractions := camera.get_world_3d().direct_space_state.cast_motion(_wall_query)
	if fractions.size() != 2 or fractions[0] >= 1.0: return 1.0
	return clampf((fractions[0] * front - WALL_CLEARANCE) / front, WALL_MIN_SCALE, 1.0)

func _advance_reading_shoulder(active: bool, normal: Vector3, native_center: Vector3, delta: float) -> Vector3:
	if not _shoulder_center.is_finite():
		_shoulder_center=native_center
	var frame:=Engine.get_physics_frames()
	if frame==_shoulder_frame or delta<=0. or get_tree().paused:
		return _shoulder_center
	_shoulder_frame=frame
	var goals: Array[Vector3]=[normal]
	if active:
		# Shoulder clearance is measured at the real model's scale. The
		# alternate side avoids a wall without moving the player or the book.
		goals.assign([camera.to_global(Vector3(.51,.17,.09)),camera.to_global(Vector3(-.51,.17,.09))])
	var space:=camera.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=_shoulder_sphere
	query.collision_mask=1
	query.exclude=[carrier._player.get_rid()]
	for goal: Vector3 in goals:
		query.transform=Transform3D(Basis.IDENTITY,goal)
		if not space.intersect_shape(query,1).is_empty(): continue
		var travel: Vector3=(goal-_shoulder_center).limit_length(1.55*delta)
		if travel.length_squared()<.000001:
			if not active:
				_shoulder_center=Vector3.INF
				_shoulder_turn=0.
				return normal
			_shoulder_turn=move_toward(_shoulder_turn,1.,delta*4.)
			break
		query.transform=Transform3D(Basis.IDENTITY,_shoulder_center)
		query.motion=travel
		var fractions:=space.cast_motion(query)
		if fractions.size()!=2 or fractions[0]<.01: continue
		_shoulder_center+=travel*fractions[0]
		_shoulder_turn=move_toward(_shoulder_turn,1. if active else 0.,delta*4.)
		break
	return _shoulder_center

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_before_draw): RenderingServer.frame_pre_draw.disconnect(_before_draw)
	if is_instance_valid(camera): camera.cull_mask = (camera.cull_mask & ~DEVICE_MASK) | (_main_mask & DEVICE_MASK)
