extends Node3D
var local
var failures = 0

func check(ok,label):
	if not ok:
		failures += 1
		push_error(label)

func gate_checks():
	# Capsule sweeps on both sides of every rotating bar and at the end walls.
	var probe = CharacterBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = PlayerController.BODY_RADIUS
	shape.shape.height = PlayerController.STANDING_HEIGHT
	shape.position.y = PlayerController.STANDING_HEIGHT*.5
	probe.add_child(shape)
	local.station.add_child(probe)
	await get_tree().physics_frame
	for t in [0.,10.,15.,21.]:
		local.age = t
		local.service(0.)
		for x in [-13.,-9.,-5.,-1.,-.4,0.,.4,1.,5.,9.,13.]:
			for y in [.06,1.15]:
				var start = local.station.global_transform*Transform3D(Basis.IDENTITY,Vector3(x,y,2.))
				check(probe.test_move(start,Vector3.FORWARD*4.),"Unsecured platform "+str(x))
				check(not probe.test_move(start,Vector3.FORWARD*.63),"Blocked public aisle "+str(x))
		for pair in local.doors:
			var gap = absf(pair[0].position.x-pair[1])
			check(gap>.89 if t in [10.,15.] else gap<.01,"Door phase "+str(t))
	probe.queue_free()

func _ready():
	local = preload("res://showcase/ink_local.gd").new()
	add_child(local)
	local.add_child(local.entrance)
	local.kiosk()
	local.build()
	await gate_checks()
	var dummy = Node3D.new()
	local.station.add_child(dummy)
	dummy.position = Vector3(0.,0.,1.12)
	var hint = Label.new()
	dummy.add_child(hint)
	local.road = {"player":dummy,"phase":0,"hint":hint}
	local.inside = true
	dummy.position.z = 4.
	local.refresh_prompt(dummy.position)
	check(not hint.visible,"Empty strip over gallery")
	dummy.position.z = 1.12
	local.refresh_prompt(dummy.position)
	check(hint.visible and "Check travel pass" in hint.text,"Reader instruction lost")
	var key = InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	var mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	check(local.check_pass(key),"Pass reader ignored use")
	local.service(.25)
	check(local.flag.visible and local.inside and dummy.position.z>1.,"Unauthorized travel")
	Input.mouse_mode = mode
	local.inside = false
	local.road = null
	local.refused = 0.
	for source in ["res://showcase/street.gd","res://showcase/ink_city.gd","res://showcase/gloves.gd","res://showcase/errands.gd","res://showcase/visit_log.gd"]:
		var script = load(source)
		check(script!=null and script.can_instantiate(),source)
	var cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.fov = 72.
	for view in [
		["entry",Vector3(2,1.62,5),Vector3(0,1.56,0),0.],
		["stair",Vector3(0,5.84,14.3),Vector3(0,1.55,1),3.],
		["reader",Vector3(0,1.41,.91),Vector3(0,1.41,-3.),9.2],
		["refused",Vector3(0,1.41,.91),Vector3(0,1.41,-3.),9.4],
		["platform",Vector3(0,1.41,4.33),Vector3(0,1.67,-3),9.],
		["local",Vector3(6.3,1.41,1.28),Vector3(5.2,1.57,-4.68),10.],
		["mail",Vector3(6.3,1.41,1.28),Vector3(5.2,1.57,-4.68),38.],
		["back",Vector3(3,1.65,1.6),Vector3(0,2.,5.),11.]]:
		var origin = local.station.position if view[3]>0. else Vector3.ZERO
		cam.position = origin+view[1]
		cam.look_at(origin+view[2])
		local.refused = 1.3 if view[0]=="refused" else 0.
		local.age = view[3]
		local.service(0.)
		for i in 5:await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SHOT_DIR")+"/"+view[0]+".jpg")==OK,"No capture")
	print("INK LOCAL CHECK ",failures," failures")
	get_tree().quit(1 if failures else 0)
