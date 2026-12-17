extends "v4_walk_contrast.gd"

func story_scope():
	return ["v4_delivery", "Solo delivery with marked shelf, matching hand prop, return to ordinary milk and one arcade charge."]

func press(k):
	if k != KEY_F7 or demo.district() != "shop":
		await super(k)
		return
	var shop = demo.street_scene.grocery
	var chapter = demo.table.state.chapter
	var cap = shop.milk.get_node_or_null("RedCap")
	var shelf = shop.get_node_or_null("DairyTicket")
	var hand = shop.copies[shop.milk].get_node_or_null("RedCap")
	if chapter == 0:
		verify(cap and cap.is_visible_in_tree() and hand and not hand.is_visible_in_tree(), "single marked quart on shelf")
		verify("red cap" in demo.bill.objective(), "pickup names cap")
		verify(shelf and shelf.is_visible_in_tree(), "shelf ticket")
		await shot("shelf")
	if chapter == 2:
		verify("Give the milk" in demo.bill.objective() and "gold register" in demo.bill.objective(), "counter named")
	await super(k)
	if chapter == 0:
		verify(cap and not cap.is_visible_in_tree() and hand and hand.is_visible_in_tree(), "cap in hand only")
		verify(shelf and shelf.is_visible_in_tree(), "shelf ticket stays")
		verify("Turn around" in demo.bill.objective(), "look back across the aisle before delivery")
		await shot("carried")
	elif chapter == 2:
		verify(not demo.reserved and not shop.carrying and cap and cap.is_visible_in_tree() and hand and not hand.is_visible_in_tree(), "bottle restored after delivery")
		verify(demo.table.state.purse == 5, "first delivery paid once")
