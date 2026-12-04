extends RefCounted
## One latched hand, with all values and permission retained by the mechanism.
const FRAMED_COMPANION_LAYER := 1 << 23

var player: Node3D
var target: Dictionary = {}
var contact := Vector3.ZERO
var changed := false
var _motion_origin: Variant
var _holder_pose := Transform3D.IDENTITY
var last_hit: Dictionary = {}
var motion_feedback := "grabbed"
var _feedback_pending := false
var _feedback_requested: Variant
var _feedback_frame := 0
var _feedback_limit := false
var _feedback_until := 0
var profiling := false
var profile_records: Array[Dictionary] = []
var _held_depth := 0.0
var _held_body: PhysicsBody3D
var _added_holder_exception := false
var _added_stock_exception := false
var _gesture_axis := Vector2.ZERO
var transform_axis: int=-1
var transform_rotating:=false
var pressed_part: Node3D
var pressed_until := 0

## Named actions (design/INPUT_SYSTEM_2026-11-29.md, step M1). Their defaults
## are the right button and X Y Z, as the literal checks were.
const AXIS_ACTIONS: Array[StringName] = [&"grab_axis_x", &"grab_axis_y", &"grab_axis_z"]

func transform_input(event: InputEvent) -> bool:
	# Precision manipulation belongs to the existing static inspection view;
	# ordinary FPS look and hinged controls retain their established gestures.
	if not active() or target.kind!="free" or not player.inspecting():return false
	if event.is_action(&"grab_turn_hold"):
		if not target.get("read_basis") is Callable or not target.get("write_basis") is Callable:return false
		transform_rotating=event.is_pressed();return true
	for axis: int in AXIS_ACTIONS.size():
		if event.is_action_pressed(AXIS_ACTIONS[axis]):
			transform_axis=-1 if transform_axis==axis else axis
			return true
	# The controller cycles none, X, Y, Z with the D-pad (step M3).
	if event.is_action_pressed(&"grab_axis_next"):
		transform_axis=transform_axis+1 if transform_axis<2 else -1
		return true
	if event.is_action_pressed(&"grab_axis_previous"):
		transform_axis=2 if transform_axis<0 else transform_axis-1
		return true
	return false

func _translation_step(relative: Vector2,point: Vector3) -> Vector3:
	var camera: Camera3D=player.camera
	var depth: float=maxf(.05,-camera.to_local(point).z)
	var pixel: Vector2=camera.unproject_position(point)
	if transform_axis<0:return camera.project_position(pixel+relative,depth)-point
	# Axis gestures stay usable even when that axis points into the camera.
	# Right/up both advance the selected owner-local axis; no near-zero screen
	# projection can silently remove a degree of movement.
	var metre_per_pixel: float=camera.project_position(pixel+Vector2.RIGHT,depth).distance_to(camera.project_position(pixel,depth))
	var axis:=Vector3.ZERO;axis[transform_axis]=1.
	return target.frame.global_basis*axis*((relative.x-relative.y)*metre_per_pixel)

func _rotate_step(relative: Vector2,roll: float=0.) -> void:
	var read: Variant=target.get("read_basis")
	var write: Variant=target.get("write_basis")
	if not read is Callable or not write is Callable or not read.is_valid() or not write.is_valid():return
	var before: Basis=read.call()
	var turn:=Basis.IDENTITY
	if transform_axis>=0:
		var axis:=Vector3.ZERO;axis[transform_axis]=1.
		turn=Basis(axis,clampf((relative.x-relative.y)*.008+roll,-.25,.25))
	else:
		var inverse: Basis=target.frame.global_basis.inverse()
		turn=Basis((inverse*player.camera.global_basis.z).normalized(),roll)*Basis((inverse*player.camera.global_basis.y).normalized(),clampf(relative.x*.008,-.25,.25))*Basis((inverse*player.camera.global_basis.x).normalized(),clampf(-relative.y*.008,-.25,.25))
	var wanted: Basis=turn*before
	var started:=Time.get_ticks_usec() if profiling else 0
	write.call(wanted)
	_record_cost("free_rotation",str(target.owner.name),started)
	var accepted: Basis=read.call()
	if not before.is_equal_approx(accepted):changed=true
	motion_feedback="grabbed" if accepted.is_equal_approx(wanted) else "blocked"
	_feedback_until=Time.get_ticks_msec()+250

func _record_cost(stage: String, owner_name: String, started: int) -> void:
	if not profiling: return
	profile_records.append({"stage":stage,"owner":owner_name,"ms":float(Time.get_ticks_usec()-started)/1000.0})
	if profile_records.size()>256: profile_records.pop_front()

func _init(holder: Node3D) -> void:
	player = holder

var seat_lookup: Callable

func find_target() -> Dictionary:
	# A carried instrument has its own rendered World3D. Ask its authoritative
	# provider only in the explicit free-cursor inspection context.
	var carried: Node=player.carried_device
	if player.inspecting() and carried==player.inspect_owner and is_instance_valid(carried) and carried.has_method("find_manipulation_target"):
		last_hit={}
		return carried.find_manipulation_target()
	var camera: Camera3D = player.camera
	var cursor: Vector2 = player.close_look_cursor() if player.inspecting() else camera.get_viewport().get_visible_rect().size*.5
	var origin := camera.project_ray_origin(cursor)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(cursor)*2.1)
	query.collide_with_areas = true
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	last_hit = hit
	if hit.is_empty(): return _seat_target(origin,camera.project_ray_normal(cursor),2.1)
	var node: Node = hit.collider
	while node != null:
		if node.has_method("manipulation_target"):
			# A seat that is itself an operable part (4B's lowered toilet seat; seat_gestures'
			# sit_over_parts) is sat on from its top face; its edge still operates the part.
			if (hit.normal as Vector3).y > 0.7:
				var seat := _seat_target(origin,camera.project_ray_normal(cursor),origin.distance_to(hit.position))
				if bool(seat.get("sit_over_parts",false)): return seat
			var result: Dictionary = node.call("manipulation_target",hit)
			if result.get("legacy",false): return {}
			if result.is_empty(): return {"blocked":true}
			var inspection_owner := _context_owner(result,true)
			if player.inspecting() and inspection_owner!=player.inspect_owner: return {"blocked":true}
			if not result.is_empty(): result["hit_position"] = hit.position
			return result
		node = node.get_parent()
	return _seat_target(origin,camera.project_ray_normal(cursor),origin.distance_to(hit.position))

## A seat is what the ray passes over, because a chair's hull is not its seat.
func _seat_target(origin: Vector3,direction: Vector3,hit_distance: float) -> Dictionary:
	return seat_lookup.call(origin,direction,hit_distance) if seat_lookup.is_valid() and not player.inspecting() else {}

func _context_owner(descriptor: Dictionary,inspection := false) -> Node:
	var owner: Node=descriptor.get("owner")
	if owner!=null and not inspection and owner.has_method("interaction_owner_for"): return owner.interaction_owner_for(descriptor.part)
	if owner!=null and owner.has_method("inspection_owner_for"): return owner.inspection_owner_for(descriptor.part)
	return owner

func _same_assembly(hit: Dictionary) -> bool:
	var node: Node=hit.collider
	while node!=null:
		if node.has_method("manipulation_target"):
			var other: Dictionary=node.manipulation_target(hit)
			return not other.is_empty() and _context_owner(other)==_context_owner(target)
		node=node.get_parent()
	return false

func active() -> bool:
	return not target.is_empty()

func holding_pickup() -> bool:
	return active() and target.kind=="free" and bool(target.get("pickup",true)) and not player.inspecting()

func held_physics_body() -> PhysicsBody3D:
	return _held_body if holding_pickup() and is_instance_valid(_held_body) else null

func acquire(candidate: Dictionary) -> bool:
	if active() or candidate.is_empty() or candidate.get("blocked",false): return false
	if not is_instance_valid(candidate.get("part")) or not is_instance_valid(candidate.get("owner")): return false
	if candidate.get("control")=="tap":
		_press(candidate)
		return false
	var started := Time.get_ticks_usec() if profiling else 0
	if candidate.has("begin") and not candidate.begin.call(): return false
	_record_cost("begin",str(candidate.owner.name),started)
	target = candidate
	transform_axis=-1;transform_rotating=false
	_gesture_axis=candidate.get("gesture_screen_axis",Vector2.ZERO)
	if candidate.has("bind_holder"):candidate.bind_holder.call(player)
	contact = target.part.to_local(candidate.hit_position)
	changed = false
	motion_feedback = "grabbed"
	_feedback_pending = false
	_feedback_until = 0
	_motion_origin=target.read.call()
	_held_depth=0.
	_holder_pose=player.global_transform
	_bind_carrier_collision()
	return true

func _bind_carrier_collision() -> void:
	if not holding_pickup() or player is not PhysicsBody3D: return
	var body: Node=target.get("physics_body")
	if not is_instance_valid(body) or not body is PhysicsBody3D:
		body=target.part
		while body!=null and body is not PhysicsBody3D: body=body.get_parent()
	if body==null or body==player: return
	_held_body=body as PhysicsBody3D
	var holder:=player as PhysicsBody3D
	_added_holder_exception=not holder.get_collision_exceptions().has(_held_body)
	_added_stock_exception=not _held_body.get_collision_exceptions().has(holder)
	if _added_holder_exception: holder.add_collision_exception_with(_held_body)
	if _added_stock_exception: _held_body.add_collision_exception_with(holder)

func _unbind_carrier_collision() -> void:
	if is_instance_valid(_held_body) and is_instance_valid(player):
		var holder:=player as PhysicsBody3D
		if holder!=null:
			if _added_holder_exception: holder.remove_collision_exception_with(_held_body)
			if _added_stock_exception: _held_body.remove_collision_exception_with(holder)
	_held_body=null;_added_holder_exception=false;_added_stock_exception=false

func follow_holder() -> void:
	var previous := _holder_pose
	_holder_pose=player.global_transform
	if not active() or target.kind!="free" or player.inspecting(): return
	validate()
	if not active(): return
	if holding_pickup():
		var hold: Variant=target.get("hold_pose")
		var view: Transform3D=player.camera.global_transform.translated_local(Vector3(0,0,-_held_depth))
		if hold is Callable and hold.is_valid(): hold.call(view)
		else:
			# Free stock shares the existing owner's constrained setter. A
			# tether, pilot, wall or stop may keep it short of the hand pose.
			var point: Vector3=target.part.to_global(contact)
			var motion: Vector3=(view*Vector3(.17,-.16,-.48)-point).limit_length(.06)
			if motion.length_squared()>1e-10:
				var before: Vector3=target.read.call()
				var request: Vector3=before+target.frame.global_basis.inverse()*motion
				target.write.call(request)
				# Continuous hand-follow must retain the last published result;
				# replacing it with optimistic feedback every tick hides stops.
				_expect_motion(request,false,true)
		_observe_motion()
		return
	var point: Vector3=target.part.to_global(contact)
	var motion: Vector3=_holder_pose*previous.affine_inverse()*point-point
	if motion.length()>.5:
		release()
		return
	if motion.length_squared()<1e-12: return
	var before: Vector3=target.read.call()
	target.write.call(before+target.frame.global_basis.inverse()*motion)
	if not before.is_equal_approx(target.read.call()): changed=true
	validate()

func release(notify_change := true, by_primary := false) -> void:
	if not active(): return
	_observe_motion()
	var old := target
	var accepted_change:=changed
	_unbind_carrier_collision()
	target = {}
	transform_axis=-1;transform_rotating=false
	_feedback_pending = false
	changed=false
	if is_instance_valid(old.get("owner")):
		var started := Time.get_ticks_usec() if profiling else 0
		var owner_name := str(old.owner.name)
		if old.has("owns") and not old.owns.call(): changed=false;return
		# A durable placement may be accepted only on the explicit primary action.
		if by_primary and old.has("primary_end"):
			old.primary_end.call()
		elif old.has("end"):
			old.end.call()
		_record_cost("end",owner_name,started)
		if accepted_change and notify_change:
			var source := old.owner as Node3D
			if not is_instance_valid(source):
				source = old.get("part") as Node3D
			var origin := source.global_position if is_instance_valid(source) else Vector3.INF
			var resolve: Variant=old.get("change_origin")
			if resolve is Callable and resolve.is_valid():
				var physical: Variant=resolve.call()
				if physical is Vector3 and physical.is_finite(): origin=physical
			if origin.is_finite():
				started=Time.get_ticks_usec() if profiling else 0
				player.world_modified.emit(origin, owner_name)
				_record_cost("world_modified",owner_name,started)
		# The carried set prints the owner's researched card for the change the hand just made.
		if accepted_change and notify_change and player.has_method("present_service_card_after_grab"):
			player.present_service_card_after_grab(old.owner)
	changed = false

func _observe_motion() -> void:
	# AnimatableBody3D may publish an accepted transform on the next physics
	# tick. Observe the real readback, not just the immediate setter result.
	if not active() or not is_instance_valid(target.get("part")) or not is_instance_valid(target.get("owner")) or not is_instance_valid(target.get("frame")):return
	var current: Variant=target.read.call()
	if current is Vector3 and _motion_origin is Vector3:
		changed=changed or not current.is_equal_approx(_motion_origin)
	elif typeof(current) in [TYPE_FLOAT,TYPE_INT] and typeof(_motion_origin) in [TYPE_FLOAT,TYPE_INT]:
		changed=changed or not is_equal_approx(float(current),float(_motion_origin))
	# Read back the owner's accepted value after physics publishes moving bodies.
	# No extra sweep or collision query belongs to the indicator.
	var pending: Variant=target.get("motion_pending")
	if pending is Callable and pending.is_valid() and bool(pending.call()):
		motion_feedback="grabbed"
		return
	if _feedback_pending and Engine.get_physics_frames() > _feedback_frame:
		var accepted: bool = current.is_equal_approx(_feedback_requested) if current is Vector3 else absf(float(current)-float(_feedback_requested)) < .0001
		motion_feedback = ("limit" if _feedback_limit else "grabbed") if accepted else "blocked"
		_feedback_pending = false
		_feedback_until = Time.get_ticks_msec()+250
	elif not _feedback_pending and Time.get_ticks_msec() > _feedback_until:
		motion_feedback = "grabbed"

func _expect_motion(requested: Variant, at_limit := false, retain_feedback := false) -> void:
	_feedback_requested = requested
	_feedback_limit = at_limit
	_feedback_frame = Engine.get_physics_frames()
	_feedback_pending = true
	if not retain_feedback:motion_feedback = "limit" if at_limit else "grabbed"

func feedback(aimed: Dictionary) -> Dictionary:
	var descriptor := target if active() else aimed
	var owner := _context_owner(descriptor, true)
	if not active() and descriptor.get("blocked",false) and descriptor.get("fixed_stock",false):
		return {"state":"idle","inspectable":false}
	var state: String=motion_feedback if active() else "available" if descriptor.get("part") is Node3D else "blocked" if descriptor.get("blocked",false) else "idle"
	# Some free mechanisms accept a swept proposal in two phases. Their
	# authoritative result is available before physics publishes a transform.
	# Read that same result at presentation; do not scan or infer another hit.
	var constraint: Variant=descriptor.get("constraint_feedback")
	if active() and constraint is Callable and constraint.is_valid():
		var observed: Variant=constraint.call()
		if observed is String and observed in ["grabbed","blocked","limit"]:state=observed
	return {"state":state,"guide":guide(descriptor),
		"transform_axis":transform_axis if active() and player.inspecting() else -1,
		"transform_rotating":transform_rotating if active() and player.inspecting() else false,
		"inspectable":is_instance_valid(owner) and owner.has_method("inspection_view")}

## One click works an instant control. Nothing is latched and nothing follows
## the mouse; the owner alone decides whether the press is allowed.
func _press(candidate: Dictionary) -> void:
	var press: Variant=candidate.get("press")
	if not press is Callable or not press.is_valid() or not bool(press.call()):return
	pressed_part=candidate.part
	pressed_until=Time.get_ticks_msec()+220
	var source:=candidate.owner as Node3D
	if is_instance_valid(source):player.world_modified.emit(source.global_position,str(source.name))

## Screen pixels travelled per unit of constraint value at this contact. The
## hand and the reticle's arrow share this projection, so they cannot disagree.
func _screen_axis(descriptor: Dictionary,point: Vector3,camera: Camera3D) -> Vector2:
	var part: Node3D = descriptor.part
	var frame: Node3D = descriptor.frame
	var local_axis: Vector3 = descriptor.axis.call() if descriptor.axis is Callable else descriptor.axis
	var axis: Vector3 = (frame.global_basis * local_axis).normalized()
	var tangent: Vector3 = axis
	if descriptor.kind == "hinge":
		tangent = axis.cross(point-part.global_position)
		# A click on the centre of a small knob still has a useful lever arm.
		if tangent.length() < float(descriptor.get("minimum_lever",.025)):
			tangent = axis.cross(camera.global_basis.x)*.06
			if tangent.length() < .01: tangent = axis.cross(camera.global_basis.y)*.06
	var screen_axis: Vector2=(camera.unproject_position(point+tangent*.01)-camera.unproject_position(point))/.01
	# A closed leaf viewed face-on initially moves into/out of the screen.
	if screen_axis.length()<24.0 and absf(tangent.dot(camera.global_basis.z))>tangent.length()*.5:
		screen_axis=Vector2(0,tangent.dot(camera.global_basis.z)*180.0)
	return screen_axis

## How the aimed or held part is worked, for the reticle and the keyline only.
## Reads the owner's descriptor; it never writes, scans or decides anything.
func guide(descriptor: Dictionary) -> Dictionary:
	var part: Variant=descriptor.get("part")
	if not part is Node3D or not is_instance_valid(part) or not is_instance_valid(descriptor.get("frame")):return {}
	var kind:=str(descriptor.get("kind",""))
	var result:={"archetype":"tap" if descriptor.get("control")=="tap" else "take" if kind=="free" else "dial" if descriptor.get("control")=="dial" else "slide",
		"pressed":part==pressed_part and Time.get_ticks_msec()<pressed_until,
		"part":part,"label":str(descriptor.get("label","")),"ends":descriptor.get("ends",[]),
		"tint":descriptor.get("tint",Color(0,0,0,0))}
	var camera: Camera3D=descriptor.get("view_camera",player.camera)
	if not is_instance_valid(camera) or not part.is_inside_tree():return result
	var held:=active() and is_same(descriptor,target)
	var point: Vector3=part.to_global(contact) if held else descriptor.get("hit_position",part.global_position)
	if not camera.is_position_behind(point):result["anchor"]=camera.unproject_position(point)
	if kind=="free":return result
	var read: Variant=descriptor.get("read")
	if read is Callable and read.is_valid():
		var value: Variant=read.call()
		var span:=float(descriptor.get("maximum",0.))-float(descriptor.get("minimum",0.))
		if typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(span) and span>0.:
			result["fraction"]=clampf((float(value)-float(descriptor.minimum))/span,0.,1.)
	var direction: Vector2=_gesture_axis if held else descriptor.get("gesture_screen_axis",Vector2.ZERO)
	if (float(descriptor.get("gesture_travel_px",0.))<=0. or direction.is_zero_approx()) and result.has("anchor") and descriptor.has("axis"):
		direction=_screen_axis(descriptor,point,camera)
	if direction.is_finite() and not direction.is_zero_approx():result["direction"]=direction.normalized()
	return result

func _continue_grab() -> bool:
	# An owner's representation can change while the same primary-click hand
	# remains latched (for example, extracting a hose then carrying its tip).
	# Accept only a descriptor from that same owner; do not acquire or release
	# it again, scan a new target, or duplicate the mechanism's state.
	var continuation: Variant=target.get("continue_grab")
	if continuation is Callable and continuation.is_valid():
		var candidate: Variant=continuation.call()
		if candidate is Dictionary and not candidate.is_empty():
			if candidate.get("owner")!=target.owner or candidate.get("kind")!="free" or not is_instance_valid(candidate.get("part")) or not is_instance_valid(candidate.get("frame")):
				release();return false
			var point: Vector3=target.part.to_global(contact)
			_unbind_carrier_collision();target=candidate
			contact=target.part.to_local(point);_motion_origin=target.read.call()
			transform_axis=-1;transform_rotating=false;_gesture_axis=Vector2.ZERO
			_feedback_pending=false;_feedback_until=0;motion_feedback="grabbed";_held_depth=0.
			if target.has("bind_holder"):target.bind_holder.call(player)
			_bind_carrier_collision()
			return true
	return false

func validate() -> void:
	if not active(): return
	if not is_instance_valid(target.get("owner")) or not is_instance_valid(target.get("part")) or not is_instance_valid(target.get("frame")):
		release()
		return
	if target.has("owns") and not target.owns.call():
		target={};changed=false
		return
	_observe_motion()
	_continue_grab()
	if not active():return
	var view: Camera3D=target.get("view_camera",player.camera)
	var valid: Variant=target.get("interaction_valid")
	if not is_instance_valid(view) or (valid is Callable and (not valid.is_valid() or not valid.call())):
		release();return
	var reach: Vector3=target.reach_point.call() if target.has("reach_point") else target.part.to_global(contact)
	if player.call_locked or player.mouse_released \
			or (not player.touch_input and not player.inspecting() and not player.pointer_captured()) \
			or not target.part.is_inside_tree() \
			or view.global_position.distance_to(reach) > 2.4:
		release()
		return
	# A held pickup may be occluded when its swept hand pose meets a wall.
	# Keep possession and let the owner's physical constraint stop it. Reach,
	# cancellation and ownership checks above still apply.
	if holding_pickup() or target.get("unobstructed_hold",false): return
	var query := PhysicsRayQueryParameters3D.create(player.camera.global_position,target.part.to_global(contact))
	query.collide_with_areas = true
	query.exclude = [player.get_rid()]
	# A foreground companion can cross an already-latched hand. Ignore its
	# pick layer here so both the housing and moving controls yield. The
	# acquisition ray and all physical world obstructions keep their masks.
	query.collision_mask &= ~FRAMED_COMPANION_LAYER
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider != target.owner and not target.owner.is_ancestor_of(hit.collider) and not _same_assembly(hit): release()

func move(relative: Vector2) -> void:
	validate()
	if not active() or not relative.is_finite(): return
	if target.kind=="free" and player.inspecting() and transform_rotating:
		_rotate_step(relative);return
	if holding_pickup():
		player.apply_look(relative)
		return
	var camera: Camera3D = target.get("view_camera",player.camera)
	var part: Node3D = target.part
	var frame: Node3D = target.frame
	if target.kind == "free":
		var point: Vector3=part.to_global(contact)
		if camera.is_position_behind(point): release();return
		var displacement: Vector3=_translation_step(relative,point)
		displacement=displacement.limit_length(.08)
		var before: Vector3=target.read.call()
		var started := Time.get_ticks_usec() if profiling else 0
		target.write.call(before+frame.global_basis.inverse()*displacement)
		_record_cost("free_motion",str(target.owner.name),started)
		_expect_motion(before+frame.global_basis.inverse()*displacement)
		if not before.is_equal_approx(target.read.call()): changed=true
		return
	var point: Vector3 = part.to_global(contact)
	var gesture_pixels: float=float(target.get("gesture_travel_px",0.))
	var screen_axis := _gesture_axis
	# Explicit fixed gestures already have a screen direction. A wide door can
	# pass the camera during its swing without ending the latched hand. Keep
	# reach, ownership and focus checks in validate(); project only when needed.
	if gesture_pixels<=0. or screen_axis.is_zero_approx():
		if camera.is_position_behind(point):
			release()
			return
		screen_axis=_screen_axis(target,point,camera)
	if screen_axis.length_squared() < .01: return
	var step := relative.dot(screen_axis)/screen_axis.length_squared()
	var gesture_range: float=float(target.maximum)-float(target.minimum)
	if gesture_pixels>0.:
		if not is_finite(gesture_pixels) or gesture_pixels<1. or not is_finite(gesture_range) or gesture_range<=0.:return
		# A long or bent rail can share one bounded gesture. Keep its initial
		# screen direction so crossing a rail corner does not reverse the hand.
		if _gesture_axis.is_zero_approx():_gesture_axis=screen_axis.normalized()
		step=relative.dot(_gesture_axis)*gesture_range/gesture_pixels
	var motion_scale: float=float(target.get("motion_scale",1.0))
	if not is_finite(motion_scale) or motion_scale<=0.:return
	step*=motion_scale
	var limit := .24 if target.kind == "hinge" else .08
	if gesture_pixels>0.:limit=gesture_range*.24
	step = clampf(step,-limit,limit)
	var before: float = target.read.call()
	var value := clampf(before+step,float(target.minimum),float(target.maximum))
	if is_zero_approx(step): return
	_expect_motion(value, not is_equal_approx(value,before+step))
	if is_equal_approx(value,before): return
	var started := Time.get_ticks_usec() if profiling else 0
	var moving_target := target
	var owner_name := str(moving_target.owner.name)
	moving_target.write.call(value)
	_record_cost("constrained_motion",owner_name,started)
	# A scalar setter may synchronously open dialogue and release this hand.
	# A replacement grab also owns its own origin/change state, even if its
	# descriptor has equal contents. Do not read or continue either one here.
	if not active() or not is_same(target,moving_target): return
	if not is_equal_approx(float(target.read.call()),before): changed = true
	if _continue_grab():follow_holder()

func move_depth(distance: float) -> bool:
	validate()
	if not active() or target.kind!="free" or not is_finite(distance): return false
	if player.inspecting() and transform_rotating:
		_rotate_step(Vector2.ZERO,distance*4.);return true
	if holding_pickup():
		_held_depth=clampf(_held_depth+clampf(distance,-.08,.08),-.12,.35)
		return true
	var point: Vector3=target.part.to_global(contact)
	var axis: Vector3=(point-player.camera.global_position).normalized()
	if transform_axis>=0:
		axis=Vector3.ZERO;axis[transform_axis]=1.;axis=(target.frame.global_basis*axis).normalized()
	var before: Vector3=target.read.call()
	target.write.call(before+target.frame.global_basis.inverse()*axis*clampf(distance,-.08,.08))
	_expect_motion(before+target.frame.global_basis.inverse()*axis*clampf(distance,-.08,.08))
	if not before.is_equal_approx(target.read.call()): changed=true
	return true
