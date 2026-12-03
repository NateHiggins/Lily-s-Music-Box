extends RefCounted
## OY10 physical business. The resident route owns travel and the seat lease.
const RESIDENT := "mae_kessler"
const CHAIR := "6C_din_dc1"
const TABLE := "6C_din_t"
const PHASE := "ordinary:OY10"
const ALIGNMENT := Vector3(-2.22, 16.0, 8.915)
const STOCK := "res://assets/props/appraisal_gloves.glb"
const Sets := preload("res://scripts/generated/material_sets.gd")
const Momentum := preload("res://scripts/characters/momentum.gd")
const SeatPose := preload("res://scripts/characters/sewing_seat_pose.gd")
const LimbSolver := preload("res://scripts/characters/mina_caption_pose.gd")
const Grip := preload("res://scripts/characters/price_prop_grip.gd")
const PICK := Vector3(-.27,.742,-.378)
const STACK := Vector3(-.20,.742,-.40)
const SET := Vector3(-.205,.751,-.398)
const SIT_TIME := 1.8
const GLOVE_TIME := 1.45

var route: Node3D
var actor: AnimatedResident
var chair: Node3D
var table: Node3D
var owner: Node3D
var rig: Skeleton3D
var pipeline: Node
var chair_pose: Transform3D
var table_pose: Transform3D
var alignment: Vector3
var destination: String
var home: Transform3D
var seated: Transform3D
var heading: float
var phase := ""
var playing := false
var progress := 0.0
var glove_time := 0.0
var glove_started := false
var releasing := false
var finishing_glove := false
var before: Array[Transform3D] = []
var after: Array[Transform3D] = []
var legs: Array[Dictionary] = []
var chair_rids: Array[RID] = []
var envelope := CapsuleShape3D.new()
var arm: RefCounted
var solver := LimbSolver.new()
var stock: Node3D
var glove: MeshInstance3D
var original_face := true


func begin(resident_route: Node3D) -> bool:
	route = resident_route
	actor = route.actor as AnimatedResident
	if not is_instance_valid(actor) or not is_instance_valid(actor.cast_body) or not is_instance_valid(actor.attention):
		return false
	rig = actor.cast_body.skeleton
	pipeline = actor.attention.pipeline
	if not is_instance_valid(rig) or not is_instance_valid(pipeline) or pipeline.yard_kneel != null \
			or pipeline.sewing_seat != null or pipeline.seated_feet != null or pipeline.work_hands != null:
		return false
	if not actor._animation_player.has_animation("clip_06"):
		return false
	chair = route.world.adapter.resolve(CHAIR) as Node3D
	table = route.world.adapter.resolve(TABLE) as Node3D
	owner = route.world.seat_gestures
	if not is_instance_valid(chair) or not is_instance_valid(table) or not is_instance_valid(owner) \
			or not owner.seats.has(CHAIR) or owner.seats[CHAIR].area.get_parent() != chair:
		return false
	if not owner.can_reserve(CHAIR,RESIDENT,actor):
		return false
	alignment = route.world.adapter.root.to_global(ALIGNMENT)
	home = actor.global_transform
	if home.origin.distance_to(alignment) > .46:
		return false
	var facing := (table.global_position-chair.global_position).slide(Vector3.UP).normalized()
	heading = atan2(facing.x,facing.z)
	var at := chair.global_position+facing*.105
	chair_pose = chair.global_transform
	table_pose = table.global_transform
	var space := actor.get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, facing.cross(Vector3.UP)*.095, -facing.cross(Vector3.UP)*.095]:
		var probe := at+offset
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe+Vector3.UP*.59,probe+Vector3.UP*.38,1))
		if hit.is_empty() or (hit.collider != chair and not chair.is_ancestor_of(hit.collider)) or (hit.normal as Vector3).y < .8:
			return false
		if offset == Vector3.ZERO:
			at.y = float(hit.position.y)-CastBodies.seated_support(RESIDENT,"clip_06",.488)
	seated = Transform3D(Basis(Vector3.UP,heading),at)
	envelope.radius = .28
	envelope.height = 1.4
	if chair is CollisionObject3D: chair_rids.append((chair as CollisionObject3D).get_rid())
	for child: Node in chair.find_children("*","CollisionObject3D",true,false):
		chair_rids.append((child as CollisionObject3D).get_rid())
	if chair_rids.is_empty() or not _clear(home.origin,alignment,false) or not _clear(alignment,seated.origin,true):
		return false
	if not owner.reserve(CHAIR,RESIDENT,actor):
		return false
	destination = route.destination
	original_face = actor.face_interacting_player
	actor.face_interacting_player = false
	phase = "align"
	return true


func tick(delta: float, active: bool, cue: bool) -> bool:
	if not _live():
		close()
		return false
	if not active:
		releasing = true
	var dt := minf(delta,.05)
	finishing_glove = releasing and phase == "seated" and glove_time >= .55 and glove_time < 1.19
	if finishing_glove:
		glove_time = minf(1.19,glove_time+dt)
		_place_glove()
		return true
	if phase == "align":
		if releasing:
			phase = "return"
		elif _step(alignment,dt):
			actor._set_walking(false)
			if Momentum.turn_body(actor,heading,dt,.2,deg_to_rad(120.0)):
				if _bind():
					phase = "sit"
				else:
					releasing = true
					phase = "return"
	elif phase == "sit" or phase == "seated":
		if releasing or phase == "sit":
			var next := move_toward(progress,0.0 if releasing else 1.0,dt/SIT_TIME)
			var point := alignment.lerp(seated.origin,smoothstep(0.,1.,next))
			if _clear(actor.global_position,point,true):
				progress = next
				actor.global_position = point
				if is_zero_approx(progress) and releasing:
					_release_pose()
					phase = "return"
				elif is_equal_approx(progress,1.0):
					phase = "seated"
		elif cue or glove_started:
			glove_started = true
			glove_time = minf(GLOVE_TIME,glove_time+dt)
			_place_glove()
	if phase == "return" and _step(home.origin,dt):
		close()
		return false
	return true


func _step(point: Vector3, dt: float) -> bool:
	var displacement := point-actor.global_position
	if displacement.length() <= .003:
		actor._set_walking(false)
		return true
	var next := actor.global_position.move_toward(point,route.route_speed*dt*.7)
	if not _clear(actor.global_position,next,false):
		actor._set_walking(false)
		return false
	Momentum.turn_body(actor,atan2(displacement.x,displacement.z),dt,.18,deg_to_rad(135.0))
	actor.global_position = next
	actor.set_route_motion(true,0.,route.route_speed*.7)
	return false


func _clear(from: Vector3, to: Vector3, transfer: bool) -> bool:
	if not route._route_step_allowed(to) or not route._characters_clear(to):
		return false
	var space := actor.get_world_3d().direct_space_state
	var args := PhysicsShapeQueryParameters3D.new()
	args.shape = envelope
	args.collision_mask = 1
	if transfer: args.exclude = chair_rids
	args.transform.origin = from+Vector3.UP*.95
	args.motion = to-from
	var sweep := space.cast_motion(args)
	if sweep.size() != 2 or sweep[0] < 1.:
		return false
	args.motion = Vector3.ZERO
	args.transform.origin = to+Vector3.UP*.95
	if not space.intersect_shape(args,1).is_empty():
		return false
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to+Vector3.UP*.23,to-Vector3.UP*.15,1,args.exclude))
	return not floor_hit.is_empty() and (floor_hit.normal as Vector3).y > .9 and absf(float(floor_hit.position.y)-to.y) <= .035


func _bind() -> bool:
	for bone in rig.get_bone_count():
		before.append(rig.get_bone_pose(bone))
	after = SeatPose.new()._sample(rig,actor._animation_player.get_animation("clip_06"),0.)
	var globals: Array[Transform3D] = []
	for bone in after.size():
		var parent := rig.get_bone_parent(bone)
		globals.append(after[bone] if parent < 0 else globals[parent]*after[bone])
	var seated_rig := seated * actor.global_transform.affine_inverse() * rig.global_transform
	for side: String in ["Left","Right"]:
		var foot := rig.find_bone(side+"Foot")
		var toe := rig.find_bone(side+"ToeBase")
		if foot < 0 or toe < 0: return false
		var level := rig.get_bone_global_rest(foot).basis
		var sole := _sole_offset(foot,toe,level,seated_rig.basis)
		if is_inf(sole): return false
		var start := rig.to_global(rig.get_bone_global_pose(foot).origin)
		var end := seated_rig*globals[foot].origin
		legs.append({"side":side,"level":level,"toe":toe,"sole":sole,"start":start,"end":end})
	arm = Grip.new()
	if not arm.add_arm(rig,"Right",false) or not _mount_stock():
		return false
	# Reuse the existing seated base-pose and hand-contact slots so staff
	# profile fingerprints keep their original shared skeleton compositor.
	pipeline.sewing_seat = self
	pipeline.work_hands = self
	return true


func _sole_offset(foot: int, toe: int, level: Basis, world_basis: Basis) -> float:
	var lowest := INF
	var part := str(actor.cast_body.wardrobe.worn.get("feet",""))
	for draw: MeshInstance3D in actor.cast_body.wardrobe._meshes.get(part,[]):
		if draw.skin == null: continue
		var mesh := draw.bake_mesh_from_current_blend_shape_mix() if draw.mesh.get_blend_shape_count() > 0 else draw.mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or binds.is_empty(): continue
			var stride := int(binds.size()/vertices.size())
			for vertex in vertices.size():
				var local := Vector3.ZERO
				var total := 0.0
				for slot in stride:
					var sample := vertex*stride+slot
					if weights[sample] <= 0.: continue
					var bind := binds[sample]
					var label := draw.skin.get_bind_name(bind)
					var bone := draw.skin.get_bind_bone(bind) if label.is_empty() else rig.find_bone(label)
					if bone not in [foot,toe]: continue
					var point := draw.skin.get_bind_pose(bind)*vertices[vertex]
					if bone == toe: point = rig.get_bone_rest(toe)*point
					local += point*weights[sample]
					total += weights[sample]
				if total > .999:
					lowest = minf(lowest,(world_basis*level*local).y)
	return lowest


func apply_base(body: Skeleton3D, _delta: float) -> void:
	if not _live() or before.is_empty(): return
	var weight := smoothstep(.4,1.,progress)
	for bone in before.size():
		body.set_bone_pose(bone,before[bone].interpolate_with(after[bone],weight))
	var hips := body.find_bone("Hips")
	if hips >= 0:
		var flex := body.get_bone_global_pose(hips)
		flex.origin -= body.global_basis.inverse()*Vector3.UP*(.064*(1.-smoothstep(.03,.27,progress)))
		body.set_bone_global_pose(hips,flex)
	var spine := body.find_bone("Spine")
	if spine >= 0:
		var shoulder := body.get_bone_global_pose(spine)
		var side := body.global_basis.inverse()*actor.global_basis.z.cross(Vector3.UP)
		shoulder.basis = Basis(side.normalized(),deg_to_rad(-38.)*smoothstep(.7,1.,progress))*shoulder.basis
		body.set_bone_global_pose(spine,shoulder)
	for leg: Dictionary in legs:
		var side: String = leg.side
		var phase_time := clampf((progress-(.08 if side == "Right" else 0.))/.92,0.,1.)
		var target: Vector3 = (leg.start as Vector3).lerp(leg.end,smoothstep(0.,1.,phase_time))
		target.y = alignment.y-float(leg.sole)+.002+.07*sin(PI*phase_time)
		var knee := body.find_bone(side+"Leg")
		solver._limb(body,side+"UpLeg",side+"Leg",side+"Foot",target,
			body.to_global(body.get_bone_global_pose(knee).origin),leg.level,side)
		var toe: int = leg.toe
		body.set_bone_pose(toe,body.get_bone_rest(toe))


func posture_turn(_body: Skeleton3D) -> Quaternion:
	return Quaternion.IDENTITY


func apply(body: Skeleton3D, write: Callable) -> void:
	if progress < 1. or not glove_started or (releasing and not finishing_glove) or not _live() or not is_instance_valid(glove):
		return
	var joined := arm.arms[0] as Dictionary
	var t := glove_time
	var hover := .038*(1.-smoothstep(.13,.55,t))+.052*smoothstep(1.19,GLOVE_TIME,t)
	var ahead := actor.global_basis.z
	var center := _glove_center()
	joined.target = Transform3D(Basis(Vector3.UP.cross(ahead),Vector3.UP,ahead),table.to_global(center+Vector3.UP*(.024+hover)))
	joined.curl = .12+.24*smoothstep(.25,.55,t)*(1.-smoothstep(1.13,1.26,t))
	joined.weight = smoothstep(0.,.16,t)*(1.-smoothstep(1.25,GLOVE_TIME,t))
	arm.apply(body,write)


func _glove_center() -> Vector3:
	return PICK.lerp(SET,smoothstep(.67,1.13,glove_time))+Vector3.UP*(.044*smoothstep(.55,.81,glove_time)*(1.-smoothstep(.94,1.19,glove_time)))


func _place_glove() -> void:
	_place(glove,_glove_center(),lerpf(.12,-.57,smoothstep(.67,1.13,glove_time)))


func _mount_stock() -> bool:
	stock = table.get_node_or_null("MaeAppraisalGloves") as Node3D
	if stock == null:
		var source := load(STOCK) as PackedScene
		if source == null: return false
		stock = source.instantiate() as Node3D
		stock.name = "MaeAppraisalGloves"
		table.add_child(stock)
	var resting := stock.find_child("GloveLeft",true,false) as MeshInstance3D
	glove = stock.find_child("GloveRight",true,false) as MeshInstance3D
	if resting == null or glove == null:
		return false
	var finish := MatLib.get_mat("book_brown").duplicate() as StandardMaterial3D
	finish.uv1_triplanar = false
	finish.uv1_scale = Vector3.ONE/float(Sets.SETS["book_brown"][3])
	for draw in [resting,glove]:
		draw.set_surface_override_material(0,finish)
	_place(resting,STACK,-.28)
	_place_glove()
	return true


func frame_player(player: PlayerController, delta: float) -> void:
	if not _live() or releasing or not is_instance_valid(player.camera):
		return
	var eye := actor.global_position + Vector3.UP*lerpf(1.47,1.08,progress)
	var point := eye
	if glove_started and is_instance_valid(glove):
		point = eye.lerp(table.to_global(_glove_center()),.40)
	var camera := player.camera
	var direction := point-camera.global_position
	if direction.length_squared() < .01:
		return
	var carried := -camera.global_basis.z*direction.length()
	var aim := camera.global_position+carried.lerp(direction,1.-exp(-6.*delta))
	player.face_world_point(aim)


func _place(piece: MeshInstance3D, local: Vector3, turn: float) -> void:
	var box := piece.get_aabb()
	var center := box.get_center()
	var basis := Basis(Vector3.UP,turn)
	piece.global_transform = table.global_transform*Transform3D(basis,local-basis*Vector3(center.x,box.position.y,center.z))


func _live() -> bool:
	if not is_instance_valid(route) or not is_instance_valid(actor) or route.actor != actor \
			or not is_instance_valid(chair) or not is_instance_valid(table) or not is_instance_valid(owner):
		return false
	var claim: Variant = owner.taken.get(CHAIR)
	return claim is Dictionary and claim.get("owner") is WeakRef and claim.owner.get_ref() == actor \
			and chair.global_transform.is_equal_approx(chair_pose) and table.global_transform.is_equal_approx(table_pose)


func close() -> void:
	_release_pose()
	if is_instance_valid(actor):
		actor.face_interacting_player = original_face
		actor._set_walking(false)
		if is_instance_valid(owner): owner.release(CHAIR,RESIDENT,actor)
	if is_instance_valid(glove) and is_instance_valid(table):
		if glove_time >= .55:
			_place(glove,SET,-.57)
		else:
			_place(glove,PICK,.12)
	phase = ""


func _release_pose() -> void:
	if not is_instance_valid(pipeline): return
	if pipeline.sewing_seat == self: pipeline.sewing_seat = null
	if pipeline.work_hands == self: pipeline.work_hands = null
