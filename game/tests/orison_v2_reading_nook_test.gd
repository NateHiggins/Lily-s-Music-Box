extends "res://tests/orison_v2_city_sweep.gd"
## Original nook and all five task-lamp installations in the composed world.
const NativeLamp := preload("res://scripts/props/native_task_lamp.gd")
var batch_mode := true
var capture_enabled := true
var originals := {}
var mounted_ids: Array[int] = []

func _ready() -> void: pass

func validate_in_world(world: OrisonV2RuntimeRoot) -> Dictionary:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/orison_reading_nook.json"))
	var installations: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/orison_v2/task_lamp_installations.json"))
	check(FileAccess.get_sha256("res://assets/props/reading_nook.glb") == fixture.asset_sha256, "nook export matches construction fixture")
	var count := 0
	var triangles := 0
	for row: Dictionary in fixture.runtime.assemblies:
		var body := world.adapter.resolve(str(row.id)) as StaticBody3D
		check(body != null and body.get_meta("v2_nook_source", "") == row.id, "one physical owner for original nook record: " + str(row.id))
		if body == null: continue
		mounted_ids.append(body.get_instance_id())
		check(body.position.is_equal_approx(Vector3(row.position[0], row.position[1], row.position[2])), "retained rigid composition: " + str(row.id))
		for part: Dictionary in row.parts:
			var draw := body.find_child(str(part.name), true, false) as MeshInstance3D
			check(draw != null and draw.owner == null, "actor owns unbound native part: " + str(part.name))
			if draw == null: continue
			var expected: Dictionary = fixture.parts.filter(func(p): return p.name == part.name)[0]
			var faces := draw.mesh.get_faces()
			check(faces.size()/3 == int(expected.triangles), "exact native triangle partition")
			count += 1; triangles += faces.size()/3
			_check_cap_mapping(draw.mesh, true)
			var material := draw.mesh.surface_get_material(0) as StandardMaterial3D
			check(material != null and not material.uv1_triplanar and material.uv1_scale.is_equal_approx(Vector3.ONE/float(part.tile)), "actual source material uses metre UVs")
			if part.has("catalog_key"):
				var library := MatLib.get_mat(str(part.catalog_key))
				check(material != library and material.albedo_texture == library.albedo_texture and material.normal_texture == library.normal_texture, "catalogue maps remain local to nook")
			else:
				var spec: Dictionary = fixture.runtime.local_materials[str(part.key)]
				check(material.normal_texture.resource_path.ends_with(str(spec.files[2])) and material.roughness_texture.resource_path.ends_with(str(spec.files[1])), "original source maps reach noncatalogue finish")
		var shapes := body.find_children("*", "CollisionShape3D", false, false)
		check(shapes.size() == row.parts.size(), "each nook part has its exact visible collision")
		for shape: CollisionShape3D in shapes: check(shape.shape is ConcavePolygonShape3D, "no broad invisible nook obstruction")
	check(count == fixture.parts.size() and triangles == int(fixture.triangles), "all native nook partitions accounted for")
	check(fixture.book_stock.size() == 60, "all 57 shelf volumes and three table books retained")
	for probe: Dictionary in fixture.contacts:
		var point: Array = probe.point
		var at: Vector3 = world.adapter.root.to_global(Vector3(point[0], point[1]+fixture.runtime.floor_y, point[2]))
		var direction := Vector3(probe.direction[0], probe.direction[1], probe.direction[2])
		var child := world.adapter.resolve(str(probe.assembly)) as StaticBody3D
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+direction*.004, at-direction*.004, 1, [child.get_rid()]))
		var owner: Node = world.adapter.resolve(str(probe.owner)) if probe.owner != "floor" else null
		check(not hit.is_empty() and hit.position.distance_to(at)<.00003 and hit.normal.dot(direction)>.9 and (owner==null or hit.collider==owner), "actual reciprocal nook bearing: " + str(probe.label))
	var radii := {"emeralite":.095,"office_green":.078,"bench_friction":.110,"landlord_enamel":.082,"architect_counterweight":.112}
	var stations := {"B1_NOOK_LAMP":Vector3(.70,-3.18,.60),"F02_A_LAMP_01":Vector3(-12.30,3.22,6.75),"F03_B_LAMP_01":Vector3(13.65,6.42,-1.35),"F04_B_LAMP_01":Vector3(-9.90,9.62,.70),"F05_A_LAMP_01":Vector3(-11.,12.82,-4.60),"F03_C_LAMP_01":Vector3(1.6,6.42,10.4)}
	for row: Dictionary in installations.lamps:
		var lamp := world.adapter.resolve(str(row.id)) as LampProp
		var support := world.adapter.resolve(str(row.support)) as StaticBody3D
		check(lamp != null and lamp.get_script() == NativeLamp, "original lamp restored as native actor: " + str(row.id))
		if lamp == null or support == null: continue
		mounted_ids.append(lamp.get_instance_id())
		check(lamp.variant == row.variant and lamp.graph_node_id == row.id and lamp.get_meta("source_unit") == row.unit, "original variant, household and electrical identity")
		var local := support.to_local(lamp.global_position)
		check(local.is_equal_approx(Vector3(row.position[0],row.position[1],row.position[2])), "lamp rests at its fitted support-local datum")
		check(row.existing or lamp.get_parent() == support, "new lamp lifetime follows actual support")
		var graph: Dictionary = AcousticGraphData.nodes[str(row.id)]
		check(GameBoot.b2g(graph.pos).is_equal_approx(lamp.global_position), "electrical graph follows actual installed lamp")
		check(world.adapter._acoustic_originals.has(row.id), "source graph saved for restoration")
		originals[str(row.id)] = world.adapter._acoustic_originals[str(row.id)].duplicate(true)
		for ring: float in [.0,.33,.67,1.]:
			for index in (1 if ring == 0. else 64):
				var angle := TAU*index/64.
				var at := lamp.global_position+Vector3(cos(angle)*radii[row.variant]*ring,0,sin(angle)*radii[row.variant]*ring)
				var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.004,at-Vector3.UP*.004,1))
				check(not hit.is_empty() and hit.collider==support and hit.position.distance_to(at)<.00003 and hit.normal.y>.99, "full lamp footprint has actual visible bearing: "+str(row.id))
		var feet: Vector3 = world.adapter.root.to_global(stations[str(row.id)])
		check(_city_clear_station(world,feet), "standing clearance at installed lamp: "+str(row.id))
		world.player.global_position=feet; world.player.velocity=Vector3.ZERO
		# Direct manipulation (RUL-013): the ordinary ray reaches the key, primary grabs it, the mouse turns it,
		# primary releases it. A click alone no longer toggles the lamp.
		var key: Node3D = lamp.get("_switch_key")
		world.player.face_world_point(key.global_position)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var enabled := lamp.is_locally_enabled()
		check(world.player._grab.find_target().get("part") == key, "ordinary player ray reaches lamp key: "+str(row.id))
		# A held control needs the captured pointer a player always has (ConstrainedGrab.validate).
		var mouse_mode := Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		world.player.use_primary_interaction()
		check(world.player._grab.active(), "primary grabs the lamp key: "+str(row.id))
		var player_physics: bool = world.player.is_physics_processing()
		world.player.set_physics_process(true)
		# The same call a captured mouse's motion makes (PlayerController._unhandled_input); the key's screen
		# direction depends on the stance, so each way is tried until the lamp answers.
		for relative: Vector2 in [Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40), Vector2(0, -40)]:
			if lamp.is_locally_enabled() != enabled or not world.player._grab.active(): break
			for step in 3:
				world.player._grab.move(relative)
				await get_tree().physics_frame
		check(lamp.is_locally_enabled()!=enabled, "turning the grabbed key switches the lamp: "+str(row.id))
		if world.player._grab.active(): world.player.use_primary_interaction()
		check(not world.player._grab.active(), "primary releases the lamp key: "+str(row.id))
		world.player.set_physics_process(player_physics)
		Input.mouse_mode = mouse_mode
		lamp.set_local_enabled(enabled,false)
		if capture_enabled and not row.existing:
			await _city_capture(world,feet,lamp.global_position+Vector3.UP*.3,str(row.id)+"_context","fitted task lamp",str(row.id))
	# The desk radio terminal left 4B (Lily, prologue_vantry_console_20261202);
	# its anchor stays as the calls' acoustic and conductor origin.
	var anchor := world.adapter.resolve("F04_B_MONITOR_01") as Node3D
	check(anchor != null and (not anchor is SignalTerminalProp or anchor.has_meta("fabrication_test_hosted")), "no desk radio terminal is mounted in 4B; its anchor remains")
	var zone := world.adapter.root.get_node_or_null("F04_B_DESK_ZONE") as DeskZone
	check(zone != null, "the support desk zone stands without the terminal")
	if anchor != null and AcousticGraphData.nodes.has("F04_B_MONITOR_01"):
		check(GameBoot.b2g(AcousticGraphData.nodes["F04_B_MONITOR_01"].pos).distance_to(anchor.global_position) < .01, "call graph node stands at the desk anchor")
	var operator := world.adapter.resolve("F04_B_MONITOR_STANCE") as Node3D
	check(_city_clear_station(world,operator.global_position+Vector3.UP*.02), "original terminal working stance remains clear")
	# The adjacent lamp must not steal the desk's ordinary player ray.
	world.player.global_position=operator.global_position
	world.player.camera.global_position=operator.global_position+Vector3.UP*PlayerController.STANDING_EYE
	world.player.face_world_point(zone.global_position+Vector3.UP*.9 if zone != null else operator.global_position+Vector3.LEFT)
	world.call_interface.fast=true; world.call_interface.fast_factor=.05
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().process_frame; await get_tree().process_frame
	Input.action_release("interact")
	await get_tree().process_frame; await get_tree().process_frame
	var entered := world.player.call_locked and world.player.seated_interaction is DeskZone
	check(entered and world.call_interface._panel.visible, "actual interact action still enters the sole Vantry call owner")
	if entered:
		world.player.face_world_point(world.player.global_position+Vector3.LEFT)
		Input.action_press("interact")
		await get_tree().process_frame; await get_tree().process_frame
		Input.action_release("interact")
		await get_tree().process_frame; await get_tree().process_frame
		check(not world.player.call_locked and world.player.seated_interaction==null and not world.call_interface._panel.visible, "seated interact releases the same call owner after looking away")
	for identity: String in ["2A_desk","5A_plantable"]:
		var owner := world.adapter.resolve(identity) as StaticBody3D
		for collision: CollisionShape3D in owner.find_children("*","CollisionShape3D",false,false):
			check(collision.shape is ConcavePolygonShape3D,"lamp-bearing furniture collision follows actual source triangles")
	# Sample the open floor round the nook as it stands (Lily's ruling nook_layout_20261116: the layout stays,
	# the samples and the lamp's standing spot move off the furniture), plus the original laundry and stair
	# approaches. These are physical clearance checks, not a route contract.
	for local: Vector3 in [Vector3(-1.65,-3.18,.55),Vector3(-.55,-3.18,1.4),Vector3(.70,-3.18,.80),Vector3(-1.80,-3.18,-1.5),Vector3(1.9,-3.18,2.4)]:
		check(_city_clear_station(world,world.adapter.root.to_global(local)), "nook leaves sampled basement approach clear: "+str(local))
	return {"checks":checks,"parts":count,"triangles":triangles,"production_lamps":installations.lamps.size(),"failures":failures.duplicate()}

func validate_after_teardown() -> Dictionary:
	for identity: String in originals:
		check(AcousticGraphData.nodes[identity] == originals[identity], "teardown restores original electrical graph: "+identity)
	for id: int in mounted_ids: check(not is_instance_id_valid(id), "teardown frees the actual mounted nook/lamp owner")
	return {"checks":checks,"failures":failures.duplicate()}
