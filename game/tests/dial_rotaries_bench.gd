extends Node3D
## Production player and hand on an isolated bench with the five remaining
## small rotaries: the kitchen service stops, a radiator supply wheel, the
## range gas cocks, a wall gas cock and the roof tank stop. Each is aimed at,
## taken with a primary click and turned by actual relative mouse motion from
## at least two sides (the roof tank stop, which backs onto the bulkhead, from
## the stance its own hand test uses). Proves the shared dial gesture (owner ruling 2026-11-27:
## right is on, left is off) against each owner's own opening, that vertical
## travel turns nothing, that the reticle names the control, and that the next
## click lets go without snapping. Not occupied-world qualification or
## artistic acceptance.
const KitchenSink := preload("res://scripts/building/orison_v2_kitchen_sink.gd")
const SinkMount := preload("res://scripts/building/orison_v2_sink.gd")
const KitchenPlumbing := preload("res://scripts/building/orison_v2_kitchen_plumbing.gd")

var player: PlayerController
var checks := 0
var failures: Array[String] = []
var directory := ""

func check(ok: bool,label: String) -> bool:
	checks+=1
	print("DIAL ROTARY ","PASS " if ok else "FAIL ",label)
	if not ok:failures.append(label)
	return ok

func settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame

func click() -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true
	player._unhandled_input(event)
	await settle()

## Actual relative mouse motion, in small steps like a hand.
func drag(pixels: Vector2) -> void:
	var steps:=maxi(1,ceili(pixels.length()/12.))
	for step in steps:
		var motion:=InputEventMouseMotion.new()
		motion.relative=pixels/float(steps)
		motion.screen_relative = motion.relative
		player._unhandled_input(motion)
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame

func stand(at: Vector3,aim: Vector3) -> void:
	player.position=at
	player.velocity=Vector3.ZERO
	player.face_world_point(aim)
	await settle()
	player.face_world_point(aim)
	await settle()

func shot(label: String) -> void:
	if directory.is_empty():return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(label+".png"))

## Stands around the part, nearest first, from which the hand finds it.
func stands_for(part: Node3D,distance: float,floor_y:=0.) -> Array[Vector3]:
	var found: Array[Vector3]=[]
	var aim:=part.global_position
	for step in 16:
		var heading:=TAU*float(step)/16.
		var at:=Vector3(aim.x+sin(heading)*distance,floor_y,aim.z+cos(heading)*distance)
		await stand(at,aim)
		if player._grab.find_target().get("part")==part:found.append(at)
	return found

## Two stands at least 60 degrees apart around the part, when they exist.
func two_sides(part: Node3D,found: Array[Vector3]) -> Array[Vector3]:
	if found.is_empty():return []
	var first: Vector3=found[0]
	var centre:=Vector2(part.global_position.x,part.global_position.z)
	var a:=Vector2(first.x,first.z)-centre
	for at: Vector3 in found:
		var b:=Vector2(at.x,at.z)-centre
		var pair: Array[Vector3]=[first,at]
		if absf(a.angle_to(b))>=deg_to_rad(60.):return pair
	var single: Array[Vector3]=[first]
	return single

## One whole visit: aim, read the mark, take hold, turn right and left, let go.
func exercise(control: Dictionary,at: Vector3,label: String,capture:="") -> void:
	var part: Node3D=control.part
	(control.shut as Callable).call()
	var aim: Vector3=(control.aim as Callable).call() if control.has("aim") else part.global_position
	await stand(at,aim)
	var opening: Callable=control.opening
	if not check(player._grab.find_target().get("part")==part,label+": aim selects the part itself"):return
	var guide: Dictionary=player._target_dot.guide
	check(guide.get("archetype")=="dial" and guide.get("label")==control.word and guide.get("ends")==control.ends,label+": hover is the dial mark naming %s %s, got %s %s %s"%[control.word,str(control.ends),str(guide.get("archetype")),str(guide.get("label")),str(guide.get("ends"))])
	check((guide.get("direction",Vector2.ZERO) as Vector2).is_equal_approx(Vector2.RIGHT),label+": hover arrow points right for open")
	check(is_zero_approx(float(opening.call())),label+": starts shut")
	await click()
	if not check(player._grab.active() and player._grab.target.part==part,label+": primary click takes the control"):return
	check(is_zero_approx(float(opening.call())),label+": taking hold moves nothing")
	await drag(Vector2(0,72));await drag(Vector2(0,-72))
	check(is_zero_approx(float(opening.call())),label+": vertical travel does not turn a dial")
	await drag(Vector2(120,0))
	check(absf(float(opening.call())-.5)<.01,label+": 120 px right is half open, got "+str(opening.call()))
	if capture!="":await shot(capture)
	await drag(Vector2(400,0))
	check(is_equal_approx(float(opening.call()),1.),label+": right stops at fully open")
	await drag(Vector2(-60,0))
	check(absf(float(opening.call())-.75)<.01,label+": left closes it by the same measure, got "+str(opening.call()))
	await drag(Vector2(-400,0))
	check(is_zero_approx(float(opening.call())),label+": left to the stop shuts it")
	await drag(Vector2(96,0))
	await click()
	check(not player._grab.active() and absf(float(opening.call())-.4)<.01,label+": next click lets go without snapping, got "+str(opening.call()))
	(control.shut as Callable).call()
	await settle()

func visit(control: Dictionary,distance: float) -> void:
	var title: String=control.name
	var found: Array[Vector3]=[]
	if control.has("stands"):
		for at: Vector3 in control.stands:
			await stand(at,(control.aim as Callable).call())
			var candidate: Dictionary=player._grab.find_target()
			if candidate.get("part")==control.part:found.append(at)
			else:
				var point: Vector3=(control.aim as Callable).call()
				var query:=PhysicsRayQueryParameters3D.create(player.camera.global_position,point,1,[player.get_rid()])
				query.collide_with_areas=true
				print("DIAL ROTARY DIAGNOSTIC ",title," stand=",at," camera=",player.camera.global_position," aim=",point," part=",(control.part as Node3D).global_position," candidate=",candidate.get("part")," hit=",get_world_3d().direct_space_state.intersect_ray(query))
	else:found=await stands_for(control.part,distance,float(control.get("floor",0.)))
	var sides: Array[Vector3]=two_sides(control.part,found)
	var wanted: int=int(control.get("sides",2))
	if not check(sides.size()>=wanted,title+": the hand reaches it from %d side(s) at least 60 degrees apart (found %d stands)"%[wanted,found.size()]):
		if sides.is_empty():return
	for index in sides.size():
		await exercise(control,sides[index],title+" from side "+str(index+1),(title.replace(" ","_")+"_"+str(index+1)) if not directory.is_empty() else "")

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	directory=OS.get_environment("SHOT_DIR")
	if not directory.is_empty():DirAccess.make_dir_recursive_absolute(directory)
	RealityState.persistence_enabled=false;RealityState.reset_campaign_for_tests()
	var floor_body:=StaticBody3D.new();add_child(floor_body)
	var collision:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(60,.2,20)
	collision.shape=box;collision.position.y=-.1;floor_body.add_child(collision)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.055,.067,.074)
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color(.72,.78,.85);environment.environment.ambient_light_energy=.7;add_child(environment)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38,-32,0);sun.light_energy=1.2;add_child(sun)

	# Kitchen service stops on an actual kitchen sink, beneath its basin.
	var kitchen:=KitchenSink.new();kitchen.prop_type="sink";kitchen.fixture="kitchen_sink";kitchen.unit="4B";kitchen.position=Vector3(-12,0,0);add_child(kitchen)
	check(SinkMount.new().mount(kitchen),"kitchen sink collision mounts")
	var plumbing:=KitchenPlumbing.new()
	var stops: Variant=null
	if check(plumbing.load_source(),"kitchen plumbing source binds"):
		for template: Dictionary in plumbing.source.templates:
			if bool(template.compact)==kitchen.compact_kitchen:stops=plumbing.install(kitchen,template);break
	check(stops!=null and stops.wheels.size()==2,"kitchen service stops install on the sink")

	var radiator:=RadiatorProp.new();radiator.use_native_v2=true;radiator.position=Vector3(-6,0,0);add_child(radiator)
	var stove:=StoveProp.new();stove.position=Vector3(0,0,0);add_child(stove)

	# A wall gas cock as the vestibule mounts one: a key on its pipe.
	var fitting:=OrisonV2GasFitting.new();fitting.position=Vector3(6,1.45,0);add_child(fitting)
	var flame:=OmniLight3D.new();flame.position=Vector3(0,.12,0);flame.light_energy=.6;fitting.add_child(flame)
	var key:=MeshInstance3D.new();var key_mesh:=BoxMesh.new();key_mesh.size=Vector3(.06,.012,.014);key.mesh=key_mesh;key.name="CockKey";fitting.add_child(key)
	fitting.configure(flame,key)

	var tank:=RoofTankBallcockProp.new();tank.name="ROOF_TANK_BALLCOCK";tank.position=Vector3(12,.75,0);add_child(tank)
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/orison_v2/service_instruments.json"))
	data.actors=data.actors.filter(func(a): return a.id=="ROOF_TANK_BALLCOCK")
	data.source_materials=[];data.work_lights=[];data.dumbwaiter_ropes=[]
	var file:=FileAccess.open("user://dial_rotary_tank.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data));file.close()
	var factory:=preload("res://scripts/building/orison_v2_native_service_instruments.gd").new()
	check(factory.mount(self,"user://dial_rotary_tank.json") and tank._hand_controls!=null,"native roof tank geometry binds")

	player=PlayerController.new();player.position=Vector3(0,0,-3);add_child(player)
	player.set_physics_process(false);player.set_lamp_enabled(false);player.camera.make_current()
	for frame in 8:await get_tree().process_frame
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await settle()

	var controls: Array[Dictionary]=[]
	if stops!=null:
		for index in 2:
			controls.append({"name":"kitchen "+("hot" if index==0 else "cold")+" stop","part":stops.wheels[index],
				"word":"HOT STOP" if index==0 else "COLD STOP","ends":["SHUT","OPEN"],"distance":.75,
				"opening":func(): return stops.openings[index],
				"shut":func(): stops.openings[index]=0.;stops.apply_pose()})
	controls.append({"name":"radiator supply","part":radiator._wheel,"word":"SUPPLY","ends":["SHUT","OPEN"],"distance":.8,
		"opening":func(): return radiator.supply_position,
		"shut":func(): radiator.set_supply_position(0.,0.)})
	for index in [0,stove._knobs.size()-1]:
		controls.append({"name":"range gas cock "+str(index),"part":stove._knobs[index],"word":"GAS","ends":["OFF","ON"],"distance":.75,
			"opening":func(): return stove._gas_openings[index],
			"shut":func(): stove._set_gas_opening(index,0.)})
	controls.append({"name":"wall gas cock","part":key,"word":"GAS","ends":["OFF","ON"],"distance":.7,
		"opening":func(): return fitting.opening,
		"shut":func(): fitting.set_opening(0.)})
	if tank._hand_controls!=null:
		var hand: Variant=tank._hand_controls
		# As in roof_tank_hand_test, the player stands 0.75 m below the tank's
		# origin; installed, the tank backs onto the bulkhead, so one side is the test.
		var stop: MeshInstance3D=hand.parts.stop
		controls.append({"name":"roof tank stop","part":stop,"word":"SUPPLY","ends":["SHUT","OPEN"],"sides":1,"distance":0.,
			"stands":[tank.to_global(Vector3(.35,-.75,1.45))],
			"aim":func(): return stop.to_global(stop.get_aabb().get_center()+Vector3(.066,0,0)),
			"opening":func(): return 1.-hand.stop_angle/(TAU*2),
			"shut":func(): hand.stop_angle=TAU*2;tank.riser_open=false;tank._refresh_mechanism()})

	for control: Dictionary in controls:
		await visit(control,float(control.distance))

	# The roof stop still seats clockwise about its own spindle: only the hand's
	# gesture is fixed. Opening it lets the riser supply the tank again.
	if tank._hand_controls!=null:
		var hand: Variant=tank._hand_controls
		hand.stop_angle=TAU*2;tank.riser_open=false;tank._refresh_mechanism()
		var grip: Dictionary=hand.grip("stop")
		check(grip.begin.call(),"roof stop: hand takes the wheel")
		grip.write.call(TAU*2.)
		check(tank.riser_open and is_zero_approx(hand.stop_angle),"roof stop: full opening is the spindle backed fully out")
		grip.write.call(0.)
		check(not tank.riser_open and is_equal_approx(hand.stop_angle,TAU*2),"roof stop: no opening is the spindle seated clockwise")
		grip.end.call()

	await stand(Vector3(0,0,-6),Vector3(0,3,-12))
	check(player._target_dot.state=="idle","aim away: idle ring")
	finish()

func finish() -> void:
	print("DIAL ROTARY RESULT checks=",checks," failures=",failures.size())
	for failure: String in failures:print("DIAL ROTARY FAILURE: ",failure)
	get_tree().quit(1 if not failures.is_empty() else 0)
