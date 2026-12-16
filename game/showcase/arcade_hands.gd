extends Node3D
## Mechanical input echoes. Only the game owns score, timing and input.
## The detents, caps and fingertip targets share one cabinet-local transform.
var counter
var works
var left := Vector2.ZERO
var pulse := Vector2.ZERO
var caps: Array[Node3D] = []
var points := [Vector3.ZERO, Vector3.ZERO]
var pressure := Vector2.ZERO
var grip := 0.
var key_x := [-.192, .192]

func install(c, stock) -> void:
	counter = c
	works = stock
	process_priority = 8
	for i in 2:
		var mount := Node3D.new()
		add_child(mount)
		caps.append(mount)
		works._tile("foot%d"%i,mount,Vector3(0,0,-42),Vector3(106,104,80),"ink")
		works._tile("rim%d"%i,mount,Vector3(0,0,-4),Vector3(101,99,9),"gold")
		var cap: Node3D = works._part("keycap%d"%i,"Cap",mount,Vector3.ZERO)
		cap.scale = Vector3(.86,.86,1.)
		for mesh in cap.get_children():
			if mesh.material_override == works.finishes.jade:
				mesh.material_override = works.finishes["jade" if i==0 else "red"]
	reset()

func reset() -> void:
	left = Vector2.ZERO
	pulse = Vector2.ZERO
	pressure = Vector2.ZERO
	key_x = [-.192,.192]
	grip = 0.
	hide()
	set_process(false)

func engage() -> void:
	reset()
	show()
	set_process(true)
	_process(0.)

func steer(v: Vector2) -> void:
	if v != Vector2.ZERO:
		left = v.normalized()
		pulse.x = .17

func tap() -> void:
	pulse.y = .18

func _process(dt: float) -> void:
	var mode: int = counter.mode
	var machine = counter.machines[mode-counter.MOTH] if mode>=counter.MOTH else null
	var box: Node3D = machine.box if machine else counter.signal_boxes[mode]
	var photo: bool = mode==counter.PHOTO
	var camera: Camera3D = counter.player.camera
	global_transform = camera.global_transform if photo else box.global_transform
	var aim := left * smoothstep(0.,.12,pulse.x)
	var drive := Vector2(smoothstep(0.,.12,pulse.x),smoothstep(0.,.14,pulse.y))
	if machine and mode==counter.MOTH and machine.choice<2:
		aim = machine.tilt / 22.
		drive.x = aim.length()
	var desk: bool = machine and machine.deck != null
	if desk:
		drive = Vector2(machine.lift[0], machine.lift[1])
		var goal := 1. if machine.waiting and machine.phase!=machine.BELL and not machine.held[1] else 0.
		# Both staplers move on the table, but the other player's button
		# must not animate this player's fingers. Only the right seat pulls.
		if machine.club_role >= 0:
			if machine.club_role != 1:
				drive.x = 0.
			if machine.club_role != 2:
				drive.y = 0.
				goal = 0.
		grip = goal if dt==0. or machine.held[1] else move_toward(grip,goal,dt*7.)
	pressure = pressure.lerp(drive,1.-exp(-dt*38.))
	for i in 2:
		var side := 2.*i-1.
		var mount := caps[i]
		var cap: Node3D = works.pieces["keycap%d"%i]
		mount.visible = mode != counter.HUSH
		if mode==counter.HUSH:
			if counter.organ_key>=0 and (counter.organ_key<6)==(i==0):
				key_x[i] = (counter.organ_key-6)*.048
			var valve: Node3D = works.pieces.get("pipe%d"%(6+roundi(key_x[i]/.048)))
			points[i] = valve.global_position + global_basis*Vector3(0,.030,.007) if valve else to_global(Vector3(key_x[i],1.048,.28))
			continue
		var height := .64 if mode==counter.RECORDS else (1.045 if mode==counter.WYRM else 1.083)
		mount.position = Vector3(side*(.342 if mode==counter.RECORDS else .379),height,.352)
		mount.visible = mount.visible and not (photo and counter.printing)
		if photo:
			var viewport := camera.get_viewport().get_visible_rect().size
			mount.position = to_local(camera.project_position(viewport*Vector2(.5+side*.33,.78),.55))
			mount.rotation.x = 0.
		elif desk:
			mount.position = Vector3(side*.37,.949,.484)
			mount.rotation.x = -.75
		else:
			mount.rotation.x = 0.
		cap.position = Vector3(0,0,.023-.017*pressure[i])
		if i==0 and not desk:
			cap.position += Vector3(aim.x,-aim.y,0)*.022
		for mesh in cap.get_children():
			if mesh.material_override in [works.finishes.lamp, works.finishes.mint, works.finishes.rose]:
				mesh.material_override = works.finishes.lamp if pressure[i]<.25 else (works.finishes.mint if i==0 else works.finishes.rose)
		# The sloping pinball deck meets the pad farther back from the tip.
		var pad := .016
		if desk: pad += .005+.0025*pressure[i]
		points[i] = cap.to_global(Vector3(0,0,pad))
		if i==1 and grip>0.:
			var t := smoothstep(0.,1.,grip)
			points[i] = points[i].lerp(machine.plunger_knob,t) + global_basis.z*.08*sin(t*PI)
	pulse.x = maxf(0., pulse.x-dt)
	pulse.y = maxf(0., pulse.y-dt)
