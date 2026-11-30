extends "res://tests/golden/stage_last_night.gd"

func walk_last_night() -> void:
	var loop: Node = world.temporal_loop
	var clock: CampaignClock = world.campaign_clock
	var carrier: Node = world.service_set_carrier
	var paper: Node = carrier.device.teletype
	var night: Dictionary = loop.table.arc.last_night
	paper.card_presenting.connect(func(card: Dictionary, _serial: int): prints.append(str(card.get("body", ""))))
	if not _tea_check("normal Continue restores the earned unanswered choice",
			loop.case_closed() and loop.awaiting_choice() and loop.ending() == ""
			and loop.ledger().arc.get("choice", "") == "" and floori(clock.minute_of_day()) == 1437):
		return
	if not _tea_check("world setup binds the printer before any keyboard interaction",
			loop.slip.is_connected(carrier.session._temporal_slip) and not carrier.session.typing
			and not carrier.session.opening and carrier.session._edit.text.is_empty()):
		return
	var ended := func() -> bool: return loop.ending() == "left" and _count_prints(night.epilogues.left) == 1 \
			and paper.copy_delivered() and carrier.session._loop_slips.is_empty()
	if not _tea_check("leaving the keyboard untouched prints the left ending at closure",
			clock.advance_to(clock.elapsed_minutes() + (1439.01 - clock.minute_of_day())) and await _until(ended, 100)):
		return
	if not _tea_check("the closing run sends no completion card or finished epilogue",
			_count_prints(night.card) == 0 and _count_prints(night.epilogues.finished) == 0):
		return
	RealityState.flush_background_saves()
	var retained: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	_tea_check("the native save records the printed left ending and all eleven clues",
			retained.temporal.arc.get("ending") == "left" and retained.temporal.items.size() == 11
			and "the_case" in retained.temporal.deductions)
	_write_prints()

