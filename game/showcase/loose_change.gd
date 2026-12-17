extends Node3D
## Spare change belongs to this outing. The idle visitor can't farm a single spot.
# Street, Half Baked, arcade, bar, roof. Heights are local walking surfaces.
const SITES = [
	[
		["under the showbills", 2.54, 27.52],
		["at the foot of the street organ", -5.8, 25.1],
		["across the avenue", 7.72, 15.24],
		["by the arcade approach", 13.88, 26.36]
	],
	[
		["by the mop", .05, -5.43],
		["at the back of the grocery", .38, -8.12],
		["under Barnaby's counter", -.42, -2.36],
		["beneath the milk shelf", .88, -4.65]
	],
	[
		["under the photo booth", 15.19, 40.46],
		["at Tardi's end of the aisle", 12.86, 44.92],
		["by the red runner", 14.62, 56.37],
		["past the last cabinet", 13.72, 59.57]
	],
	[
		["below the stage", -2.36, 34.13],
		["along the west aisle", -5.86, 34.18],
		["at the end of the bar", -1.7, 31.36],
		["by the east aisle", 1.73, 33.74]
	],
	[
		["beside the telescope", .64, -9.76],
		["at the organ", -3.68, -5.52],
		["at the skyline lookout", -11.4, -9.88],
		["by the aurora lookout", -11., 6.85]
	]
]
const HEIGHTS = [0., 0., 0., -2.8, 19.30]
var wallet
var drops = {}
var previous = {}
var recent = {}
var area := -1
var clock := 0.
var due := 0.
var target := -1
var reach := 1.
var point := Vector2.ZERO
var origin := Vector3.ZERO
var pickup
var rng = RandomNumberGenerator.new()
var prototype: Node3D


func install(host):
	wallet = host
	rng.randomize()
	prototype = Node3D.new()
	add_child(prototype)
	prototype.hide()
	var bag = wallet.bag
	var copper = Color("d87836")
	var gold = Color("ffb952")
	bag.disc(prototype, 0, 0, 0, .084, .009, gold)
	bag.disc(prototype, 0, .005, 0, .075, .005, copper)
	bag.box(prototype, 0, .009, 0, .007, .003, .045, gold)
	bag.box(prototype, 0, .009, .021, .025, .003, .005, gold)
	bag.box(prototype, -.005, .009, -.018, .015, .003, .005, gold).rotation.y = .68
	for i in 16:
		var t = i * TAU / 16.
		bag.disc(prototype, .033 * cos(t), .008, .033 * sin(t), .003, .002, gold)
	var shine = Node3D.new()
	shine.name = "Glint"
	prototype.add_child(shine)
	shine.position = Vector3(.026, .014, -.017)
	var flash = StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.albedo_color = Color(1., .86, .47)
	flash.emission_enabled = true
	flash.emission = Color(1., .75, .31)
	flash.emission_energy_multiplier = 2.8
	for a in [0., PI * .5]:
		bag.roundel(shine, 0, 0, 0, .011, .158, .011, flash).rotation.z = a


func anchor(zone):
	match zone:
		0:
			return wallet.demo.street_scene.bar
		1:
			return wallet.demo.street_scene.grocery
		2:
			return wallet.hall
		3:
			return wallet.demo.world.bar_region
		_:
			return wallet.demo.world.adapter.root


# Roof rolls slope towards the drains and the avenue drops below the curb.
# Measure once at spawn so a coin can never land under the walking surface.
func site_position(zone, index):
	var spot = SITES[zone][index]
	var pos = anchor(zone).to_global(Vector3(spot[1], HEIGHTS[zone] + .018, spot[2]))
	if zone == 4 or zone == 0:
		var query = PhysicsRayQueryParameters3D.create(
			pos + Vector3.UP * .22, pos + Vector3.DOWN * .34, 1
		)
		query.exclude = [wallet.demo.player.get_rid()]
		var hit = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.normal.y > .8:
			pos.y = hit.position.y + .018
	return pos


func seed_area(zone):
	var choices = []
	for n in SITES[zone].size():
		var id = zone * 10 + n
		if drops.has(id) or (previous.get(zone, -1) == id and recent.get(zone, 0.) > clock):
			continue
		var pos = site_position(zone, n)
		if pos.distance_to(wallet.demo.player.global_position) < 1.1:
			continue
		choices.append([id, pos])
	if choices.is_empty():
		return
	var pick = choices[rng.randi_range(0, choices.size() - 1)]
	var penny = prototype.duplicate()
	add_child(penny)
	penny.global_position = pick[1]
	penny.rotation.y = rng.randf_range(-.68, .68)
	penny.show()
	drops[pick[0]] = penny


func nearest():
	var eye = wallet.demo.player.camera
	target = -1
	var best = .953
	for id in drops:
		if int(id / 10) != area:
			continue
		var coin = drops[id]
		var ray = eye.to_local(coin.global_position)
		if ray.length() > 2.94 or -ray.normalized().z < best:
			continue
		var params = PhysicsRayQueryParameters3D.create(
			eye.global_position, coin.global_position + Vector3.UP * .045
		)
		params.exclude = [wallet.demo.player.get_rid()]
		if not eye.get_world_3d().direct_space_state.intersect_ray(params).is_empty():
			continue
		best = -ray.normalized().z
		target = id


func collect():
	if reach < .75 or not drops.has(target):
		return
	if not wallet.settle(1):
		return
	pickup = drops[target]
	origin = pickup.global_position
	point=wallet.demo.player.camera.unproject_position(origin)/get_viewport().get_visible_rect().size
	reach = 0.
	wallet.tell("+1¢   ·   Found " + SITES[area][target % 10][0], 2.4)
	previous[area] = target
	recent[area] = clock + 150.
	drops.erase(target)
	target = -1


func tick(delta, zone):
	if is_instance_valid(pickup):
		reach = minf(1., reach + delta / .79)
		if reach >= .78 or area != zone:
			pickup.queue_free()
			pickup = null
			reach = 1.
		else:
			var cam = wallet.demo.player.camera
			var extent = cam.get_viewport().get_visible_rect().size
			var u = smoothstep(.38, .82, reach)
			var end = cam.project_position(extent * Vector2(.75, .81), .51)
			pickup.global_position = origin.lerp(end, u)
			pickup.rotation.x = 1.19 * u
			point = cam.unproject_position(pickup.global_position) / extent
	target = -1
	visible = zone>=0
	if zone < 0:
		area=-1
		return
	clock += delta
	area = zone
	if not recent.has(zone):
		seed_area(zone)
		recent[zone] = clock
	if clock >= due:
		due = clock + rng.randf_range(38., 72.)
		var count = 0
		for id in drops:
			if int(id / 10) == zone:
				count += 1
		if count < 2 and clock > 1.:
			seed_area(zone)
	for id in drops:
		var penny = drops[id]
		penny.visible = int(id / 10) == zone
		if penny.visible:
			var flash = penny.get_node("Glint")
			flash.visible = fposmod(clock + id * .67, 3.55) < .69
			if flash.visible:
				var pulse = sin(PI * fposmod(clock + id * .67, 3.55) / .69)
				flash.scale = Vector3.ONE * maxf(.01, pulse)
				flash.look_at(wallet.demo.player.camera.global_position, Vector3.FORWARD)
				flash.rotate_object_local(Vector3.BACK, clock * 1.4)
	nearest()
