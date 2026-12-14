extends Node
## The inherited sky preview parks PlayerController._process. Run only its native
## optical callbacks, after both the flight spring and the camera have settled.
var demo
var player
var carrier
var lamp
var escort
var lit = false
var clearance = 1.


func bind(host):
	demo = host
	player = host.player
	carrier = host.world.service_set_carrier
	lamp = player.flashlight
	process_priority = 95
	# Keep the device lit but out of its own shadow map on supported builds.
	if "shadow_caster_mask" in lamp:
		lamp.shadow_caster_mask &= ~(1 << (ServiceSetProp.DEVICE_LAYER - 1))
	lamp.spot_range = 11.5
	lamp.spot_angle = 28.
	player.set_lamp_base_energy(3.8)
	player.set_lamp_enabled(true)
	lit = true


func _process(dt):
	if demo._closing or not is_instance_valid(carrier) or not is_instance_valid(player):
		return
	var visible_bot = false
	if demo.roof_active:
		visible_bot = demo.ready_for_input and not demo._scoping and not demo._touring
	elif is_instance_valid(demo.street_scene):
		escort = demo.street_scene.escort
		if (
			is_instance_valid(demo.bar_scene)
			and demo.bar_scene.post
			and demo.bar_scene.post.creatures
			and demo.bar_scene.post.creatures.is_open()
		):
			return  # The creature lens borrows the same spotlight and restores it.
		visible_bot = is_instance_valid(escort) and escort.present
	if lit != visible_bot or player.lamp_is_enabled() != visible_bot:
		player.set_lamp_enabled(visible_bot)
		lit = visible_bot
	if not lit:
		lamp.hide()
		return
	player._advance_lamp(dt)
	player._carry_service_light(dt)
	var motion = carrier.motion
	if not motion.light_target_valid:
		lamp.hide()
		return
	var eye = player.camera
	# _carry_service_light has already placed the parent at the true aperture.
	# No local transform from yesterday's obstruction may follow us outdoors.
	lamp.transform = Transform3D.IDENTITY
	var lens = lamp.global_position
	var query = PhysicsRayQueryParameters3D.create(
		motion.global_position, lens, 1, [player.get_rid()]
	)
	var hit = eye.get_world_3d().direct_space_state.intersect_ray(query)
	var blocked = not hit.is_empty()
	if blocked:
		lamp.global_position = hit.position + hit.normal * .064
	clearance = 0. if blocked else move_toward(clearance, 1., dt * 6.)
	var target = motion.light_target
	if is_instance_valid(escort) and escort.rescuing:
		var street = demo.street_scene
		target = street.landing + Vector3.UP * .12
		if street.phase == street.Phase.REBOUND:
			target = eye.to_global(Vector3(-.19, -.37, -.77))
	var gap = lamp.global_position.distance_to(target)
	if gap > .01:
		var dir = lamp.global_position.direction_to(target)
		var up = eye.global_basis.y
		lamp.look_at(target, eye.global_basis.x if absf(dir.dot(up)) > .999 else up)
	# Back off on near white paper, let the warm pool carry down the street.
	# A V3 flight is a story loan. Campaign absence suppresses the bulb,
	# although the robot and its real torch lens are visible in this scene.
	var power = 1.
	if is_instance_valid(player.lamp_presentation):
		var optics = {}
		player.lamp_presentation.state.write_output(optics)
		power = optics.intensity
		carrier.set_lamp_optical_output(
			optics.color,
			optics.filament_emission * smoothstep(.2, .84, eye.global_position.distance_to(lens))
		)
	lamp.visible = power > .001
	lamp.spot_angle = 28.
	lamp.light_energy = (
		player._lamp_base_energy
		* power
		* lerpf(.18, lerpf(.27, 1.45, smoothstep(.65, 5.8, gap)), clearance)
	)
