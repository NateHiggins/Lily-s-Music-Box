extends "res://tests/orison_v2_connected_exterior_route_test.gd"

const Hands := preload("res://tests/v2_fire_maintenance_hand_bench.gd")
const SHOP := "harukiya"
const DRINK := "whiskey_no_questions"


func _init() -> void:
	route_label = "HARUKIYA BAR SALE"


func _route() -> void:
	await _exercise_counter()
	var output := FileAccess.open(OS.get_environment("SHOT_DIR").path_join("bar_sale_observation.json"), FileAccess.WRITE)
	if not _require(output != null, "write the bar transaction observation"): return
	output.store_string(JSON.stringify({"shop": SHOP, "item": DRINK, "checks": interaction_checks}, "  "))
	output.close()


func _exercise_counter() -> void:
	var bar := world.shop_counters.get(SHOP) as Node3D
	if not _require(is_instance_valid(bar) and bar.get_parent() == world.bar_region.actors,
			"Harukiya mounts one point through its bar region"): return
	if not _require(is_instance_valid(world.harukiya_counter.glass) and is_instance_valid(world.harukiya_strips.top),
			"the staff glass and comic strip stack still mount"): return
	if not _require(bar.item_ids == ["house_lager", DRINK, "sake_warm", "soda_and_bitters", "rice_crackers", "shoyu_bottle"],
			"the picker lists the authored bar group and leaves the stage and strips to their existing owners"): return
	# Probe the unobstructed top next to the housing, clear of the moving controls.
	var top := bar.to_global(Vector3.RIGHT * .24)
	var support := PhysicsRayQueryParameters3D.create(top + Vector3.UP * .08, top + Vector3.DOWN * .12, 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(support)
	var surface := hit.get("collider") as Node
	if not _require(surface != null and world.bar_region.is_ancestor_of(surface)
			and absf(hit.position.y - top.y) < .025,
			"the placed sale point has the registered bar countertop below it"): return
	var clock := CampaignClock.new()
	clock.configure_date(1928, 11, 15, 1200)
	var economy: Node = world.get_node("CaretakerEconomy")
	economy.book().cash = 100
	var units: float = world.shop_stock.units(SHOP, "bar")
	var case_state := var_to_bytes(CarriedCase.data())
	var hand := Hands.new()
	hand.set_meta("shared_world_validation", true)
	add_child(hand)
	hand.player = player
	var customer_stance := Vector3.LEFT * .82 + Vector3.DOWN * 1.08 + Vector3.FORWARD * .92
	player.global_position = bar.to_global(customer_stance + Vector3.FORWARD * .50)
	player.velocity = Vector3.ZERO
	player.set_mouse_released(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not await _walk_world(bar.to_global(customer_stance)): return
	if not _require(player.is_on_floor(), "the player reaches the selector from the actual bar floor"): return
	await hand.aim(bar.selector.to_global(Vector3(0, .094, -.025)))
	hand.click()
	if not _require(player._grab.active() and player._grab.target.part == bar.selector,
			"ordinary primary input grabs the selector from the customer side"): return
	var index: int = bar.item_ids.find(DRINK)
	var moved: bool = await hand._gesture_to(bar._stop_travel(index))
	if player._grab.active():
		hand.click()
	if not _require(moved and not player._grab.active() and bar.selected_item() == DRINK,
			"mouse travel selects the whiskey and the next click releases"): return
	await _capture_interaction("harukiya_whiskey_selected")
	if not _require(await hand._stroke(bar.terminal, bar.terminal.TRAVEL),
			"ordinary input completes the settlement lever stroke"): return
	if not _require(bar.flag.text == "SETTLED" and economy.book().cash == 65,
			"the bar accepts exactly thirty-five cents"): return
	var sale: Dictionary = economy.book().get("sales", {}).get(SHOP + "/" + DRINK, {})
	_require(sale == {"count": 1, "cents": 35} and is_equal_approx(world.shop_stock.units(SHOP, "bar"), units - 1.0),
			"the ledger records one sale and one stock unit is removed")
	_require(PersonInventory.goods_count(PersonInventory.PLAYER, DRINK) == 0 and var_to_bytes(CarriedCase.data()) == case_state,
			"the consumed drink leaves the carried case unchanged")
	await _capture_interaction("harukiya_whiskey_settled")
	clock.configure_date(1928, 11, 15, 1080)
	var closed_units: float = world.shop_stock.units(SHOP, "bar")
	if not _require(await hand._stroke(bar.terminal, bar.terminal.TRAVEL),
			"the same lever can be operated before opening time"): return
	_require(bar.flag.text == "LINE CLOSED" and economy.book().cash == 65
			and is_equal_approx(world.shop_stock.units(SHOP, "bar"), closed_units)
			and economy.book().get("sales", {}).get(SHOP + "/" + DRINK, {}) == sale,
			"closed service leaves cash, stock and the sale ledger untouched")
