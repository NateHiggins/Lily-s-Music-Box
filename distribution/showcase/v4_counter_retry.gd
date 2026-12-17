extends "v4_ticket_games.gd"
## Run the complete award suite after a failed checkout. Resolve the very
## first game without leaving the glass, so retry cannot mask a second fee.
func story_scope():
	return ["v4_counter_retry", "Declined credit and same-cabinet retry, then the full solo ticket run"]

func _post():
	var slot = counter.POSTMAN
	var mark = hall.MARKS[slot]
	await place(hall, Vector3(14., .06, mark.z), mark + Vector3.UP * 1.31)
	verify(await until(func(): return hall.target == slot and hall._aim() == slot, 4.), "face solo cabinet")
	verify(not counter.club_game(slot) and counter.mode < 0, "solo charge on entry")
	if failures:
		return
	var bag = demo.errands
	var before = bag.pennies
	verify(bag.memory.checkpoint(bag), "wallet ready")
	var path = bag.memory.save_path
	var digest = FileAccess.get_sha256(path)
	bag.memory.writable = false
	await press(KEY_E)
	verify(counter.mode < 0 and _unchanged(), "no unpaid start")
	verify(bag.pennies == before and digest == FileAccess.get_sha256(path), "declined credit did not charge")
	verify("save" in bag.toast and bag.remaining > 0, "cabinet explains save failure")
	await shot("declined-credit")
	bag.memory.writable = true
	if failures:
		return
	await press(KEY_E)
	verify(counter.mode == slot and _unchanged(), "retry works at same cabinet")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	verify(saved.coins == before-1 and bag.pennies == before-1, "one saved charge")
	await _leave()
	if not failures:
		await super()


func _finish():
	_save_checks()
	quit(failures)
