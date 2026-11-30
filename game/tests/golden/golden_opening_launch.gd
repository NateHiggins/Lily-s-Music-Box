extends "res://tests/title_continue_actual_launch_test.gd"
## Golden stage 1: the real title's Begin, the whole prologue and S01, by
## TitleContinueActualLaunchTest's own observer, then golden_opening.gd in the
## same world before the observer closes it.
##
## The reviewed launch test is not edited (its host-clock anchors are bound to
## its exact text by tools/audit_systemic_situation_authority.py). This
## subclass launches the Begin path with an observer that extends the original
## LaunchObserver and only adds the golden stage after the original S01 play.

const GOLDEN_OPENING := "res://tests/golden/golden_opening.gd"


class GoldenObserver extends LaunchObserver:
	func _play_s01(world: OrisonV2RuntimeRoot, checks: Dictionary) -> void:
		await super(world, checks)
		var s01_passed := checks.values().all(func(value: Variant) -> bool: return value == true)
		var after: Node = (load(GOLDEN_OPENING) as Script).new()
		add_child(after)
		checks["golden_opening_passes"] = s01_passed and bool(await after.call("run", world, s01_source))
		after.queue_free()


func _ready() -> void:
	Engine.max_physics_steps_per_frame = preload("res://tests/golden/golden_common.gd").PHYSICS_STEPS
	OS.set_environment("TITLE_ACTUAL_ACTION", "begin")
	OS.set_environment("PROLOGUE_TITLE_FULL_SEQUENCE", "1")
	OS.set_environment("PROLOGUE_UNINTERRUPTED", "1")
	OS.set_environment("TITLE_ACTUAL_THROUGH_S01", "1")
	super._ready()


## The original _launch, reduced to the fresh-title Begin path this stage uses
## (no Harukiya, nook, packed-washer or timed-bedroom witnesses), with the
## golden observer in place of LaunchObserver.
func _launch(action: String, _clock: CampaignClock, timed_bedroom: bool, packed_washer := false) -> void:
	if action != "begin" or timed_bedroom or packed_washer or _harukiya != null or not _nook_export.is_empty():
		push_error("The golden opening runs only the fresh-title Begin path")
		get_tree().quit(2)
		return
	var observer := GoldenObserver.new()
	observer.s01_started = Time.get_ticks_msec()
	observer.s01_source = observer._s01_sources()
	if observer.s01_source.is_empty() or OS.get_environment("SHOT_DIR").is_empty():
		observer.free()
		push_error("S01 continuity requires frozen sources and a receipt directory")
		get_tree().quit(2)
		return
	observer.action = action
	observer.timed_bedroom = false
	observer.nook_export = _nook_export
	observer.packed_washer = false
	observer.expected = {}
	observer.expected_absolute = 13 * 60 + 27
	observer.expected_bytes = PackedByteArray()
	get_tree().root.add_child.call_deferred(observer)
	var title := load("res://scenes/ui/title_screen.tscn").instantiate() as OrisonTitleScreen
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	if title._primary_button.text != "BEGIN THE NIGHT":
		get_tree().quit(1)
		return
	observer.mark("title_action")
	observer.action_usec = observer.timing.title_action
	title._primary_button.pressed.emit()
