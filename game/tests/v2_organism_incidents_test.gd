extends Node
## Organism incidents in V2 (v1r_organism_incidents_20261109): a resident
## reports a neighbour's organism in their flat as a V2 work order, the report
## can hold one of the flat's appliances, and fixing it closes the order and
## drives the growth out.

var _fails := 0
var _checks := 0


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_fails += 1
		print("  [FAIL] ", label)
	else:
		print("  [PASS] ", label)
	return ok


func _ready() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	var world := (load("res://scenes/building/orison_v2_runtime.tscn") as PackedScene).instantiate()
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	_check(not world.startup_failed, "the V2 world starts")
	if world.startup_failed:
		_finish(world)
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	var inc: Node = world.organism_incidents
	_check(inc != null and inc.enabled, "organism incidents are composed and enabled")
	if inc == null:
		_finish(world)
		return
	var with_props := 0
	for unit: String in inc.flat_props:
		if not (inc.flat_props[unit] as Array).is_empty():
			with_props += 1
	print("[V2 ORGANISM INCIDENTS] %d flats can report; %d hold appliances" % [inc.flats.size(), with_props])
	_check(inc.flats.size() >= 10, "case flats on living storeys can report")
	_check(with_props * 2 >= inc.flats.size(), "most reporting flats hold appliances it can fault")

	# Mina's organism in someone else's flat on her storey.
	var enc: Node = world.apartment_encroachment
	var source_case := "mina_caption_crisis"
	var storey: String = enc._floor_of(source_case)
	var unit := ""
	var appliance: FunctionalProp
	for candidate: String in inc.flats:
		if str(inc.flats[candidate].floor_id) != storey or str(inc.flats[candidate].case_id) == source_case:
			continue
		for prop: FunctionalProp in inc.flat_props.get(candidate, []):
			var identity: String = inc._appliance_identity(prop)
			if not str(prop.name).begins_with("@") and not identity.is_empty() \
					and inc._find_appliance(candidate, {"appliance": identity, "condition": prop.prop_type}) == prop:
				unit = candidate
				appliance = prop
				break
		if appliance != null:
			break
	_check(appliance != null, "a neighbour of Mina's on %s holds an identified appliance" % storey)
	if appliance == null:
		_finish(world)
		return
	var at := appliance.global_position
	inc._forced_roll = "1"
	var before := int(inc.reports_filed)
	inc._report(unit, source_case, {"at": at, "count": 40})
	_check(int(inc.reports_filed) == before + 1, "the resident of %s files a report" % unit)
	var record: Dictionary = inc._record(unit)
	var order_id := str(record.get("order_id", ""))
	_check(order_id.begins_with("ORG-" + unit), "the report is a V2 work order (%s)" % order_id)
	_check(world.work_orders.is_active(order_id),
		"the work order is active")
	var condition := str(record.get("condition", ""))
	_check(not condition.is_empty(), "the report holds one of the flat's appliances")
	var prop := inc._find_appliance(unit, record) as FunctionalProp
	if not _check(prop == appliance and prop != null and prop.state == FunctionalProp.PState.FAULT,
			"the recorded appliance is in fault"):
		_finish(world)
		return
	_check(record.has("appliance") and record.has("site_in_unit") and not record.has("prop") and not record.has("at"),
		"the open repair saves an appliance identity and a flat-relative site")
	var shifted: Dictionary = inc.flats[unit].duplicate()
	shifted.rect += Vector4(2, -3, 2, -3)
	shifted.floor_y += 3.2
	var shifted_position: Vector3 = inc._report_position(shifted, record)
	_check(shifted_position.distance_to(at + Vector3(2, 3.2, -3)) < .001,
		"the report site follows the current rectangle and storey instead of its old world position")
	var rebuilt: Node = await _reload_condition(world, unit, order_id, record, appliance)
	_finish(rebuilt)


func _reload_condition(world: Node, unit: String, order_id: String, record: Dictionary,
		appliance: FunctionalProp) -> Node:
	var prior_save := RealityState.save_path
	var prior_persistence := RealityState.persistence_enabled
	var path := "user://tests/organism_repair_%s/campaign.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	RealityState.save_path = path
	RealityState.persistence_enabled = true
	RealityState.data.intro_complete = true

	# Preserve the real station while simulating an authored reparent in the
	# saved world. The second V2 instance uses its original production tree.
	var relocated := Node3D.new()
	relocated.name = "RetiredOrganismFixtureParent"
	world.add_child(relocated)
	appliance.reparent(relocated, true)
	var old_path := str(world.get_path_to(appliance))
	var stable := str(record.get("appliance", ""))
	var saved := RealityState.save_game()
	var disk_bytes := FileAccess.get_file_as_bytes(path) if saved else PackedByteArray()
	var disk: Variant = JSON.parse_string(disk_bytes.get_string_from_utf8()) if saved else null
	_check(disk is Dictionary and disk.get("organism_incidents", {}).get(unit, {}).get("appliance") == stable,
		"the production writer commits the open repair to disk")
	var shot_dir := OS.get_environment("SHOT_DIR")
	if not shot_dir.is_empty():
		var retained := FileAccess.open(shot_dir.path_join("open_repair_snapshot.json"), FileAccess.WRITE)
		_check(retained != null and not disk_bytes.is_empty(), "retain the exact pre-closure save generation")
		if retained != null:
			retained.store_buffer(disk_bytes)
			retained.close()
	world.shutdown_for_tests()
	remove_child(world)
	world.free()
	await get_tree().physics_frame
	await get_tree().process_frame

	RealityState.reset_campaign_for_tests()
	RealityState.load_game()
	_check(RealityState.load_status().get("status") == "loaded",
		"the production reader opens the campaign after teardown")
	var rebuilt := (load("res://scenes/building/orison_v2_runtime.tscn") as PackedScene).instantiate()
	add_child(rebuilt)
	while not rebuilt.startup_failed and rebuilt.startup_ms <= 0.0:
		await get_tree().process_frame
	_check(not rebuilt.startup_failed, "the reloaded V2 world starts")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var incidents: Node = rebuilt.organism_incidents
	if not rebuilt.startup_failed and incidents != null:
		var entry: Dictionary = incidents._record(unit)
		var held := incidents._find_appliance(unit, entry) as FunctionalProp
		_check(not entry.is_empty() and entry.get("appliance") == stable
				and rebuilt.work_orders.is_active(order_id), "the same open order survives reconstruction")
		if held != null:
			_check(rebuilt.get_node_or_null(old_path) == null and held.state == FunctionalProp.PState.FAULT,
				"the identified appliance is held at its rebuilt scene path")
			var service_point := held.get_node_or_null("OrganismConditionPoint")
			_check(service_point != null, "the rebuilt appliance has a service point")
			if service_point != null:
				service_point.free()
			held.state = FunctionalProp.PState.IDLE
			entry.erase("appliance")
			entry["prop"] = old_path
			entry.erase("site_in_unit")
			var legacy_site := held.global_position
			entry["at"] = [legacy_site.x, legacy_site.y, legacy_site.z]
			var legacy_position: Vector3 = incidents._report_position(incidents.flats[unit], entry)
			_check(legacy_position.is_equal_approx(legacy_site), "older reports preserve their saved site")
			incidents.attach_props()
			_check(entry.get("appliance") == stable and not entry.has("prop")
					and held.state == FunctionalProp.PState.FAULT,
				"an older save with a stale parent path rebinds the uniquely named appliance")
			incidents.attach_props()
			_check(held.find_children("OrganismConditionPoint*", "", false, false).size() == 1,
				"rearming a held condition twice creates one service point")
			_check(incidents.fix(unit, held), "fixing the restored appliance is accepted")
			_check(held.state == FunctionalProp.PState.IDLE, "the appliance is restored")
			_check(bool(incidents._record(unit).get("closed", false)), "the original work order closes")
		else:
			_check(false, "the reloaded condition resolves its original appliance")
	else:
		_check(false, "the reloaded world owns the organism condition")
	RealityState.persistence_enabled = prior_persistence
	RealityState.save_path = prior_save
	return rebuilt

func _finish(world: Node) -> void:
	var ok := _fails == 0
	print("[V2 ORGANISM INCIDENTS] RESULT: %s (%d checks, %d failures)" % ["PASS" if ok else "FAIL", _checks, _fails])
	if world.has_method("shutdown_for_tests"):
		world.shutdown_for_tests()
	get_tree().quit(0 if ok else 1)
