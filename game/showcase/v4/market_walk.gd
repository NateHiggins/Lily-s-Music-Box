extends "res://showcase/ward_guide.gd"
## The stairways and the west arch have no nodes on the street survey.
## Use the walked line here and our own reverse field out in the ward.
const Device = preload("res://showcase/input_device.gd")
const NAMES = ["", "Loading Yard", "Night Market"]
const PLAZA = [
	Vector3(79, 16.68, 5.9),
	Vector3(61, 16.68, 6),
	Vector3(61, 16.68, 3.225),
	Vector3(67.2, 14.03, 3.225),
	Vector3(67.2, 14.03, 4.775),
	Vector3(61, 11.38, 4.775),
	Vector3(61, 11.38, 6),
	Vector3(30.8, 11.38, 6),
	Vector3(30.8, 11.38, 3.225),
	Vector3(36.97, 8.79, 3.225),
	Vector3(36.97, 8.79, 4.775),
	Vector3(30.8, 6.2, 4.775),
	Vector3(30.8, 6.2, -5.75),
	Vector3(37.8, 3.1, -5.75),
	Vector3(37.8, 3.1, -4.2),
	Vector3(30, 0, -4.2)
]
const ARCADE = [
	Vector3(26, 0, -14),
	Vector3(26, -.1, 8),
	Vector3(14, -.1, 8),
	Vector3(14, 0, 49.355),
	Vector3(-2, -.02, 49.355),
	Vector3(-2, -.02, 50),
	Vector3(-36, -.16, 50)
]
const POST = [
	Vector3(-35.18, -.16, 43),
	Vector3(-36, -.16, 43),
	Vector3(-36, -.16, 50),
	Vector3(-36, -.16, 58),
	Vector3(-150, -1.85, 58),
	Vector3(-150, -1.88, 178),
	Vector3(-161, -2.04, 178),
	Vector3(-161, -2.04, 177.18)
]
var stop = 0
var platform = false
var invitation = 0.
var approach = []
var delivery = []
var leg = ""
var surface = ""
var detour = false


func open_air(demo):
	var street = demo.street_scene
	return (
		demo.bill.visible
		and not demo.bill.menu
		and not demo.bill.tucked()
		and not demo.bill.shared_card()
		and not demo._closing
		and not get_tree().paused
		and not street.zoom
		and not street.subway.inside
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	)


func toggle(event, demo):
	var key = event is InputEventKey and (event.keycode == KEY_P or event.physical_keycode == KEY_P)
	var pad = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_SHOULDER
	if not (key or pad) or not event.is_pressed() or event.is_echo():
		return false
	var street = demo.street_scene
	if (
		demo.district() not in ["street", "overlook"]
		or street.phase != street.Phase.WALK
		or not open_air(demo)
		or demo.cinema.gameplay_binding(event)
		or street._reading_bill()
		or street.passage_age >= 0.
		or street.songpost.armed > 0.
	):
		return false
	Device.observe(event)
	stop = (stop + 1) % 3
	invitation = 0.
	target = -1
	tail = 0
	cooldown = 0.
	ready_path = false
	route.clear()
	hide()
	if stop:
		if approach.is_empty():
			var rail = ward.railway
			if is_instance_valid(rail.cab):
				for point in PLAZA:
					approach.append(ward.to_local(rail.to_global(point)))
			approach.append_array(ARCADE)
		delivery = POST.duplicate()
		if stop == 1:
			delivery.reverse()
	return true


func offer():
	return Device.pick("P", "LB") + "   Songpost walk   ·   Loading Yard → Night Market"


func advance(desk, p, delta):
	var demo = desk.town
	var zone = demo.district()
	var upper = (
		zone == "street"
		and p.y > 15.
		and ward.railway.cab
		and (ward.railway.to_local(demo.player.global_position).distance_to(PLAZA[0]) < 11.)
	)
	if upper and not platform and not stop:
		invitation = 5.
	platform = upper
	invitation = maxf(0., invitation - delta)
	if not stop:
		return
	if (
		zone not in ["street", "arcade"]
		or not open_air(demo)
		or calls.guide.freight_stop
		or calls.letter_to
	):
		cooldown = 0.
		hide()
		return
	if zone == "arcade" and demo.bar_scene.post.encore.gesture() in ["cabinet", "menu", "inspect"]:
		cooldown = 0.
		hide()
		return
	cooldown -= delta
	if cooldown > 0. and surface == zone and last_pos.distance_squared_to(p) < .36:
		return
	surface = zone
	last_pos = p
	cooldown = .09
	ready_path = false
	route.clear()
	hide()
	if p.distance_to(delivery.back()) < .64:
		leg = "Face the keys"
		return
	# Compare distances in three dimensions. Each landing sits directly
	# above another part of the walk, with a different outbound turn.
	var best = 2.1 * 2.1
	var path = []
	var index = 0
	for line in [delivery, approach]:
		for i in range(1, line.size()):
			var q = Geometry3D.get_closest_point_to_segment(p, line[i - 1], line[i])
			var gap = p.distance_squared_to(q)
			if gap < best:
				best = gap
				path = line
				index = i
	detour = path.is_empty()
	if detour:
		if zone == "arcade":
			leg = "Main aisle   ·   Take the west arch"
		elif p.y > 1.:
			leg = "Take the stairs marked STREET"
		else:
			leg = ""
			if target < 0:
				begin(delivery.back())
			if cursor < tail:
				expand()
				cooldown = .025
			follow(p)
		return
	route = PackedVector3Array(path.slice(index))
	if path == approach:
		route.append_array(PackedVector3Array(delivery.slice(delivery.find(ARCADE.back()) + 1)))
	while route.size() > 1 and p.distance_to(route[0]) < .35:
		route.remove_at(0)
	ahead = route[0]
	remaining = maxf(.51, p.distance_to(ahead))
	ready_path = true
	leg = ""
	if p.y > 1.:
		leg = "Downstairs" if ahead.y < p.y - .25 else "Street exit"
	elif ahead == ARCADE[3]:
		leg = "Right at the west arch" if remaining < 9. else "Walk through Vantry Arcade"
	elif ahead == ARCADE[4]:
		leg = "West arch"
	draw_notes(p)


func caption(desk, pinned):
	var demo = desk.town
	if not stop and (not platform or invitation <= 0. or pinned):
		return ""
	if not open_air(demo) or desk.hint or calls.guide.freight_stop or calls.letter_to:
		return ""
	var local = ward.railway.link
	if local and local.available and local.ticket >= 0:
		return ""
	if not stop:
		return "Eastern Plaza   ·   " + offer()
	var zone = demo.district()
	if zone == "overlook":
		return NAMES[stop] + "   ·   Take the train to Eastern Plaza"
	if zone == "arcade":
		var arcade = demo.bar_scene.post.encore
		# In the aisle the directory and visiting-machine list are passive.
		# Retain focus for a real cabinet, shop window, ledger or creature.
		if (
			arcade.gesture() != "idle"
			or arcade.post.creatures.aim_target() == "Tardi"
			or arcade.shops.inside(arcade.to_local(demo.player.global_position))
			or (detour and arcade.shops.hint)
		):
			return ""
	elif zone == "street":
		var road = demo.street_scene
		if (
			road.phase != road.Phase.WALK
			or road._reading_bill()
			or calls.nearby
			or road.grocery.close_by
			or road.house.door
			or ward.blocks.tip_ready()
			or road._near_leaf()
			or road._near_arcade()
		):
			return ""
	else:
		return ""
	var text = NAMES[stop] + "   ·   "
	if ready_path:
		text += direction()
		if leg:
			text += "   ·   " + leg
	elif leg:
		text += leg
	else:
		text += "Finding the path" if cursor < tail else "Go back to the street"
	if zone == "street" and (pinned or desk.active or platform):
		text += (
			"   ·   " + Device.pick("P", "LB") + ("   Night Market" if stop == 1 else "   End walk")
		)
	return text


# Flat enamel chevrons, with no collision or shadows. Project only the next
# few steps and keep them on the indicated flight, even over a lower walk.
func draw_notes(at):
	if markers.is_empty():
		var mesh = BoxMesh.new()
		mesh.size = Vector3(.225, .016, .057)
		var ink = StandardMaterial3D.new()
		ink.albedo_color = Color("63e6cc")
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = ink
		for j in 5:
			var arrow = Node3D.new()
			add_child(arrow)
			for s in [-1, 1]:
				var side = MeshInstance3D.new()
				side.mesh = mesh
				side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				arrow.add_child(side)
				side.position.x = .081 * s
				side.rotation.y = -.66 * s
			markers.append(arrow)
	for arrow in markers:
		arrow.hide()
	var prev = at
	var count = 0
	var camera = get_viewport().get_camera_3d()
	var screen = get_viewport().get_visible_rect().size
	for point in route:
		if detour:
			point.y = at.y
		if count >= markers.size():
			break
		var length = prev.distance_to(point)
		var forward = prev.direction_to(point)
		# Fixed spacing measured backwards from the next corner keeps
		# the paint still under the player's feet as they walk towards it.
		var first = floori((length - .46) / 1.74)
		for i in range(first, maxi(-1, first - 6), -1):
			if count >= markers.size():
				break
			var q = point - forward * (.46 + 1.74 * i)
			if q.distance_to(at) < .75:
				continue
			var hit = ward.trace(q + Vector3.UP * .65, q - Vector3.UP * .72)
			if not hit or hit.normal.y < .73:
				continue
			var spot = hit.position + Vector3.UP * .08
			# At a wide aspect ratio the nearest arrow can cut right
			# through the subtitle. Keep the caption strip clear.
			if camera and at.distance_squared_to(spot) < 16.:
				var world = ward.to_global(spot)
				if not camera.is_position_behind(world):
					var uv = camera.unproject_position(world) / screen
					if uv.y > .84 and absf(uv.x - .5) < .32:
						continue
			var arrow = markers[count]
			arrow.position = spot
			arrow.rotation.y = atan2(-forward.x, -forward.z)
			arrow.show()
			count += 1
		prev = point
		if prev.distance_to(at) > 9.:
			break
	visible = count > 0
