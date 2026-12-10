extends "res://tests/carried_case_route_test.gd"
## Flat 4B's kitchen in the production V2 root (slice C, ruling p4b_cooking). The
## runtime root mounts the player's kitchen on 4B's work table with its larder:
## the pantry goods stand on the table, the icebox shows the flat's cold stock,
## the player's aim finds the plate and the cookbook as grips, and a real click
## takes the plate's grip. A dish served and the cookbook open on a kitchen card
## are photographed with the food's loaded PBR maps checked for complete mips.
## The grips' drags (make, eat, turn) are exercised in PlayerKitchenTest and
## CookbookDirectTest; a lit burner and a served dish are fixtures here.

const STATION := "KitchenPrep_4B"
var shots: Array[String] = []


func _init() -> void:
	route_label = "PLAYER KITCHEN ROUTE"


func _run() -> void:
	await super._run()
	get_tree().quit(0 if failures.is_empty() else 1)


func _clear_feet(at: Vector3) -> bool:
	var collision: CollisionShape3D = null
	for child: Node in player.get_children():
		if child is CollisionShape3D:
			collision = child
			break
	if collision == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = Transform3D(Basis.IDENTITY, at) * collision.transform
	query.exclude = [player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _stand_at(station: Node3D) -> bool:
	for distance: float in [.75, .9, 1.05, 1.2]:
		for x: float in [-.3, -.15, 0.]:
			var feet: Vector3 = station.to_global(Vector3(x, .025, -distance))
			if _clear_feet(feet + Vector3.UP * .02):
				player.global_position = feet
				player.velocity = Vector3.ZERO
				await get_tree().physics_frame
				await get_tree().physics_frame
				return true
	return false


func _aim(point: Vector3) -> void:
	player.camera.look_at(point)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.camera.look_at(point)


func _shot(label: String) -> void:
	var directory := OS.get_environment("SHOT_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in 6:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if _require(image.save_png(directory.path_join(label + ".png")) == OK, "photographed " + label):
		shots.append(label)


func _route() -> void:
	var station := world.adapter.resolve(STATION) as Node3D
	if not _require(station != null, "4B's work table is installed"):
		return
	var kitchen := station.get_node_or_null("PlayerKitchen") as PlayerKitchen
	var cookbook := station.get_node_or_null("Cookbook") as CookbookProp
	if not _require(kitchen != null and cookbook != null, "the runtime root mounts 4B's kitchen beside the cookbook"):
		return
	var larder: KitchenLarder = kitchen.larder
	_require(larder.player_unit == "4B" and larder.state.units.has("4B"), "4B's larder rides the household save record")
	_require(station.get_node_or_null("Pantry") == null, "4B shows its own goods, not the generic pantry boxes")
	var shelf := kitchen.get_node("Larder")
	_require(shelf.get_node_or_null("LarderLoaf") != null and shelf.get_node_or_null("LarderCoffeeTin") != null \
			and shelf.get_node_or_null("LarderSoupTin1") != null, "the loaf, the coffee and the soup stand on the table")
	var icebox: Node = world.adapter.root.find_child("F04_B_FRIDGE_01", true, false)
	_require(icebox != null and bool(icebox.get("larder_bound")) and not (icebox.get("larder_items") as Array).is_empty(),
			"4B's icebox shows the flat's cold stock")
	var cold_rows: Array = []
	if icebox != null:
		cold_rows = icebox.get_children().filter(func(row): return row.has_meta("source_larder_item") and row.has_node("LarderFood"))
	_require(cold_rows.size() == PlayerKitchen.COLD.size(), "the eggs, butter, cheese and milk on 4B's shelves are the approved models (%d)" % cold_rows.size())
	for row: Node in cold_rows:
		_require((row.get_node("LarderFood") as Node3D).is_visible_in_tree()
				and row.get_children().all(func(c): return c.name == &"LarderFood" or not (c as Node3D).visible),
				"only the approved model shows on row %s" % row.name)
	var maps := {}
	for draw: MeshInstance3D in kitchen.find_children("*", "MeshInstance3D", true, false):
		var material := draw.mesh.surface_get_material(0) as StandardMaterial3D
		if not _require(material != null and not material.uv1_triplanar, "authored PBR on " + str(draw.name)):
			continue
		for texture: Texture2D in [material.albedo_texture, material.normal_texture, material.roughness_texture]:
			if texture == null or maps.has(texture.resource_path):
				continue
			var image := texture.get_image()
			maps[texture.resource_path] = image != null and image.has_mipmaps() \
					and image.get_mipmap_count() == int(floor(log(maxi(image.get_width(), image.get_height())) / log(2.)))
			_require(maps[texture.resource_path], "complete loaded mip chain: " + texture.resource_path)
	_require(not maps.is_empty(), "the food's catalogue maps are loaded")
	if not _require(await _stand_at(station), "a clear stance at 4B's work table"):
		return
	player.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Aiming at the plate offers its grip; aiming alone changes nothing.
	await _aim(kitchen.serving.global_position + Vector3.UP * 0.01)
	var target: Dictionary = player._grab.find_target()
	_require(target.get("owner") == kitchen and target.get("part") == kitchen.serving, "the aim finds the plate's grip")
	_require(larder.player_served() == "" and not player._grab.active(), "aiming makes nothing")
	await _shot("kitchen_table_4b")
	await _aim(cookbook.global_position + Vector3.UP * 0.03)
	var book_target: Dictionary = player._grab.find_target()
	_require(book_target.get("owner") == cookbook, "the aim finds the cookbook's cover")
	# Fixtures: a lit burner, a dish served, the book laid open on its first card.
	var stove: Node = world.adapter.root.find_child("F04_B_STOVE_01", true, false)
	_require(stove != null and stove.has_method("any_burner_lit"), "4B's stove answers whether it is lit")
	# Burner 0 may be the service game's blocked jet; light the first one that takes.
	var burner := -1
	for index in 4:
		if index != int(stove.get("blocked_burner")) and stove.set_burner_lit(index, true):
			burner = index
			break
	await get_tree().create_timer(0.5).timeout
	_require(burner >= 0 and stove.any_burner_lit(), "a burner on 4B's stove is lit (%d)" % burner)
	_require(kitchen.make("eggs_on_toast") and larder.player_served() == "eggs_on_toast",
			"eggs on toast is made over the lit burner (short %s, served '%s', line '%s')" % [larder.player_short("eggs_on_toast"), larder.player_served(), kitchen.shown_line()])
	var cover: Dictionary = cookbook.cover_grip()
	cover.begin.call()
	cover.write.call(PI)
	cover.end.call()
	while cookbook.open_card() == "" and cookbook.spread_index < cookbook.spread_count() - 1:
		var leaf: Dictionary = cookbook.leaf_grip(true)
		leaf.begin.call()
		leaf.write.call(PI)
		leaf.end.call()
		await get_tree().process_frame
	_require(cookbook.open_card() == "eggs_on_toast", "the book opens on the first kitchen card")
	await get_tree().create_timer(0.6).timeout
	await _aim(kitchen.serving.global_position.lerp(cookbook.global_position, 0.5))
	await _shot("kitchen_served_and_card")
	player.camera.global_position = kitchen.serving.global_position + Vector3(0.0, 0.32, -0.28)
	player.camera.look_at(kitchen.serving.global_position)
	await _shot("kitchen_dish_close")
	# A real click takes the served plate's lift and the next click lets it go.
	await _aim(kitchen.serving.global_position + Vector3.UP * 0.02)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	player._unhandled_input(event)
	await get_tree().physics_frame
	_require(player._grab.active() and kitchen._held == "eat", "a click takes the plate to lift it")
	player._unhandled_input(event)
	await get_tree().physics_frame
	_require(not player._grab.active() and kitchen._held == "", "the next click lets it go")
	if burner >= 0:
		stove.set_burner_lit(burner, false)
	# The icebox opened, its shelves seen from where the player would stand.
	if icebox != null and icebox.has_method("set_door_open"):
		icebox.set_door_open(true)
		await get_tree().create_timer(0.7).timeout
		var box := icebox as Node3D
		player.camera.global_position = box.to_global(Vector3(0.05, 0.62, -0.78))
		player.camera.look_at(box.to_global(Vector3(0.0, 0.48, 0.0)))
		await _shot("kitchen_icebox_open")
		icebox.set_door_open(false)
	var directory := OS.get_environment("SHOT_DIR")
	if not directory.is_empty():
		FileAccess.open(directory.path_join("player_kitchen_route.json"), FileAccess.WRITE).store_string(JSON.stringify({
			"evidence_class": "INERT", "scope": "Installed 4B kitchen mount, the icebox's approved cold goods, aim targets, a real click on the plate grip, loaded PBR mips and posed views; drags and save round trips are in PlayerKitchenTest and CookbookDirectTest. No artistic acceptance.",
			"shots": shots, "loaded_maps": maps, "failures": failures}, "\t"))
