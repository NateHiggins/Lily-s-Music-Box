extends Node
## The mail bank as a system: deliveries gate on campaign state, the 4B
## door opens and closes, taking mail records it, and packages carry
## upgrades into RealityState.data.

var failures := 0


func _ready() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	for case_id in RealityCases.definitions:
		RealityState.ensure_case(case_id,
				str(RealityCases.definitions[case_id].get("resident_id", "")))
	var bank := MailBankProp.new()
	add_child(bank)
	await get_tree().process_frame
	var geometry := bank.inspection_state()
	_check(int(geometry.address_count) == 24
			and int(geometry.card_count) == 18
			and int(geometry.fixed_door_count) == 17,
			"twenty-four addresses display only eighteen occupied boxes")
	_check(int(geometry.empty_slot_count) == 6,
			"six apartments without resident profiles remain empty gaps")
	_check(int(geometry.carrier_flap_count) == 18,
			"only occupied Couch compartments have carrier flaps")
	_check(absf(float(geometry.player_center_y) - 1.41) < 0.001,
			"box 4B remains centred at the five-foot worker's eye line")
	_check(absf(float(geometry.open_angle_deg) - 95.0) < 0.001,
			"working leaf uses the ruled ninety-five-degree stop")
	_check(int(geometry.mesh_count) <= 16,
			"closed bank stays within sixteen visible meshes (%d)" %
			int(geometry.mesh_count))

	# Day one: the welcome note, the hum notice and, since 2026-11-22, the dated
	# Plate 12 photograph (o1_plate12_print) are always-deliveries.
	var day_one: Array = bank.pending().map(func(item): return str(item.id))
	_check(day_one == ["welcome_note", "notice_hum", "o1_plate12_print"],
			"day one: three always-deliveries wait %s" % [day_one])
	_check("3 waiting" in bank.interact_prompt(),
			"the closed door counts its mail")
	bank.interact(null)
	_check(bank.door_open, "interacting opens the 4B door")
	await get_tree().create_timer(0.45).timeout
	_check(absf(rad_to_deg(bank._hinge.rotation.y) - 95.0) < 0.2,
			"4B leaf reaches its physical open stop")
	bank._panel.choose(0)  # take the welcome note
	bank._panel.choose(0)  # take the hum notice, offered immediately after
	bank._panel.choose(0)  # take the Plate 12 print
	_check(bank.pending().is_empty(), "all three letters taken")
	_check(RealityState.data.get("mail_taken", []).size() == 3,
			"taken ids are recorded against the campaign")
	_check(not bank.door_open, "the door closes itself after the last item")

	# The contact mic ships only after the case's first practical repair.
	RealityCases.activate_case("mina_caption_crisis")
	_check(bank.pending().is_empty(), "no package before the first repair")
	RealityCases.stabilize_case("mina_caption_crisis")
	_check(bank.pending().size() == 1,
			"the contact mic ships after repair one")
	bank.interact(null)
	bank._panel.choose(0)
	_check("contact_mic" in RealityState.data.get("upgrades", []),
			"taking the package grants the upgrade")
	_check(not bank.door_open, "door closed again")

	# Mina's parcel posts on resolution, and leaving mail keeps it waiting.
	var state := RealityState.case_state("mina_caption_crisis")
	state.stage = "resolved"
	state.resolved = true
	_check(bank.pending().size() == 1, "resolution posts Mina's parcel")
	bank.interact(null)
	bank._panel.choose(1)  # leave it for now
	_check(bank.pending().size() == 1, "left mail stays in the box")
	_check(bank.door_open, "the door stays open while mail waits")
	bank.interact(null)
	bank._panel.choose(0)
	_check(bank.pending().is_empty(), "the parcel can be taken later")
	_check(RealityState.data.get("upgrades", []) == ["contact_mic"],
			"a keepsake parcel grants nothing mechanical")

	# The finished night's epilogue posts to 4B after its finale, in its own words
	# (ending_4b_mail_20261130). The left night posts nothing: box 4B stays empty,
	# as its epilogue says (ending_left_4b_box_20261130).
	_check(MailBankProp.TEMPORAL_KEY == load("res://scripts/game/temporal_loop.gd").KEY,
			"the bank reads the temporal loop's own ledger")
	var anchors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/temporal/anchors.json"))
	var epilogues: Dictionary = anchors.arc.last_night.epilogues
	var row: Dictionary = {}
	for item: Dictionary in bank.deliveries:
		if str(item.id) == "epilogue_finished": row = item
	_check(not row.is_empty() and str(row.title) + " " + str(row.body) == str(epilogues.finished),
			"the finished epilogue's mail is its printed text, word for word")
	_check(bank.deliveries.all(func(item): return str(item.get("when", {}).get("ending", "")) != "left"),
			"the left night has no letter in the catalogue")
	var taken_before: Array = RealityState.data.get("mail_taken", []).duplicate()
	RealityState.data["temporal"] = {"arc": {"ending": "finished", "finale": "due"}}
	_check(bank.pending().all(func(item): return not str(item.id).begins_with("epilogue_")),
			"no epilogue in the box before the finale has played")
	RealityState.data.temporal.arc.finale = "played"
	var posted: Array = bank.pending().filter(func(item): return str(item.id).begins_with("epilogue_"))
	_check(posted.size() == 1 and str(posted[0].id) == "epilogue_finished",
			"after the finale, box 4B holds the finished night's epilogue, and only it")
	RealityState.data.temporal.arc.ending = "left"
	posted = bank.pending().filter(func(item): return str(item.id).begins_with("epilogue_"))
	_check(posted.is_empty(), "after the left night's finale, box 4B stays empty")
	RealityState.data.temporal.arc.ending = "finished"
	while not bank.pending().is_empty():
		if not bank.door_open: bank.interact(null)
		bank._panel.choose(0)
	_check("epilogue_finished" in RealityState.data.get("mail_taken", []),
			"the epilogue can be taken from the box like any letter")
	RealityState.data.erase("temporal")
	RealityState.data["mail_taken"] = taken_before

	print("MAIL BANK TEST: %s" %
			("PASS" if failures == 0 else "FAIL (%d)" % failures))
	get_tree().quit(failures)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  [mail ok] ", label)
	else:
		failures += 1
		printerr("  [MAIL FAIL] ", label)
