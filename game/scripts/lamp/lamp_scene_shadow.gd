extends Node3D
## A lamp-space depth view uses actual opaque scene geometry, including native
## vertex deformation. It is a shadow map sampled into voxels, not solid voxelization.
##
## It is drawn only on frames whose field takes a fresh injection: on any other
## frame the effect has nothing to shadow and returns. While the lamp moves the
## field is re-injected every frame, and the view is drawn every second one; the
## frame between re-applies the depth drawn the frame before, so the shadowing in
## the beam's air lags the lamp by one frame (Lily, carried_lamp_idle_20261130).
var viewport: SubViewport
var camera: Camera3D
var effect: CompositorEffect
var field: RefCounted
var lamp: SpotLight3D
var excluded_light_layers := 0
## Views drawn and frames that reused the previous frame's depth (diagnostics).
var drawn := 0
var reused := 0
var _seen_updates := -1
var _drew_last_frame := false
const HOSE_ARM_LAYERS: int = preload("res://scripts/player/first_person_hose_arm.gd").DRAW_LAYERS
func setup(owner_field: RefCounted, owner_lamp: SpotLight3D, use_scene_occlusion := false, depth_light_exclusions := 0) -> void:
	field = owner_field
	lamp = owner_lamp
	excluded_light_layers = depth_light_exclusions
	viewport = SubViewport.new()
	viewport.size = Vector2i(128,128)
	viewport.world_3d = get_world_3d()
	# This unshaded camera supplies scene depth, not a second lit presentation.
	# Keep original opaque geometry/deformation without rendering every light's
	# shadow atlas again. Paired near/mid injection remains byte-identical.
	viewport.positional_shadow_atlas_size = 0
	viewport.use_occlusion_culling = use_scene_occlusion
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	add_child(viewport)
	camera = Camera3D.new()
	camera.near = field.NEAR
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	viewport.add_child(camera)
	effect = preload("res://scripts/lamp/lamp_scene_shadow_effect.gd").new()
	effect.field_ref = weakref(field)
	camera.compositor = Compositor.new()
	camera.compositor.compositor_effects = [effect]
	process_priority = 110
	_aim()
func _process(_delta: float) -> void:
	if not is_instance_valid(lamp) or field == null: return
	if not effect.failed.is_empty():
		field.failed = "Scene shadow: " + effect.failed
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# The field's owner (priority 100) has observed the lamp this frame. A changed
	# count means an injection is queued for this frame's render.
	var updates := int(field.updates)
	var fresh: bool = updates != _seen_updates
	_seen_updates = updates
	if not field.enabled or not fresh:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_drew_last_frame = false
		return
	if _drew_last_frame and effect.has_depth():
		# Queued after the field's own injection, so it attenuates this frame's
		# fresh light with last frame's depth.
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		RenderingServer.call_on_render_thread(effect.reapply)
		_drew_last_frame = false
		reused += 1
		return
	_aim()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_drew_last_frame = true
	drawn += 1
func _aim() -> void:
	if not is_instance_valid(lamp): return
	camera.global_transform = lamp.global_transform
	camera.far = lamp.spot_range
	camera.fov = lamp.spot_angle*2.0
	# Layer 15 is the player's private tardigrade percept. Its fluid transport
	# owns internal attenuation; it must never become an opaque world blocker.
	# Layer 2 is the separately composited handheld instrument, not world
	# geometry. Including it here lets its housing black out the optical field
	# even though the player/world camera deliberately cannot see that layer.
	# The first-person hose arm is drawn for the eye only; its depth is squeezed
	# to the near plane, so in this view it would black out the whole field.
	camera.cull_mask = lamp.shadow_caster_mask & ~excluded_light_layers & ~((1 << 14) | (1 << 1) | HOSE_ARM_LAYERS)
func _exit_tree() -> void:
	if effect != null: effect.dispose()
	field = null
	lamp = null
