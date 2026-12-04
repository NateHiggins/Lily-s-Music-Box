extends Node3D
## Actual native-input/save diagnostic. Occupied-world qualification is separate.
const Campaign = preload("res://scripts/device/companion_campaign_state.gd")
const Opening = preload("res://scripts/game/prologue_state.gd")
## Ruling vantry_framing_30fps_recheck_20261130: the 30 fps whip-turn bound.
const WHIP_30FPS_RIGHT_ALLOWANCE_PX := 11.0
var player: PlayerController
var carrier: Node
var checks: Array[Dictionary] = []
var directory := ""
var finished := false
var saved_campaign := false
var accept_trace: Array[Dictionary] = []
var late_camera_stress := false
var diagnostic_scope := "Native companion session/input diagnostic; occupied-world acceptance separate"

func _process(_delta: float) -> void:
	if late_camera_stress and is_instance_valid(player): player.camera.rotation.y += .02

func check(ok: bool, label: String) -> bool:
	checks.append({"name":label, "passed":ok})
	print("COMPANION SESSION: ", label, " = ", ok)
	if not ok and is_instance_valid(carrier) and carrier.session != null:
		var state := {"label":label, "ticks":Time.get_ticks_msec(), "available":carrier.session.available(),
			"reading":carrier.reading, "opening":carrier.session.opening, "typing":carrier.session.typing,
			"printing":carrier.device.teletype.printing, "powered":carrier.device.radio_powered, "incoming_call":carrier.device.incoming_call,
			"protected_input":player.protected_input_active(), "input_owner":str(player.text_input_owner), "mouse_mode":Input.mouse_mode,
			"mouse_released":player.mouse_released, "paused":get_tree().paused, "sleep":carrier._sleep_onset,
			"foreign_editor":carrier.session._foreign_editor_active(), "focus":str(get_viewport().gui_get_focus_owner()),
			"camera_current":player.camera.is_current(), "hidden":carrier.is_capture_hidden(), "inspecting":player.inspecting(),
			"grab_active":player._grab.active(), "hud_conversation":player.telegram_hud != null and player.telegram_hud._conversation_active}
		FileAccess.open(directory.path_join("failure_state_%02d.json" % checks.size()), FileAccess.WRITE).store_string(JSON.stringify(state, "\t"))
	return ok

func _ready() -> void:
	if OS.get_environment("ORISON_REVIEW_FULLSCREEN")=="1":
		GameBoot.settings.fullscreen=true;GameBoot.apply_user_settings()
	_run.call_deferred()
	get_tree().create_timer(145.0).timeout.connect(func():
		if not finished: check(false, "diagnostic deadline"); finish())

func _run() -> void:
	directory = OS.get_environment("SHOT_DIR")
	if directory.is_empty(): get_tree().quit(1); return
	DirAccess.make_dir_recursive_absolute(directory)
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	for driver: CampaignClockDriver in get_tree().get_nodes_in_group("campaign_time_owner"): driver.set_frozen_for_tests(true)
	Engine.max_fps = 120
	var floor_body := StaticBody3D.new()
	add_child(floor_body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new(); box.size = Vector3(12, .2, 12)
	shape.shape = box; shape.position.y = -.1
	floor_body.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new(); mesh.size = box.size
	visual.mesh = mesh; visual.position = shape.position
	floor_body.add_child(visual)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -25, 0); add_child(light)
	player = PlayerController.new(); add_child(player)
	player.set_physics_process(false)
	player.camera.make_current(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	carrier = preload("res://scripts/device/companion_world_carrier.gd").new()
	await carrier.setup(player, player.camera, null)
	player.carried_device = carrier
	if not check(carrier.world_ready, "native companion and session initialize"): finish(); return
	if OS.get_environment("ORISON_COMPANION_DRAW_REVIEW")=="1":
		diagnostic_scope="Scoped repeated-draw cadence, real-frame handoff and paused reflection privacy; not full session, played-world or performance acceptance"
		await exercise_draw_cadence()
		await exercise_story_reflection_privacy()
		finish();return
	await exercise()

func exercise_draw_cadence() -> void:
	await joy(JOY_BUTTON_DPAD_DOWN)
	if not check(await wait_for(func():return carrier.motion.steady_for_input() and not carrier.device.teletype.printing),"draw review recalls the actual companion before typing"):return
	await joy(JOY_BUTTON_A)
	if not check(await wait_for(func():return carrier.session.typing),"draw review acquires the real keyboard editor"):
		carrier.session.close();return
	await type_text("not sent")
	check(carrier.session.draft=="not sent" and player.text_input_owner==carrier.session,"draw review starts with a nonempty actual typed draft")
	await get_tree().process_frame
	var frame: Node=carrier.screen_frame
	frame._before_draw()
	var flight_before: float=frame._flight_clock
	var node_pose: Transform3D=player.camera.global_transform
	var facts: Dictionary=RealityState.data.duplicate(true)
	var draft: String=carrier.session.draft
	var editor: Node=player.text_input_owner
	var arrivals: Array=[0]
	var completed: Callable=func():arrivals[0]+=1
	frame.world_handoff_finished.connect(completed)
	frame.begin_world_handoff(carrier.rig.global_transform)
	var handoff_before: float=frame._handoff_age
	var process_before:=Engine.get_process_frames()
	for index in 6:RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	check(Engine.get_process_frames()==process_before,"forced draws do not advance the process frame")
	check(frame._flight_clock==flight_before,"repeated draws do not replay companion flight delta")
	check(frame._handoff_age==handoff_before and frame._world_handoff and arrivals[0]==0,"repeated draws cannot complete the visual handoff early")
	check(player.camera.global_transform==node_pose,"render preparation preserves player camera pose")
	check(RealityState.data==facts and carrier.session.draft==draft and player.text_input_owner==editor,"forced draws preserve campaign facts, typed draft and input owner")
	check(await wait_for(func():return not frame._world_handoff,4.0),"ordinary frames complete the visual handoff")
	check(arrivals[0]==1,"ordinary handoff emits exactly once")
	frame.world_handoff_finished.disconnect(completed)
	await capture("draw_cadence_restored.png")
	await key(KEY_ESCAPE)
	check(carrier.session.draft=="not sent" and player.text_input_owner==null,"closing the real editor retains the draft and releases input")

func exercise_story_reflection_privacy() -> void:
	var owner:=Node.new();owner.name="ReflectionLeaseOwner";add_child(owner)
	var home:Transform3D=carrier.motion.global_transform
	var draft:String=carrier.session.draft
	check(carrier.acquire_story_absence(owner) and carrier.begin_story_reflection(owner),"story projection borrows the original absent device")
	check(not carrier.begin_story_reflection(self) and not carrier.pose_story_reflection(self,Transform3D.IDENTITY,true),"foreign story caller cannot acquire or move the projection")
	check(carrier.pose_story_reflection(owner,home,true),"owned story pose is accepted without a second rig")
	await frames(2)
	check(carrier.rig.visible and carrier.is_capture_hidden(),"story rig is present only behind disabled ordinary framing")
	get_tree().paused=true
	var other:=Camera3D.new();other.name="PausedProjectionObserver"
	other.cull_mask=player.camera.cull_mask|(1<<(ServiceSetProp.DEVICE_LAYER-1))
	add_child(other);other.global_transform=player.camera.global_transform;other.make_current()
	await frames(2);await RenderingServer.frame_post_draw
	var hidden:bool=not carrier.rig.visible
	check(hidden,"paused observer change cannot expose a reflection-only device")
	if not hidden:await capture("paused_projection_forbidden.png")
	else:await capture("paused_projection_hidden.png")
	player.camera.make_current();other.queue_free()
	await frames(2);await RenderingServer.frame_post_draw
	check(carrier.rig.visible and carrier.motion.global_transform.is_equal_approx(home),"paused return restores only visibility and preserves the exact frozen pose")
	get_tree().paused=false
	carrier.end_story_reflection(owner)
	check(carrier.motion.global_transform.is_equal_approx(home) and not carrier._story_reflection,"projection retirement restores its borrowed pose")
	carrier.release_story_absence(owner)
	check(not carrier.is_story_absent() and carrier.session.draft==draft,"projection retirement preserves the unsent draft and releases only its owner")
	owner.queue_free()

func exercise() -> void:
	await exercise_story_reflection_privacy()
	await exercise_screen_framing()
	await measure_foreground_cost()
	await joy(JOY_BUTTON_DPAD_DOWN)
	if not check(await wait_for(func(): return carrier.motion.steady_for_input() and not carrier.device.teletype.printing), "recall and existing paper finish before input"):
		finish(); return
	var reports: int = carrier.device.printed_count
	Input.action_press("ui_right")
	await joy(JOY_BUTTON_A)
	var typing_ready := await wait_for(func(): return carrier.session.typing)
	Input.action_release("ui_right")
	if not check(typing_ready and carrier.session._edit.is_editing(), "controller deploys the physical keyboard and enables text while a direction is held"):
		finish(); return
	check(player.text_input_owner == carrier.session and player.call_locked and not player.protected_input_active(), "typing acquires a separate movement/input lease")
	await type_text("who are you")
	var space_was_down: bool = await key(KEY_SPACE, 32, "SPACE")
	check(space_was_down, "actual text space depresses native spacebar")
	var backspace_was_down: bool = await key(KEY_BACKSPACE, 0, "BACKSPACE")
	check(backspace_was_down and carrier.session.draft == "who are you", "actual Backspace depresses its key and edits the native draft")
	check(carrier.device.radio_powered, "typed R remains text rather than toggling radio")
	check(carrier.session.draft == "who are you", "native key input reaches preserved draft")
	check(carrier.rig.typing_ready() and carrier.device.teletype._draft_ink.text.contains("who are you"), "native keyboard and physical paper present typed text")
	check(carrier.device.printed_count == reports, "draft editing does not mint received reports")
	await capture("typing.png")
	var paper := carrier.device.teletype._paper as MeshInstance3D
	var tray := carrier.rig.model.find_child("CompanionKeyboard__CompanionSteel", true, false) as MeshInstance3D
	var paper_rect := projected_bounds(paper)
	var keyboard_rect := projected_bounds(tray)
	FileAccess.open(directory.path_join("framing.json"), FileAccess.WRITE).store_string(JSON.stringify({"paper":str(paper_rect), "keyboard":str(keyboard_rect), "paper_height_fraction":paper_rect.size.y/get_viewport().get_visible_rect().size.y, "keyboard_to_paper_width":keyboard_rect.size.x/paper_rect.size.x, "reading_distance":carrier.reading_distance, "fov":player.camera.fov}, "\t"))
	check(keyboard_rect.size.x < paper_rect.size.x * 2.0, "retracted keyboard no longer dominates the reading surface in perspective")
	check(get_viewport().get_visible_rect().encloses(paper_rect) and get_viewport().get_visible_rect().encloses(keyboard_rect), "physical reading surface and keyboard fit within viewport")
	var foreign := LineEdit.new(); add_child(foreign)
	foreign.grab_focus()
	await frames(3)
	check(not carrier.session.typing and carrier.session.draft == "who are you", "foreign native editor suspends typing without discarding draft")
	check(foreign.has_focus() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "suspension preserves another editor's focus and pointer")
	foreign.release_focus(); foreign.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "explicit input resumes after foreign editor leaves"):
		finish(); return
	player.call_locked = true
	await frames(3)
	check(not carrier.session.typing and carrier.session.draft == "who are you", "protected conversation interrupts without losing draft")
	check(player.call_locked and player.protected_input_active() and player.text_input_owner == null, "interruption releases only companion lease")
	await key(KEY_ENTER)
	check(not carrier.session.opening and not carrier.session.typing, "protected owner refuses new typing")
	player.call_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "explicit input resumes after protected owner leaves"):
		finish(); return
	check(carrier.session._edit.text == "who are you", "resumed native editor retains exact draft")
	var enter_was_down: bool = await send_pad("ENTER")
	check(enter_was_down, "actual submission depresses native Enter key")
	check(not player._grab.active(), "editor-owned controller submission does not grab the world target behind the console")
	check(carrier.session.draft.is_empty() and not player.call_locked, "submission clears accepted draft and returns player input")
	if not check(not carrier.session.dialogue.memory.history.is_empty() and carrier.session.dialogue.memory.history.back().intent == "identity", "physical submission reaches offline conversation"):
		finish(); return
	check(carrier.device.printed_count == reports + 1 and carrier.device.teletype.printing, "accepted reply uses original animated printer")
	if not check(await wait_for(func(): return not carrier.device.teletype.printing), "reply physically finishes printing"):
		finish(); return
	await get_tree().create_timer(.5).timeout
	var ink: Label3D = carrier.device.teletype.ink
	var ink_rect := projected_aabb(ink, ink.get_aabb())
	var glass_rect := projected_bounds(carrier.rig.glazing)
	FileAccess.open(directory.path_join("reply_layout.json"), FileAccess.WRITE).store_string(JSON.stringify({"ink":str(ink_rect), "glass":str(glass_rect), "ink_local":str(ink.position), "text":ink.text}, "\t"))
	check(glass_rect.grow(2.0).encloses(ink_rect), "delivered physical copy fits within the reading glass after feed settles")
	check(carrier.rig.keyboard_open < .01 and not carrier.rig.keyboard_requested and carrier.reading,
		"reply reading keeps the companion face visible after typing ends")
	await capture("reply.png")
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "next exchange deploys keyboard"):
		finish(); return
	await type_text("help")
	await joy(JOY_BUTTON_B)
	check(not carrier.session.typing and carrier.session.draft == "help" and player.text_input_owner == null, "controller cancel keeps draft and relinquishes only its lease")
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "controller-cancelled draft explicitly resumes"):
		finish(); return
	carrier.device.set_radio_powered(false)
	await frames(2)
	check(not carrier.session.typing and carrier.session.draft == "help" and not player.call_locked, "power interruption retains draft and relinquishes focus")
	await key(KEY_ENTER)
	check(not carrier.session.typing and not carrier.session.opening, "unpowered radio cannot accept correspondence")
	carrier.device.set_radio_powered(true)
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "powered keyboard explicitly resumes"):
		finish(); return
	carrier.device.set_incoming_call(true)
	await frames(2)
	check(not carrier.session.typing and carrier.session.draft == "help", "real incoming-call print preempts editing")
	check(carrier.device.teletype.pages[0].contains("L. ORTIZ"), "protected incoming-call paper retains original facts")
	carrier.device.set_incoming_call(false)
	await wait_for(func(): return not carrier.device.teletype.printing)
	await key(KEY_ENTER)
	await wait_for(func(): return carrier.session.typing)
	get_tree().paused = true
	await frames(2)
	check(not carrier.session.typing and carrier.session.draft == "help" and player.text_input_owner == null, "pause suspends focus and preserves exact draft")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var clock := CampaignClock.new(); clock.configure_date(1928, 11, 10, 1080)
	await publication_pass(clock)
	clock.configure_date(1928, 11, 10, 1080)
	await touch_pass()
	await additional_checks()
	var path := "user://tests/companion_session_bench.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	RealityState.save_path = path
	RealityState.persistence_enabled = true
	var before: Dictionary = carrier.session.dialogue.memory.snapshot()
	var expected_chatter: bool = carrier.session.chatter_enabled
	saved_campaign = RealityState.save_game()
	check(saved_campaign, "existing campaign storage saves companion domain")
	carrier.session.dialogue.respond("eat it", {})
	carrier.session.draft = "unsaved change"
	carrier.witness.last_read = {"paper":"record", "date":"1928-11-10"}
	carrier.session.queue_event("story_discovery")
	RealityState.load_game()
	FileAccess.open(directory.path_join("reload_comparison.json"), FileAccess.WRITE).store_string(JSON.stringify({"before":before, "after":carrier.session.dialogue.memory.snapshot(), "draft":carrier.session.draft}, "\t"))
	check(carrier.session.dialogue.memory.snapshot() == before and carrier.session.draft == "help", "validated disk reload restores correspondence and draft")
	check(carrier.session.chatter_enabled == expected_chatter, "reload preserves the most recent explicit quiet preference")
	check(carrier.witness.last_read.is_empty() and carrier.session._events.is_empty(), "reload retires stale paper witnesses and queued discoveries")
	var invalid := Campaign.fresh(); invalid.memory.extra = "x".repeat(10000)
	check(not Campaign.valid(invalid), "unbounded hidden memory fields are rejected")
	invalid = Campaign.fresh(); invalid.draft = "x".repeat(513)
	check(not Campaign.valid(invalid), "oversized drafts are rejected")
	var corrupt := RealityState.data.duplicate(true); corrupt.companion = invalid
	check(not RealityState._validate_document(corrupt).ok, "campaign validator refuses corrupt companion before adoption")
	var legacy := RealityState.data.duplicate(true); legacy.erase("companion")
	check(RealityState._validate_document(legacy).ok, "existing campaigns without companion domain remain compatible")
	check(RealityState.save_game(), "second validated generation prepares real recovery control")
	var malformed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	malformed.companion.draft = "x".repeat(513)
	var malformed_bytes := JSON.stringify(malformed, "\t")
	FileAccess.open(directory.path_join("malformed_companion.json"), FileAccess.WRITE).store_string(malformed_bytes)
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string(malformed_bytes); damaged = null
	RealityState.load_game()
	check(RealityState.load_status().status == "recovered" and carrier.session.draft == "help", "real storage rejects malformed companion and recovers validated previous generation")
	check(Campaign.valid(RealityState.data.companion), "recovery never adopts corrupt correspondence fields")
	await exercise_s01()
	await exercise_outbox_reload()
	finish()


## An arc slip sent while the paper is busy survives save and Continue: the
## loop has already committed that it was sent, so the outbox is its only copy.
func exercise_outbox_reload() -> void:
	await frames(2)
	var installed_loop: Node = carrier.session._temporal_loop()
	var loop := preload("res://scripts/game/temporal_loop.gd").new()
	loop.table = loop._load_table()
	add_child(loop)
	carrier.session.bind_temporal_loop(loop)
	await _exercise_outbox_reload(loop)
	(loop.ledger() as Dictionary).erase("arc_bench_sent")
	carrier.session.bind_temporal_loop(installed_loop)
	loop.queue_free()

func _exercise_outbox_reload(loop: Node) -> void:
	if not check(carrier.session._temporal_loop() == loop and loop.slip.is_connected(carrier.session._temporal_slip),
			"outbox: the session listens to this loop"):
		return
	await wait_for(func(): return not carrier.device.teletype.printing)
	var reports: int = carrier.device.printed_count
	var copy := "THE ROOF. THE LAST COPY. (bench)"
	carrier.device.incoming_call = true  # the paper is taken by a line request
	loop.slip.emit("", copy)
	loop.ledger()["arc_bench_sent"] = true  # the loop's own commit, as on the roof
	RealityState.commit()
	check(carrier.device.printed_count == reports and (loop.ledger().get("outbox", []) as Array) == [copy],
		"outbox: a slip sent to a busy paper waits in the temporal ledger (%s)" % str(loop.ledger().get("outbox")))
	var saved := RealityState.save_game()
	if not check(saved, "outbox: the campaign saves while the slip waits (%s, %s)" % [
			str(RealityState.last_save_result()),
			str(preload("res://scripts/game/reality_save_document.gd").validate(RealityState.data.duplicate(true), 99))]):
		return
	carrier.session._loop_slips.clear()  # a fresh session knows nothing of it
	RealityState.load_game()
	var restored: Variant = RealityState.data.get("temporal")
	check(restored is Dictionary and preload("res://scripts/game/temporal_loop.gd").valid(restored)
			and carrier.session._loop_slips == [copy], "outbox: Continue restores the waiting slip from the save (%s)" % str(carrier.session._loop_slips))
	carrier.device.incoming_call = false
	check(await wait_for(func(): return carrier.device.printed_count == reports + 1, 8.0),
		"outbox: once the paper is free the restored slip prints exactly once")
	await wait_for(func(): return not carrier.device.teletype.printing)
	check(carrier.session._loop_slips.is_empty() and not (loop.ledger() as Dictionary).has("outbox"),
		"outbox: a printed slip leaves the ledger")
	await frames(30)
	check(carrier.device.printed_count == reports + 1, "outbox: nothing prints twice")
	var bad: Dictionary = (loop.ledger() as Dictionary).duplicate(true)
	bad["outbox"] = [3]
	check(not preload("res://scripts/game/temporal_loop.gd").valid(bad), "outbox: a malformed outbox fails validation")



## S01 on the real keyboard: her hands type the line, the player cannot hurry
## or change it, and the exchange counts only once the paper has taken it.
class RefusingLoop extends "res://scripts/game/temporal_loop.gd":
	var refuse_device: Node = null
	func command(raw: String) -> Dictionary:
		var reply: Dictionary = super(raw)
		if refuse_device != null:
			refuse_device.incoming_call = true  # a line request takes the paper: this print is refused
			refuse_device = null
		return reply


func exercise_s01() -> void:
	var installed_loop: Node = carrier.session._temporal_loop()
	var loop := RefusingLoop.new()
	loop.table = loop._load_table()
	add_child(loop)
	carrier.session.bind_temporal_loop(loop)
	var had_prologue: bool = RealityState.data.has("prologue")
	var prologue_before: Dictionary = RealityState.data.get("prologue", {})
	# The scripted exchange autosaves. Use a complete skipped-opening
	# fixture so the temporary state is valid without moving the live clock.
	var prologue := Opening.initial()
	prologue["phase"] = "prologue_complete"
	prologue["skipped"] = true
	prologue["target"] = {
		"utc_unix_seconds": Opening.LOOP_START_UTC,
		"local_bias_minutes": -300,
		"local_zone": "Queens EST",
	}
	prologue["effects"] = {"companion_materialized": true, "clock_applied": true}
	RealityState.data["prologue"] = prologue
	(loop.ledger() as Dictionary).erase("arc")
	await _exercise_s01(loop)
	# Restore the bound production owner even when a fixture check fails.
	if had_prologue: RealityState.data["prologue"] = prologue_before
	else: RealityState.data.erase("prologue")
	carrier.session.bind_temporal_loop(installed_loop)
	loop.queue_free()

func _exercise_s01(loop: RefusingLoop) -> void:
	var own_draft: String = carrier.session.draft
	var first := "Adela Voss. Photo Supplies. Across the street."
	if not carrier.device.radio_powered: carrier.device.set_radio_powered(true)
	await frames(2)
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "S01: the keyboard opens after the prologue"):
		return
	check(carrier.session._scripted == first and carrier.session._edit.text.length() < first.length(), "S01: her hands begin typing her line, key by key")
	var reports: int = carrier.device.printed_count
	var early: bool = await send_pad("ENTER")
	check(early and carrier.session.typing and carrier.device.printed_count == reports and loop.arc_draft() == first,
		"S01: an early send presses Enter but sends nothing while her line is still being typed")
	await type_text("zq")
	check(first.begins_with(carrier.session._edit.text) and not carrier.session._edit.text.contains("z"),
		"S01: the player's keys cannot change her line (%s)" % carrier.session._edit.text)
	if not check(await wait_for(func(): return carrier.session._edit.text == first, 8.0), "S01: the whole line is typed"):
		return
	await wait_for(func(): return carrier.rig.typing_ready(), 4.0)
	loop.refuse_device = carrier.device
	await send_pad()
	check(loop.refuse_device == null and not carrier.session.typing and carrier.device.printed_count == reports and loop.arc_draft() == first and not (loop.ledger().get("arc", {}) as Dictionary).has("s01"),
		"S01: a refused print counts for nothing; her line waits to be sent again")
	check(carrier.session.draft == own_draft, "S01: the player's own draft is untouched by her line")
	carrier.device.incoming_call = false
	await wait_for(func(): return carrier.session.available(), 6.0)
	await key(KEY_ENTER)
	if not check(await wait_for(func(): return carrier.session.typing), "S01: the keyboard opens again for the retry"):
		return
	if not check(await wait_for(func(): return carrier.session._edit.text == first, 8.0), "S01: her line is typed again"):
		return
	await wait_for(func(): return carrier.rig.typing_ready(), 4.0)
	var save_request_before := int(RealityState.background_save_status().requested)
	await send_pad()
	check(carrier.device.printed_count == reports + 1 and loop.arc_draft() == "Is that enough?",
		"S01: the retry prints, and only then does she ask if it is enough")
	check(carrier.session.draft == own_draft, "S01: the player's draft is still their own")
	RealityState.flush_background_saves()
	var saved := RealityState.background_save_status()
	check(int(saved.requested) > save_request_before and int(saved.completed) == int(saved.requested)
			and bool(RealityState.last_save_result().get("ok", false)),
			"S01: the accepted retry saves through the background queue")
	await wait_for(func(): return not carrier.device.teletype.printing)
	await capture("s01_reply.png")

func publication_pass(clock: CampaignClock) -> void:
	var catalog := reading_catalog()
	clock.configure_date(1928, 11, 10, 359)
	carrier.witness.last_read.clear()
	var panel := NewspaperPanel.new(); add_child(panel)
	panel.open(player, catalog, "record", "1928-11-10")
	await frames(2)
	check(carrier.witness.last_read.is_empty(), "actual reading owner withholds unpublished morning edition")
	check(panel._page.get_child(0).text == "This edition has not been published.", "future edition is not drawn by reading panel")
	panel.close(); await frames(2)
	clock.configure_date(1928, 11, 10, 360)
	panel = NewspaperPanel.new(); add_child(panel)
	panel.open(player, catalog, "record", "1928-11-10")
	await frames(2)
	check(carrier.witness.last_read == {"paper":"record", "date":"1928-11-10"}, "actual published reading surface supplies exact witnessed edition")
	var calendar: Dictionary = carrier.witness.calendar()
	var context := preload("res://scripts/device/companion_calendar_context.gd").enrich({}, clock, str(calendar.source), calendar.conditions, calendar.catalog, calendar.read_issue)
	check(str(context.get("newspaper_report", "")).contains("Count of Tuesday"), "reading-owner context retains literal published lead")
	panel.close(); await frames(2)
	clock.configure_date(1928, 11, 12, 360)
	panel = NewspaperPanel.new(); add_child(panel)
	panel.open(player, catalog, "record", "1928-11-10")
	calendar = carrier.witness.calendar()
	context = preload("res://scripts/device/companion_calendar_context.gd").enrich({}, clock, str(calendar.source), calendar.conditions, calendar.catalog, calendar.read_issue)
	check(context.get("newspaper_comment_id") == "news_comment_old" and str(context.get("newspaper_report", "")).contains(catalog.long_date("1928-11-10")), "archive reading remains explicitly dated and historically framed")
	panel.close(); await frames(2)
	if catalog.get_parent() == self: catalog.queue_free()

func reading_catalog() -> NewspaperCatalog:
	var catalog := NewspaperCatalog.new(); add_child(catalog)
	return catalog

func additional_checks() -> void:
	pass

func physical_key_down(character: String) -> bool:
	var index: int = carrier.rig._key_names.find(character)
	return index >= 0 and carrier.rig.key_transform(index).origin.z > carrier.rig._key_homes[index].origin.z + .0001

func exercise_screen_framing() -> void:
	var frame: Node = carrier.screen_frame
	check(frame != null and carrier.motion.screen_framed, "production companion uses foreground flight framing")
	var old_priority := process_priority
	process_priority = 2000
	late_camera_stress = true
	var was_physics := player.is_physics_processing()
	player.set_physics_process(false)
	var saved_rotation := player.rotation
	var saved_camera_rotation := player.camera.rotation
	var saved_velocity := player.velocity
	var saved_fov := player.camera.fov
	var saved_fps := Engine.max_fps
	var all_inside := true; var rays_match := true; var center_clear := true
	var largest_error := 0.0
	for cap: int in [30, 60, 144]:
		Engine.max_fps = cap
		for pitch: float in [-1.44, 0.0, 1.44]:
			# Actual mouse events exercise the look path; the staged velocity is
			# a presentation stressor, not a claimed walked route.
			var event := InputEventMouseMotion.new(); event.relative = Vector2(1500.0, pitch * 100.0);event.screen_relative=event.relative
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			player.camera.rotation.x = pitch
			player.velocity = Vector3(8.0, 0.0, -8.0)
			await frames(3)
			await RenderingServer.frame_post_draw
			var size := get_viewport().get_visible_rect().size
			var bounds := projected_bounds(carrier.device.teletype._paper)
			# Lily's ruling vantry_framing_30fps_recheck_20261130: he stays close
			# (vantry_compact_size_20261127), so in this whip turn at 30 fps the
			# paper may pass the right edge by up to 11 px (measured 1.1-10.3).
			# Every other edge and every other rate stays strict.
			var right_allowance := WHIP_30FPS_RIGHT_ALLOWANCE_PX if cap == 30 else 0.0
			all_inside = all_inside and Rect2(Vector2.ZERO, size).grow_individual(0, 0, right_allowance, 0).encloses(bounds)
			center_clear = center_clear and not frame.image.get_rect().has_point(size * .5)
			var paper: MeshInstance3D = carrier.device.teletype._paper
			var point := paper.to_global(paper.mesh.get_aabb().get_center())
			var composite: Vector2 = frame.view_camera.unproject_position(point) / Vector2(frame.view.size) * frame.image.size + frame.image.position
			largest_error = maxf(largest_error, composite.distance_to(player.camera.unproject_position(point)))
			rays_match = rays_match and largest_error < 2.0
	check(all_inside, "framed paper stays on screen through abrupt turns and pitch extremes at 30 60 144 fps")
	check(center_clear, "foreground rectangle never covers the centre reticle during travel")
	check(rays_match, "rendered foreground projection agrees within two pixels after late camera updates")
	check(carrier.motion.query_count == 0 and carrier.motion.collision_mask == 0, "screen flight performs no environment sweep or pursuit queries")
	var old_size := get_window().size
	var resize_clear := true; var resize_rays := true
	for window_size: Vector2i in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(960, 540)]:
		print("COMPANION FRAMING RESIZE: ", window_size, " ticks=", Time.get_ticks_msec())
		get_window().size = window_size
		await frames(4)
		await RenderingServer.frame_post_draw
		var size := get_viewport().get_visible_rect().size
		resize_clear = resize_clear and not frame.image.get_rect().has_point(size * .5)
		var paper: MeshInstance3D = carrier.device.teletype._paper
		var point := paper.to_global(paper.mesh.get_aabb().get_center())
		var projected: Vector2 = frame.view_camera.unproject_position(point) / Vector2(frame.view.size) * frame.image.size + frame.image.position
		resize_rays = resize_rays and projected.distance_to(player.camera.unproject_position(point)) < 2.0
	get_window().size = old_size
	check(resize_clear and resize_rays, "resize and 4:3 framing preserve centre clearance and authoritative rays")
	late_camera_stress = false
	process_priority = old_priority
	player.rotation = saved_rotation; player.camera.rotation = saved_camera_rotation
	player.velocity = saved_velocity; player.camera.fov = saved_fov; Engine.max_fps = saved_fps
	player.set_physics_process(was_physics)
	await frames(3)
	await capture("framed_travel.png")
	FileAccess.open(directory.path_join("screen_framing.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT", "scope":"Native mouse turning, staged pitch/velocity, cropped projection and centre keepout. Not a walked world route or human readability acceptance.", "maximum_projection_error_px":largest_error, "stock_bounds":str(frame.stock_bounds), "query_count":carrier.motion.query_count, "reserved_rect":str(frame.safe_rect), "pass_size":str(frame.view.size)}, "\t"))

func measure_foreground_cost(allow_switching := true) -> void:
	var rows: Array = []
	var frame: Node = carrier.screen_frame
	var old_cap := Engine.max_fps
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	RenderingServer.viewport_set_measure_render_time(frame.view.get_viewport_rid(), true)
	for enabled: bool in ([true, false, false, true] if allow_switching else [true]):
		print("COMPANION RENDER DIAGNOSTIC: path=", enabled, " switching=", allow_switching, " ticks=", Time.get_ticks_msec())
		frame.composite_enabled = enabled
		await frames(24)
		var before := Time.get_ticks_usec()
		for index in 90:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			rows.append({"foreground":enabled, "wall_ms":float(now-before)/1000.0,
				"render_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()),
				"render_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
				"foreground_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(frame.view.get_viewport_rid()),
				"foreground_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(frame.view.get_viewport_rid())})
			before = now
	frame.composite_enabled = true
	Engine.max_fps = old_cap
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)
	RenderingServer.viewport_set_measure_render_time(frame.view.get_viewport_rid(), false)
	FileAccess.open(directory.path_join("foreground_cost.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT", "scope":("Same-world ABBA foreground-visible/hidden diagnostic with fixed native rig pose; main camera always excludes instrument stock; warm-up24 and90 sampled intervals per leg. Render-loop diagnostic, not an FPS gain or full route proof; viewport monitors overlap and are not additive." if allow_switching else "Production foreground cost only; main camera always excludes instrument stock. Warm-up24 and90 intervals; no before/after gain or route qualification; monitors overlap."), "render_path_switching":allow_switching, "vsync_mode":DisplayServer.window_get_vsync_mode(), "rows":rows}, "\t"))

func projected_bounds(draw: MeshInstance3D) -> Rect2:
	return projected_aabb(draw, draw.mesh.get_aabb())

func projected_aabb(draw: Node3D, box: AABB) -> Rect2:
	var rect := Rect2(player.camera.unproject_position(draw.to_global(box.position)), Vector2.ZERO)
	for i in 8:
		var point := box.position + box.size * Vector3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1))
		rect = rect.expand(player.camera.unproject_position(draw.to_global(point)))
	return rect

func touch_pass() -> void:
	var controls := player.get_parent().get_node_or_null("TouchControls") as TouchControls
	var created := controls == null
	if created:
		controls = TouchControls.new(); add_child(controls)
		controls.enable_companion_actions()
		controls.companion_action_requested.connect(carrier.request_correspondence)
	var was_enabled := controls.enabled
	var was_touch := player.touch_input
	controls.set_enabled(true); player.touch_input = true
	carrier.reading = false
	await frames(3)
	await touch_wire(controls)
	check(carrier.reading, "real touchscreen WIRE request recalls companion")
	await wait_for(func(): return carrier.motion.steady_for_input() and not carrier.device.teletype.printing)
	await touch_wire(controls)
	check(await wait_for(func(): return carrier.session.typing), "real touchscreen WIRE request deploys native text entry")
	await touch_wire(controls)
	check(not carrier.session.typing and carrier.session.draft == "help" and player.text_input_owner == null, "touchscreen cancellation keeps draft and returns focus")
	controls.set_enabled(was_enabled); player.touch_input = was_touch
	if created: controls.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await frames(3)

func touch_wire(controls: TouchControls) -> void:
	for button: Dictionary in controls._buttons:
		if button.action != "companion": continue
		for pressed in [true, false]:
			var event := InputEventScreenTouch.new()
			event.index = 4; event.position = get_viewport().get_final_transform() * button.centre; event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await frames(3)
		return

## While typing, a controller sends with RT (ruling input_pad_typing_20261129,
## input step M5); A strikes the marked key instead.
func send_pad(observe_character := "") -> bool:
	var observed := false
	for strength: float in [1.0, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_TRIGGER_RIGHT; event.axis_value = strength
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for tick in 3:
			await frames(1)
			if not observe_character.is_empty(): observed = observed or physical_key_down(observe_character)
	return observed

func joy(button: JoyButton, observe_character := "") -> bool:
	var observed := false
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button; event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for tick in 3:
			await frames(1)
			if not observe_character.is_empty(): observed = observed or physical_key_down(observe_character)
	return observed

func select_all() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_A; event.physical_keycode = KEY_A; event.ctrl_pressed = true; event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(2)

func wait_for(predicate: Callable, seconds := 18.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if predicate.call(): return true
		await get_tree().process_frame
	return false

func frames(count: int) -> void:
	for index in count: await get_tree().process_frame

func key(code: Key, unicode := 0, observe_character := "") -> bool:
	if code == KEY_ENTER and is_instance_valid(carrier) and carrier.session != null:
		accept_trace.append({"ticks":Time.get_ticks_msec(), "available":carrier.session.available(), "reading":carrier.reading,
			"printing":carrier.device.teletype.printing, "opening":carrier.session.opening, "typing":carrier.session.typing,
			"protected":player.protected_input_active(), "mouse_mode":Input.mouse_mode, "focus":str(get_viewport().gui_get_focus_owner())})
		if accept_trace.size() > 64: accept_trace.pop_front()
		FileAccess.open(directory.path_join("accept_trace.json"), FileAccess.WRITE).store_string(JSON.stringify(accept_trace, "\t"))
	var observed := false
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code; event.physical_keycode = code; event.unicode = unicode if pressed else 0; event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for tick in 2:
			await frames(1)
			if not observe_character.is_empty(): observed = observed or physical_key_down(observe_character)
	return observed

func type_text(text: String) -> void:
	for character in text:
		await key(character.to_upper().unicode_at(0), character.unicode_at(0))

func capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(filename))

func finish() -> void:
	if finished: return
	finished = true
	RealityState.persistence_enabled = false
	var failed := checks.filter(func(record: Dictionary): return not record.passed)
	FileAccess.open(directory.path_join("session.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT", "scope":diagnostic_scope, "checks":checks, "failures":failed}, "\t"))
	get_tree().quit(0 if failed.is_empty() else 1)
