extends Node3D
## First-person practice on the fitted Harukiya table. Ball centres, baize
## height and the six pocket mouths use the native Blender table's frame.
const CENTRE := Vector3(-7.4, -2.0275, 31.25)
const RAD := .0275
const RAIL := Vector2(.85, .50)
const MOUTH := Vector2(.84, .49)
const POCKET_RADIUS := .058
const ROLL_DECEL := .42
const DEVICE := preload("res://showcase/input_device.gd")

var player: PlayerController
var table: Node3D
var cue: MeshInstance3D
var cue_home: Transform3D
var rack_tip: Vector3
var rack_direction: Vector3
var balls: Array[MeshInstance3D] = []
var homes: Array[Transform3D] = []
var starts: Array[Vector2] = []
var centres: Array[Vector2] = []
var speeds: Array[Vector2] = []
var drops: Array[float] = []
var spin: Array[Basis] = []
var panel := CanvasLayer.new()
var help := Label.new()
var pair
var held := false
var drawing := false
var power := 0.0
var bearing := 0.0
var pad := false
var rolling := false
var stroke := 0.0
var eye_home := Transform3D.IDENTITY
var eye_fov := 74.
var shot_origin := Vector2.ZERO
var bridge_point := Vector3.ZERO
var back_grip := Vector3.ZERO
var shaft_direction := Vector3.FORWARD
var count := 0
var versus := false
var opponent := false
var manual_pull := false
var finished := false
var points := [0,0]
var turn_time := 0.
var start_count := 0
var plan := Vector2.ZERO
var practice := {}
var clack := AudioStreamPlayer3D.new()

func setup(world: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	player = viewer
	var room := world.bar_region
	table = room.get_node("RetainedBarGeometry/BarPool")
	cue = room.destination.get_node("Architecture/F01_retail_bar_destination_Destination_PoolCue_cue")
	var original: Dictionary = room.destination.spec.relocations.pool.cue
	rack_tip = room.destination.to_global(GameBoot.b2g(original.p1))
	rack_direction = room.destination.to_global(GameBoot.b2g(original.p0)).direction_to(rack_tip)
	_fit_cue()
	cue_home = cue.transform
	balls.resize(5)
	for draw: MeshInstance3D in table.find_children("*", "MeshInstance3D", true, false):
		var part := str(draw.get_meta("bar_pool_part", ""))
		if part.begins_with("retail_bar_ball"):
			var id := int(part.trim_prefix("retail_bar_ball").get_slice("__",0))
			balls[id] = draw
	for ball in balls:
		homes.append(ball.transform)
		var local := table.to_local(ball.to_global(ball.get_aabb().get_center())) - CENTRE
		starts.append(Vector2(local.x,local.z))
		speeds.append(Vector2.ZERO)
		drops.append(0.)
		spin.append(Basis.IDENTITY)
	centres = starts.duplicate()
	# A short resin impact with two resonances, positioned at the contact.
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(1544)
	for frame in 772:
		var t := frame / 22050.
		var wave := sin(TAU * 1610. * t) * .60 + sin(TAU * 2670. * t) * .40
		pcm.encode_s16(frame * 2,roundi(28000. * wave * exp(-190. * t)))
	sample.data = pcm
	clack.stream = sample
	clack.max_polyphony = 3
	clack.unit_size = 1.5
	add_child(clack)
	panel.layer = 116
	add_child(panel)
	panel.add_child(help)
	help.draw.connect(_draw_stroke)
	# Keep the grip, cue stroke and score in separate parts of the frame.
	help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	help.offset_top = 18
	help.offset_bottom = 90
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	help.add_theme_constant_override("outline_size",6)
	panel.hide()
	set_physics_process(false)

# Replace only the fitted cue's visual. Its authored rack endpoints still
# own pickup, put-down and the axis used by the stroke.
func _fit_cue() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var data := FileAccess.get_file_as_bytes("res://showcase/house_cue.glb")
	if doc.append_from_buffer(data, "", state) != OK:
		push_error("Cannot decode house cue")
		return
	var model := doc.generate_scene(state)
	var part := model.find_child("HarukiyaCue", true, false) as MeshInstance3D
	if not part:
		model.free()
		push_error("Missing turned cue mesh")
		return
	cue.mesh = part.mesh
	model.free()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://showcase/house_cue.gdshader")
	finish.set_shader_parameter("walnut", preload("res://assets/building/textures/T_library_furniture_walnut_albedo.png"))
	finish.set_shader_parameter("grain_normal", preload("res://assets/building/textures/T_library_furniture_walnut_normal.png"))
	finish.set_shader_parameter("grain_rough", preload("res://assets/building/textures/T_library_furniture_walnut_rough.png"))
	cue.material_override = finish
	cue.global_transform = Transform3D(Basis(Quaternion(Vector3.BACK, rack_direction)), rack_tip)


func _point(at: Vector2) -> Vector3:
	return table.to_global(CENTRE + Vector3(at.x,0,at.y))

func aim_target() -> String:
	if held: return ""
	var camera := player.camera
	var eye := camera.global_position
	var ray := -camera.global_basis.z
	var local_eye := table.to_local(eye) - CENTRE
	var local_ray := table.global_basis.inverse() * ray
	var target := Vector3.INF
	if local_ray.y < -.01:
		var distance := -local_eye.y / local_ray.y
		var crossing := local_eye + local_ray * distance
		if distance > 0 and distance < 2.6 and absf(crossing.x) < 1.0 and absf(crossing.z) < .65:
			target = eye + ray * distance
	if not target.is_finite():
		for distance: float in [.12,.4,.72,1.0]:
			var wood := rack_tip - rack_direction * distance
			var gap := wood - eye
			if gap.length() < 2.5 and gap.normalized().dot(ray) > .992:
				target = wood
				break
	if not target.is_finite(): return ""
	var query := PhysicsRayQueryParameters3D.create(eye,target,1,[player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and eye.distance_to(hit.position) < eye.distance_to(target) - .13:
		return ""
	return "Pick up pool cue"

func play_akane() -> void:
	# Preserve the practice rack across a separate race to three.
	practice = {"centres":centres.duplicate(),"spin":spin.duplicate(),"drops":drops.duplicate(),"count":count}
	versus = true
	points = [0,0]
	_rack()
	start_count = 0
	_open()


func interact() -> void:
	if held or aim_target().is_empty(): return
	_open()


func _open() -> void:
	if count == 4 and not rolling: _rack()
	eye_home = player.camera.transform
	eye_fov = player.camera.fov
	held = true
	shot_origin = centres[0]
	var near_side := table.to_local(player.global_position) - CENTRE
	bearing = atan2(shot_origin.y - near_side.z, shot_origin.x - near_side.x)
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	panel.show()
	refresh_input_hint(DEVICE.is_pad())
	set_physics_process(true)
	_present()

func is_open() -> bool:
	return held

# A pocket, two balls and a moving cue. Keep the sign clear of scores
# and never cover the first-person sight line on small windows.
func _draw_stroke() -> void:
	if opponent or finished or count == 4 or (pair and pair.invitation):
		return
	var width := help.get_theme_font("font").get_string_size(
		help.text.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1,
		help.get_theme_font_size("font_size")
	).x
	if help.size.x - width < 330.:
		return
	var ink := Color("130f1df0")
	var gold := Color("f8c777")
	var mint := Color("64e4cc")
	var pull := power if drawing else 0.
	help.draw_rect(Rect2(15, -5, 132, 29), ink)
	help.draw_line(Vector2(34 - pull * 13, 7), Vector2(60 - pull * 13, 7), gold, 3.)
	help.draw_circle(Vector2(69, 7), 5., Color("fff6dc"), true, -1., true)
	help.draw_circle(Vector2(85, 7), 5., Color("ef725e"), true, -1., true)
	help.draw_line(Vector2(94, 7), Vector2(114, 7), mint, 2.)
	for side in [-1, 1]:
		help.draw_line(Vector2(109, 7 + 4 * side), Vector2(114, 7), mint, 2., true)
	help.draw_arc(Vector2(128, 7), 7., 0., TAU, 20, gold, 2., true)
	help.draw_rect(Rect2(22, 18, 117, 3), Color("635454"))
	if drawing:
		help.draw_rect(Rect2(22, 18, 117 * pull, 3), mint)


func refresh_input_hint(use_pad: bool) -> void:
	pad = use_pad
	help.queue_redraw()
	var instruction := (
		"Right stick   Aim   ·   Hold A for power   ·   Let go to shoot   ·   B   Leave"
		if pad else
		"Mouse   Aim   ·   Hold left click for power   ·   Let go to shoot   ·   E / Esc   Leave"
	)
	if count == 4 and not rolling:
		instruction = (
			"A   Play again   ·   B   Leave"
			if pad
			else "Click   Play again   ·   E / Esc   Leave"
		)
	if not versus: instruction += "   ·   Start   Pause" if pad else "   ·   P   Pause"
	help.text = (
		"%s   ·   %d / 4\n%s"
		% ["White ball went in" if drops[0] > 0 else "Sink all 4 balls", count, instruction]
	)
	if versus:
		var status := "Your turn" if not opponent else "Akane’s turn"
		if finished:
			status = "You win" if points[0]>=3 else "Akane wins"
			instruction = get_parent().games.invitation() if points[0]>=3 else "Akane   “Again sometime. I’ll still be better.”"
			instruction += (
				"   ·   X   Games   ·   B   Leave" if pad else "   ·   R   Games   ·   Esc   Leave"
			)
		elif opponent:
			instruction = "Take turns. If the white ball goes in, the shot scores 0."
		if not finished: instruction += "   ·   Start   Pause" if pad else "   ·   P   Pause"
		help.text = (
			"You  %d    ·    Akane  %d    ·    Sink 3 to win    ·    %s\n%s"
			% [points[0], points[1], status, instruction]
		)
	if drawing:
		help.text += "   %d%%" % roundi(power * 100.)
	if pair and not versus:
		if pair.invitation: help.text = pair.caption()
		else: help.text += "\n" + pair.caption()

func handle_overlay_input(event: InputEvent) -> bool:
	if not held: return false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E,KEY_ESCAPE] or DEVICE.is_pad_back(event):
		put_down()
		return true
	if DEVICE.is_pause(event):
		put_down()
		get_parent().pause_requested.emit()
		return true
	if pair and not versus:
		if pair.has_method("cycle_target") and (event is InputEventKey and event.keycode == KEY_TAB or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y) and event.is_pressed() and not event.is_echo():
			pair.cycle_target()
			return true
		if (event is InputEventKey and (event.keycode == KEY_F9 or event.physical_keycode == KEY_F9) or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X) and event.is_pressed() and not event.is_echo():
			pair.toggle()
			return true
		if pair.locked(): return true
	if opponent or finished: return true
	if event is InputEventMouseMotion:
		if drawing:
			if absf(event.screen_relative.y) >= 2.: manual_pull = true
			if manual_pull: power = clampf(power + event.screen_relative.y * .004,0.06,1.)
			refresh_input_hint(false)
		else:
			bearing += event.screen_relative.x * .0035 * preload("res://showcase/preferences.gd").gain()
		return true
	var trigger: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A
	if trigger:
		if event.is_pressed() and not rolling:
			if count == 4:
				_rack()
			else:
				drawing = true
				power = .12
				manual_pull = false
		elif not event.is_pressed() and drawing:
			drawing = false
			if pair and pair.active:
				pair.strike()
				return true
			speeds[0] = Vector2.from_angle(bearing) * lerpf(.22,2.25,power)
			rolling = true
			stroke = .22
			_impact(centres[0], power, 1.08)
		refresh_input_hint(DEVICE.is_pad())
	return true

func put_down() -> void:
	if not held: return
	if pair: pair.cancel()
	held = false
	if versus:
		versus = false
		opponent = false
		finished = false
		rolling = false
		stroke = 0.
		centres = practice.centres
		spin = practice.spin
		drops = practice.drops
		count = practice.count
		for i in balls.size():
			speeds[i] = Vector2.ZERO
			balls[i].show()
			_draw_ball(i)
		practice.clear()
	drawing = false
	power = 0.
	cue.transform = cue_home
	cue.show()
	player.camera.transform = eye_home
	player.camera.fov = eye_fov
	player.set_physics_process(true)
	panel.hide()
	set_physics_process(rolling)

func _rack() -> void:
	count = 0
	for i in balls.size():
		_reset_ball(i)
	shot_origin = centres[0]
	refresh_input_hint(pad)

func _reset_ball(i: int) -> void:
	var place := starts[i]
	if i == 0:
		# A scratch respots on clear baize even if another ball occupies the mark.
		for attempt in 33:
			var free := true
			for other in range(1,balls.size()):
				if drops[other] == 0 and place.distance_to(centres[other]) < RAD * 2.1: free = false
			if free: break
			place = Vector2(-.63 + .14 * (attempt % 10), -.30 + .15 * floori(attempt / 10.))
	centres[i] = place
	drops[i] = 0.
	speeds[i] = Vector2.ZERO
	spin[i] = Basis.IDENTITY
	balls[i].show()
	_draw_ball(i)

func _opponent_shot() -> Vector2:
	# Rank contact lines to the six pockets. A blocked line is still a
	# legal safety shot when there is no straight pot.
	var best := INF
	var shot := Vector2.RIGHT
	for i in range(1,balls.size()):
		if drops[i]>0: continue
		for x in [-1.,0.,1.]:
			for y in [-1.,1.]:
				var mouth := Vector2(x*MOUTH.x,y*MOUTH.y)
				var out := centres[i].direction_to(mouth)
				var contact := centres[i]-out*RAD*2.
				var approach := centres[0].direction_to(contact)
				var alignment := out.dot(approach)
				var run := centres[0].distance_to(contact)
				var far := centres[i].distance_to(mouth)
				var cost := run*.38+far+.8*(1.-alignment)
				for j in range(1,balls.size()):
					if j==i or drops[j]>0: continue
					for line in [[centres[0],contact],[centres[i],mouth]]:
						if Geometry2D.get_closest_point_to_segment(centres[j],line[0],line[1]).distance_to(centres[j]) < RAD*2.: cost += 3.
				if cost>=best: continue
				best = cost
				var speed := sqrt(2.*ROLL_DECEL*(run+far/maxf(.16,alignment*alignment))+.45)
				# Give the opening break more scatter and ease off when ahead.
				var spread := .048 if points[1] == 0 or points[1] > points[0] else .024
				shot = approach.rotated(randf_range(-spread,spread))*minf(2.2,speed)
	return shot


func _settle_turn(scratch: bool) -> void:
	var who := 1 if opponent else 0
	if not scratch: points[who] += count-start_count
	if points[who]>=3:
		finished = true
		if who==0: get_parent().games.record_win("pool")
		return
	if count==4: _rack()
	start_count = count
	opponent = not opponent
	power = 0.
	if opponent:
		plan = _opponent_shot()
		turn_time = 1.45


func _physics_process(delta: float) -> void:
	if held and pair and pair.invitation:
		pair.tick(delta)
		if pair.frozen: return
	if held and opponent and not rolling and not finished:
		turn_time -= delta
		bearing = lerp_angle(bearing,plan.angle(),1.-exp(-delta*6.))
		drawing = true
		power = smoothstep(.8,.08,turn_time)
		if turn_time <= 0.:
			bearing = plan.angle()
			drawing = false
			speeds[0] = plan
			_impact(centres[0],.75,1.)
			rolling = true
			stroke = .22
	elif held and not finished and not (pair and pair.locked()):
		if drawing and (pad or not manual_pull):
			power = minf(1.,power + delta * .85)
			refresh_input_hint(pad)
		elif not drawing:
			bearing += Input.get_axis("look_left","look_right") * delta * 1.9
	if rolling and not (pair and pair.active and pair.seat == 1):
		# Limit travel per substep to less than a ball radius, so a fast break
		# cannot tunnel through a ball or skip a pocket between ticks.
		var steps := maxi(1,ceili(delta / .006))
		for step in steps: _step(delta / steps)
		rolling = false
		for i in balls.size():
			if speeds[i] != Vector2.ZERO or (drops[i] > 0 and drops[i] < 1): rolling = true
			_draw_ball(i)
		if not rolling:
			var scratch := drops[0] > 0
			if scratch: _reset_ball(0)
			if versus: _settle_turn(scratch)
			if pair and pair.active: pair.settled()
			shot_origin = centres[0]
			refresh_input_hint(pad)
			if not held: set_physics_process(false)
	if held:
		stroke = maxf(0.,stroke-delta)
		_present()

func _step(dt: float) -> void:
	for i in balls.size():
		if drops[i] > 0:
			drops[i] = minf(1.,drops[i] + dt * 4.)
			continue
		if speeds[i] == Vector2.ZERO: continue
		var travel := speeds[i] * dt
		centres[i] += travel
		var axis := Vector3(travel.y,0,-travel.x).normalized()
		spin[i] = Basis(axis,travel.length() / RAD) * spin[i]
		speeds[i] = speeds[i].move_toward(Vector2.ZERO, ROLL_DECEL * dt)
		var p := centres[i]
		var pocket := Vector2(0 if absf(p.x) < .3 else signf(p.x) * MOUTH.x,signf(p.y) * MOUTH.y)
		if p.distance_to(pocket) <= POCKET_RADIUS:
			_impact(pocket,speeds[i].length(),.46)
			drops[i] = .001
			centres[i] = pocket
			speeds[i] = Vector2.ZERO
			if i != 0: count += 1
			refresh_input_hint(pad)
			continue
		var limit := RAIL - Vector2.ONE * RAD
		if absf(p.x) > limit.x:
			_impact(p,absf(speeds[i].x),.60)
			centres[i].x = signf(p.x) * limit.x
			speeds[i].x = -signf(p.x) * absf(speeds[i].x) * .82
		if absf(p.y) > limit.y:
			_impact(p,absf(speeds[i].y),.60)
			centres[i].y = signf(p.y) * limit.y
			speeds[i].y = -signf(p.y) * absf(speeds[i].y) * .82
	for i in balls.size():
		if drops[i] > 0: continue
		for j in range(i+1,balls.size()):
			if drops[j] > 0: continue
			var gap := centres[j] - centres[i]
			var length := gap.length()
			if length >= 2. * RAD or length <= .000001: continue
			var normal := gap / length
			var correction := normal * (2. * RAD - length) * .5
			centres[i] -= correction
			centres[j] += correction
			var impact := (speeds[i] - speeds[j]).dot(normal)
			if impact > 0:
				_impact(centres[j],impact,1.)
				speeds[i] -= normal * impact * .97
				speeds[j] += normal * impact * .97

func _impact(at: Vector2, strength: float, pitch: float) -> void:
	if strength < .09: return
	clack.global_position = _point(at)
	clack.volume_db = lerpf(-27.,-11.,clampf(strength / 1.6,0.,1.))
	clack.pitch_scale = pitch
	clack.play()

func _draw_ball(i: int) -> void:
	var ball := balls[i]
	if drops[i] >= 1:
		ball.hide()
		return
	var home_centre := CENTRE + Vector3(starts[i].x,0,starts[i].y)
	var moved := CENTRE + Vector3(centres[i].x,-.17 * drops[i] * drops[i],centres[i].y)
	var in_table := Transform3D(spin[i],moved - spin[i] * home_centre)
	ball.global_transform = table.global_transform * in_table * table.global_transform.affine_inverse() * ball.get_parent_node_3d().global_transform * homes[i]

func _present() -> void:
	var forward := table.global_basis * Vector3(cos(bearing),0,sin(bearing))
	var origin := _point(shot_origin)
	var viewing := origin - forward * 1.08 + Vector3.UP * .64
	# Watch the reply from the rail, with the same physical grip on the shaft.
	if opponent:
		viewing += forward.cross(Vector3.UP)*-.47 + Vector3.UP*.16
	var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * .10,viewing,1,[player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): viewing = (hit.position as Vector3) + (hit.normal as Vector3) * .08
	player.camera.global_position = viewing
	player.camera.look_at(origin + forward * (-.11 if opponent else .035), Vector3.UP)
	player.camera.fov = 63.
	# The palm stays on the cloth. Slide the shaft through a fixed V between
	# thumb and forefinger instead of translating its whole line on draw.
	var aim := (forward - Vector3.UP * .095).normalized()
	shaft_direction = aim
	var travel := (.15 * power if drawing else 0.) - sin(stroke / .22 * PI) * .085
	var tip := origin - aim * (.072 + travel)
	bridge_point = origin - forward * .285 - Vector3.UP * RAD
	back_grip = tip - aim * .435
	var original := cue.get_parent_node_3d().global_transform * cue_home
	var turn := Basis(Quaternion(rack_direction,aim))
	cue.global_transform = Transform3D(turn,tip - turn * rack_tip) * original
	cue.visible = not finished and (not rolling or stroke > 0)
	if pair and pair.watching(): pair.spectate()
