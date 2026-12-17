extends "v4_walk.gd"

func story_scope():
	return ["v4_show_cards", "Standalone concert cards. Cycle all 12 months in both directions on one mounted card."]

func run():
	var bar=load("res://showcase/bar.gd").new()
	root.add_child(bar)
	bar.set_physics_process(false) # Isolated cards have no live stage or cast.
	bar.screen=CanvasLayer.new()
	bar.add_child(bar.screen)
	bar.background=ColorRect.new()
	bar.screen.add_child(bar.background)
	bar.background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.show_id="kindness_for_the_unseen"
	bar.director=load("res://showcase/live_set.gd").new()
	bar.add_child(bar.director)
	bar.director.duration=59.7
	bar._build_walk_on_title()
	bar.act=bar.Act.HOUSE
	bar._fade_walk_on_title(2.)
	await process_frame
	await shot("walk-on")
	verify(bar.walk_on_details.text.contains("1:00"),"correct minute carry")
	verify(root.get_visible_rect().encloses(bar.walk_on_title.get_global_rect()),"long title fits")
	bar.act=bar.Act.CREDITS
	bar.walk_on_title.hide()
	var identity=0
	var order=bar.Calendar.ORDER.duplicate()
	for direction in 2:
		for id in order:
			bar.show_id=id
			bar._present_bill("")
			if not identity:
				identity=bar.card.get_instance_id()
				await create_timer(.6).timeout
			var vocals=id in ["stripes_of_velvet","golden_hour_blinds","a_threat_in_the_blue","amber_rivers","kindness_for_the_unseen","pull_up_a_chair"]
			verify(identity==bar.card.get_instance_id() and bar.card.is_visible_in_tree(),"reuse "+id)
			verify(bar.credit_song.text=="“"+bar.selection()+"”","title "+id)
			verify(bar.credit_rhythm.text.contains("bass and voice")==vocals,"harmony "+id)
			if not direction and id in ["stripes_of_velvet","bloom_in_the_quiet"]:
				await shot(id)
			bar.card.hide()
		order.reverse()
	# Normally adopted by the full venue. This probe mounts only the cards.
	for node in [bar.intermission_hint,bar.ink_band.coin,bar.ink_band,bar.trim.street_side,bar.trim.stage_side,bar.trim]:
		if is_instance_valid(node) and not node.get_parent(): node.free()
	bar.queue_free()
	await process_frame
	await process_frame
	_save_checks()
	quit(failures)
