extends Node
## The house cookbook worked by hand (RUL-013), headless: no legacy control or
## reading panel; shut, it has no open card and no close look; the front
## board's hinge grip opens it past the reading angle onto the title spread;
## the right-hand leaf carried across turns on through every house receipt to
## flat 4B's kitchen cards, announcing the first; the left-hand leaf carried
## back turns back; on the title spread the left page is the board and shuts
## the book. Grips are taken through the real ManipulationArea targets and
## worked by their own begin, write and end, as ConstrainedGrab works them.

var failures: Array[String] = []
var checks := 0


func check(ok: bool, label: String) -> bool:
	checks += 1
	print(("  [ok] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)
	return ok


func _ready() -> void:
	await _run()
	print("[COOKBOOK DIRECT] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _run() -> void:
	var dishes: Variant = JSON.parse_string(FileAccess.get_file_as_string(KitchenLarder.COOKBOOK))
	var homes := {}
	for dish: Dictionary in dishes.dishes:
		homes[str(dish.resident)] = "T_" + str(dish.resident)
	var larder := KitchenLarder.new()
	if not check(larder.load_data(homes) and larder.load_player(), "the larder and the player's dishes load: %s" % [larder.errors]):
		return
	var cards := larder.player_dish_ids()
	check(not cards.is_empty(), "flat 4B has kitchen cards")

	var book := CookbookProp.new()
	book.name = "Cookbook"
	book.setup(larder)
	add_child(book)
	await get_tree().process_frame
	var heard: Array[String] = []
	book.card_opened.connect(func(id: String): heard.append(id))

	var legacy := 0
	for node: Node in book.find_children("*", "", true, false):
		if node is PropControlArea or node is CookbookPanel:
			legacy += 1
	check(legacy == 0 and not book.has_method("interact_control") and not book.has_method("control_prompt"),
			"no PropControlArea, reading panel or legacy control remains")
	check(book.is_in_group("cookbooks"), "the book is still in the cookbooks group")
	check(book.open_card() == "" and book.inspection_view().is_empty(), "shut: no open card and no close look")
	check(not book.inspection_view_for(book).is_empty(), "shut in the hand: the close look still has a view of the cover")

	var cover := _target(book, "CoverPivot/FrontBoard/ManipulationTarget")
	check(str(cover.get("kind", "")) == "hinge" and cover.get("part") == book.get_node("CoverPivot")
			and cover.get("axis") == Vector3.BACK and is_equal_approx(float(cover.get("maximum", 0.0)), PI),
			"the front board is a hinge about the spine, 0 to PI")
	check(_target(book, "TurningLeaf/ManipulationTarget").is_empty(), "shut: no leaf can be turned")
	check(_work(cover, 0.4) and is_equal_approx(book.opening, 0.4) and not book.get_node("RightPage").visible,
			"a little open: the cover follows the hand, nothing to read yet")
	check(_work(_target(book, "CoverPivot/FrontBoard/ManipulationTarget"), PI) and is_equal_approx(book.opening, PI),
			"the cover carried over lies open")
	check(book.get_node("RightPage").visible and book.get_node("CoverPivot/LeftPage").visible and book.spread_index == 0,
			"open: a two-page spread shows, at the title")
	check(_texts(book, "CoverPivot/LeftPage").has(str(larder.cookbook.title).to_upper())
			and _texts(book, "RightPage").has(str(larder.cookbook.foreword)), "the title spread prints the title and the foreword")
	var view := book.inspection_view()
	var eye: Vector3 = view.get("from", Vector3.ZERO)
	var spread_at: Vector3 = view.get("at", Vector3.ZERO)
	check(view.has("from") and view.has("at") and absf(eye.distance_to(spread_at) - 0.35) < 0.02,
			"open: the close look looks down on the spread from about 0.35 m")
	check(book.open_card() == "" and heard.is_empty(), "the title spread is no kitchen card")

	var leaf := _target(book, "TurningLeaf/ManipulationTarget")
	check(str(leaf.get("kind", "")) == "hinge" and leaf.get("gesture_screen_axis") == Vector2.LEFT,
			"the right page's leaf is a hinge carried left")
	check(_work(leaf, 0.8) and book.spread_index == 0, "a leaf lifted and let go short of upright falls back")
	check(_work(_target(book, "TurningLeaf/ManipulationTarget"), PI) and book.spread_index == 1,
			"a leaf carried over turns to the next spread")
	var first: Dictionary = larder.cookbook.dishes[0]
	check(_texts(book, "CoverPivot/LeftPage").has(str(first.name)) and _texts(book, "RightPage").has("METHOD"),
			"the first receipt prints its name on the left and its method on the right")
	var total: int = 1 + larder.cookbook.dishes.size() + cards.size()
	check(book.spread_count() == total, "one spread for the title, each house dish and each kitchen card: %d" % book.spread_count())

	var first_card := ""
	for _turn: int in total:
		if not _work(_target(book, "TurningLeaf/ManipulationTarget"), PI):
			break
		if first_card == "" and book.open_card() != "":
			first_card = book.open_card()
			check(first_card == cards[0] and heard.size() == 1 and heard[0] == cards[0], "the first kitchen card is %s, and announced" % cards[0])
			var dish := larder.player_dish(cards[0])
			check(_texts(book, "CoverPivot/LeftPage").has(str(dish.name))
					and _texts(book, "RightPage").has("On the stove." if str(dish.station) == "stove" else "At the table."),
					"the card prints the dish's name and where it is made")
	check(first_card == cards[0], "turning on reaches the kitchen cards")
	check(book.spread_index == total - 1 and book.open_card() == cards[cards.size() - 1], "the last spread is the last card")
	var stuck := _target(book, "TurningLeaf/ManipulationTarget")
	check(float(stuck.get("maximum", PI)) < 1.0 and _work(stuck, PI) and book.spread_index == total - 1,
			"with no page left the leaf only lifts at the corner")

	var back := _target(book, "ReturnLeaf/ManipulationTarget")
	check(str(back.get("kind", "")) == "hinge" and back.get("gesture_screen_axis") == Vector2.RIGHT and back.get("part") == book.get_node("ReturnLeaf"),
			"the left page's leaf is a hinge carried right")
	check(_work(back, PI) and book.spread_index == total - 2 and book.open_card() == cards[cards.size() - 2],
			"carried back, it turns to the previous card")
	while book.open_card() != "":
		if not _work(_target(book, "ReturnLeaf/ManipulationTarget"), PI):
			break
	check(book.spread_index == total - cards.size() - 1 and heard[heard.size() - 1] == "",
			"turning back off the cards announces no card")

	_work(_target(book, "TurningLeaf/ManipulationTarget"), PI)
	check(book.open_card() == cards[0], "a card lies open again")
	check(_work(_target(book, "CoverPivot/FrontBoard/ManipulationTarget"), 0.0) and book.opening == 0.0,
			"the board carried back shuts the book")
	check(book.open_card() == "" and heard[heard.size() - 1] == "" and book.inspection_view().is_empty() and book.spread_index == 0,
			"shut again: no card, announced, no close look, back at the title")

	_work(_target(book, "CoverPivot/FrontBoard/ManipulationTarget"), PI)
	var shut_by_page := _target(book, "ReturnLeaf/ManipulationTarget")
	check(shut_by_page.get("part") == book.get_node("CoverPivot"), "on the title spread the left page is the front board")
	check(_work(shut_by_page, 0.0) and book.opening == 0.0, "carried right, it shuts the book")


## What the ray would find on this part: its ManipulationArea's descriptor.
func _target(book: Node, path: String) -> Dictionary:
	var area := book.get_node_or_null(path)
	if area == null or not area.has_method("manipulation_target"):
		return {}
	return area.manipulation_target({})


## Grabs, moves in small steps as ConstrainedGrab clamps each motion, lets go.
func _work(grip: Dictionary, value: float) -> bool:
	if grip.is_empty() or not grip.begin.call():
		return false
	var from := float(grip.read.call())
	for step: int in range(1, 9):
		grip.write.call(clampf(lerpf(from, value, float(step) / 8.0), float(grip.minimum), float(grip.maximum)))
	var owned := bool(grip.owns.call())
	grip.end.call()
	return owned


func _texts(book: Node, path: String) -> Array[String]:
	var out: Array[String] = []
	for child: Node in book.get_node(path).get_children():
		if child is Label3D:
			out.append((child as Label3D).text)
	return out
