extends Node
## Golden stage 1, after S01: the same fresh-title world carries on through the
## first lead (tea, pinned, dated and placed), the second clue and the first
## deduction, then keeps the native save for the next stage's Continue.
## GoldenOpening.tscn's observer (golden_opening_launch.gd) calls run() after
## the original S01 play, before the observer closes the world.
const Common := preload("res://tests/golden/golden_common.gd")
const FIRST_CLUE := "res://tests/golden/route_first_clue.gd"
const DEDUCTION := "res://tests/golden/stage_deduction.gd"


func run(world: Node, s01_source: Dictionary) -> bool:
	var folder := OS.get_environment("SHOT_DIR")
	var world_id := world.get_instance_id()
	var player_id: int = world.player.get_instance_id()
	var session_id: int = world.service_set_carrier.session.get_instance_id()
	var save_path: String = RealityState.save_path
	var records := {}

	# The first lead, filed.
	var tea: Dictionary = await Common.run_driver(self, world, FIRST_CLUE, "walk_tea")
	tea.passed = tea.failures.is_empty() and bool(tea.checks.get("the first pin, date and place are kept in the actual save", false)) \
			and world.temporal_loop.filed("order_slip") and not world.temporal_loop.in_visit()
	tea.output_sha256 = Common.keep_save(folder, "first_filing_save.json")
	records.tea = tea
	print("GOLDEN OPENING tea: ", "PASS" if tea.passed else "FAIL")

	# The second clue and the first deduction, by one driver as the harness ran them.
	if tea.passed:
		var driver: Node = (load(DEDUCTION) as Script).new()
		driver.externally_managed = true
		driver.world = world
		driver.player = world.player
		get_tree().root.add_child(driver)
		await driver.walk_second_clue()
		var second := {"checks": driver.checks.duplicate(true), "failures": driver.failures.duplicate(), "waypoints": driver.trace.size()}
		second.passed = driver.failures.is_empty() and bool(second.checks.get("both clues are owned by the validated campaign save", false))
		records.second_clue = second
		print("GOLDEN OPENING second clue: ", "PASS" if second.passed else "FAIL")
		if second.passed:
			driver.checks.clear()
			await driver.walk_first_deduction()
			var deduction := {"checks": driver.checks.duplicate(true), "failures": driver.failures.duplicate(), "waypoints": driver.trace.size()}
			deduction.passed = driver.failures.is_empty() \
					and bool(deduction.checks.get("the native save retains the first deduction and all three filings", false))
			records.first_deduction = deduction
			print("GOLDEN OPENING first deduction: ", "PASS" if deduction.passed else "FAIL")
		driver.queue_free()

	var installed := get_tree().current_scene as CampaignShell
	var same_owners: bool = installed != null and installed.active_world == world and world.get_instance_id() == world_id \
			and world.player.get_instance_id() == player_id and world.service_set_carrier.session.get_instance_id() == session_id \
			and RealityState.save_path == save_path
	var output_sha := Common.keep_save(folder, "opening_save.json")
	var passed: bool = same_owners and records.has("first_deduction") and bool(records.first_deduction.passed) and not output_sha.is_empty()
	Common.write_contract(folder, "golden_opening", {
		"scope_stage": "Fresh title Begin, the whole prologue, S01 and LEADS, the first lead filed, the second clue and the first deduction, in one installed world.",
		"source": s01_source, "source_hashes": Common.source_hashes([FIRST_CLUE, DEDUCTION]),
		"contracts": {"golden_opening": {"attempted": true, "executed": records.has("first_deduction"), "passed": passed}},
		"input_save_sha256": "", "output_save_sha256": output_sha, "output_save": "opening_save.json",
		"lineage": Common.lineage(RealityState.data), "same_world_player_session_and_save": same_owners,
		"leads": records})
	print("GOLDEN STAGE golden_opening: ", "PASS" if passed else "FAIL")
	return passed
