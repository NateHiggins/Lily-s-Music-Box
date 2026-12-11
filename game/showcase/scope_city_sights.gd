extends RefCounted
## Telescope-only picking for the retained city. Each collider stops the ray,
## including unlabelled walls. Distant visual-only blocks use their drawn faces.
const PROFILE_FILE := "res://data/orison_v2/exterior/city_horizon.json"
const NAMES := {
	"water_tower": "Rooftop water tower", "aerial_mast": "Aerial mast",
	"rooftop_aerial": "Rooftop aerial", "rooftop_beacon": "Masthead beacon",
	"orison_house_tank": "Orison house tank", "orison_roof_fan": "Orison ventilation fan",
	"eastern_plaza": "Eastern Plaza station", "queensboro_bridge": "Queensboro Bridge",
	"clock_tower": "Clock tower", "city_building": "City building",
	"rowhouse": "Rowhouse", "walkup": "Walk-up apartments", "factory": "Factory",
	"midtown": "Midtown Manhattan", "welfare_island": "Welfare Island",
	"sunnyside_yard": "Sunnyside Yard", "greenpoint": "Greenpoint",
	"long_island_city": "Long Island City", "far_shore": "Manhattan waterfront",
	"east_river": "East River", "bank_clock": "Bank of Manhattan Company clock tower",
	"queensboro_el": "Queensboro elevated railway",
}
const DISTRICTS := {"midtown":"midtown","welfare":"welfare_island","sunnyside":"sunnyside_yard",
	"greenpoint":"greenpoint","queens_north":"long_island_city","queens_east":"long_island_city",
	"queens_south":"long_island_city"}
const PLANT := {"RooftopTanks":"water_tower","RooftopMasts":"aerial_mast",
	"RooftopAerials":"rooftop_aerial","RooftopBeacons":"rooftop_beacon","FittedHouseTank":"orison_house_tank",
	"EasternPlazaStation":"eastern_plaza","QueensboroBridge":"queensboro_bridge"}
# Actual landmark footprints in the FarDistricts exporter, not names attached
# to a compass sector. The reticle must first hit a Midtown mesh triangle.
# Values are building-centre X/Z and footprint width/depth from the generator.
const MIDTOWN_LOTS := {
	"chanin": Vector4(-2148.476,-192.900,58,40), "chrysler_steel": Vector4(-2088.241,-132.900,62,58),
	"new_york_central": Vector4(-2336.545,-448.900,70,42), "graybar": Vector4(-2207.257,-281.900,80,60),
}
const LANDMARK_NAMES := {"chanin":"Chanin Building","chrysler_steel":"Chrysler Building steelwork",
	"new_york_central":"New York Central Building","graybar":"Graybar Building"}
var last_blocked := false
var world: Node3D
var viewer: CollisionObject3D
var _groups: Array[Dictionary] = []
var _clock_faces := PackedVector3Array()
var _movement_limit: RID
var _ready := false

func setup(runtime: Node3D, player: CollisionObject3D = null) -> void:
	world = runtime
	viewer = player
	var boundary := world.get_node_or_null("StreetBoundaries/TemporaryExteriorLimit") as CollisionObject3D
	_movement_limit = boundary.get_rid() if boundary else RID()
	_groups.clear()
	_clock_faces.clear()
	_ready = false
	last_blocked = false

func _index() -> void:
	_ready = true
	var groups := {}
	var profiles := {}
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_FILE))
	for building: Dictionary in source.buildings:
		profiles[building.id] = str(building.window_typology)
	var horizon := world.get_node_or_null("CityShells/CityHorizon") as Node3D
	if horizon != null:
		for face: Dictionary in source.clock_faces:
			var at: Array = face.center_godot
			_clock_faces.append(horizon.to_global(Vector3(at[0],at[1],at[2])))
	var shells := world.get_node_or_null("CityShells") as Node3D
	if shells != null:
		for hand: Dictionary in shells.get("_clock_hands"):
			if is_equal_approx(float(hand.period), 60.):
				_clock_faces.append(shells.to_global(hand.pivot))
	for branch in ["CityShells/CityHorizon","FarDistricts","Midground","CityFronts","CityShells/QueensboroBridge"]:
		var root := world.get_node_or_null(NodePath(branch))
		if root == null: continue
		for draw: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			if draw.mesh == null: continue
			var part := str(draw.name)
			var site := part.get_slice("__",0)
			var material := part.get_slice("__",1)
			var id := ""
			if draw.has_meta("v2_city_horizon_building"):
				site = str(draw.get_meta("v2_city_horizon_building"))
				id = str(profiles.get(site,"city_building"))
				if not NAMES.has(id): id = "city_building"
			elif draw.has_meta("v2_city_far_district"):
				id = str(DISTRICTS.get(site,""))
			elif branch == "CityFronts":
				if not (part.begins_with("RoofTank_") or str(draw.mesh.resource_name).contains("__Tank__")): continue
				id = "water_tower"
				site = str((draw.global_transform * draw.get_aabb()).get_center().snapped(Vector3.ONE * 12.0))
			elif draw.has_meta("v2_city_midground"):
				# The always-visible landmark group contains exactly the bank clock
				# and the elevated viaduct, each exported in its own materials.
				if site == "lm": id = "queensboro_el" if material in ["iron_neutral","site_softwood"] else "bank_clock"
				elif material == "tank_staves": id = "water_tower"
				elif material in ["brick","city_grey_brick","limewash_plaster","limestone","terracotta","roof_bitumen"] or material.begins_with("far_"): id = "city_building"
			elif draw.has_meta("v2_city_bridge"):
				# The steel, road and piers have physical triangle colliders.
				if material not in ["soil","water_clear"]: continue
				id = "east_river" if material == "water_clear" else ""
			else: continue
			_index_draw(groups, branch + "/" + site, draw, id)
	var shore := world.get_node_or_null("CityShells/FarShoreSkyline") as MeshInstance3D
	if shore != null: _index_draw(groups,"far_shore",shore,"far_shore")
	_groups.assign(groups.values())

func _index_draw(groups: Dictionary, site: String, draw: MeshInstance3D, id: String) -> void:
	var box := draw.global_transform * draw.get_aabb()
	if not groups.has(site): groups[site] = {"box":box, "parts":[]}
	var group: Dictionary = groups[site]
	group.box = (group.box as AABB).merge(box)
	group.parts.append({"draw":draw,"box":box,"id":id,"inverse":draw.global_transform.affine_inverse()})

func identify(camera: Camera3D, player: CollisionObject3D = null) -> Dictionary:
	last_blocked = false
	if not is_instance_valid(world) or not is_instance_valid(camera): return {}
	if not _ready: _index()
	var eye := camera.global_position
	var ray := -camera.global_basis.z.normalized()
	var start := eye + ray * camera.near
	var distance := camera.far
	var end := eye + ray * distance
	var observer := player if player != null else viewer
	var query := PhysicsRayQueryParameters3D.create(start,end,1)
	var excluded: Array[RID] = []
	if observer != null: excluded.append(observer.get_rid())
	# The invisible player perimeter surrounds the roof and skyline.
	if _movement_limit.is_valid(): excluded.append(_movement_limit)
	query.exclude = excluded
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	var id := ""
	if not hit.is_empty():
		last_blocked = true
		distance = eye.distance_to(hit.position)
		end = hit.position
		id = _physical_id(hit.collider,hit.position)
	# Both levels of bounds are only a broad phase. A tower's empty gaps and
	# a skyline's gaps between buildings must still show the sky beyond.
	var candidates: Array[Dictionary] = []
	for group: Dictionary in _groups:
		if (group.box as AABB).intersects_segment(start,end) == null: continue
		for part: Dictionary in group.parts:
			var box: AABB = part.box
			var crossing: Variant = box.intersects_segment(start,end)
			if crossing == null: continue
			var lower := 0.0 if box.has_point(start) else eye.distance_to(crossing)
			candidates.append({"part":part, "lower":lower})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.lower < b.lower)
	for candidate: Dictionary in candidates:
		if float(candidate.lower) > distance + .005: break
		var part: Dictionary = candidate.part
		var draw: MeshInstance3D = part.draw
		if not draw.is_visible_in_tree() or (draw.layers & camera.cull_mask) == 0: continue
		var view_distance := eye.distance_to((part.box as AABB).get_center())
		if view_distance < draw.visibility_range_begin - draw.visibility_range_begin_margin: continue
		if draw.visibility_range_end > 0.0 and view_distance > draw.visibility_range_end + draw.visibility_range_end_margin: continue
		# Mesh caches its native BVH and invalidates it when the resource changes.
		var triangles := draw.mesh.generate_triangle_mesh()
		if triangles == null: continue
		var inv: Transform3D = part.inverse
		var surface := triangles.intersect_segment(inv * start, inv * end)
		if surface.is_empty(): continue
		var point: Vector3 = draw.to_global(surface.position)
		distance = eye.distance_to(point)
		end = point
		last_blocked = true
		id = str(part.id)
		if id in ["factory","city_building","walkup","rowhouse"] and _on_clock(point):
			id = "clock_tower"
		elif id == "midtown":
			id = _midtown_building(world.to_local(point))
	if id.is_empty(): return {}
	if LANDMARK_NAMES.has(id):
		return {"id":id,"name":LANDMARK_NAMES[id],"kind":"landmark","class":"landmark","blocked":true}
	var kind := "building"
	if id in PLANT.values(): kind = "rooftop"
	if id in ["clock_tower","eastern_plaza","queensboro_bridge","east_river","bank_clock","queensboro_el"]: kind = "landmark"
	if id in DISTRICTS.values() or id == "far_shore": kind = "district"
	return {"id":id,"name":NAMES[id],"kind":kind,"class":kind,"blocked":true}

func _physical_id(collider: Node, at: Vector3) -> String:
	var node := collider
	while node != null and node != world:
		var key := str(node.name)
		if PLANT.has(key): return str(PLANT[key])
		if key.begins_with("ROOF_VENT_FAN_"): return "orison_roof_fan"
		# The native house tank installs its fitted triangle shapes on the
		# original fabrication body and leaves its four structural posts.
		if key.begins_with("ROOF_TANK_") and node.has_meta("fabrication_part"):
			return "orison_house_tank"
		if node.has_meta("retained_city_shell"):
			return "clock_tower" if key.begins_with("site_far_e__") and _on_clock(at) else "city_building"
		node = node.get_parent()
	return ""

func _midtown_building(point: Vector3) -> String:
	for id: String in MIDTOWN_LOTS:
		var lot: Vector4 = MIDTOWN_LOTS[id]
		var delta := Vector2(point.x - lot.x,point.z - lot.y).rotated(deg_to_rad(-29.708333))
		if absf(delta.x) <= lot.z * .5 + .1 and absf(delta.y) <= lot.w * .5 + .1:
			return id
	return "midtown"

func _on_clock(point: Vector3) -> bool:
	for centre: Vector3 in _clock_faces:
		if point.distance_squared_to(centre) <= 2.25:
			return true
	return false
