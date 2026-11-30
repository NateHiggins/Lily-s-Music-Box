extends "res://tests/title_continue_actual_launch_test.gd"
## Golden stage 1: the real title's Begin, the whole prologue and S01, by
## TitleContinueActualLaunchTest, then golden_opening.gd in the same world.

func _ready() -> void:
	Engine.max_physics_steps_per_frame = preload("res://tests/golden/golden_common.gd").PHYSICS_STEPS
	OS.set_environment("TITLE_ACTUAL_ACTION", "begin")
	OS.set_environment("PROLOGUE_TITLE_FULL_SEQUENCE", "1")
	OS.set_environment("PROLOGUE_UNINTERRUPTED", "1")
	OS.set_environment("TITLE_ACTUAL_THROUGH_S01", "1")
	OS.set_environment("TITLE_ACTUAL_AFTER_S01", "res://tests/golden/golden_opening.gd")
	super._ready()
