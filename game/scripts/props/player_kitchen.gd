class_name PlayerKitchen
extends Node3D
## Flat 4B's own kitchen (ruling p4b_cooking): what the larder holds stands on
## the work table, a dish is made on the plate and eaten by hand. Lily's words:
## "A small 1929 larder (eggs, bread, butter, cheese, tinned soup, coffee, milk)
## making four or five dishes; eating gives a line and a small comfort, no
## hunger system". The comfort is the line and the meal kept in the save.
##
## Direct manipulation only (RUL-013). With nothing served, the player pulls the
## plate toward them: the cookbook's open kitchen card is made, over a lit
## burner when it is cooked. With a dish served, the player lifts it to their
## mouth and holds it there until it is gone. The larder (KitchenLarder) owns
## the stock, the dish and the meals; this node only shows and asks.

const FoodFamily := preload("res://scripts/props/larder_food_family.gd")
## Work-table metres (the Oak120 top is 0.9 high, the player stands at -Z).
const TOP := 0.9
const PLATE_AT := Vector3(-0.44, TOP, -0.12)
const SHELF := {"LarderLoaf": Vector3(-0.42, TOP, 0.21), "LarderCoffeeTin": Vector3(0.04, TOP, 0.21)}
const TINS_AT := [Vector3(-0.24, TOP, 0.21), Vector3(-0.15, TOP, 0.21)]
const PULL := 0.08
const MADE_AT := 0.75
const LIFT := 0.42
const AT_MOUTH := 0.9
const MOUTH := Vector3(0.0, -0.1, -0.26)
const EAT_SECONDS := 4.0
const SETTLE_SPEED := 1.4
const NEAR := 3.0
const LINE_SECONDS := 5.0
## The cold goods' approved models: 4B's icebox shows these in place of the
## shared household stock, on the shelves the fridge's own rows choose.
const COLD := {"eggs": "LarderEggs", "butter": "LarderButter", "cheddar": "LarderCheese", "milk": "LarderMilk"}

var larder: KitchenLarder
var cookbook: Node
var stove: Node
var clock := Callable()
var show_line := Callable()
var serving: Node3D
## 4B's icebox (a FridgeProp); its larder rows are dressed in the approved food.
var icebox: Node
var _dish_draws: Dictionary = {}
var _shelf: Node3D
var _family: RefCounted
var _held := ""
var _pull := 0.0
var _lift := 0.0
var _eating := 0.0
var _unpack_wait := 0.0
var _line: Label
var _line_left := 0.0


func configure(source: KitchenLarder, book: Node, gas_range: Node, minutes: Callable, line := Callable()) -> bool:
	larder = source
	cookbook = book
	stove = gas_range
	clock = minutes
	show_line = line if line.is_valid() else Callable(self, "_show_own_line")
	if larder == null or larder.player_unit == "":
		return false
	_family = FoodFamily.new()
	if not _family.prepare():
		return false
	for dish_id: String in larder.player_dish_ids():
		if not _family.has_variant(str(larder.player_dish(dish_id).model)):
			return false
	serving = Node3D.new()
	serving.name = "Serving"
	add_child(serving)
	serving.position = PLATE_AT
	for dish_id: String in larder.player_dish_ids():
		var holder := Node3D.new()
		holder.name = str(larder.player_dish(dish_id).model)
		serving.add_child(holder)
		_family.mount_variant_visuals_on(holder, holder.name)
		_dish_draws[dish_id] = holder
	_shelf = Node3D.new()
	_shelf.name = "Larder"
	add_child(_shelf)
	preload("res://scripts/props/manipulation_area.gd").install(serving, _grip)
	larder.changed.connect(_on_larder_changed)
	refresh()
	_dress_icebox.call_deferred()
	return true


func _on_larder_changed(unit: String) -> void:
	if unit == larder.player_unit:
		refresh()
		# The runtime root restocks the icebox on the same signal, after this.
		_dress_icebox.call_deferred()


## Rebuilds the table from the save: the pantry goods in stock and the plate.
func refresh() -> void:
	for child: Node in _shelf.get_children():
		_shelf.remove_child(child)
		child.queue_free()
	var unit := larder.player_unit
	if larder.qty(unit, "white_bread") >= 1.0:
		_place("LarderLoaf", SHELF.LarderLoaf)
	if larder.qty(unit, "coffee") >= 1.0:
		_place("LarderCoffeeTin", SHELF.LarderCoffeeTin)
	for i in mini(int(larder.qty(unit, "tinned_soup")), TINS_AT.size()):
		_place("LarderSoupTin", TINS_AT[i], "LarderSoupTin%d" % (i + 1))
	_show_plate()


func _place(variant: String, at: Vector3, label := "") -> void:
	var holder := Node3D.new()
	holder.name = label if label != "" else variant
	_shelf.add_child(holder)
	holder.position = at
	_family.mount_variant_visuals_on(holder, variant)


## Each of 4B's icebox rows that is a cold good the larder keeps gets that
## good's approved model in place of the shared stock's draws; the row, its
## shelf and its turn stay the fridge's. Returns how many rows wear them.
func _dress_icebox() -> int:
	if icebox == null or not is_instance_valid(icebox):
		return 0
	var looks: Dictionary = larder.groceries.get("icebox_looks", {})
	var dressed := 0
	for row: Node in icebox.get_children():
		if not row.has_meta("source_larder_item"):
			continue
		if row.has_node("LarderFood"):
			dressed += 1
			continue
		var source: Array = row.get_meta("source_larder_item")
		var variant := ""
		for good: String in COLD:
			var look: Array = looks.get(good, [])
			if look.size() >= 3 and str(look[0]) == str(source[0]) 					and is_equal_approx(float(look[1]), float(source[2])) and is_equal_approx(float(look[2]), float(source[3])):
				variant = COLD[good]
		if variant == "":
			continue
		for draw: Node in row.get_children():
			(draw as Node3D).visible = false
		if row is MeshInstance3D:
			(row as MeshInstance3D).mesh = null
		var holder := Node3D.new()
		holder.name = "LarderFood"
		row.add_child(holder)
		_family.mount_variant_visuals_on(holder, variant)
		var box := AABB()
		for draw: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			var part := draw.transform * draw.mesh.get_aabb()
			box = part if box.size == Vector3.ZERO else box.merge(part)
		# Centred on the row, standing on its shelf.
		holder.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
		dressed += 1
	return dressed


## The served dish whole; after a meal, that dish's empty crockery; before the
## first, a clean plate.
func _show_plate() -> void:
	var served := larder.player_served()
	var last := str(larder.state.get("units", {}).get(larder.player_unit, {}).get("dish", ""))
	var shown := served if served != "" else (last if _dish_draws.has(last) else "bread_and_butter")
	for dish_id: String in _dish_draws:
		var holder: Node3D = _dish_draws[dish_id]
		holder.visible = dish_id == shown
		for draw: Node in holder.get_children():
			(draw as Node3D).visible = served != "" or str(draw.name).ends_with("_ON_crockery")


func _grip() -> Dictionary:
	if _held != "":
		return {}
	if larder.player_served() != "":
		return {"owner": self, "part": serving, "frame": self, "kind": "slide", "axis": Vector3.UP,
			"minimum": 0.0, "maximum": LIFT, "gesture_travel_px": 220.0, "gesture_screen_axis": Vector2.UP,
			"read": func(): return _lift,
			"write": func(value: float):
				_lift = value
				_pose(),
			"owns": func(): return _held == "eat",
			"begin": func():
				_held = "eat"
				_eating = 0.0
				return true,
			"end": func():
				_held = ""}
	return {"owner": self, "part": serving, "frame": self, "kind": "slide", "axis": Vector3.BACK,
		"minimum": 0.0, "maximum": PULL, "gesture_travel_px": 140.0, "gesture_screen_axis": Vector2.DOWN,
		"read": func(): return _pull,
		"write": func(value: float):
			_pull = value
			_pose(),
		"owns": func(): return _held == "make",
		"begin": func():
			_held = "make"
			return true,
		"end": func():
			_held = ""
			if _pull >= PULL * MADE_AT:
				make(cookbook.open_card() if cookbook != null and cookbook.has_method("open_card") else "")}


## Makes the dish on the open kitchen card. Returns true when one is served.
func make(dish_id: String) -> bool:
	if larder.player_served() != "":
		return false
	if dish_id == "":
		_say(larder.player_line("empty"))
		return false
	var dish := larder.player_dish(dish_id)
	if dish.is_empty():
		return false
	if str(dish.station) == "stove" and not (stove != null and stove.has_method("any_burner_lit") and stove.any_burner_lit()):
		_say_once(larder.player_line("unlit"))
		return false
	if not larder.player_short(dish_id).is_empty():
		_say(larder.player_line("short"))
		return false
	if not larder.player_make(dish_id, _now()):
		return false
	_say(larder.player_line("ready") % str(dish.name))
	return true


## The meal: its approved line, and the plate left empty.
func eat() -> String:
	var line := larder.player_eat(_now())
	if line != "":
		_say(line)
	return line


func _pose() -> void:
	var home := PLATE_AT
	var player: Node3D = get_tree().get_first_node_in_group("player_controller") as Node3D if is_inside_tree() else null
	if _lift > 0.0 and player != null and "camera" in player:
		var raised := _lift / LIFT
		var camera: Camera3D = player.camera
		serving.position = home.lerp(to_local(camera.global_transform * MOUTH), raised)
		serving.global_basis = Basis(camera.global_basis.x, 0.2 * raised)
		return
	serving.basis = Basis.IDENTITY
	serving.position = home + Vector3(0, 0, -_pull)


func _process(delta: float) -> void:
	if larder == null:
		return
	if _held == "eat":
		if _lift >= LIFT * AT_MOUTH:
			_eating += delta
			if _eating >= EAT_SECONDS and larder.player_served() != "":
				eat()
		_pose()
	elif _lift > 0.0 or _pull > 0.0:
		_lift = maxf(_lift - SETTLE_SPEED * delta * LIFT, 0.0)
		_pull = maxf(_pull - SETTLE_SPEED * delta * PULL, 0.0)
		_pose()
	_unpack_wait -= delta
	if _unpack_wait <= 0.0:
		_unpack_wait = 1.0
		var player := get_tree().get_first_node_in_group("player_controller") as Node3D
		if player != null and player.global_position.distance_to(global_position) <= NEAR \
				and _carries_groceries():
			larder.player_unpack(_now())
	if _line != null and _line_left > 0.0:
		_line_left -= delta
		if _line_left <= 0.0:
			_line.text = ""


func _carries_groceries() -> bool:
	for record: Variant in PersonInventory.items(PersonInventory.PLAYER).values():
		if record is Dictionary and str(record.get("kind", "")) == "grocery":
			return true
	return false


func _now() -> float:
	return float(clock.call()) if clock.is_valid() else 0.0


## As _say, but not again while the same words are still on screen: a
## repeated attempt does not stack the same line.
func _say_once(words: String) -> void:
	if words != "" and shown_line() == words and _line_left > 0.0:
		return
	_say(words)


func _say(words: String) -> void:
	if words != "" and show_line.is_valid():
		show_line.call(words)


## Until the room's look-line subtitle is handed in, the line shows low and
## centred like the luncheonette's overheard talk.
func _show_own_line(words: String) -> void:
	if _line == null:
		var layer := CanvasLayer.new()
		layer.layer = 59
		add_child(layer)
		_line = Label.new()
		_line.name = "KitchenLine"
		_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_line.offset_left = 160.0
		_line.offset_right = -160.0
		_line.offset_top = -170.0
		_line.offset_bottom = -70.0
		_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_line.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_line.add_theme_color_override("font_color", Color(0.93, 0.92, 0.88))
		_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_line.add_theme_constant_override("outline_size", 6)
		_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_line)
	_line.text = words
	_line_left = LINE_SECONDS


func shown_line() -> String:
	return _line.text if _line != null else ""
