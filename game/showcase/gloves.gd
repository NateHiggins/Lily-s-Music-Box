extends CanvasLayer
## The same two cel rigs through every camera cut. Screen-space blocking keeps
## the telescope's variable lens and the director's cameras out of the IK.
const Hose := preload("res://scripts/player/first_person_hose_arm.gd")
const Street := preload("res://showcase/street.gd")
const Bar := preload("res://showcase/bar.gd")
var demo: Node
var camera := Camera3D.new()
var view := SubViewport.new()
var arms: Array[Hose] = []
var time := 0.0
var stride := 0.0
var idle := 0.0
var gesture := ""
var age := 0.0
var roll := [0., 0.]
var point := [0., 0.]
var greeted := false
var wave_after := 0.
var noticed_guest := false
var speaker := ""
var previous := Vector3.ZERO
var sway := Vector2.ZERO
var spring_velocity := Vector2.ZERO
const DART_PINCH := [-.055, .77, 1.50, .78, 1.65, .88]
const DART_RELEASE := [.18, .14, .65, .38, .95, .44]
const DART_FAN := [.07, 0., .08, 0., .17, 0.]
const TAP_OFFSETS := [0., 3., 5.]
const SHOCK := [1.32, 1.12, 1.12, .90, 1.04, 1.]
const IMPACT := [.68, .68, .80, 1.19, 1.08, .94, 1.]
var prop := Node2D.new()
var pin := Vector3.INF
var contact := Vector2.ZERO


func setup(route: Node) -> void:
	demo = route
	layer = 179 # The reader draws its own split grip around the paper.
	process_priority = 60
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	_resize()
	get_viewport().size_changed.connect(_resize)
	camera.fov = 76.
	view.add_child(camera)
	var overlay := TextureRect.new()
	overlay.texture = view.get_texture()
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prop)
	prop.draw.connect(_draw_prop)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The base export is frozen. Load the new skin once, sharing its mesh
	# between the mirrored skeletons without changing the campaign's rig.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes("res://showcase/ink_glove.glb")
	var model: Node3D
	if document.append_from_buffer(bytes, "", state) == OK:
		model = document.generate_scene(state) as Node3D
	if not model:
		push_error("Cannot decode showcase ink glove")
	for side in [-1., 1.]:
		var mount := Node3D.new()
		camera.add_child(mount)
		mount.scale.x = -side
		var arm := Hose.new()
		mount.add_child(arm)
		var skin := model.duplicate() as Node3D if model else null
		if arm.bind(self, skin):
			if skin: _paint(skin)
			arm.set_process(false)
			arm.visible = true
			arm.reach = 1.
			arms.append(arm)
	if model: model.free()
	_process(0.)


func _paint(skin: Node3D) -> void:
	for part: MeshInstance3D in skin.find_children("*", "MeshInstance3D", true, false):
		var fill := ShaderMaterial.new()
		fill.shader = preload("res://showcase/glove_fill.gdshader")
		fill.set_shader_parameter("glove", part.name.begins_with("HoseGlove"))
		var outline := ShaderMaterial.new()
		outline.shader = preload("res://showcase/glove_outline.gdshader")
		fill.next_pass = outline
		part.set_surface_override_material(0, fill)


func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	view.size = Vector2i(size * minf(1., 900. / maxf(size.y, 1.)))


func _action() -> String:
	if demo.roof_active:
		if demo._scoping: return "lens"
		if demo._roof_panel.visible: return "menu"
		if demo._travel_waiting or demo._travel_age >= 0.: return "wind"
		if demo._stop_holds():
			var title: String = demo._stops[demo._sky_index].title
			if title in ["Rain", "Thunderstorm", "Hail", "Blood rain", "Frog fall", "Coastal cyclone"]:
				return "umbrella"
			if title == "Snow": return "catch"
			match demo._stops[demo._sky_index].get("id", ""):
				"tornado", "red_sprite": return "shield"
				"aurora", "rainbow", "halo_22": return "marvel"
		var target: Node3D = demo._aimed_instrument()
		if target != null and target == demo._bot:
			return "idle" if greeted else "wave"
		greeted = false
		if target != null: return "point"
	elif is_instance_valid(demo.bar_scene):
		var bar: Node = demo.bar_scene
		if bar.act == Bar.Act.LIVE and not bar.director.walking: return "frame"
		if bar.act == Bar.Act.CREDITS: return "bravo"
		if bar.post and bar.post.encore != null: return bar.post.encore.gesture()
		if not bar.post or not bar.post.active: return "frame"
		var item: Node = bar.post._open_exhibit()
		if item:
			if item == bar.post.games: return "listen"
			if item == bar.post.pool: return "menu" if item.finished else "cue"
			if item == bar.post.darts: return "darts"
			if item == bar.post.readables: return "read"
			if item == bar.post.jukebox: return "menu"
			return "inspect"
		if not bar.guest.in_sight:
			noticed_guest = false
		elif not noticed_guest and time >= wave_after:
			noticed_guest = true
			wave_after = time + 12.
		if noticed_guest and wave_after - time > 10.9: return "greet"
		if bar.act == Bar.Act.LIVE: return "beat"
		if bar.post.aimed_exhibit: return "point"
		if not bar.post.banter.quiet(): speaker = bar.post.banter.speaking
		if (bar.post.escort and bar.post.escort.speaking()) or not bar.post.banter.quiet():
			return "listen"
	elif is_instance_valid(demo.street_scene):
		var street: Node = demo.street_scene
		if street.phase in [Street.Phase.FALL, Street.Phase.REBOUND]: return "fall"
		if street.zoom: return "inspect"
		if street._near_leaf(): return "push"
		if street.escort and street.escort.speaking(): return "listen"
	return "idle"


func _process(delta: float) -> void:
	if not is_instance_valid(demo.player): return
	var eye: Camera3D = demo.player.camera
	var basis := eye.global_basis
	# Project the previous gaze into this frame. No yaw wrap at north.
	var offset := basis.inverse() * previous
	previous = basis.z
	# Exact underdamped spring over this frame. Use the angle as an impulse,
	# not a velocity sample, so a long frame cannot blow up the integration.
	spring_velocity += Vector2(-offset.x, offset.y) * 2.2
	var decay := exp(-8. * delta)
	var c := cos(12. * delta)
	var sn := sin(12. * delta) / 12.
	var before := sway
	sway = ((before * (c + 8. * sn) + spring_velocity * sn) * decay).limit_length(.048)
	spring_velocity = (spring_velocity * (c - 8. * sn) - before * 208. * sn) * decay
	var next := _action()
	if next == "idle" and (gesture == "listen" or (gesture == "reply" and age < .65)):
		next = "reply"
	if next == "idle" and pin.is_finite() and eye.current and not eye.is_position_behind(pin):
		contact = eye.unproject_position(pin) / eye.get_viewport().get_visible_rect().size
		if Rect2(.53, .30, .36, .55).has_point(contact):
			next = "brace"
		else:
			pin = Vector3.INF
	else:
		pin = Vector3.INF
	if gesture != next:
		if gesture == "reply": speaker = ""
		gesture = next
		age = 0.
	if gesture == "wave" and age >= 2.: greeted = true
	time += delta
	age += delta
	var speed := Vector2(demo.player.velocity.x, demo.player.velocity.z).length()
	stride += delta * minf(11., speed * 2.6)
	idle = idle + delta if gesture == "idle" and speed < .15 else 0.
	var pool: Node = demo.bar_scene.post.pool if gesture == "cue" else null
	var darts: Node = demo.bar_scene.post.darts if gesture == "darts" else null
	for i in arms.size():
		var arm := arms[i]
		var mount := arm.get_parent_node_3d()
		var gripping: bool = (pool != null and (not pool.rolling or pool.stroke > 0.)) or (darts != null and i==1)
		var parent := eye if gripping else camera
		if mount.get_parent() != parent:
			mount.reparent(parent, false)
			arm.player = demo.player if gripping else self
			arm.position = Vector3(-.48, -.20, .12) if gripping else Hose.SHOULDER
			if darts:
				# Let the hose rise from below the pinching hand.
				arm.position = Vector3(-.55, -.36, .12)
			arm._fresh = true
			for part: MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
				part.layers = 1 if gripping else Hose.DRAW_LAYERS
			if not gripping:
				arm.skeleton.reset_bone_pose(arm._thumbs[0])
				arm.skeleton.reset_bone_pose(arm._thumbs[1])
				arm._target = Vector3(-.12 if i == 0 else .12, -.34, -.66)
		if gripping:
			_grip_pose(arm, darts if darts else pool, i, delta, darts != null)
		else:
			_animate(i, delta, clampf(speed * .5, 0., 1.))
	prop.queue_redraw()


# During the stroke both gloves share the real cue's depth buffer. The
# existing mirrored mounts turn the two opposite wrist frames into proper
# rotations in bone space. Local +Y follows the fingers, +Z is the dorsum.
func _grip_pose(arm: Hose, item: Node, i: int, delta: float, dart: bool) -> void:
	var shaft: Vector3 = item.shaft_direction
	var right := shaft.cross(Vector3.UP).normalized()
	var ahead := Vector3.UP.cross(right)
	var up := right.cross(shaft)
	var unit := .32 if dart else (.60 if i == 0 else .54)
	arm.get_parent_node_3d().scale = Vector3(1. if i == 0 else -1., 1., 1.) * unit
	var frame: Basis
	var wrist: Vector3
	if i == 0:
		frame = Basis(right, ahead, Vector3.UP).rotated(Vector3.UP, .12).rotated(ahead, .13)
		wrist = item.bridge_point - right * .052 - ahead * .052 + Vector3.UP * .0435
	elif dart:
		# Pinch the barrel at the fingertips with the palm facing in.
		frame = Basis(-shaft, up, right)
		wrist = item.back_grip - frame * Vector3(.027, .1051, -.029) * unit * Hose.GLOVE_SCALE
	else:
		frame = Basis(shaft, -right, -up)
		wrist = item.back_grip + right * .054 - up * .026
	arm._target = wrist + frame.y * (Hose.PALM_FROM_WRIST * Hose.GLOVE_SCALE * unit)
	arm._drawing_seconds = maxf(delta, .001)
	arm.curl = .16 if i == 0 else .86
	arm._pose(wrist)
	var rig := arm.skeleton
	var local := rig.global_transform.affine_inverse()
	var pose := Transform3D(frame.scaled(Vector3.ONE * unit * Hose.GLOVE_SCALE), wrist)
	rig.set_bone_global_pose(arm._hand, local * pose)
	if i == 0:
		var thumb := arm._thumbs[0]
		# Seat the 9 mm radius shaft on the web. Open the thumb from
		# its base, then curl only the tip up alongside the wood.
		var tip := arm._thumbs[1]
		var open := Quaternion(Vector3.UP, .03) * Quaternion(Vector3.BACK, -.46)
		rig.set_bone_pose_rotation(thumb, open * rig.get_bone_rest(thumb).basis.get_rotation_quaternion())
		rig.set_bone_pose_rotation(tip, rig.get_bone_rest(tip).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, .99))
	else:
		# Oppose the thumb over the shaft, rather than leaving the
		# first phalanx buried in the wood on a closed fist.
		var root := arm._thumbs[0]
		var tip := arm._thumbs[1]
		var first := Vector3(.24, .50, -.84).normalized()
		var second := Vector3(-.28, .89, -.36).normalized()
		if dart:
			# Oppose the thumb pad across the index, then let it peel away.
			var opening := 0. if item.phase == item.Phase.AIM else 1.
			rig.set_bone_pose_position(root, Vector3(.037, .054, -.0288))
			first = Vector3(-.18, .55, -.81).normalized()
			second = Vector3(-.29 + .86*opening, .85, -.32).normalized()
		var rest := rig.get_bone_rest(root).basis
		var orient := Basis(Quaternion(rest.y.normalized(), first)) * rest
		rig.set_bone_pose_rotation(root, orient.get_rotation_quaternion())
		var distal := rig.get_bone_rest(tip).basis
		var end := Quaternion(distal.y.normalized(), orient.inverse() * second)
		rig.set_bone_pose_rotation(tip, end * distal.get_rotation_quaternion())
	for joint in 6:
		var digit := arm._fingers[joint]
		var bend := (.21 if joint % 2 == 0 else .08) if i == 0 else (1.38 if joint % 2 == 0 else 1.13)
		var fan := (float(joint / 2) - 1.) * .13 if i == 0 and joint % 2 == 0 else 0.
		if dart:
			bend = DART_PINCH[joint] if item.phase == item.Phase.AIM else DART_RELEASE[joint]
			fan = DART_FAN[joint]
		var rest := rig.get_bone_rest(digit).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(digit, rest * Quaternion(Vector3.BACK, fan) * Quaternion(Vector3.RIGHT, -bend))


func _animate(i: int, delta: float, walk: float) -> void:
	var side := -1. if i == 0 else 1.
	var swing := side * sin(stride) * walk
	var pos := Vector2(.15 + .035 * swing, .845 - .055 * swing + .012 * sin(time * 2.6 + i))
	var grip := .35 + .12 * sin(time * 3. + i)
	var tilt := .2 * swing
	var index := 0.
	var spread := 0.
	var drum := 0.
	var drawing := 1.
	var scale := .76
	var blend := 1. - exp(-delta * 12.) if time > 0. else 1.
	match gesture:
		"idle":
			# Tap an invisible pane, then offer a palms-up shrug.
			var t := fmod(idle, 13.)
			if t > 2. and t < 4.5 and i == 1:
				pos += Vector2(.10, -.15 + .027 * cos(t * 14.))
				grip = .92
				index = 1.
				tilt = -.65
			elif t > 5. and t < 7.5:
				drum = smoothstep(5., 5.3, t) * (1. - smoothstep(7.2, 7.5, t))
				pos += Vector2(.084, -.08 + .015 * sin(t * 7. + i)) * drum
				grip = .1
			elif t > 8. and t < 10.:
				pos.y -= .12 + .03 * sin(t * 9. + i)
				spread = .6
				tilt = 2.6
				grip = .06
		"wave", "point", "push":
			if i == 1:
				pos = Vector2(.23, .70)
				if gesture == "wave":
					var wave := sin(age * 10.) * (1. - smoothstep(1., 2., age))
					pos.x += .05 * wave
					tilt = wave
				index = 1. if gesture == "point" else 0.
				grip = .92 if index > 0. else .02
		"brace":
			if i == 1:
				pos = Vector2(1. - contact.x, contact.y)
				grip = 0.
				blend = 1. if age > .22 else blend
		"greet":
			if i == 1:
				var lift := sin(PI * minf(1., age / 1.1))
				pos += Vector2(.04 * sin(age * 14.), -.21) * lift
				tilt = lift * (.5 + .45 * sin(age * 14.))
				spread = lift
				grip = .02
		"shield":
			var shock := exp(-age * 2.5)
			pos += Vector2(.025 * sin(age * 21.) * shock, -.14 - .1 * shock)
			grip = .55 - .5 * shock
			tilt = -.9
			spread = .7
		"marvel":
			var rise := smoothstep(.0, .55, age) * (1. - smoothstep(1.6, 3., age))
			pos += Vector2(.06, -.16) * rise
			tilt = 2.75 * rise
			spread = .65 * rise
			grip = .04
		"listen":
			grip = .16
			pos.y += .02
		"reply":
			if i == 1:
				var nod := sin(minf(age * 2., 1.) * PI)
				pos.y -= .14 * nod
				match speaker:
					"cam_ortiz", "evelyn_marsh":
						tilt = 2.7
						spread = nod
						grip = .05
					"lena_ortiz", "juno_kells":
						index = nod
						tilt = -.5
						grip = .88
					_:
						tilt = 1.4
						grip = .94
		"catch":
			tilt = 2.9
			pos.y -= .12 + .04 * sin(age * 3. + i)
			grip = .12
		"umbrella", "inspect":
			if i == 1:
				var whip := 1. - smoothstep(.04, .25, age)
				pos = Vector2(.15 - .05 * whip, .79 + .012 * sin(age * 5.) + .14 * whip)
				grip = 1.
				tilt = 1.4
		"wind":
			# The free hand winds furiously while the other holds the watch.
			if i == 0:
				pos += Vector2(.055 * cos(age * 8.), -.10 + .065 * sin(age * 8.))
				index = 1.
			else:
				pos = Vector2(.16, .80 + .012 * sin(age * 6.))
				tilt = 1.45
			grip = .9
		"lens":
			pos = Vector2(.12, .70)
			grip = .7
			tilt = 1.2
		"fall":
			var street: Node = demo.street_scene
			var fall := minf(street.elapsed / Street.FALL_SECONDS, 1.) if street.phase == Street.Phase.FALL else 1.
			var beat: float = fall * 9. + street.elapsed * 3.2 + i * 2.2
			pos = Vector2(.295 - .065 * cos(beat), .61 - .12 * sin(beat) - street.spring * .27)
			grip = .45 - street.spring * .3
			scale = 1.
			# Only the shock drawings tick on twos. Camera, body, IK and
			# rebound always use their own continuous clocks.
			var pose: Array = SHOCK if street.phase == Street.Phase.FALL else IMPACT
			var frame := floori(street.elapsed * 12.)
			if frame < pose.size():
				drawing = pose[frame]
				spread = 1. - smoothstep(2., float(pose.size()), float(frame))
				grip *= 1. - spread
				pos.y -= .065 * spread
				blend = 1. - exp(-delta * 24.)
		"beat", "frame":
			var bar: Node = demo.bar_scene
			var pulse := 0.
			if bar.act == Bar.Act.LIVE:
				pulse = bar.session._feel.pulse(bar.session._transport._seconds)
			if gesture == "frame":
				scale = .63
				pos = Vector2(.10, .85 - .025 * pulse)
				index = 1.
				grip = 1.
				tilt = -.75
			else:
				pos.y -= .09 * pulse
				grip = .3 + .6 * pulse
				index = float(i)
		"bravo":
			pos = Vector2(.062, .854 + .043 * sin(age * 10. + i))
			scale = .57
			grip = .95
		"menu", "read":
			pos = Vector2(.075, .84)
			scale = .58
		"darts":
			pos = Vector2(.16, .785 + .01*sin(time*3.))
			tilt = -.54
			grip = .63
			index = 1.
			scale = .64
		"cue":
			scale = .60
	if gesture in ["idle", "point", "wave", "reply", "push"]:
		pos += Vector2(-side * sway.x, sway.y)
	var arm := arms[i]
	var mount := arm.get_parent_node_3d()
	var size := lerpf(absf(mount.scale.y), scale, blend)
	mount.scale = Vector3(-side, 1., 1.) * size
	if i == 1: pos.x = 1. - pos.x
	arm._target = arm._target.lerp(camera.project_position(Vector2(view.size) * pos, .66), blend)
	arm.curl = lerpf(arm.curl, grip, blend)
	if gesture != "cue": arm.clock += delta
	if (gesture == "brace" and i == 1) or gesture == "cue":
		# Cancel the rig's rhythmic bob while maintaining the contact mark.
		arm._target.y -= Hose.GLOVE_BOB * arm.beat() * size * blend
	arm._drawing_seconds = maxf(delta, .001)
	arm._pose()
	roll[i] = lerpf(roll[i], tilt, blend)
	point[i] = lerpf(point[i], index, blend)
	var rig := arm.skeleton
	var palm := rig.get_bone_global_pose(arm._hand)
	palm.basis *= Basis(Vector3.UP, roll[i])
	# Quick rubbery squash at contact, a stretch and a damped return.
	if gesture in ["wave", "bravo", "brace", "push", "fall", "reply", "wind"]:
		var stretch := drawing if gesture == "fall" else 1. - .21 * sin(age * 26.) * exp(-age * 5.)
		palm.basis = palm.basis.scaled_local(Vector3(1. / sqrt(stretch), stretch, 1.))
	rig.set_bone_global_pose(arm._hand, palm)
	for joint in 2:
		var bone := arm._fingers[joint]
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(rest, point[i]))
	if spread > 0. or drum > 0.:
		# Three beats, two, three. The other hand answers a quaver later.
		for finger in 3:
			var digit := arm._fingers[finger * 2]
			var phase := fposmod(idle * 8. - TAP_OFFSETS[finger] - i, 8.)
			var tap := drum * sin(PI * minf(1., phase / 2.))
			var fan := Quaternion(Vector3.BACK, (finger - 1.) * .34 * spread)
			var bend := Quaternion(Vector3.RIGHT, .22 * spread - .83 * tap)
			rig.set_bone_pose_rotation(digit, rig.get_bone_pose_rotation(digit) * fan * bend)


# Lock to a real surface only in ordinary first-person exploration. Drop
# contact as soon as the player backs away or turns past the reach limit.
func _physics_process(_delta: float) -> void:
	if gesture not in ["idle", "brace"] or not is_instance_valid(demo.player):
		return
	var eye: Camera3D = demo.player.camera
	if not eye.current: return
	if pin.is_finite():
		if eye.global_position.distance_to(pin) > 1.2:
			pin = Vector3.INF
		return
	var ray := eye.project_ray_normal(eye.get_viewport().get_visible_rect().size * Vector2(.64, .61))
	var origin := eye.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * .92, 1, [demo.player.get_rid()])
	var surface := eye.get_world_3d().direct_space_state.intersect_ray(query)
	if not surface.is_empty() and absf(surface.normal.y) < .65:
		pin = surface.position


# Silent sight gags. Draw behind the knuckles using the actual animated palm.
func _draw_prop() -> void:
	if gesture not in ["umbrella", "inspect", "wind"] or arms.size() != 2: return
	var screen := get_viewport().get_visible_rect().size
	var palm := camera.unproject_position(arms[1].palm_position()) * screen / Vector2(view.size)
	var pop := smoothstep(.04, .26, age) + .14 * sin(18. * age) * exp(-age * 4.)
	if pop < .01: return
	var smear := 1. - smoothstep(.05, .24, age)
	var shape := Vector2(1. - .38 * smear, 1. + .55 * smear)
	prop.draw_set_transform(palm, .12 * sin(time * 3.) + .42 * smear, shape * screen.y / 720. * pop)
	var ink := Color.BLACK
	var gold := Color("#f4c663")
	if gesture == "wind":
		var dial := Vector2(0, -70)
		prop.draw_line(dial, Vector2.ZERO, ink, 14., true)
		prop.draw_line(dial, Vector2.ZERO, gold, 8., true)
		prop.draw_circle(dial + Vector2.UP * 54., 8., ink, true, -1., true)
		prop.draw_circle(dial + Vector2.UP * 54., 5., gold, true, -1., true)
		for radius: int in [53, 49, 43, 41]:
			var color := ink
			if radius == 49: color = gold
			if radius == 41: color = Color("#f4efe6")
			prop.draw_circle(dial, radius, color, true, -1., true)
		for hour in 12:
			var mark := Vector2.from_angle(hour * TAU / 12.)
			prop.draw_line(dial + mark * 32., dial + mark * 38., ink, 3., true)
		var sign_time := -1. if demo._travel_target < demo._travel_start else 1.
		prop.draw_line(dial, dial + Vector2.UP.rotated(age * 2. * sign_time) * 21., ink, 5., true)
		prop.draw_line(dial, dial + Vector2.UP.rotated(age * 24. * sign_time) * 31., Color("#c92c54"), 3., true)
		prop.draw_circle(dial, 4., ink, true, -1., true)
	elif gesture == "inspect":
		var centre := Vector2(0, -102)
		prop.draw_line(Vector2.ZERO, Vector2(0, -56), ink, 18., true)
		prop.draw_line(Vector2.ZERO, Vector2(0, -56), gold, 9., true)
		prop.draw_arc(centre, 46., 0., TAU, 64, ink, 11., true)
		prop.draw_arc(centre, 46., 0., TAU, 64, gold, 5., true)
		prop.draw_circle(centre, 41., Color("#77cfcf68"), true, -1., true)
		prop.draw_arc(centre, 32., 3.32, 4.48, 24, Color.WHITE, 6., true)
		prop.draw_circle(centre + Vector2(7,-32), 3., Color.WHITE)
	else:
		prop.draw_line(Vector2.ZERO, Vector2(0, -162), ink, 10., true)
		prop.draw_line(Vector2.ZERO, Vector2(0, -162), gold, 4., true)
		var top := Vector2(0,-151)
		for i in 4:
			var left := Vector2(-81 + 40.5 * i, -94)
			var right := left + Vector2(40.5, 0)
			var path := PackedVector2Array()
			for k in 17:
				var t := k / 16.
				path.append(top.bezier_interpolate(top + Vector2(left.x * .7, 0), left + Vector2(0,-38), left, t))
			for k in range(1,17):
				var t := k / 16.
				path.append(left.lerp(right,t) + Vector2.UP * sin(t * PI) * 9.)
			for k in range(1,17):
				var t := k / 16.
				path.append(right.bezier_interpolate(right + Vector2(0,-38), top + Vector2(right.x * .7,0), top, t))
			prop.draw_colored_polygon(path, Color("#e93762") if i % 2 == 0 else Color("#ffdfab"))
			prop.draw_polyline(path, ink, 4., true)
