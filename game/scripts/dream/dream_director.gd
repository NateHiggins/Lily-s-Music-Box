class_name DreamDirector
extends Node
## N4's persistent scene-transition and dream-transaction owner.
##
## It receives the already-earned request from CoreLoopDirector, commits every
## transition before asking CampaignShell to replace a world, and reconciles a
## saved transaction forward. It owns no onset timing, topology, pursuit,
## hazard, case or work-order rules.

signal dream_armed(case_id: String, profile_id: String)
signal dream_entered(case_id: String, seed_hex: String)
signal dream_ended(case_id: String, outcome: String)
signal world_swap_requested(kind: String)

const CATALOG_PATH := "res://data/dream_module_catalog.json"
const PHASES: Array[String] = ["awake", "armed", "entered", "active",
		"return_pending"]
const OUTCOMES: Array[String] = ["capture", "fall", "contact"]

var core_loop: CoreLoopDirector


func setup(loop: CoreLoopDirector) -> void:
	core_loop = loop
	if not core_loop.dream_requested.is_connected(_on_dream_requested):
		core_loop.dream_requested.connect(_on_dream_requested)
	_reconcile_saved_revision()


func phase() -> String:
	return str(_state().phase)


func is_release_print() -> bool:
	return bool((_state().window as Dictionary).get("release", false))


func dream_state() -> Dictionary:
	return _state().duplicate(true)


func context() -> Dictionary:
	var state := _state()
	return {
		"case_id": str(state.case_id),
		"profile_id": str(state.profile_id),
		"window": (state.window as Dictionary).duplicate(true),
		"seed_hex": str(state.seed_hex),
		"maze_revision": int(state.maze_revision),
		# The other half of the dream's reconstruction identity. seed_hex says
		# WHICH building; this says how far gone it is.
		"night_index": int(state.get("night_index", 0)),
		# Which room the fractal wakes them in: DreamAtlas.spawn_path(anchor).
		"spawn_anchor": int(state.get("spawn_anchor", 0)),
		"outcome": str(state.outcome),
	}


## N5 will decide when an armed request may enter. N4 deliberately stops here
## in production until that owner calls enter_armed_dream().
func _on_dream_requested(case_id: String, profile_id: String,
		window: Dictionary) -> void:
	_arm_dream(case_id, profile_id, window, false)


## Developer preview uses the same authored identity, onset owner, committed
## transition and world swap as a campaign-earned dream. Its one distinction
## is return ownership: it must not forge a completed work/case boundary.
func debug_arm_dream(case_id: String, profile_id: String,
		window: Dictionary) -> bool:
	if GameBoot.launch_mode != GameBoot.LaunchMode.DEBUG:
		return false
	return _arm_dream(case_id, profile_id, window, true)


## A sleeping pill (CoreLoopDirector.pill_dream_request; Lily's rulings
## p4b_pill_in_prologue_20261204 and p4b_pill_dream_content_20261204) arms the next
## print as the same non-consuming preview, in any launch mode: it counts no
## night, records no print as dreamed, moves no case or job boundary, and wakes
## at the 4B bedside. Refused while any dream is armed, entered or active.
func arm_pill_dream() -> bool:
	if core_loop == null:
		return false
	var request := core_loop.pill_dream_request()
	if request.is_empty():
		return false
	return _arm_dream(str(request.case_id), str(request.profile_id),
			request.window as Dictionary, true)


func _arm_dream(case_id: String, profile_id: String, window: Dictionary,
		debug_preview: bool) -> bool:
	var state := _state()
	if str(state.phase) != "awake" or case_id.is_empty() \
			or profile_id.is_empty():
		return false
	var revision := _catalog_revision()
	if revision <= 0:
		push_warning("dream module catalog has no valid revision")
		return false
	var seed_hex := str(RealityState.data.get("dream_seed", ""))
	if not _valid_seed_hex(seed_hex):
		push_warning("campaign dream seed is not a nonzero 64-bit hex value")
		return false
	state.phase = "armed"
	state.active = false
	state.debug_preview = debug_preview
	state.case_id = case_id
	state.profile_id = profile_id
	state.window = window.duplicate(true)
	state.seed_hex = seed_hex
	state.maze_revision = revision
	# Unstamped until this passage actually enters. Arming is not a night --
	# an armed request that never fires must not consume one, or the building
	# would rot on a schedule the player never dreamed.
	state.night_index = -1
	state.spawn_anchor = -1
	state.outcome = ""
	RealityState.commit()
	dream_armed.emit(case_id, profile_id)
	return true


## Older saves can already have an armed print. Hold that same request without
## consuming a night until the wall has its first deduction. Active dreams resume.
func entry_waits_for_first_deduction() -> bool:
	return core_loop != null and not bool(_state().get("debug_preview", false)) \
			and not core_loop.first_deduction_made()


## Commit `entered` and the complete reconstruction identity before the waking
## world is touched. CampaignShell performs the swap on a deferred boundary.
func enter_armed_dream() -> bool:
	var state := _state()
	if str(state.phase) != "armed" or not _valid_seed_hex(str(state.seed_hex)) \
			or int(state.maze_revision) <= 0 or entry_waits_for_first_deduction():
		return false
	state.phase = "entered"
	state.active = true
	# WHICH NIGHT THIS IS, fixed here and never again. The fractal's decay is
	# a function of the night count, so the count has to be stamped onto the
	# passage BEFORE the world is built, not read live from the campaign
	# total: reloading into an active dream re-enters this state, and a
	# counter still ticking would hand the reconstruction a differently
	# rotted building than the one the player was standing in.
	if int(state.get("night_index", -1)) < 0:
		state.night_index = int(RealityState.data.get("dreams_had", 0))
		# A debug preview sees the next truthful decay state but cannot consume
		# that night from the campaign merely because a tool button was used.
		if not bool(state.get("debug_preview", false)):
			RealityState.data.dreams_had = int(state.night_index) + 1
	# WHERE THEY WAKE, which is a different clock from how forgotten the
	# building is. Owner ruling 2026-08-18: the waking place holds until a
	# case is solved. Decay still counts nights, because that is what decay
	# is; the spawn counts cases, because that is what the ruling says. The
	# two only agree while every dream resolves a case, and they must not be
	# collapsed into one number on the strength of that coincidence -- a
	# retried passage, or the ambient dreams the brief leaves open, separate
	# them immediately.
	if int(state.get("spawn_anchor", -1)) < 0:
		state.spawn_anchor = RealityState.cases_resolved()
	RealityState.commit()
	world_swap_requested.emit("dream")
	return true


## Called only after DreamMazeRoot is the sole child of WorldSlot. Loading an
## active dream repeats this signal and restarts the run at D00 by contract;
## no live chase transform is restored.
func notify_dream_world_active() -> bool:
	var state := _state()
	if str(state.phase) not in ["entered", "active"]:
		return false
	if str(state.phase) == "entered":
		state.phase = "active"
		state.active = true
		RealityState.commit()
	dream_entered.emit(str(state.case_id), str(state.seed_hex))
	return true


## Outcome is committed while the dream is still the sole active world. The
## shell then rebuilds waking Orison; wake acceptance and residue happen there.
func end_dream(outcome: String) -> bool:
	var state := _state()
	if str(state.phase) != "active" or outcome not in OUTCOMES:
		return false
	state.phase = "return_pending"
	state.active = false
	state.outcome = outcome
	RealityState.commit()
	world_swap_requested.emit("waking")
	return true


## Clear return_pending last. A restored transaction may already have crossed
## the CoreLoop wake boundary; both paths reconcile to the same awake fact.
func complete_return() -> bool:
	var state := _state()
	if str(state.phase) != "return_pending" or core_loop == null:
		return false
	var debug_preview := bool(state.get("debug_preview", false))
	if debug_preview:
		# The waking scene has already rebound the persistent coordinator, so
		# this lands at the real 4B bedside while leaving its loop facts alone.
		core_loop.return_player_to_safe_anchor()
	else:
		# The persisted window names the return owner. A release print never
		# consults the job boundary: a restore that already crossed its wake
		# must not complete Mina's separate pending dream in its place.
		var profile := str(state.profile_id)
		if bool((state.window as Dictionary).get("release", false)):
			if core_loop.is_release_dream(profile):
				if not core_loop.notify_release_wake(profile):
					return false
			elif not core_loop.release_dream_done(profile):
				return false
		elif core_loop.boundary() == "dream_pending":
			if not core_loop.notify_wake_complete():
				return false
		elif core_loop.boundary() != "wake_complete":
			return false
	state.phase = "awake"
	state.active = false
	state.debug_preview = false
	RealityState.commit()
	dream_ended.emit(str(state.case_id), str(state.outcome))
	return true


func _catalog_revision() -> int:
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(CATALOG_PATH))
	if parsed is not Dictionary:
		return 0
	return int((parsed as Dictionary).get("meta", {}).get("version", 0))


func _catalog_meta() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	return (parsed as Dictionary).get("meta", {}) if parsed is Dictionary else {}


## Saved dream transactions are reconstruction identities, not suggestions.
## A catalog may explicitly declare an old revision compatible; otherwise an
## in-flight transaction is cancelled before any world swap can occur.
func _reconcile_saved_revision() -> bool:
	var state := _state()
	if str(state.phase) == "awake":
		return true
	var meta := _catalog_meta()
	var current := int(meta.get("version", 0))
	var saved := int(state.maze_revision)
	var compatible: Array = meta.get("compatible_saved_revisions", [])
	if current > 0 and (saved == current or compatible.has(saved)):
		state.maze_revision = current
		RealityState.commit()
		return true
	var seed := str(state.seed_hex)
	state.clear()
	state.merge({"phase": "awake", "active": false, "debug_preview": false,
			"case_id": "", "profile_id": "", "window": {},
			"seed_hex": seed, "maze_revision": 0, "night_index": -1,
			"spawn_anchor": -1, "outcome": ""})
	RealityState.commit()
	push_warning("saved dream revision %d is unavailable; transaction cancelled" % saved)
	return false


func _valid_seed_hex(value: String) -> bool:
	return value.length() == 16 and value.is_valid_hex_number(false) \
			and value != "0000000000000000"


func _state() -> Dictionary:
	if not RealityState.data.has("dream") \
			or RealityState.data.dream is not Dictionary:
		RealityState.data.dream = {}
	var state: Dictionary = RealityState.data.dream
	state.merge({
		"phase": "awake",
		"active": false,
		"debug_preview": false,
		"case_id": "",
		"profile_id": "",
		"window": {},
		"seed_hex": str(RealityState.data.get("dream_seed", "")),
		"maze_revision": 0,
		"night_index": -1,
		"spawn_anchor": -1,
		"outcome": "",
	})
	if str(state.phase) not in PHASES or state.window is not Dictionary:
		state.clear()
		state.merge({
			"phase": "awake", "active": false, "debug_preview": false,
			"case_id": "",
			"profile_id": "", "window": {},
			"seed_hex": str(RealityState.data.get("dream_seed", "")),
			"maze_revision": 0, "night_index": -1, "spawn_anchor": -1,
				"outcome": "",
		})
	return state
