extends Node3D
## The two living subjects from the Harukiya film, still observable after the song.
## All coordinates below are in the installed bar's Godot frame.
const Bell := preload("res://scripts/dream/critters/guide_bell.gd")
const TARDI_FLOOR := Vector3(-7.21, -2.80, 34.16)
const CELL_FLOOR := Vector3(-1.75, -2.80, 35.18)
const TARDI := "Tardi"
const CELL := "Waking cell"

var world: OrisonV2RuntimeRoot
var player: PlayerController
var bar: Node3D
var controller: DreamCritterController
var specimen := {}
var previous_specimen := {}
var was_running := false
var was_visible := false
var cell: DreamMossColonyRenderer
var bells: Array[Node3D] = []
# The hall may open before the first physics tick establishes the home floor.
# A temporary location must never overwrite the bar's raycast result.
var arcade_floor := Vector3.INF
var specimen_floor := Vector3.ZERO
var age := 0.0
var walking_seconds := 0.0
var focused := ""
var examined_tardi := false
var eye_home := Transform3D.IDENTITY
var fov_home := 70.0
var locomotion_home := true
var lamp_home := false
var lamp_pose_home := Transform3D.IDENTITY
var inspection_entry_eye := Vector3.ZERO
var _camera_volume := SphereShape3D.new()
var caption_layer: CanvasLayer
var caption: Label
var _awaiting_stage := false

func setup(runtime: OrisonV2RuntimeRoot, observer: PlayerController) -> void:
	world = runtime
	player = observer
	_camera_volume.radius = .09
	bar = world.bar_region
	# Physical support, the same caster and the lamp receiver field are available
	# on the first physics tick. Queries here would be outside the physics step.
	_awaiting_stage = true
	caption_layer = CanvasLayer.new()
	caption_layer.layer = 115
	add_child(caption_layer)
	caption = Label.new()
	caption_layer.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -72
	caption.offset_bottom = -18
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	caption.add_theme_constant_override("outline_size", 6)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_layer.hide()

func _floor(at: Vector3) -> Dictionary:
	var point := bar.to_global(at)
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .48,
		point - Vector3.UP * .52, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray)

func _stage() -> void:
	var floor_hit := _floor(TARDI_FLOOR)
	if not floor_hit.is_empty():
		specimen_floor = floor_hit.position
		for node in world.get_children():
			if node is DreamCritterController and node.companion != null:
				controller = node
				break
		if controller != null:
			_bind_tardi()
		var air := world.get_node_or_null("LampAtmosphere")
		# The bells sit outside the walking oval, leaving the head and eight feet
		# visible from the near edge of the table throughout the gait.
		var spots := [Vector2(-.86, .28), Vector2(-.14, .80), Vector2(.87, .36)]
		for offset: Vector2 in spots:
			var hit := _floor(TARDI_FLOOR + Vector3(offset.x, 0, offset.y))
			if hit.is_empty():
				continue
			var bell := Bell.new()
			add_child(bell)
			var p: Vector3 = hit.position
			var contact := hit.collider as Node3D
			if not contact.is_visible_in_tree():
				contact = bar
			if bell.start({"owner": contact, "position": p, "coordinate": p}, 10.0,
					specimen_floor, 61025 + bells.size() * 97, 1.0, air.field if air != null else null):
				bells.append(bell)
			else:
				bell.queue_free()
		_pool_light(specimen_floor, true)
	var stage_hit := _floor(CELL_FLOOR)
	if not stage_hit.is_empty():
		var spot: Vector3 = stage_hit.position
		var colony := DreamMossColony.new()
		colony.configure(9129, 77)
		colony.seed_at(spot)
		var residue := DreamResidue.new()
		add_child(residue)
		residue.setup(9129)
		cell = DreamMossColonyRenderer.new()
		cell.residue = residue
		# The front of the stage, clear of the band, chairs and reading tables.
		cell.crawl_bounds = Rect2(Vector2(spot.x - .95, spot.z - .9), Vector2(1.90, 1.80))
		# Hold the film's emergence in its roaming phase for the playable visit.
		# The native renderer still drives the cilia, lamp response, trail and feet.
		cell.arc_enabled = false
		add_child(cell)
		cell.setup(colony)
		_pool_light(spot)
	print("SHOWCASE CREATURES ready tardi=", not specimen.is_empty(), " cell=", is_instance_valid(cell), " bells=", bells.size())

func _pool_light(at: Vector3, beside_table := false) -> void:
	# Rake the table-side specimen from behind. Its feet catch the cool
	# edge of the light while the red tile remains visible through its body.
	var pool := SpotLight3D.new()
	add_child(pool)
	pool.light_color = Color(.36, .84, 1.0) if beside_table else Color(.75, .59, 1.0)
	pool.light_energy = 2.15 if beside_table else 1.7
	pool.light_specular = .48 if beside_table else .65
	pool.spot_range = 1.60 if beside_table else 3.4
	pool.spot_angle = 32.0 if beside_table else 36.0
	pool.light_cull_mask |= (1 << 14) | (1 << 17) | (1 << 25)
	pool.shadow_enabled = false
	var offset := Vector3(.46, .54, .75) if beside_table else Vector3(.36, 1.65, -.35)
	pool.global_position = at + bar.global_basis * offset
	pool.look_at(at + bar.global_basis.z * (-.15 if beside_table else 0.0), Vector3.UP)

func _bind_tardi() -> void:
	controller._space = get_world_3d().direct_space_state
	for c: Dictionary in controller.critters:
		if int(c.id) == int(controller.companion.specimen_id):
			specimen = c
			break
	if specimen.is_empty():
		# Same authored companion body/seed the installed controller would
		# create. This covers a player who reached the bar before its birth.
		var morph: Dictionary = controller.GeneratorScript.generate(controller.SpeciesScript.Kind.TARDIGRADE, 240304)
		specimen = controller._spawn_specimen(morph, specimen_floor + Vector3.UP * float(morph.tall) * .5,
			Vector3.UP, INF, null, {})
		controller.companion.specimen_id = int(specimen.id)
	previous_specimen = specimen.duplicate(true)
	was_running = controller.is_physics_processing()
	was_visible = controller.visible
	controller.set_physics_process(false)
	controller.show()
	specimen.leg_state = []
	specimen.erase("leg_ray_delta")
	specimen.leg_ray_pos = Vector3.INF
	specimen.tun = 0.0
	specimen.fold = 0.0
	specimen.meal = Vector4.ZERO
	_pose_tardi(0.0)

func _pose_tardi(delta: float) -> void:
	# A loop along the same lamp pool used in the film. Turns, settled poses
	# and contact are drawn through the native eight-leg gait and toon springs.
	var t := fmod(age, 11.0)
	var pace := smoothstep(0.0, .7, t) * (1.0 - smoothstep(7.6, 8.4, t))
	walking_seconds += delta * pace
	var bearing := walking_seconds * .48
	var offset := Vector3(.48 * sin(bearing), 0, .21 * cos(bearing))
	var heading := bar.global_basis * Vector3(.48 * cos(bearing), 0, -.21 * sin(bearing))
	if arcade_floor.is_finite():
		# Keep the oval between the change machine and folding chair.
		offset=Vector3(.13*sin(bearing),0,.258*cos(bearing))
		heading=bar.global_basis*Vector3(.13*cos(bearing),0,-.258*sin(bearing))
	var support := arcade_floor if arcade_floor.is_finite() else specimen_floor
	var next := support + bar.global_basis * offset + Vector3.UP * float(specimen.morph.tall) * .52
	var travel := minf(.04, next.distance_to(specimen.get("pos", next)))
	specimen.pos = next
	specimen.up = Vector3.UP
	specimen.fwd = heading.normalized()
	specimen.age = float(specimen.age) + delta
	specimen.moving = pace > .12
	specimen.gait = float(specimen.gait) + travel / .085 * TAU
	specimen.spin = float(specimen.age) * .8
	controller.companion.toon.update(specimen, "explore" if specimen.moving else "peek", delta)
	controller._leg_frustum_ready = false
	controller._advance_crab_gait(specimen, delta)
	controller._push()
	for bell in bells:
		if arcade_floor.is_finite():
			bell.colony_alarm=0.
			continue
		var away: Vector3 = bell.global_position - next
		bell.colony_alarm = 1.0 - smoothstep(.13, .72, away.length())
		if away.length_squared() > .0001:
			bell.direction_target = bell.global_position + away.normalized() * .45

func _physics_process(delta: float) -> void:
	if _awaiting_stage:
		_awaiting_stage = false
		_stage()
	age += delta
	if not specimen.is_empty() and is_instance_valid(controller):
		_pose_tardi(delta)

func target_position(subject: String) -> Vector3:
	if subject == TARDI and not specimen.is_empty():
		return specimen.pos
	if subject == CELL and is_instance_valid(cell) and is_instance_valid(cell._waking):
		return cell._waking.global_position + Vector3.UP * .09
	return Vector3.INF

func floor_movement_hint() -> String:
	if examined_tardi or specimen.is_empty() or not specimen.moving or is_open():
		return ""
	var gap: Vector3 = target_position(TARDI) - player.global_position
	if absf(gap.y) > .7 or Vector2(gap.x, gap.z).length_squared() > 3.35 * 3.35:
		return ""
	var direction := player.global_basis.inverse() * gap
	if direction.z > absf(direction.x):
		return "Something is moving across the floor behind you"
	if absf(direction.x) > absf(direction.z):
		return "Movement on the floor to your left" if direction.x < 0 else "Movement on the floor to your right"
	return "Something is moving across the floor ahead"

func aim_target() -> String:
	if not is_instance_valid(player) or is_open():
		return ""
	var eye := player.camera.global_position
	var forward := -player.camera.global_basis.z
	var chosen := ""
	# Leave room for controller aim without selecting the floor exhibit when
	# the reticle is on the performers above it.
	var best := cos(deg_to_rad(12.0))
	for subject: String in [TARDI, CELL]:
		var point := target_position(subject)
		if not point.is_finite(): continue
		var to := point - eye
		if to.length() <= .02 or to.length() > 4.2: continue
		var match_score := forward.dot(to.normalized())
		if match_score > best:
			var ray := PhysicsRayQueryParameters3D.create(eye, point + Vector3.UP * .05, 1, [player.get_rid()])
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				chosen = subject
				best = match_score
	return chosen

func interact() -> void:
	var subject := aim_target()
	if subject.is_empty(): return
	focused = subject
	if subject == TARDI:
		examined_tardi = true
	inspection_entry_eye = player.camera.global_position
	eye_home = player.camera.transform
	fov_home = player.camera.fov
	locomotion_home = player.is_physics_processing()
	lamp_home = player.lamp_is_enabled()
	lamp_pose_home = player.flashlight.transform
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.camera.fov = 44.
	player.set_lamp_enabled(true)
	refresh_input_hint(get_parent().get("pad_mode") == true)
	caption_layer.show()
	_update_eye()
	print("SHOWCASE CREATURE INSPECT ", focused)

func refresh_input_hint(pad: bool) -> void:
	caption.text = "%s\n%s" % [focused, "B to return" if pad else "Esc, E or click to return"]

func _clear_tardi_view(at: Vector3, centre: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var exclusion: Array[RID] = [player.get_rid()]
	var volume := PhysicsShapeQueryParameters3D.new()
	volume.shape = _camera_volume
	volume.transform.origin = at
	volume.exclude = exclusion
	if not space.intersect_shape(volume, 1).is_empty():
		return false
	# Both ends of the walking animal must remain visible. A clear ray to
	# the body's midpoint can still put the mouth behind a chair or table.
	var half_length := float(specimen.morph.length) * .36
	var axis: Vector3 = specimen.fwd
	for point: Vector3 in [centre, centre + axis * half_length, centre - axis * half_length]:
		var beam := PhysicsRayQueryParameters3D.create(at, point, 0xffffffff, exclusion)
		beam.hit_from_inside = true
		if not space.intersect_ray(beam).is_empty():
			return false
	return true

func _tardi_eye(centre: Vector3) -> Vector3:
	# The open approach is on the aisle side, toward smaller local Z. Never
	# orbit to the furniture side because Tardi happened to reverse heading.
	var span := float(specimen.morph.length)
	for local: Vector3 in [Vector3(.21,.88,-1.53), Vector3(-.52,1.04,-1.42),
			Vector3(.78,1.05,-1.17),Vector3(0,1.48,-.65),Vector3(0,1.82,-.20)]:
		# The side aisle faces +X. The bar sightline faces -Z.
		# The coin chute has no physics collider, so choose the open
		# side before applying the same clearance checks in either room.
		var sightline := Vector3(-local.z,local.y,local.x) if arcade_floor.is_finite() else local
		var candidate := centre + bar.global_basis * sightline * span
		if _clear_tardi_view(candidate, centre):
			return candidate
	# The last resort approaches along the player's original, visibly aimed
	# line. Retain their entry eye when no collision-safe macro position fits.
	var sight := centre.direction_to(inspection_entry_eye)
	for distance: float in [1.75, 1.35, 1.12]:
		var candidate := centre + sight * span * distance
		if _clear_tardi_view(candidate, centre):
			return candidate
	return inspection_entry_eye

func _update_eye() -> void:
	var target := target_position(focused)
	if not target.is_finite(): return
	var offset: Vector3
	if focused == TARDI:
		offset = _tardi_eye(target) - target
	else:
		offset = bar.global_basis * Vector3(.67, .42, -.55)
	player.camera.global_position = target + offset
	player.camera.look_at(target, Vector3.UP)
	# The player-only membrane discards fragments from other cameras. Publish
	# the final inspection eye after tracking the walking body this frame.
	if focused == TARDI and controller.blender_visuals != null:
		for material: ShaderMaterial in controller.blender_visuals.micro_materials:
			material.set_shader_parameter("micro_pc_eye", player.camera.global_position)
	player.flashlight.global_position = target + offset * .72 + Vector3.UP * .16
	player.flashlight.look_at(target, Vector3.UP)

func _process(_delta: float) -> void:
	if is_open():
		_update_eye()

func is_open() -> bool:
	return not focused.is_empty()

func handle_overlay_input(event: InputEvent) -> bool:
	if not is_open(): return false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_ESCAPE]:
		_close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_X]:
		_close()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close()
	return true

func _close() -> void:
	focused = ""
	player.camera.transform = eye_home
	player.camera.fov = fov_home
	player.flashlight.transform = lamp_pose_home
	player.set_lamp_enabled(lamp_home)
	player.set_physics_process(locomotion_home)
	caption_layer.hide()

func _exit_tree() -> void:
	if is_open() and is_instance_valid(player) and is_instance_valid(player.camera):
		_close()
	if is_instance_valid(controller) and not previous_specimen.is_empty():
		specimen.clear()
		specimen.merge(previous_specimen)
		controller.visible = was_visible
		controller.set_physics_process(was_running)
