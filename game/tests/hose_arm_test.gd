extends "res://tests/orison_v2_connected_exterior_route_test.gd"
## The first-person rubber-hose arm with the real hand: hidden at rest, reaching in
## and gripping while a part is held, palm on the grip, stowed and hidden again after
## release, drawn only by the first-person camera (never in mirrors), with captures.
const Hands := preload("res://tests/v2_fire_maintenance_hand_bench.gd")
const Arm := preload("res://scripts/player/first_person_hose_arm.gd")
const Receivers := preload("res://scripts/lamp/lamp_optical_receivers.gd")
var _hand: Node

func _init() -> void:
	route_label = "HOSE ARM"


func _route() -> void:
	var arm: Node3D = player.camera.get_node_or_null("FirstPersonHoseArm")
	if not _require(arm != null and arm.skeleton != null, "the first-person hose arm is mounted on the player camera"):
		return
	var draws := arm.find_children("*", "MeshInstance3D", true, false)
	_require(draws.size() >= 3 and draws.all(func(d): return d.layers == Arm.DRAW_LAYERS and d.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
			"the arm uses only its own drawing and ink layers and casts no shadow")
	_require(player.camera.cull_mask & Arm.LAYER != 0, "the first-person camera draws the arm layer")
	if DisplayServer.get_name() != "headless" and GameBoot.world_look() in ["cel", "comic"]:
		var mask := player.find_child("CelNativeDepth", true, false) as SubViewport
		var mask_camera := mask.get_camera_3d() if mask != null else null
		_require(mask_camera != null and (mask_camera.cull_mask & Arm.DRAW_LAYERS) == Arm.INK_LAYER,
				"the native-depth camera sees only the glove ink tag from the arm")
	var mirrors := world.find_children("*", "Node", true, false).filter(func(n): return n.get_script() == preload("res://scripts/building/planar_mirror_renderer.gd"))
	var mirror_cameras := 0
	var mirror_ok := true
	var lights_kept := true
	for mirror: Node in mirrors:
		var camera: Camera3D = mirror.get("_camera")
		if camera != null:
			mirror_cameras += 1
			mirror_ok = mirror_ok and camera.cull_mask & Arm.DRAW_LAYERS == 0
			# Ordinary lights sit on the depth-light bit while the lamp isolates depth;
			# a mirror must still draw them whenever the eye does.
			lights_kept = lights_kept and camera.cull_mask & Receivers.DEPTH_LIGHT_LAYER == player.camera.cull_mask & Receivers.DEPTH_LIGHT_LAYER
	_require(mirror_cameras > 0 and mirror_ok, "no mirror camera draws the arm (%d of %d mirrors have cameras)" % [mirror_cameras, mirrors.size()])
	_require(player.camera.cull_mask & Receivers.DEPTH_LIGHT_LAYER != 0 and lights_kept, "mirrors keep the ordinary depth-light bit the eye draws")
	_require(Arm.DRAW_LAYERS & (Receivers.DEPTH_CAMERA_EXCLUSIONS | Receivers.LAYER) == 0, "the arm layer is none of the lamp's reserved layers")
	_require(_arm_keeps_depth_isolation(arm, "mounted"), "with the arm mounted, nothing of the arm disturbs the lamp's depth isolation")
	_require(not arm.visible, "at rest the arm is out of view")
	_hand = Hands.new()
	_hand.set_meta("shared_world_validation", true)
	add_child(_hand)
	_hand.player = player
	var counter: Node3D = world.shop_counters.hardware_paint
	var forward: Vector3 = -counter.global_basis.z
	player.global_position = counter.global_position + forward * 0.95 + Vector3.DOWN * 1.1
	player.velocity = Vector3.ZERO
	for frame in 3:
		await get_tree().physics_frame
	player.camera.look_at(counter.global_position)
	await _capture_interaction("hose_arm_before")
	await _hand.aim(counter.selector.to_global(Vector3(0, .094, -.025)))
	_hand.click()
	if not _require(player._grab.active(), "the real hand takes the picker"):
		return
	# The reach takes a fifth of a second, drawn on twos; wait by time, not frames.
	await get_tree().create_timer(0.5).timeout
	var grip: Vector3 = player._grab.target.part.to_global(player._grab.contact)
	var gap: float = arm.palm_position().distance_to(grip)
	_require(arm.visible and arm.reach >= 0.999 and arm.curl >= 0.95, "holding, the arm has reached in and the glove is closed (reach %.2f, curl %.2f)" % [arm.reach, arm.curl])
	_require(gap < 0.06, "the drawn palm is on the grip (%.3f m)" % gap)
	var socket: BoneAttachment3D = arm.glove_socket()
	var wrist_gap := -1.0
	if socket != null:
		wrist_gap = socket.global_position.distance_to(arm.palm_position() - socket.global_basis.y.normalized() * Arm.PALM_FROM_WRIST * Arm.GLOVE_SCALE)
	_require(socket != null and socket.name == "GloveSocket" and socket.bone_name == "Hand" and int(socket.get_meta("render_layers", 0)) == Arm.LAYER and wrist_gap >= 0.0 and wrist_gap < 0.005,
			"the glove socket rides the Hand bone at the wrist, on the arm's layer (%.4f m)" % wrist_gap)
	_require(_arm_keeps_depth_isolation(arm, "drawn"), "with the arm drawn, nothing of the arm disturbs the lamp's depth isolation")
	var depth_view: Camera3D = world.get_node("LampAtmosphere").get("scene_shadow").get("camera")
	_require(arm.visible and depth_view != null and depth_view.cull_mask & Arm.DRAW_LAYERS == 0,
			"with the glove visible, the lamp's depth camera does not draw the arm (mask %d)" % (depth_view.cull_mask if depth_view != null else -1))
	await _capture_interaction("hose_arm_holding")
	# Move the picker while holding: the glove follows it.
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-60, 0)
	motion.screen_relative = motion.relative
	player._unhandled_input(motion)
	for frame in 20:
		await get_tree().process_frame
	# The glove poses on its own drawing cadence, independently of the render rate.
	var previous_drawing: float = arm.clock
	var drawing_deadline := Time.get_ticks_msec() + ceili(2000.0 / Arm.DRAWINGS_PER_SECOND)
	while arm.clock == previous_drawing and Time.get_ticks_msec() < drawing_deadline:
		await get_tree().process_frame
	grip = player._grab.target.part.to_global(player._grab.contact)
	var follow_gap: float = arm.palm_position().distance_to(grip)
	_require(arm.clock != previous_drawing and follow_gap < 0.06, "the glove follows the moved part (%.3f m)" % follow_gap)
	await _capture_interaction("hose_arm_moved")
	# Momentum shapes the waves: turning the view side to side swings the glove
	# horizontally across the hose, nodding swings it vertically.
	var swing: Vector2 = await _swing(arm, Vector3.UP)
	_require(swing.x > Arm.WRITHE_SIDE and swing.x > swing.y * 1.5,
			"swinging sideways, the hose throws horizontal waves (mean side %.3f m, lift %.3f m)" % [swing.x, swing.y])
	await _capture_interaction("hose_arm_swing_side")
	var nod: Vector2 = await _swing(arm, Vector3.RIGHT)
	_require(nod.y > Arm.WRITHE_LIFT and nod.y > nod.x * 1.5,
			"nodding, the hose throws vertical waves (mean side %.3f m, lift %.3f m)" % [nod.x, nod.y])
	await _capture_interaction("hose_arm_swing_nod")
	await get_tree().create_timer(0.6).timeout
	grip = player._grab.target.part.to_global(player._grab.contact)
	_require(player._grab.active() and arm.palm_position().distance_to(grip) < 0.06, "after the swings the glove is still on the grip (%.3f m)" % arm.palm_position().distance_to(grip))
	_hand.click()
	_require(not player._grab.active(), "the next click lets go")
	await get_tree().create_timer(0.5).timeout
	_require(not arm.visible and arm.reach == 0.0, "after release the arm stows itself out of view")
	await _capture_interaction("hose_arm_after")
	# Something held, nothing grabbed: the held-objects slice raises the flag and the
	# glove carries it low in the corner of the view, then stows when it is put away.
	arm.set_holding(true)
	await get_tree().create_timer(0.5).timeout
	var carry: Vector3 = player.camera.to_global(Arm.CARRY)
	var carry_gap: float = arm.palm_position().distance_to(carry)
	_require(arm.visible and arm.reach >= 0.999 and arm.curl >= 0.95 and carry_gap < 0.03,
			"holding something with no grab, the glove carries it in view (%.3f m from its place)" % carry_gap)
	_require(arm.glove_socket().to_global(arm.palm_offset()).distance_to(arm.palm_position()) < 0.005, "palm_offset() is the palm in socket space")
	await _capture_interaction("hose_arm_carrying")
	arm.set_holding(false)
	await get_tree().create_timer(0.5).timeout
	_require(not arm.visible and arm.reach == 0.0, "put away, the arm stows itself again")


## The depth view excludes only reserved bits no scene geometry needs.
## The arm must leave both bits available to the existing isolation owner.
func _arm_keeps_depth_isolation(arm: Node3D, when: String) -> bool:
	var air: Node = world.get_node_or_null("LampAtmosphere")
	if air == null:
		return false
	var receivers: RefCounted = air.get("receivers")
	var shadow: Node = air.get("scene_shadow")
	if receivers == null or shadow == null:
		return false
	var offenders: Array[String] = []
	var arm_offends := false
	var occupied_layers := 0
	for node: Node in world.find_children("*", "GeometryInstance3D", true, false):
		var reserved_layers := (node as GeometryInstance3D).layers & Receivers.DEPTH_CAMERA_EXCLUSIONS
		if reserved_layers:
			occupied_layers |= reserved_layers
			arm_offends = arm_offends or arm.is_ancestor_of(node)
			if offenders.size() < 8:
				offenders.append("%s layers=%d" % [world.get_path_to(node), (node as GeometryInstance3D).layers])
	var exclusion_mask: int = receivers.get("depth_exclusion_mask")
	var effective: int = shadow.get("excluded_light_layers")
	print("HOSE ARM DEPTH ISOLATION (%s): occupied=%d eligible=%d excluded=%d geometry=%s" % [when, occupied_layers, exclusion_mask, effective, offenders])
	return bool(receivers.get("isolate_depth_lights")) and not arm_offends \
			and (effective & occupied_layers) == 0 and effective == exclusion_mask


## Turns the view back and forth about one camera axis while holding (out and back,
## so it ends where it started), after letting the arm settle, and returns the mean
## side and lift waves drawn over the swing; the peaks are printed alongside.
func _swing(arm: Node3D, axis: Vector3) -> Vector2:
	await get_tree().create_timer(0.6).timeout
	var total := Vector2.ZERO
	var most := Vector2.ZERO
	var samples := 0
	for leg: float in [1.0, -1.0, -1.0, 1.0]:
		for step in 6:
			player.camera.rotate_object_local(axis, 0.03 * leg)
			await get_tree().create_timer(1.0 / 24.0).timeout
			var drawn := Vector2(float(arm.get("wave_side")), float(arm.get("wave_lift")))
			total += drawn
			most = most.max(drawn)
			samples += 1
	var mean := total / maxf(samples, 1.0)
	print("HOSE ARM SWING about %s: mean side %.3f lift %.3f, peak side %.3f lift %.3f" % [axis, mean.x, mean.y, most.x, most.y])
	return mean
