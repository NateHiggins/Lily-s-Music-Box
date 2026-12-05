extends "res://tests/orison_v2_city_sweep.gd"
## Shared checks for source-equivalent native furniture variants and all copies.
const EntrySmallStock := preload("res://scripts/building/orison_v2_entry_small_stock.gd")
var batch_mode := true
var capture_enabled := true
var mounted_ids: Array[int] = []
var factory_id := 0
func _ready() -> void: pass
func _family() -> String: return ""
func _factory_key() -> String: return "v2_native_domestic_factory"

func validate_in_world(world: OrisonV2RuntimeRoot) -> Dictionary:
	var held := _hold_house_haunts(world)
	var family := _family()
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/orison_"+family+".json"))
	check(FileAccess.get_sha256(str(fixture.runtime.asset)) == fixture.asset_sha256,"native export matches construction: "+family)
	var factory: RefCounted = world.adapter.root.get_meta(_factory_key())
	factory_id = factory.get_instance_id()
	var variants: Dictionary = {}
	for row: Dictionary in fixture.runtime.assemblies: variants[str(row.id)] = row
	var shared_meshes: Dictionary = {}
	var shared_shapes: Dictionary = {}
	var first_actors: Dictionary = {}
	var anchors: Dictionary = {}
	var levels: Dictionary = {}
	for anchor: Dictionary in world.layout.anchors: anchors[str(anchor.id)] = anchor
	for level: Dictionary in world.layout.levels: levels[str(level.id)] = float(level.y)
	var first_floor_layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OrisonV2RuntimeRoot.FIRST_FLOOR_LAYOUT))
	var first_floor_moves: Dictionary = {}
	for move: Dictionary in first_floor_layout.moves:
		first_floor_moves[str(move.id)] = move
	var count := 0
	var unique_triangles := 0
	var expected_triangles := int(fixture.triangles)
	for instance: Dictionary in fixture.runtime.instances:
		var identity := str(instance.id)
		var variant := str(instance.variant)
		var row: Dictionary = variants[variant]
		var body := world.adapter.resolve(identity) as StaticBody3D
		var entry_stand := family == "domestic_objects" and identity == EntrySmallStock.STAND_ID
		var expected_variant := EntrySmallStock.STAND_VARIANT if entry_stand else variant
		check(body != null and body.get_meta("v2_furniture_id","") == identity and body.get_meta("v2_native_domestic_variant","") == expected_variant,"original furniture actor owns native variant: "+identity)
		if body == null: continue
		mounted_ids.append(body.get_instance_id())
		var anchor: Dictionary = anchors[identity]
		var placement: Dictionary = first_floor_moves.get(identity, OrisonV2RuntimeRoot.lived_in_place(anchor, anchors))
		var level := "F01" if first_floor_moves.has(identity) else str(anchor.level)
		var position: Array = placement.position
		var expected_position: Vector3 = world.adapter.root.to_global(Vector3(position[0],float(position[1])+float(levels[level]),position[2]))
		expected_position+=world.adapter.root.global_basis*preload("res://tests/v2_furnishing_clearance_review.gd").refit_delta(world.adapter.root,identity)
		check(body.global_position.is_equal_approx(expected_position) and body.global_basis.is_equal_approx(world.adapter.root.global_basis*Basis(Vector3.UP,float(placement.yaw))),"source placement and measured finish refit preserved: "+identity)
		var first := not first_actors.has(variant)
		if first: first_actors[variant] = identity
		var shapes := body.find_children("*","CollisionShape3D",false,false)
		if entry_stand:
			var entry := _check_entry_stand(body, shapes)
			count += int(entry.parts)
			unique_triangles += int(entry.triangles)
			for part: Dictionary in row.parts:
				var legacy: Dictionary = fixture.parts.filter(func(p): return p.name == part.name)[0]
				expected_triangles -= int(legacy.triangles)
			expected_triangles += 4624
			continue
		check(shapes.size() == row.parts.size(),"native actor has exact collision partitions: "+identity)
		for i in row.parts.size():
			var part: Dictionary = row.parts[i]
			var draw := body.get_node_or_null(str(part.name)) as MeshInstance3D
			check(draw != null and draw.get_parent() == body and draw.owner == null,"native part remains under its original owner")
			if draw == null: continue
			count += 1
			var shape := shapes[i] as CollisionShape3D
			check(shape.shape is ConcavePolygonShape3D and shape.transform.is_equal_approx(draw.transform),"native collision matches draw frame")
			if first:
				shared_meshes[str(part.name)] = draw.mesh.get_instance_id()
				shared_shapes[str(part.name)] = shape.shape.get_instance_id()
				var expected: Dictionary = fixture.parts.filter(func(p): return p.name == part.name)[0]
				var triangles := draw.mesh.get_faces().size()/3
				check(triangles == int(expected.triangles),"exact native variant partition")
				unique_triangles += triangles
				_check_cap_mapping(draw.mesh,true)
				var material := draw.mesh.surface_get_material(0) as StandardMaterial3D
				check(material != null and not material.uv1_triplanar and material.uv1_scale.is_equal_approx(Vector3.ONE/float(part.tile)),"native metre charts retained")
				if part.has("catalog_key"):
					var library := MatLib.get_mat(str(part.catalog_key))
					check(material != library and material.albedo_texture == library.albedo_texture and material.normal_texture == library.normal_texture and material.roughness_texture == library.roughness_texture,"local finish retains registered maps")
				if part.has("finish"):
					check(is_equal_approx(material.roughness,float(part.finish.roughness)) and is_equal_approx(material.normal_scale,float(part.finish.normal_scale)),"local finish parameters retained")
				if part.has("tint"):
					var tint: Array = part.tint
					check(material.albedo_color.is_equal_approx(Color(tint[0],tint[1],tint[2],tint[3]).linear_to_srgb()),"source colour retained")
				if part.key == "glassish":
					var optics := draw.material_override as ShaderMaterial
					check(optics != null and optics.shader.resource_path == fixture.runtime.optics.shader and is_equal_approx(float(optics.get_shader_parameter("surface_roughness")),float(fixture.runtime.optics.surface_roughness)),"existing clear glazing owner applied locally")
			else:
				check(draw.mesh.get_instance_id() == shared_meshes[str(part.name)] and shape.shape.get_instance_id() == shared_shapes[str(part.name)],"identical variants share immutable mesh and shape, including completion homes")
		for probe: Dictionary in fixture.contacts:
			if probe.assembly != variant: continue
			var point: Array = probe.point
			var at := body.to_global(Vector3(point[0],point[1],point[2]))
			var d: Array = probe.direction
			var direction: Vector3 = body.global_basis * Vector3(d[0],d[1],d[2])
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+direction*.004,at-direction*.004,1,[body.get_rid()]))
			check(not hit.is_empty() and hit.position.distance_to(at)<.00004 and hit.normal.dot(direction)>.99,"actual world meets native bearing: "+identity+" / "+str(probe.label))
	check(first_actors.size() == fixture.runtime.assemblies.size() and unique_triangles == expected_triangles,"all native variants accounted for, including the explicit entrance replacement")
	check(mounted_ids.size() == fixture.runtime.instances.size(),"all original and completion actors accounted for")
	if family in ["domestic_tables","domestic_storage","domestic_seating"]:
		var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/orison_v2/domestic_surface_props.json"))
		var stock: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/orison_surface_stock.json"))
		var ids: Array = fixture.runtime.instances.map(func(row): return row.id)
		for row: Dictionary in source.props:
			if not row.support in ids: continue
			var support := world.adapter.resolve(str(row.support)) as StaticBody3D
			var prop := support.get_node_or_null(str(row.id)) as Node3D
			check(prop != null,"passive stock retains its native table owner")
			if prop == null: continue
			check(prop.position.is_equal_approx(Vector3(row.position[0],row.position[1],row.position[2])) and is_equal_approx(prop.rotation.y,float(row.yaw)),"passive stock retains its pose")
			for contact: Dictionary in stock.contacts:
				if contact.assembly != row.id: continue
				var p: Array = contact.point
				var at := prop.to_global(Vector3(p[0],p[1],p[2]))
				# Jolt misses some short segments on the imported seat triangles.
				# The isolated bench reproduces this while a longer ray hits the
				# same point within 5 microns. Keep the 40-micron/contact-normal
				# acceptance below; increasing ray reach never accepts a gap.
				var half_ray := .25 if family=="domestic_seating" else .004
				var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*half_ray,at-Vector3.UP*half_ray,1))
				# Stock standing on the floor beside its support (position y 0) bears on the floor.
				var floor_stance := is_zero_approx(float(row.position[1]))
				var supported: bool = not hit.is_empty() and (floor_stance or hit.collider == support) and hit.position.distance_to(at)<.00004 and hit.normal.y>.99
				if not supported:
					print("RETAINED STOCK CONTACT ",row.id," / ",contact.label," at=",at," support=",support.get_path()," hit=",hit)
				check(supported,"actual native furniture supports retained stock: "+str(row.id))
	if family in ["domestic_storage","domestic_objects"]:
		var radio := world.adapter.resolve("3B_radio") as StaticBody3D
		var shelf := world.adapter.resolve("3B_tools0") as StaticBody3D
		check(radio != null and shelf != null,"existing radio and supporting shelf remain")
		if radio != null and shelf != null:
			for x in [-.16,.16]:
				for z in [-.08,.08]:
					var at := radio.to_global(Vector3(x,0,z))
					var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.004,at-Vector3.UP*.004,1,[radio.get_rid()]))
					check(not hit.is_empty() and hit.collider == shelf and hit.position.distance_to(at)<.00004 and hit.normal.y>.99,"native shelf retains actual radio bearing")
	if capture_enabled:
		var requested := OS.get_environment("ORISON_FABRICATION_ACTORS").split(",",false)
		for identity: String in requested:check(identity in first_actors.values(),"requested capture actor exists in selected native family")
		for variant: String in first_actors:
			var identity: String = first_actors[variant]
			if not requested.is_empty() and not identity in requested:continue
			var body := world.adapter.resolve(identity) as StaticBody3D
			var bounds := AABB()
			if identity != EntrySmallStock.STAND_ID:
				for part: Dictionary in variants[variant].parts:
					var draw := body.get_node(str(part.name)) as MeshInstance3D
					bounds = bounds.merge(draw.transform * draw.mesh.get_aabb())
			if family in ["domestic_storage","domestic_objects"]:
				for draw: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
					bounds = bounds.merge(body.global_transform.affine_inverse()*draw.global_transform*draw.mesh.get_aabb())
				var basin := _supported_basin(world,body)
				if basin != null:
					for draw: MeshInstance3D in basin.find_children("*","MeshInstance3D",true,false):
						bounds = bounds.merge(body.global_transform.affine_inverse()*draw.global_transform*draw.mesh.get_aabb())
				if identity=="3B_tools0":
					var radio := world.adapter.resolve("3B_radio") as Node3D
					for draw: MeshInstance3D in radio.find_children("*","MeshInstance3D",true,false):
						bounds = bounds.merge(body.global_transform.affine_inverse()*draw.global_transform*draw.mesh.get_aabb())
			var radius := maxf(1.15,maxf(bounds.size.x,bounds.size.z)*.9)
			if family in ["domestic_storage","domestic_objects"]:radius=maxf(radius,bounds.size.y*1.05)
			var station := Vector3.INF
			var directions: Array[Vector3] = [Vector3(0,0,-1),Vector3(.7,0,-.7),Vector3(-.7,0,-.7),Vector3(1,0,0),Vector3(-1,0,0),Vector3(.7,0,.7),Vector3(-.7,0,.7),Vector3(0,0,1)]
			if family in ["domestic_storage","domestic_objects"]:
				directions.clear()
				for step in 24:
					var angle := deg_to_rad(ceilf(float(step)*.5)*15.*(1. if step%2 else -1.))
					directions.append(Vector3(sin(angle),0,-cos(angle)))
			for scale in [1.,1.25,1.5,.85,.65,2.]:
				for direction: Vector3 in directions:
					var feet: Vector3 = body.to_global(direction*radius*float(scale)+Vector3.UP*.02)
					feet.y = world.adapter.root.global_position.y + float(levels[str(anchors[identity].level)]) + .02
					if _city_clear_station(world,feet) and (family not in ["domestic_storage","domestic_objects"] or _framed_at(world,body,bounds,feet)): station=feet; break
				if station.is_finite(): break
			# A tall assembly in a small room can have no single framing on the
			# generic ring. Then, and only for an assembly with an authored
			# stance, the stance must cover the whole of it in a few aimed views
			# (every point of a 3x3x3 grid over its bounds in frame and in clear
			# sight in at least one view). The ring and its rule are unchanged.
			var split: Array[Vector3] = []
			var split_feet := Vector3.INF
			if not station.is_finite() and family in ["domestic_storage","domestic_objects"]:
				var authored := world.adapter.resolve(identity+"_STANCE") as Node3D
				if authored != null:
					split_feet = Vector3(authored.global_position.x, world.adapter.root.global_position.y + float(levels[str(anchors[identity].level)]) + .02, authored.global_position.z)
					if _city_clear_station(world,split_feet):split=_split_views(world,body,bounds,split_feet)
			if not split.is_empty():
				check(true,"authored stance covers the whole storage assembly in %d aimed views: %s" % [split.size(),identity])
				for view in split.size():
					await _city_capture(world,split_feet,split[view],"%s_native_%d" % [identity,view+1],"native apartment furniture",identity)
				continue
			check(station.is_finite(),"clear standing camera station: "+identity)
			if station.is_finite():
				var target := body.to_global(bounds.get_center() if family in ["domestic_storage","domestic_objects"] else Vector3(0,bounds.end.y*.65,0))
				await _city_capture(world,station,target,identity+"_native","native apartment furniture",identity)
				if family in ["domestic_storage","domestic_objects"]:check(_framed_at(world,body,bounds,station),"entire storage assembly and retained stock remain inside frame" if not FRAMING_EXEMPTIONS.has(identity) else "named framing exemption holds for %s (%s): %s" % [identity,FRAMING_EXEMPTIONS[identity][0],FRAMING_EXEMPTIONS[identity][1]])
	_release_house_haunts(held)
	return {"checks":checks,"parts":count,"variants":first_actors.size(),"actors":mounted_ids.size(),"unique_triangles":unique_triangles,"views":discovery.duplicate(true),"shared_validator_sha256":FileAccess.get_sha256("res://tests/orison_v2_domestic_native_test.gd"),"failures":failures.duplicate()}

func _check_entry_stand(body: StaticBody3D, shapes: Array[Node]) -> Dictionary:
	var stock := body.get_node_or_null("NativeStock") as Node3D
	check(stock != null, "native entrance stand retains its stock and tray owner")
	if stock == null:
		return {"parts": 0, "triangles": 0}
	var draws := stock.find_children("*", "MeshInstance3D", true, false)
	check(draws.size() == 6 and shapes.size() == 6, "native entrance stand retains six drawn and solid partitions")
	var seen := {}
	var triangles := 0
	for draw: MeshInstance3D in draws:
		var part := str(draw.name)
		check(not seen.has(part) and part in EntrySmallStock.STAND_PARTS, "unique native entrance stand part: " + part)
		seen[part] = true
		var mesh: Mesh = draw.mesh
		check(mesh != null and draw.is_visible_in_tree(), "native entrance stand part is mounted and visible")
		if mesh == null:
			continue
		triangles += mesh.get_faces().size() / 3
		_check_cap_mapping(mesh, true)
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		var key := part.get_slice("__", 1)
		if not EntrySmallStock.FINISHES.has(key):
			continue
		var finish: Array = EntrySmallStock.FINISHES[key]
		var library := MatLib.get_mat(str(finish[0]))
		check(material != null and not material.uv1_triplanar and
			material.uv1_scale.is_equal_approx(Vector3.ONE / float(finish[1])) and
			material.albedo_texture == library.albedo_texture and material.normal_texture == library.normal_texture and
			material.roughness_texture == library.roughness_texture, "registered metre finish: " + part)
		var pose := body.global_transform.affine_inverse() * draw.global_transform
		check(shapes.any(func(shape: CollisionShape3D):
			return (shape.shape is ConcavePolygonShape3D and shape.transform.is_equal_approx(pose)
				and (shape.shape as ConcavePolygonShape3D).get_faces().size() == mesh.get_faces().size())
		), "native standalone collider matches draw frame and triangle count: " + part)
	check(triangles == 4624, "replacement stand retains all delivered triangles")
	return {"parts": draws.size(), "triangles": triangles}


func _framed_at(world: OrisonV2RuntimeRoot,body: Node3D,bounds: AABB,feet: Vector3) -> bool:
	world.player.global_position=feet
	world.player.face_world_point(body.to_global(bounds.get_center()))
	var camera: Camera3D = world.player.camera
	var frame := camera.get_viewport().get_visible_rect().grow(-16)
	var excluded: Array[RID] = [world.player.get_rid(),(body as CollisionObject3D).get_rid()]
	# Moving wardrobe leaves belong to the photographed subject. Their own
	# corner occlusion is tested against the garment meshes separately.
	if body.has_meta("v2_native_wardrobe_variant"):
		for owned: CollisionObject3D in body.find_children("*","CollisionObject3D",true,false): excluded.append(owned.get_rid())
	# This stand and the original basin are one inspection subject. The basin
	# legitimately occludes its rear support corners; unrelated walls still block.
	var basin := _supported_basin(world,body)
	if basin != null:
		for collider: CollisionObject3D in basin.find_children("*","CollisionObject3D",true,false): excluded.append(collider.get_rid())
	if body.get_meta("v2_furniture_id")=="3B_tools0":excluded.append((world.adapter.resolve("3B_radio") as CollisionObject3D).get_rid())
	# Only an item named in FRAMING_EXEMPTIONS is judged by its camera-facing side.
	var rule: Array = FRAMING_EXEMPTIONS.get(str(body.get_meta("v2_furniture_id","")),["full"])
	var mode: String = rule[0]
	# A named back face lies against a wall; its corners are inside the wall and
	# are never visible, so only they skip the occlusion probe.
	var back: String = rule[2] if rule.size() > 2 else ""
	# Named neighbours that may hide this one item. Each must resolve, so a
	# renamed or removed neighbour fails instead of silently excusing nothing.
	for neighbour: String in (rule[3] if rule.size() > 3 else []):
		var other := world.adapter.resolve(neighbour) as Node
		if other == null:return false
		if other is CollisionObject3D:excluded.append((other as CollisionObject3D).get_rid())
		for owned: CollisionObject3D in other.find_children("*","CollisionObject3D",true,false):excluded.append(owned.get_rid())
	var center := body.to_global(bounds.get_center())
	var facing_corners := 0
	for corner in 8:
		var point := body.to_global(bounds.get_endpoint(corner))
		var in_frame := not camera.is_position_behind(point) and frame.has_point(camera.unproject_position(point))
		if not in_frame and mode != "partial":return false
		if back != "" and _on_face(bounds,bounds.get_endpoint(corner),back):continue
		if mode != "full" and back == "" and (point-center).dot(camera.global_position-center) <= 0.0:continue
		if not in_frame:continue
		var probe := body.to_global(bounds.get_center()+(bounds.get_endpoint(corner)-bounds.get_center())*.94)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position,probe,1,excluded))
		if not hit.is_empty() and hit.position.distance_to(probe)>.02:return false
		facing_corners += 1
	return mode != "partial" or facing_corners >= 2

func _on_face(bounds: AABB,local: Vector3,face: String) -> bool:
	var axis := "xyz".find(face[0])
	return (local[axis] < bounds.get_center()[axis]) == (face[1] == "-")

## House haunts fire on the building's own schedule (sanity director to domestic
## witnesses). Their tells flip pictures (iris_picture_frame turns 5C_canvas_a on
## its face), turn objects and seize 4B's medicine cabinet, so a validation that
## landed inside a tell's lease saw a moved subject and failed at random. Hold
## them for the length of a fabrication validation and hand back any live tell.
## The haunts themselves are tested by their own suites (v2_domestic_witnesses,
## prologue_mirror_shield). Returns what _release_house_haunts gives back.
func _hold_house_haunts(world: OrisonV2RuntimeRoot) -> Dictionary:
	var held := {"connections": [], "live_tells": []}
	var witnesses: Node = world.get("domestic_witnesses")
	if witnesses != null:
		for connection: Dictionary in witnesses.get_incoming_connections():
			if (connection.callable as Callable).get_method() == "_on_intruded":
				(connection.signal as Signal).disconnect(connection.callable);held.connections.append(connection)
		for tell: Variant in witnesses.tells.values():
			if is_instance_valid(tell) and bool(tell.get("busy")):held.live_tells.append(str(tell.name))
		witnesses.restore_all()
	# A world with no witnesses, or none bound to a director, has no schedule to
	# hold. A renamed route would make this hold silently empty, so name it.
	check(witnesses == null or witnesses.has_method("_on_intruded"),"house intrusion route is the one held for the fabrication validation")
	if not (held.live_tells as Array).is_empty():print("HOUSE HAUNTS LIVE AT ENTRY ",held.live_tells)
	return held

func _release_house_haunts(held: Dictionary) -> void:
	for connection: Dictionary in held.connections:
		if not (connection.signal as Signal).is_connected(connection.callable):(connection.signal as Signal).connect(connection.callable)

## Up to three aimed views from `feet`, picked greedily (each adds the most
## still-unseen points; not guaranteed the fewest), that together show every
## point of a 3x3x3 grid over `bounds`: in frame and in clear sight, under the
## same 16 px margin and occlusion rule as _framed_at. Empty when no such set
## exists. Aims are points on the assembly's vertical centre line.
func _split_views(world: OrisonV2RuntimeRoot,body: Node3D,bounds: AABB,feet: Vector3) -> Array[Vector3]:
	var samples: Array[Vector3]=[]
	for i in 3:
		for j in 3:
			for k in 3:
				samples.append(bounds.position+bounds.size*Vector3(i*.5,j*.5,k*.5))
	var excluded: Array[RID]=[world.player.get_rid(),(body as CollisionObject3D).get_rid()]
	var aims: Array[Vector3]=[]
	var seen: Array=[]
	for step in 9:
		var aim := body.to_global(Vector3(bounds.get_center().x,bounds.position.y+bounds.size.y*step/8.,bounds.get_center().z))
		world.player.global_position=feet
		world.player.face_world_point(aim)
		var camera: Camera3D=world.player.camera
		var frame := camera.get_viewport().get_visible_rect().grow(-16)
		var visible := {}
		for index in samples.size():
			var point := body.to_global(samples[index])
			if camera.is_position_behind(point) or not frame.has_point(camera.unproject_position(point)):continue
			var probe := body.to_global(bounds.get_center()+(samples[index]-bounds.get_center())*.94)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position,probe,1,excluded))
			if not hit.is_empty() and hit.position.distance_to(probe)>.02:continue
			visible[index]=true
		aims.append(aim);seen.append(visible)
	var chosen: Array[Vector3]=[]
	var covered := {}
	while covered.size()<samples.size() and chosen.size()<3:
		var best := -1
		var gain := 0
		for a in aims.size():
			var fresh := 0
			for index: int in seen[a]:
				if not covered.has(index):fresh+=1
			if fresh>gain:best=a;gain=fresh
		if best<0:break
		chosen.append(aims[best])
		for index: int in seen[best]:covered[index]=true
	return chosen if covered.size()==samples.size() else ([] as Array[Vector3])

func _supported_basin(world: OrisonV2RuntimeRoot,body: Node3D) -> TapProp:
	var identity := str(body.get_meta("v2_furniture_id",""))
	if not identity.ends_with("_sink_support"): return null
	var unit := identity.get_slice("_",0)
	var key := "F%02d_%s_KITCHEN_SINK_01" % [int(unit.left(1)),unit]
	return world.adapter.resolve(key) as TapProp

func validate_after_teardown() -> Dictionary:
	for id: int in mounted_ids: check(not is_instance_id_valid(id),"native furniture actor retires with original owner")
	check(not is_instance_id_valid(factory_id),"world-owned shared variant library retires with the world")
	return {"checks":checks,"failures":failures.duplicate()}

## Named framing exemptions, each with its reason (red_suites 2026-12-05). Every
## other item must frame its whole box, unoccluded, from a clear standing spot.
## "facing": every corner stays in frame and the camera-facing corners are clear;
## the far side may stand against a wall or behind a neighbour. A third field
## names the box face embedded in a wall: exactly those corners skip the probe.
## A fourth field names neighbours allowed to hide the item; walls and every
## other neighbour still block.
## "partial": a run longer than any room can frame. At least two camera-facing
## corners are in frame, and every camera-facing corner in frame is clear.
const FRAMING_EXEMPTIONS := {
	"3B_partscrate": ["facing", "stands behind the 3B radiator; its far corners are hidden from every clear spot"],
	"5C_failed_canvases": ["facing", "leans on the bedroom wall; the box's local -z corners lie in the wall", "z-"],
	"ROOF_service_sweep_rods": ["facing", "stand against the light-court guard beside the soot sack"],
	"B1_cleat_run": ["facing", "runs along the coal-room wall beside the fuse panel"],
	"B1_rinse_taps": ["facing", "mounted on the rinse tub; the box's rear corners lie in the tub"],
	"3C_bass_case": ["facing", "sits against the bed in Lily's lived-in flat 3C (PR 297); from every clear spot the bed and its chair hide the room-side lower corners", "", ["3C_bed0", "3C_bed1_chair"]],
	"5B_aerial_wire": ["partial", "a 4.2 m run through walls and doors; no room holds the whole span"],
	"B1_washer_supply": ["partial", "a 3 m supply run behind both washers"],
	"F03_riser_marks": ["partial", "marks up the heat-stack riser in a narrow service hall"],
	"F03_riser_hose": ["partial", "hangs on the riser behind the riser crate in a narrow service hall"],
}
