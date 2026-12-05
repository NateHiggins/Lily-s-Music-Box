extends "res://tests/prologue_tutorial_route.gd"
## REDUCE CAMERA MOTION (Lily, access_camera_comfort_20261205; audit gap G9).
## The setting is turned on through the pause sheet's own checkbox and APPLY,
## then the real opening plays through the director. With it on, the death
## skyline keeps one lens and position for its whole length, and the waking is
## only ever sitting or standing, cut behind a short black dip. With it off
## (the comparison), both move exactly as authored. The opening then hands the
## camera and input back to the player. Fails unless every section finishes.

const Waking := preload("res://scripts/game/prologue_waking.gd")
const SECTIONS := ["setting", "skyline", "waking", "handoff", "restore"]
var _reached: Array[String] = []
var _setting_before := false


func _init() -> void:
	route_label = "CAMERA MOTION"


func _route() -> void:
	director = Director.new()
	world.add_child(director)
	if not _require(director.configure(world), "actual 4B prologue fixture bound: " + str(director.errors)):
		_sections()
		return
	_setting_before = bool(GameBoot.settings.get("reduce_camera_roll", false))
	if not await _apply_through_pause(true, "setting"):
		_sections()
		return
	var scene := load("res://assets/props/prologue_wake_cover.glb") as PackedScene
	if not _require(director.state.phase == "dream" and director.resume_opening(scene), "the actual opening starts"):
		_sections()
		return
	var clip: Node = director.waking
	clip.seek(9.7)
	if await _skyline(clip):
		if await _waking(clip):
			await _handoff(clip)
	await _apply_through_pause(_setting_before, "restore")
	_sections()


## Ticks the pause sheet's REDUCE CAMERA MOTION box and presses APPLY.
func _apply_through_pause(on: bool, section: String) -> bool:
	var menu := player.pause_services as PauseServices
	if not _require(menu != null and menu.open(), "the pause sheet opens (" + section + ")"):
		return false
	await get_tree().process_frame
	if not _require(menu.reduce_roll.text == "REDUCE CAMERA MOTION", "the box is labelled REDUCE CAMERA MOTION: " + menu.reduce_roll.text):
		return false
	menu.reduce_roll.button_pressed = on
	menu.apply_button.pressed.emit()
	await get_tree().process_frame
	if not _require(not menu.is_open and bool(GameBoot.settings.get("reduce_camera_roll", false)) == on,
			"APPLY stores REDUCE CAMERA MOTION = %s" % on):
		return false
	_reached.append(section)
	return true


func _skyline(clip: Node) -> bool:
	var deadline := Time.get_ticks_msec() + 30000
	var sky: Node = null
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		sky = clip.get("_sky")
		if is_instance_valid(sky) and bool(sky.get("active")):
			break
	if not _require(is_instance_valid(sky) and bool(sky.get("active")), "the death skyline starts"):
		return false
	var cam: Camera3D = sky.get("camera")
	var resume: float = sky.get("age")
	var still := []
	for at: float in [0.3, 2.5, 4.7]:
		sky.seek(at)
		still.append([cam.global_transform, cam.fov])
	_require(still[0][0].is_equal_approx(still[1][0]) and still[1][0].is_equal_approx(still[2][0])
			and is_equal_approx(still[0][1], still[2][1]) and is_equal_approx(still[0][1], 46.0),
			"with the setting on the skyline keeps one lens (%.2f) and position for its whole length" % still[0][1])
	# Comparison: off, the push-in plays as authored (64 to 46 degrees).
	GameBoot.settings.reduce_camera_roll = false
	sky.seek(0.0)
	var wide := cam.fov
	var wide_at := cam.global_transform
	sky.seek(5.0)
	_require(is_equal_approx(wide, 64.0) and is_equal_approx(cam.fov, 46.0) and not wide_at.is_equal_approx(cam.global_transform),
			"with the setting off the skyline still pushes in, %.1f to %.1f degrees" % [wide, cam.fov])
	GameBoot.settings.reduce_camera_roll = true
	sky.seek(resume)
	while Time.get_ticks_msec() < deadline + 30000 and is_instance_valid(clip.get("_sky")):
		await get_tree().process_frame
	if not _require(not is_instance_valid(clip.get("_sky")) and clip.active, "the skyline returns to the waking"):
		return false
	_reached.append("skyline")
	return true


func _waking(clip: Node) -> bool:
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline and is_instance_valid(clip) and clip.active and float(clip.get("_stand_at")) == INF:
		await get_tree().process_frame
	if not _require(is_instance_valid(clip) and clip.active and float(clip.get("_stand_at")) < INF, "the wake line is typed and the rise is scheduled"):
		return false
	# Sample the rise in this one frame, then return the clip to where it was.
	var resume: float = clip.get("age")
	var stand_at: float = clip.get("_stand_at")
	var span: float = Waking.STAND_SECONDS
	var sitting: Transform3D = clip.get("_sitting")
	var standing: Transform3D = clip.get("_standing")
	var veil: ColorRect = clip.get("_veil")
	var cam: Camera3D = clip.get("camera")
	var cut := stand_at + span * 0.5
	var only_two := true
	for at: float in [stand_at + 0.05, stand_at + 0.5, cut - 0.05, cut + 0.05, stand_at + span - 0.5, stand_at + span - 0.05]:
		clip.seek(at)
		var expect := standing if at >= cut else sitting
		only_two = only_two and cam.global_transform.is_equal_approx(expect)
	_require(only_two, "with the setting on the waking is only ever sitting or standing, cut at the middle of the rise")
	clip.seek(cut)
	var at_cut := veil.color
	clip.seek(cut - Waking.STILL_FADE - 0.05)
	var before := veil.color.a
	_require(at_cut.a > 0.99 and is_zero_approx(at_cut.r) and before < 0.01,
			"the cut sits behind a short black dip (%.2f at the cut, %.2f before it)" % [at_cut.a, before])
	# Comparison: off, the rise is the authored glide between the two.
	GameBoot.settings.reduce_camera_roll = false
	clip.seek(cut)
	_require(not cam.global_transform.is_equal_approx(sitting) and not cam.global_transform.is_equal_approx(standing),
			"with the setting off the waking still rises smoothly")
	GameBoot.settings.reduce_camera_roll = true
	clip.seek(resume)
	_reached.append("waking")
	return true


func _handoff(clip: Node) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline and is_instance_valid(clip) and clip.active:
		await get_tree().process_frame
	await get_tree().process_frame
	if _require(director.state.phase == "bedroom_exploration" and player.camera.is_current() and player.text_input_owner == null,
			"with the setting on the opening still hands camera and input back to the player"):
		_reached.append("handoff")


func _sections() -> void:
	for section: String in SECTIONS:
		_require(section in _reached, "section %s ran to its end" % section)
