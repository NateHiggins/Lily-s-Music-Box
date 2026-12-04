extends Node
## Flat 4B's kitchen (slice C, ruling p4b_cooking; lines p4b_kitchen_lines_20261204).
## Headless, with an isolated save: the larder seeds 4B once, the table shows its
## pantry goods, a dish is made from the open kitchen card (cooked ones only over
## a lit burner), eating by holding it at the mouth gives the approved first and
## then repeat line, shortages and an empty plate answer with their lines, the
## player's shop groceries unpack into the flat, and a disk reload keeps it all.

var failures: Array[String] = []
var checks := 0


class Book extends Node:
	var card := ""
	func open_card() -> String:
		return card


class GasRange extends Node:
	var lit := false
	func any_burner_lit() -> bool:
		return lit


func check(ok: bool, label: String) -> bool:
	checks += 1
	print(("  [ok] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)
	return ok


func _ready() -> void:
	await _run()
	print("[PLAYER KITCHEN] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	var dishes: Variant = JSON.parse_string(FileAccess.get_file_as_string(KitchenLarder.COOKBOOK))
	var homes := {}
	for dish: Dictionary in dishes.dishes:
		homes[str(dish.resident)] = "T_" + str(dish.resident)
	var larder := KitchenLarder.new()
	if not check(larder.load_data(homes) and larder.load_player(), "the larder and the player's dishes load: %s" % [larder.errors]):
		return
	check(larder.bind(RealityState.data, RealityState.commit), "the larder binds to the save")
	var unit := larder.player_unit
	check(unit == "4B" and larder.state.units.has("4B"), "flat 4B has a larder record")
	check(is_equal_approx(larder.qty(unit, "eggs"), 6.0) and is_equal_approx(larder.qty(unit, "tinned_soup"), 2.0),
			"it starts with the seeded groceries")
	check(KitchenLarder.valid(RealityState.data[KitchenLarder.STATE_KEY]), "the record keeps the save shape")
	check(larder.player_dish_ids().size() == 5, "five dishes, as ruled")
	larder.bind(RealityState.data, RealityState.commit)
	check(is_equal_approx(larder.qty(unit, "eggs"), 6.0), "binding again does not seed twice")

	var book := Book.new()
	var gas := GasRange.new()
	add_child(book)
	add_child(gas)
	var kitchen := PlayerKitchen.new()
	add_child(kitchen)
	# A stand-in icebox holding its rows the way FridgeProp builds them.
	var cold := Node3D.new()
	add_child(cold)
	kitchen.icebox = cold
	var looks: Dictionary = larder.groceries.icebox_looks
	for good: String in ["eggs", "butter", "cheddar", "milk", "leftovers"]:
		if not looks.has(good):
			continue
		var look: Array = looks[good]
		var row := MeshInstance3D.new()
		row.mesh = BoxMesh.new()
		row.set_meta("source_larder_item", [str(look[0]), Color.WHITE, float(look[1]), float(look[2]), int(look[4])])
		var shared := MeshInstance3D.new()
		shared.name = "SharedStock"
		row.add_child(shared)
		cold.add_child(row)
	if not check(kitchen.configure(larder, book, gas, func(): return 600.0), "the kitchen mounts its food stock"):
		return
	var shelf := kitchen.get_node("Larder")
	var names := []
	for child: Node in shelf.get_children():
		names.append(str(child.name))
	check(names.has("LarderLoaf") and names.has("LarderCoffeeTin") and names.filter(func(n): return str(n).contains("LarderSoupTin")).size() == 2,
			"the table shows the loaf, the coffee tin and two tins of soup: %s" % [names])
	await get_tree().process_frame
	var dressed := cold.get_children().filter(func(row): return row.has_node("LarderFood"))
	check(dressed.size() == 4 and dressed.all(func(row): return not (row.get_node("SharedStock") as Node3D).visible and (row as MeshInstance3D).mesh == null and not row.get_node("LarderFood").find_children("*", "MeshInstance3D", true, false).is_empty()),
			"the icebox's eggs, butter, cheese and milk wear their approved models (%d)" % dressed.size())
	check(kitchen._dress_icebox() == 4 and dressed.all(func(row): return row.get_children().filter(func(c): return str(c.name).begins_with("LarderFood")).size() == 1),
			"dressing again changes nothing")
	check(not (cold.get_child(cold.get_child_count() - 1) as Node).has_node("LarderFood"), "leftovers keep the shared carton")
	var draws := kitchen.serving.find_children("*", "MeshInstance3D", true, false)
	check(not draws.is_empty() and draws.all(func(d): return (d as MeshInstance3D).mesh != null and (d as MeshInstance3D).mesh.surface_get_material(0) != null),
			"every dish draw has its catalogue material")

	book.card = ""
	check(not kitchen.make(book.card) and kitchen.shown_line() == "Only crumbs left.", "no card open: only crumbs")
	book.card = "coffee"
	check(not kitchen.make("coffee") and larder.player_served() == "", "coffee is not made over a cold stove")
	check(kitchen.shown_line() == "Cold burner. Even I know you light it first.", "a cold burner says so (Lily's line)")
	var shown_for := kitchen._line_left
	kitchen._line_left -= 1.0
	kitchen.make("coffee")
	check(kitchen._line_left == shown_for - 1.0, "a repeated try does not say it again while it shows")
	gas.lit = true
	check(kitchen.make("coffee") and larder.player_served() == "coffee", "a lit burner makes the coffee")
	check(kitchen.shown_line() == "Coffee is ready.", "the ready line names it, and the cold-burner line is not said")
	check(is_equal_approx(larder.qty(unit, "coffee"), 7.0) and is_equal_approx(larder.qty(unit, "milk"), 3.75), "it uses the coffee and the milk")
	check(not kitchen.make("cheese_toast"), "nothing more is made while a dish waits")

	# Eat by holding it at the mouth.
	var grip: Dictionary = kitchen._grip()
	check(str(grip.get("kind", "")) == "slide" and grip.get("axis") == Vector3.UP, "a served dish lifts")
	check(bool(grip.begin.call()), "the hand takes it")
	grip.write.call(PlayerKitchen.LIFT)
	for frame in 5:
		kitchen._process(1.0)
	grip.end.call()
	check(larder.player_served() == "" and larder.player_eaten("coffee") == 1, "held at the mouth, it is drunk")
	check(kitchen.shown_line() == "Strong enough to stand a spoon in. I'm awake now.", "the first line")
	check(kitchen.make("coffee"), "another cup")
	check(kitchen.eat() == "The second cup is never as good as the first.", "and the repeat line")

	var make_grip: Dictionary = kitchen._grip()
	check(make_grip.get("axis") == Vector3.BACK, "an empty plate is pulled toward you to make the next")
	larder.state.units[unit].stock.eggs.qty = 0.0
	check(not kitchen.make("eggs_on_toast") and kitchen.shown_line() == "Not enough in the icebox for that.", "short of eggs")
	gas.lit = false
	check(kitchen.make("bread_and_butter") and kitchen.eat() == "Plain, and exactly enough.", "bread and butter needs no stove")

	# The shop's groceries come home.
	PersonInventory.carry(PersonInventory.PLAYER, "eggs", 12.0)
	var put := larder.player_unpack(700.0)
	check(put == ["eggs"] and is_equal_approx(larder.qty(unit, "eggs"), 12.0), "they go into 4B's icebox")

	# A disk reload keeps the larder and the meals.
	var path := "user://player_kitchen_%d.save" % OS.get_process_id()
	RealityState.save_path = path
	RealityState.persistence_enabled = true
	check(RealityState.save_game(), "the isolated save is written")
	RealityState.flush_background_saves()
	RealityState.data[KitchenLarder.STATE_KEY] = {"units": {}, "events": []}
	RealityState.load_game()
	var reloaded: Dictionary = RealityState.data.get(KitchenLarder.STATE_KEY, {})
	check(reloaded.get("units", {}).get("4B", {}).get("eaten", {}).get("coffee", 0) == 2 \
			and is_equal_approx(float(reloaded.units["4B"].stock.eggs.qty), 12.0), "the reload keeps the meals and the stock")
	RealityState.persistence_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
