extends Node3D
## Focused mechanism bench; production player, leaves and fixture owners.
var failures: Array[String] = []
var checks := 0
var player: PlayerController

class PoseWatch extends Node3D:
	var changes:=0
	func _ready() -> void:
		set_notify_transform(true)
	func _notification(what:int) -> void:
		if what==NOTIFICATION_TRANSFORM_CHANGED:changes+=1

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
	print("GRAB CHECK: ",label," = ",ok)

func click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	player._unhandled_input(event)

func drag(delta: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = delta
	event.screen_relative = event.relative
	player._unhandled_input(event)

func _run() -> void:
	if OS.get_environment("ORISON_GAS_RANGE_REFIT_ONLY")=="1":
		await _run_gas_range_refit()
		return
	if OS.get_environment("ORISON_TAP_PRESENTATION_ONLY")=="1":
		await _run_tap_presentation()
		return
	RealityState.persistence_enabled = false
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.12,.13,.15)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(.9,.94,1)
	environment.environment.ambient_light_energy = .65
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35,-25,0)
	sun.light_energy = 1.6
	add_child(sun)
	player = PlayerController.new()
	add_child(player)
	player.set_physics_process(false)
	player.position = Vector3(.4,0,-1.7)
	player.camera.current = true
	player.set_beam_mask_enabled(false)
	player.set_lamp_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# RUL-018 assigns traversable leaves to click controls. This bench tests
	# continuous hand motion and save ownership on a cabinet leaf.
	var door := DoorProp.new()
	door.door_kind = "cabinet"
	door.width = .55
	door.height = .72
	door.position.y = .74
	add_child(door)
	var leaf_center := Vector3(door.width * .5, door.height * .5, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var door_state := preload("res://scripts/building/orison_v2_household_state.gd").new()
	add_child(door_state)
	door_state._subjects={"bench_door":door}
	door_state._kinds={"bench_door":"mechanism"}
	door_state._defaults=door_state.snapshot()
	RealityState.data[door_state.KEY]=door_state._defaults.duplicate(true)
	door_state._restore(RealityState.data[door_state.KEY])
	door_state._bound=true
	door_state._connect(RealityState,"state_changed",door_state._on_state_changed)
	player.camera.look_at(door._body.to_global(leaf_center))
	click()
	check(player._grab.active() and player._grab.target.part == door._body,
		"mouse click acquires actual cabinet leaf hit")
	check(is_zero_approx(door._body.rotation.y),"acquire does not open leaf")
	var camera_pose := player.camera.global_transform
	for i in 8:
		drag(Vector2(8,0))
		await get_tree().physics_frame
	check(absf(door._body.rotation.y)>.01,"mouse displacement moves leaf")
	check(player.camera.global_transform.is_equal_approx(camera_pose),"hand motion leaves camera stable")
	var angle := door._body.rotation.y
	RealityState.commit()
	check(player._grab.active() and is_equal_approx(angle,door._body.rotation.y),"unrelated commit preserves held unsaved cabinet position")
	click()
	check(not player._grab.active(),"second click releases")
	check(is_equal_approx(angle,door._body.rotation.y),"release retains partial angle")
	player.camera.look_at(door._body.to_global(leaf_center))
	await get_tree().physics_frame
	click()
	check(player._grab.active(),"actual click reacquires leaf before document replacement")
	RealityState.data=RealityState.data.duplicate(true)
	check(not door_state.capture_now(),"snapshot during document replacement cannot overwrite incoming save")
	RealityState.state_changed.emit()
	await get_tree().physics_frame
	check(not player._grab.active() and is_zero_approx(door._body.rotation.y),"equal-valued replacement document restores saved position and releases hand")
	door_state.shutdown()
	door_state.queue_free()
	door.restore_mechanism({"angle":0.0})
	await get_tree().physics_frame
	player.camera.look_at(door._body.to_global(leaf_center))
	click()
	door.npc_set_open(true)
	check(player._grab.active() and is_zero_approx(door._body.rotation.y),"resident cannot take a held leaf")
	player.position.z=-4
	player._grab.validate()
	check(not player._grab.active() and not door._hand_gripped,"walking out of reach releases the hand")
	# The leaf settles only after its last physics transform is published.
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not player._grab.active() and not door._moving,"walking out of reach releases ownership")
	player.position.z=-1.7
	door.leaf_state="locked"
	await get_tree().physics_frame
	click()
	check(player._grab.active() and player._grab.target.part == door._body,"locked cabinet is still physically reachable")
	drag(Vector2(20,0));click()
	check(is_zero_approx(door._body.rotation.y) and door.leaf_state=="locked","locked leaf resists hand motion")
	door.leaf_state="closed"
	door.restore_mechanism({"angle":angle})
	_check_restore_revokes_hand(door)
	var fridge := FridgeProp.new()
	fridge.prop_type = "fridge"
	fridge.position = Vector3(3,0,0)
	add_child(fridge)
	check(fridge._door.get_node_or_null("ManipulationTarget")!=null,"food door has moving target")
	check(fridge._ice_door.get_node_or_null("ManipulationTarget")!=null,"ice door independently targetable")
	check(fridge._tray.get_node_or_null("ManipulationTarget")!=null,"drip tray independently targetable")
	var tap := preload("res://scripts/building/orison_v2_kitchen_sink.gd").new()
	tap.prop_type = "sink"
	tap.fixture = "kitchen_sink"
	tap.position = Vector3(-3,0,0)
	add_child(tap)
	check(preload("res://scripts/building/orison_v2_sink.gd").new().mount(tap),"installed sink collision mounts on bench")
	check(tap._handles.size()==2,"native tap retains two pivots")
	tap.set_valve_opening(0,.25)
	tap.set_valve_opening(1,.75)
	var flow: Dictionary = tap.get_flow_state()
	check(is_equal_approx(float(flow.hot_opening),.25) and is_equal_approx(float(flow.cold_opening),.75),"independent continuous valve values")
	check(is_equal_approx(float(flow.temperature),.175),"mix weighted by actual openings")
	tap.set_valve_opening(0,0)
	tap.set_valve_opening(1,.1)
	check(is_equal_approx(float(tap.get_flow_state().flow),.1),"partial valve produces trickle")
	check(tap._handles[0].get_node_or_null("ManipulationTarget")!=null,"tap targets real moving handle")
	var saved_door := door.mechanism_snapshot()
	door.restore_mechanism({"angle":0.0})
	door.restore_mechanism(saved_door)
	check(is_equal_approx(door._body.rotation.y,angle),"partial cabinet leaf reconstruction")
	var saved_tap: Dictionary = tap.mechanism_snapshot()
	tap.set_running(false)
	tap.restore_mechanism(saved_tap)
	check(is_equal_approx(tap._valve_openings.y,.1),"partial faucet reconstruction")
	check(not tap.valid_mechanism({"hot":NAN,"cold":0.0}),"nonfinite valve save refused")
	tap.set_running(false)
	tap.set_stopper(true)
	check(tap._stopper and tap._plug_hand.part.position.is_equal_approx(tap._plug_hand.seat),"plug seats in drain and seals actual water owner")
	player.position=tap.position+Vector3(0,0,-.7)
	player.camera.look_at(tap._kitchen_plug.global_position)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var standing_floor:=StaticBody3D.new();standing_floor.position.y=-.1;add_child(standing_floor)
	var floor_shape:=CollisionShape3D.new();var floor_box:=BoxShape3D.new();floor_box.size=Vector3(12,.2,12);floor_shape.shape=floor_box;standing_floor.add_child(floor_shape)
	player.velocity=Vector3.ZERO;player.set_physics_process(true)
	var plug_before: Vector3=tap._kitchen_plug.position
	click()
	check(player._grab.active() and tap._plug_hand.held,"mouse acquires visible loose plug")
	check(tap._kitchen_plug.position.is_equal_approx(plug_before),"plug acquisition has no automatic lift")
	drag(Vector2(0,-35))
	for frame in 8:await get_tree().physics_frame
	check(player._grab.holding_pickup(),"loose plug follows the physical FPS hand within its chain reach")
	check(tap._kitchen_plug.position.y>plug_before.y and not tap._stopper,"mouse lifts plug and opens drain")
	click()
	player.set_physics_process(false)
	await get_tree().create_timer(.3).timeout
	check(not tap._plug_hand.held and tap._plug_hand.resting,"released plug settles under gravity")
	check(is_equal_approx(tap._kitchen_plug.position.y,tap._plug_hand.support(tap._kitchen_plug.position)),"released plug rests on casting surface")
	tap._plug_hand.write_position(tap._plug_hand.seat+Vector3(.09,.10,-.04))
	var loose_saved: Dictionary=tap.mechanism_snapshot()
	tap.set_stopper(true);tap.restore_mechanism(loose_saved)
	check(tap._kitchen_plug.position.is_equal_approx(Vector3(loose_saved.plug[0],loose_saved.plug[1],loose_saved.plug[2])) and not tap._stopper,"loose plug reconstruction preserves position and open drain")
	var invalid_plug: Dictionary=loose_saved.duplicate(true);invalid_plug.plug[0]=100
	check(not tap.valid_mechanism(invalid_plug),"out-of-basin plug save rejected")
	var bath := preload("res://scripts/building/orison_v2_kitchen_sink.gd").new();bath.position=Vector3(-4.5,0,0);add_child(bath)
	check(preload("res://scripts/building/orison_v2_sink.gd").new().mount(bath),"installed bath collision mounts on bench")
	bath.set_stopper(true)
	var bath_grip: Dictionary=bath._plug_hand.grip()
	bath_grip.begin.call();bath_grip.write.call(bath._plug_hand.seat+Vector3(.08,.10,0))
	check(not bath._stopper and bath._plug_hand.held,"native bath plug follows hand independently of valve animation")
	bath_grip.end.call()
	await get_tree().create_timer(.3).timeout
	check(bath._plug_hand.resting and bath._bath_plug.position.y>=bath._plug_hand.support(bath._bath_plug.position)-.0001,"bath plug settles onto curved casting")
	var shower := TapProp.new();shower.fixture="shower";shower.prop_type="shower"
	shower.position=Vector3(-12,0,2);add_child(shower)
	player.position=shower.position+Vector3(0,-.35,-1.1)
	player.camera.look_at(shower.to_global(Vector3(0,1.25,-.32)))
	await get_tree().physics_frame
	await get_tree().physics_frame
	click()
	check(player._grab.active() and shower._curtain_hand.held,"mouse acquires actual shower cloth")
	check(is_zero_approx(shower._curtain_hand.travel),"curtain acquisition has no pose switch")
	for i in 5: drag(Vector2(-12,0))
	check(shower._curtain_hand.travel>.02 and shower._curtain_hand.travel<shower._curtain_hand.TRAVEL,"mouse gathers curtain continuously along rail")
	var curtain_saved: Dictionary=shower.mechanism_snapshot()
	click()
	check(not shower._curtain_hand.held and is_equal_approx(shower._curtain_hand.travel,curtain_saved.curtain),"curtain release keeps intermediate gathering")
	shower.set_curtain_open(true)
	check(shower._curtain_closed.visible and not shower._curtain_gathered.visible,"same authored cloth deforms through fully gathered pose")
	shower.restore_mechanism(curtain_saved)
	check(is_equal_approx(shower._curtain_hand.travel,curtain_saved.curtain),"partial curtain gathering restores")
	# Full travel should take the same gesture at different standing distances
	# and fields of view, including through the U rail's direction changes.
	for distance: float in [.85,1.55]:
		for fov: float in [55.,85.]:
			shower.set_curtain_open(false)
			player.position=shower.position+Vector3(0,-.35,-distance)
			player.camera.fov=fov;player.camera.look_at(shower.to_global(Vector3(0,1.25,-.32)))
			for frame in 2:await get_tree().physics_frame
			click()
			check(player._grab.active() and shower._curtain_hand.held,"uniform gesture acquires the real cloth")
			for step in 24:drag(Vector2(-12,0));await get_tree().physics_frame
			print("CURTAIN GESTURE: distance=",distance," fov=",fov," pixels=288 opening=",shower._curtain_hand.travel)
			check(is_equal_approx(shower._curtain_hand.travel,shower._curtain_hand.TRAVEL),"288-pixel gesture opens the complete rail")
			for step in 24:drag(Vector2(12,0));await get_tree().physics_frame
			check(is_zero_approx(shower._curtain_hand.travel),"matching reverse gesture closes the complete rail")
			click();check(not shower._curtain_hand.held,"next primary releases the gathered cloth")
	player.camera.fov=72.
	var prep := preload("res://scripts/building/orison_v2_prep_cabinet.gd").new()
	prep.position=Vector3(-6,0,0);add_child(prep);prep.setup("test")
	prep.restore_travel(.37)
	check(is_equal_approx(prep._slide.position.x,prep.TRAVEL*.37),"sliding cabinet restores partial travel")
	# The release commits what the hand last asked for, not the panel's last
	# physics frame: the two differ while the body is synchronised to physics.
	var prep_grip: Dictionary = prep.manipulation_target({"collider":prep._slide})
	check(not prep_grip.is_empty() and bool(prep_grip.begin.call()),"sliding cabinet panel can be taken by the hand")
	prep_grip.write.call(prep.TRAVEL*.5)
	prep_grip.write.call(prep.TRAVEL*.81)
	prep_grip.end.call()
	check(is_equal_approx(prep.travel_fraction(),.81) and is_equal_approx(float(prep_grip.read.call()),prep.TRAVEL*.81),
		"sliding cabinet release keeps the last frame of the hand's motion for the save")
	prep.interact()
	check(is_equal_approx(prep.travel_fraction(),0.0) and not prep.opened,"a toggled cabinet saves where it is going")
	prep.restore_travel(.37)
	var blind := preload("res://scripts/building/orison_v2_window_treatment.gd").new()
	blind.position=Vector3(-8,2,0);add_child(blind)
	var blind_grip: Dictionary = blind.control_grip("tilt",blind._wand)
	check(blind_grip.begin.call(),"blind wand can be taken")
	blind_grip.write.call(deg_to_rad(31.0));blind_grip.end.call()
	check(is_equal_approx(blind.tilt_degrees,31.0),"slats retain continuous angle after release")
	var mirror := preload("res://scripts/building/orison_v2_medicine_cabinet.gd").new()
	mirror.position=Vector3(-10,0,0);add_child(mirror);mirror.restore_travel(.42)
	await get_tree().physics_frame
	check(is_equal_approx(mirror._swing,.42),"medicine cabinet does not tween away from hand pose")
	# Load the shared save owner and switch adapter in this focused batch too.
	var household := preload("res://scripts/building/orison_v2_household_state.gd").new()
	household.free()
	var switch := preload("res://scripts/building/switch_plate.gd").new()
	switch.free()
	var lamp := LampProp.new();lamp.position=Vector3(6,0,0);add_child(lamp)
	var lamp_grip: Dictionary=lamp._key_grip()
	check(lamp_grip.begin.call(),"task lamp key acquires without power change")
	lamp_grip.write.call(-.4);lamp_grip.end.call()
	check(not lamp.is_locally_enabled(),"task lamp key crosses physical off contact")
	var fan := BoxFanProp.new();fan.position=Vector3(8,0,0);add_child(fan)
	var fan_grip: Dictionary=fan._selector_grip()
	check(fan_grip.begin.call(),"fan selector can be taken")
	fan_grip.write.call(deg_to_rad(42));fan_grip.end.call()
	check(fan.speed_step()==3,"fan selector moves through speed contacts")
	var toaster := ToasterProp.new();toaster.position=Vector3(10,0,0);add_child(toaster)
	var lever_grip: Dictionary=toaster._toaster_grip("lever")
	check(lever_grip.begin.call(),"toaster lever acquisition")
	lever_grip.write.call(toaster.LEVER_TRAVEL*.4)
	check(toaster.state==FunctionalProp.PState.IDLE,"partial toaster stroke does not start cycle")
	lever_grip.write.call(toaster.LEVER_TRAVEL);lever_grip.end.call()
	check(toaster.state==FunctionalProp.PState.OPERATING,"full physical stroke latches toaster")
	var radiator := RadiatorProp.new();radiator.position=Vector3(12,0,0);add_child(radiator)
	var wheel_grip: Dictionary=radiator.supply_grip()
	check(wheel_grip.begin.call(),"radiator wheel acquisition")
	wheel_grip.write.call(TAU*3.5*.35);wheel_grip.end.call()
	check(is_equal_approx(radiator.supply_position,.35),"radiator wheel retains actual fractional turns")

	var stove := StoveProp.new();stove.position=Vector3(14,0,0);add_child(stove)
	var oven_grip: Dictionary=stove._range_grip(stove._door)
	check(oven_grip.begin.call(),"oven leaf acquisition")
	oven_grip.write.call(.63);oven_grip.end.call()
	stove.set_door_open(false,.3)
	check(oven_grip.begin.call(),"hand interrupts oven's previous motorless animation")
	oven_grip.write.call(.51);oven_grip.end.call()
	var working_ring: int = (stove.blocked_burner+1)%4
	var cold_ring: int = (working_ring+1)%4
	var gas: Dictionary = stove.gas_grip(working_ring)
	stove.set_burner_lit(working_ring,true,1.0)
	check(gas.begin.call(),"range gas cock acquisition")
	gas.write.call(deg_to_rad(58)*.35)
	check(is_equal_approx(stove._gas_openings[working_ring],.35) and stove._burner_on[working_ring],"lit ring follows fractional valve opening")
	check(not stove.set_burner_lit(working_ring,false),"director cannot overwrite held gas cock")
	gas.end.call()
	var cold_gas: Dictionary = stove.gas_grip(cold_ring)
	cold_gas.begin.call();cold_gas.write.call(deg_to_rad(58)*.6);cold_gas.end.call()
	check(not stove._burner_on[cold_ring] and not stove._flames[cold_ring].visible,"cold gas cock never invents ignition")
	var stove_saved: Dictionary = stove.mechanism_snapshot()
	stove._set_gas_opening(working_ring,0)
	check(not stove._burner_on[working_ring],"closing gas extinguishes ring")
	stove._set_gas_opening(working_ring,.5)
	check(not stove._burner_on[working_ring],"reopening extinguished ring needs ignition")
	stove.restore_mechanism(stove_saved)
	check(stove._burner_on[working_ring] and is_equal_approx(stove._gas_openings[working_ring],.35),"gas and existing flame restore together")
	var bad_stove: Dictionary = stove_saved.duplicate(true)
	bad_stove.gas[working_ring]=0.0
	check(not stove.valid_mechanism(bad_stove),"saved flame without gas rejected")
	player.position = stove.position + Vector3(0,-.25,-1.15)
	player.camera.look_at(stove._knobs[working_ring].global_position)
	await get_tree().physics_frame
	await get_tree().physics_frame
	click()
	check(player._grab.active() and stove._hand_part==stove._knobs[working_ring],"mouse takes actual burner knob")
	var gas_before: float = stove._gas_openings[working_ring]
	drag(Vector2(14,0));drag(Vector2(0,14))
	check(not is_equal_approx(stove._gas_openings[working_ring],gas_before),"mouse motion adjusts gas cock")
	var gas_release: float = stove._gas_openings[working_ring]
	click()
	await get_tree().create_timer(1.1).timeout
	check(is_equal_approx(stove._gas_openings[working_ring],gas_release) and is_equal_approx(stove._burner_lights[working_ring].light_energy,.11*gas_release),"release retains gas and old light tween cannot overwrite flame")
	var washer := WasherProp.new();washer.position=Vector3(16,0,0);add_child(washer)
	washer.set_wringer_swing(90,0)
	var lid_grip: Dictionary=washer._washer_grip("lid")
	check(lid_grip.begin.call(),"washer lid acquisition")
	lid_grip.write.call(.7);lid_grip.end.call()
	var release_grip: Dictionary=washer._washer_grip("release")
	check(release_grip.begin.call(),"wringer release acquisition")
	release_grip.write.call(deg_to_rad(3))
	check(washer._roller_gap==0,"release bar partial travel does not trip safety")
	release_grip.write.call(deg_to_rad(8));release_grip.end.call()
	check(washer._roller_gap>=.04,"full release bar travel opens roller gap")
	var pressure_grip: Dictionary = washer.pressure_grip()
	check(pressure_grip.begin.call(),"wringer pressure screw acquisition")
	pressure_grip.write.call(TAU * 1.5);pressure_grip.end.call()
	check(is_equal_approx(washer._pressure_screw.position.y-washer._pressure_bridge.position.y,.0095),"pressure screw advances along its own thread axis")
	check(washer._roller_gap>=.04,"tightening cannot defeat tripped safety")
	washer.set_wringer_gap(0.0)
	check(is_equal_approx(washer._roller_gap,.0045),"pressure screw governs minimum roller clearance")
	var saved_washer: Dictionary = washer.mechanism_snapshot()
	washer._set_pressure_turn(0.0);washer.restore_mechanism(saved_washer)
	check(is_equal_approx(washer._pressure_turn,TAU*1.5) and is_equal_approx(washer._roller_gap,.0045),"thread position and roller clearance reconstruct together")
	check(not washer.valid_mechanism({"lid":0.0,"swing":0.0,"gap":0.0,"pressure":NAN}),"invalid pressure state refused")
	player.position = washer.position + Vector3(1.1,0,.2)
	var pressure_contact := washer._pressure_screw.to_global(Vector3(.07,.09,0))
	player.camera.look_at(pressure_contact)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var before_pressure: float = washer._pressure_turn
	click()
	check(player._grab.active() and washer._hand_control=="pressure","mouse targets actual pressure handle")
	check(is_equal_approx(washer._pressure_turn,before_pressure),"pressure acquisition makes no adjustment")
	if player._grab.active():
		for step in 5:
			var point: Vector3 = washer._pressure_screw.to_global(player._grab.contact)
			var tangent := washer._yoke.global_basis.y.cross(point-washer._pressure_screw.global_position)
			var screen_tangent := player.camera.unproject_position(point+tangent*.01)-player.camera.unproject_position(point)
			drag(screen_tangent.normalized()*8.0)
			await get_tree().physics_frame
	check(washer._pressure_turn>before_pressure,"mouse turns pressure screw counterclockwise to loosen")
	var released_pressure: float = washer._pressure_turn
	click()
	await get_tree().process_frame
	check(not player._grab.active() and is_equal_approx(washer._pressure_turn,released_pressure),"pressure handle retains its setting on second click")
	var airer := preload("res://scripts/building/orison_v2_laundry_airer.gd").new()
	airer.position=Vector3(18,0,0);add_child(airer)
	var airer_grip: Dictionary=airer._airer_grip()
	check(airer_grip.begin.call(),"native laundry rack acquisition")
	airer_grip.write.call(1.67);airer_grip.end.call()
	await get_tree().create_timer(.4).timeout
	check(is_equal_approx(stove._door.rotation.x,-.51),"released oven retains partial pose after killed tween")
	check(is_equal_approx(washer._lid.rotation.x,.7),"washer lid retains partial pose")
	check(is_equal_approx(airer._rack.position.y,1.67),"native pulley airer retains intermediate height")
	check(stove.valid_mechanism(stove.mechanism_snapshot()) and washer.valid_mechanism(washer.mechanism_snapshot()) and airer.valid_mechanism(airer.mechanism_snapshot()),"range and laundry partial poses validate for household save")

	var boiler := BoilerProp.new();boiler.position=Vector3(20,0,0);add_child(boiler)
	for cock: Node3D in boiler._column_cocks:
		var grip: Dictionary=boiler._boiler_grip(cock)
		check(grip.begin.call(),"individual boiler column cock acquisition")
		grip.write.call(0.0);grip.end.call()
	var drain_grip: Dictionary=boiler._boiler_grip(boiler._blowdown_lever)
	check(drain_grip.begin.call(),"column drain lever acquisition")
	drain_grip.write.call(deg_to_rad(34))
	await get_tree().create_timer(1.5).timeout
	check(boiler._glass_level<.025 and boiler._drain_proved,"actual isolated column drains while lever held")
	check(is_equal_approx(boiler.water_level,.62),"column proof does not change boiler water quantity")
	drain_grip.end.call()
	for cock: Node3D in boiler._column_cocks:
		var grip: Dictionary=boiler._boiler_grip(cock)
		grip.begin.call();grip.write.call(deg_to_rad(82));grip.end.call()
	var witness_grip: Dictionary=boiler._boiler_grip(boiler._witness_marker)
	witness_grip.begin.call();witness_grip.write.call(.85);witness_grip.end.call()
	await get_tree().create_timer(1.6).timeout
	check(not boiler.column_proved,"wrong witness mark cannot certify returning water")
	witness_grip.begin.call();witness_grip.write.call(boiler._column_level_y(boiler.water_level));witness_grip.end.call()
	await get_tree().process_frame
	await get_tree().process_frame
	check(boiler.column_proved and not boiler.column_isolated,"physical drain, return and witness complete original service outcome "+str(boiler.mechanism_snapshot()))
	check(boiler.valid_mechanism(boiler.mechanism_snapshot()),"boiler partial mechanisms are durable")

	var obstacle := StaticBody3D.new();var obstruction := CollisionShape3D.new();var obstruction_box := BoxShape3D.new()
	obstruction_box.size=Vector3(.9,1.8,.08);obstruction.shape=obstruction_box;obstacle.add_child(obstruction)
	obstacle.position=fridge.position+Vector3(0,.9,-.55);add_child(obstacle)
	await get_tree().physics_frame;await get_tree().physics_frame
	var food_grip: Dictionary=fridge._part_grip(fridge._door)
	food_grip.begin.call();food_grip.write.call(1.2);food_grip.end.call()
	var stopped := fridge._door.rotation.y
	check(stopped<1.0,"fridge leaf sweep stops before external solid")
	obstacle.free();await get_tree().physics_frame
	food_grip.begin.call();food_grip.write.call(1.2);food_grip.end.call()
	check(fridge._door.rotation.y>stopped+.1,"removing obstruction permits fridge travel")
	var shot_dir := OS.get_environment("SHOT_DIR")
	if not shot_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(shot_dir)
		for subject: Node3D in [door,tap,bath,shower,lamp,fan,toaster,radiator,stove,washer,airer,boiler]:
			var target := subject.global_position+Vector3(0,.4,0)
			if subject==door:target=door._body.to_global(leaf_center)
			if subject==shower:target.y=1.15
			if subject==tap or subject==bath:target.y=.79
			if subject==boiler:target.y=1.0
			if subject==washer:target.y=.75
			if subject==airer:target.y=1.3
			player.global_position=target+Vector3(.4,-player.camera.position.y,-2.4 if subject in [boiler,washer,airer,shower] else -1.25)
			if subject==tap or subject==bath: player.global_position=target+Vector3(.20,.65,-.62)-player.camera.position
			player.camera.look_at(target)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot_dir+"/"+str(subject.get_script().resource_path).get_file().get_basename()+ ("_shower" if subject==shower else "_bath" if subject==bath else "")+".png")
		player.global_position=shower.global_position+Vector3(.75,1.35-player.camera.position.y,-2.1)
		player.camera.look_at(shower.global_position+Vector3(0,1.15,0))
		for travel: float in [0.0,.89,1.78]:
			shower._curtain_hand.set_travel(travel)
			await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot_dir+"/curtain_"+str(travel)+".png")
	player._grab.release()
	await _check_loop_interruption()
	door.free();fridge.free();tap.free();bath.free();shower.free();player.free();prep.free();blind.free();mirror.free()
	lamp.free();fan.free();toaster.free();radiator.free();stove.free();washer.free();airer.free();boiler.free();sun.free();environment.free()
	await get_tree().process_frame
	print("DIRECT MANIPULATION: ","PASS" if failures.is_empty() else "FAIL","; ",checks," checks; ",failures.size()," failures")
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_loop_interruption() -> void:
	var part := MeshInstance3D.new()
	var stock := BoxMesh.new()
	stock.size = Vector3(0.18, 0.18, 0.18)
	part.mesh = stock
	# Use isolated floor space with the fixture directly along the actual hand ray.
	player.position = Vector3.FORWARD * 7.8
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	add_child(part)
	part.global_position = player.camera.to_global(Vector3.FORWARD * 1.2)
	var loop_grip: Node = preload("res://scripts/props/loop_shift_grip.gd").new()
	loop_grip.name = "LoopCancellationFixture"
	add_child(loop_grip)
	loop_grip.configure(part, Vector3.UP, 0.2)
	var notices: Array[Vector3] = []
	var record_change := func(where: Vector3, what: String) -> void:
		if what == str(loop_grip.name):
			notices.append(where)
	player.world_modified.connect(record_change)
	await get_tree().physics_frame
	await get_tree().physics_frame
	click()
	check(player._grab.active() and player._grab.target.get("owner") == loop_grip,
			"the primary input holds a part with a logical owner")
	drag(Vector2(0, -88))
	check(float(loop_grip.travel) > 0 and float(loop_grip.travel) < float(loop_grip.reach),
			"mouse motion moves the part before the interruption")
	var released_at := part.global_position
	player.call_locked = true
	player._grab.validate()
	player.call_locked = false
	check(not player._grab.active() and not loop_grip._held, "interrupted loop grip releases control")
	check(notices.size() == 1 and notices[0].is_equal_approx(released_at),
			"interrupted grip publishes the changed part's position")
	player.world_modified.disconnect(record_change)
	loop_grip.free()
	part.free()

func _tap_idle(watches:Array[PoseWatch],label:String) -> Dictionary:
	await get_tree().create_timer(.6).timeout
	await RenderingServer.frame_post_draw
	for watch:PoseWatch in watches:watch.changes=0
	for frame in 20:await RenderingServer.frame_post_draw
	var counts:Dictionary={}
	for watch:PoseWatch in watches:counts[str(watch.get_parent().name)]=watch.changes
	check(counts.values().all(func(value:int)->bool:return value==0),"settled tap parts emit no redundant transform notifications: "+label+" "+str(counts))
	return counts

func _run_tap_presentation() -> void:
	# A nearby fixture, not a replacement production spawn or a manual tick.
	var directory:=OS.get_environment("SHOT_DIR")
	check(not directory.is_empty() and DirAccess.make_dir_recursive_absolute(directory)==OK,"tap evidence directory is writable before captures")
	if not failures.is_empty():get_tree().quit(1);return
	RealityState.persistence_enabled=false
	var environment:=WorldEnvironment.new();environment.environment=Environment.new()
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.65
	add_child(environment)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-35,-25,0);sun.light_energy=1.6;add_child(sun)
	player=PlayerController.new();add_child(player);player.set_physics_process(false)
	player.set_lamp_enabled(false);player.camera.make_current();Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if player.carried_device!=null:player.carried_device.set_capture_hidden(true)
	var floor_body:=StaticBody3D.new();floor_body.position.y=-.1;add_child(floor_body)
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(12,.2,12);shape.shape=box;floor_body.add_child(shape)
	var hand:=preload("res://tests/orison_v2_first_slice_contract_test.gd").PatrolHand.new();add_child(hand);hand.player=player
	var observations:Array=[]
	for compact:bool in [false,true]:
		var tap:=preload("res://scripts/building/orison_v2_kitchen_sink.gd").new()
		tap.fixture="kitchen_sink";tap.prop_type="sink";tap.compact_kitchen=compact;add_child(tap)
		check(preload("res://scripts/building/orison_v2_sink.gd").new().mount(tap),"native sink collision mounts: "+str(compact))
		tap.set_running(false);tap.set_stopper(true)
		var watches:Array[PoseWatch]=[]
		for part:Node3D in [tap._handles[0],tap._handles[1],tap._basin_water,tap._kitchen_plug]:
			var watch:=PoseWatch.new();part.add_child(watch);watches.append(watch)
		var dry:Dictionary=await _tap_idle(watches,"dry "+str(compact))
		var saved:Dictionary=tap.mechanism_snapshot();saved.water=.5
		tap.restore_mechanism(saved)
		var wet:Dictionary=await _tap_idle(watches,"retained water "+str(compact))
		check(is_equal_approx(tap.get_flow_state().water_level,.5) and tap._basin_water.visible,"closed plug retains visible water without freezing simulation")
		var at:Vector3=tap._handles[0].to_global(Vector3(-.025,0,-.06))
		player.position=at+Vector3(0,-player.camera.position.y,-.75)
		check(await hand.operate(at,PI*.5,tap),"actual hot cap grabs,moves and releases")
		check(tap._valve_openings.x>.99 and tap._held_valve==-1,"hot valve authority follows released hand")
		await get_tree().create_timer(.25).timeout
		check(tap.get_flow_state().water_level>.5 and watches[0].changes>0 and watches[2].changes>0,"flow and moving poses still update; notification observer has a positive control")
		await RenderingServer.frame_post_draw
		var shot_path:=OS.get_environment("SHOT_DIR").path_join("tap_flow_"+("compact" if compact else "standard")+".png")
		check(get_viewport().get_texture().get_image().save_png(shot_path)==OK,"actual flowing native sink capture saved")
		at=tap._handles[0].to_global(Vector3(-.025,0,-.06))
		check(await hand.operate(at,0,tap),"actual hot cap closes")
		var plug:Vector3=tap._kitchen_plug.global_position
		player.position=tap.position+Vector3(0,.02,-.7);player.camera.look_at(plug)
		player.velocity=Vector3.ZERO;player.set_physics_process(true)
		await get_tree().physics_frame;await get_tree().physics_frame
		check(player._grab.find_target().get("part")==tap._kitchen_plug,"ray selects the actual loose plug")
		click();check(player._grab.active() and tap._plug_hand.held,"primary click holds the plug")
		drag(Vector2(0,-32))
		for frame in 8:await get_tree().physics_frame
		check(player._grab.holding_pickup() and not tap._stopper,"normal controller carries and unseats the grabbed plug")
		click();player.set_physics_process(false)
		await get_tree().create_timer(.4).timeout
		check(not tap._plug_hand.held and tap._plug_hand.resting and not tap._stopper,"mouse lift/release unseats plug and settles naturally")
		var level:float=tap._water_level
		await get_tree().create_timer(.3).timeout
		check(tap._water_level<level,"released open drain continues emptying")
		var partial:Dictionary=tap.mechanism_snapshot()
		check(tap.valid_mechanism(partial),"partial valve,plug and water snapshot remains valid")
		tap.restore_mechanism(partial);await get_tree().process_frame
		check(tap._valve_openings==Vector2(partial.hot,partial.cold),"mechanism restoration retains authoritative valve values")
		observations.append({"compact":compact,"dry_notifications":dry,"wet_notifications":wet,"snapshot":partial})
		tap.free()
	hand.free();player.free();floor_body.free();sun.free();environment.free()
	FileAccess.open(directory.path_join("tap_presentation.json"),FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT","scope":"Normal callbacks in two native kitchen fixtures,settled transform notifications with moving positive controls,actual cap/plug input,live fill/drain and mechanism restore. No occupied-world,disk-reload,whole-bathroom or performance acceptance.","checks":checks,"failures":failures,"observations":observations},"\t"))
	print("TAP PRESENTATION: ",checks," checks; ",failures.size()," failures")
	get_tree().quit(0 if failures.is_empty() else 1)

## Restoration is synchronous; no elapsed-time event grants custody.
func _check_restore_revokes_hand(door: DoorProp) -> void:
	var before := door.mechanism_snapshot()
	var old_grip: Dictionary=door.manipulation_target({"collider":door._body})
	old_grip.hit_position=door._body.to_global(Vector3(door.width * .5, door.height * .5, 0))
	check(player._grab.acquire(old_grip),"player can acquire leaf before state restoration")
	door.restore_mechanism({"angle":.2})
	player._grab.validate()
	check(not player._grab.active() and is_equal_approx(door._body.rotation.y,.2),"restoration revokes old hand ownership without overwriting new pose")
	door.restore_mechanism(before)

class ObservedRange extends "res://scripts/building/orison_v2_stove.gd":
	var strikes:=0
	func _strike_open_burners() -> void:
		strikes+=1
		super._strike_open_burners()

func _range_acquire(part:Node3D,offset:=Vector3(0,0,-.02)) -> bool:
	player.camera.look_at(part.to_global(offset))
	await get_tree().physics_frame
	await get_tree().physics_frame
	click()
	return player._grab.active() and player._grab.target.part==part

func _run_gas_range_refit() -> void:
	GameBoot.settings.fullscreen=true
	GameBoot.apply_user_settings()
	RealityState.persistence_enabled=false
	RealityState.reset_campaign_for_tests()
	var directory:=OS.get_environment("SHOT_DIR")
	check(not directory.is_empty() and DirAccess.make_dir_recursive_absolute(directory)==OK,"range evidence directory writable")
	var original_save_path:=RealityState.save_path
	RealityState.save_path=directory.path_join("range_save.json")
	var environment:=WorldEnvironment.new();environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color(.10,.12,.15)
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.55
	add_child(environment)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-35,-25,0);sun.light_energy=1.3;add_child(sun)
	player=PlayerController.new();add_child(player);player.set_physics_process(false)
	player.position=Vector3(0,0,-1.05);player.set_lamp_enabled(false);player.camera.make_current()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if player.carried_device!=null:player.carried_device.set_capture_hidden(true)
	var factory:=preload("res://scripts/building/orison_v2_native_household_stoves.gd").new()
	var prepared:=factory.prepare()
	check(prepared,"replacement native family prepares with registered finishes")
	if not prepared:get_tree().quit(1);return
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(factory.PATH))
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/orison_household_stoves.json"))
	var surface_review:=preload("res://tests/orison_v2_household_stoves_test.gd").new()
	var checked_textures:Dictionary={}
	for assembly:Dictionary in data.assemblies:
		for part:Dictionary in assembly.parts:
			var source:Dictionary=factory._variants[str(assembly.id)].filter(func(value):return value.name==part.name)[0]
			var draw:=MeshInstance3D.new();draw.mesh=source.mesh
			surface_review._check_part(draw,part,fixture)
			var material:=draw.mesh.surface_get_material(0) as StandardMaterial3D
			for texture:Texture2D in [material.albedo_texture,material.roughness_texture,material.normal_texture]:
				if texture==null or checked_textures.has(texture.get_instance_id()):continue
				checked_textures[texture.get_instance_id()]=true
				var image:=texture.get_image()
				check(image!=null and image.has_mipmaps() and image.get_mipmap_count()==int(floor(log(float(maxi(image.get_width(),image.get_height())))/log(2.))),"loaded complete mip chain: "+texture.resource_path)
			draw.free()
	check(surface_review.failures.is_empty(),"all seven imported variants pass existing UV,tangent,registered-map and loaded-mip checks: "+str(surface_review.failures))
	surface_review.free()
	var row:Dictionary=data.instances[0]
	var stove:=ObservedRange.new();stove.name=str(row.id);stove.ambient_lit=false
	stove.set_meta("native_stove_factory",factory);add_child(stove)
	check(stove.native_ready,"original live stove owns replacement native mesh")
	var fixed_body:=stove.get_node("FixtureBody") as StaticBody3D
	check(fixed_body.get_child_count()>0,"native fixed-stock collision is present in the focused fixture")
	for collision:CollisionShape3D in fixed_body.get_children():
		check(collision.shape is ConcavePolygonShape3D,"native fixture preserves real fixed-stock collision rather than one filled box")
	# Establish the unblocked control explicitly; exercise the source fault below.
	for i in 4:stove.clear_jet(i)
	check(stove._knobs.size()==4 and stove._starter!=null and stove.get_node("OvenValve")!=stove._starter,"four gas taps,separate starter and decorative oven valve")
	var household:=preload("res://scripts/building/orison_v2_household_state.gd").new();add_child(household)
	household._subjects={str(stove.name):stove};household._kinds={str(stove.name):"mechanism"}
	household._defaults=household.snapshot();RealityState.data[household.KEY]=household._defaults.duplicate(true)
	household._restore(RealityState.data[household.KEY]);household._bound=true
	household._connect(RealityState,"snapshot_preparing",household._capture_snapshot)
	household._connect(RealityState,"state_changed",household._on_state_changed)
	var hand:=preload("res://tests/fixed_gesture_patrol_hand.gd").new();hand.player=player;add_child(hand)
	await get_tree().physics_frame
	# Reproduce the original installed hull without changing production masks.
	var old_bounds:=AABB();var first:=true
	for draw:MeshInstance3D in stove.get_node("StaticCarcass").find_children("*","MeshInstance3D",true,false):
		var bounds:AABB=(stove.global_transform.affine_inverse()*draw.global_transform)*draw.get_aabb()
		old_bounds=bounds if first else old_bounds.merge(bounds);first=false
	var legacy_hull:=StaticBody3D.new();var legacy_collision:=CollisionShape3D.new();var legacy_shape:=BoxShape3D.new()
	legacy_shape.size=old_bounds.size;legacy_collision.shape=legacy_shape;legacy_collision.position=old_bounds.get_center();legacy_hull.add_child(legacy_collision);stove.add_child(legacy_hull)
	player.camera.look_at(stove._door.to_global(Vector3(0,.17,-.025)))
	await get_tree().physics_frame;await get_tree().physics_frame
	var hidden_target:Dictionary=player._grab.find_target()
	check(player._grab.last_hit.get("collider")==legacy_hull and hidden_target.get("blocked",false),"old installed bounding hull reproduces the hidden oven target")
	legacy_hull.free()
	await get_tree().physics_frame;await get_tree().physics_frame
	var rear_hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(stove.to_global(Vector3(0,.6,.8)),stove.to_global(Vector3(0,.6,.1)),1,[player.get_rid()]))
	check(not rear_hit.is_empty() and rear_hit.collider==fixed_body,"real fixed back stock still blocks a physics ray")
	check(await _range_acquire(stove._door,Vector3(0,.17,-.025)),"actual pointer selects replacement oven leaf")
	if player._grab.active():check(await hand.move_to(.5),"actual mouse opens replacement oven leaf");click()
	check(await _range_acquire(stove._door,Vector3(0,.17,-.025)),"open oven leaf can be reacquired")
	if player._grab.active():check(await hand.move_to(0.),"actual mouse closes replacement oven leaf");click()
	# The retained mechanism pivot lies below the new front. Aim at the actual
	# exported Bakelite handle: world-local Y=.260,Z=-.361,not the pivot Y=.205.
	var broiler_contact:=Vector3(0,.055,-.045)
	check(await _range_acquire(stove._broiler,broiler_contact),"actual pointer selects replacement broiler drawer")
	if player._grab.active():check(await hand.move_to(.1),"actual mouse pulls replacement broiler drawer");click()
	check(await _range_acquire(stove._broiler,broiler_contact),"open broiler drawer can be reacquired")
	if player._grab.active():check(await hand.move_to(0.),"actual mouse reseats replacement broiler drawer");click()
	check(await _range_acquire(stove._starter),"actual pointer selects starter independently")
	if player._grab.active():
		check(await hand.move_to(.008),"actual mouse depresses starter")
		check(stove.strikes==1 and not stove._burner_on.has(true),"starter with closed taps supplies no flame")
		click()
	check(await _range_acquire(stove._starter),"starter can be regrabbed during return")
	if player._grab.active():
		check(await hand.move_to(.003),"regrabbed starter reaches a held partial stroke")
		await get_tree().create_timer(.18).timeout
		check(is_equal_approx(stove.starter_grip().read.call(),.003),"regrab cancels the old spring tween")
		check(not stove.gas_grip(0).begin.call(),"another control cannot take the held hand")
		click()
	var paused_position:=stove._starter.position
	get_tree().paused=true
	await get_tree().create_timer(.16,true).timeout
	check(stove._starter.position==paused_position,"pause holds the release spring")
	get_tree().paused=false
	await get_tree().create_timer(.2).timeout
	check(stove._starter.position.is_equal_approx(stove._starter_home),"released starter springs to rest")
	for i in 4:
		check(await _range_acquire(stove._knobs[i]),"actual pointer selects indexed gas tap "+str(i))
		if player._grab.active():
			check(await hand.move_to(deg_to_rad(58)*(.2+.15*i)),"mouse turns indexed gas tap "+str(i))
			click()
		check(is_equal_approx(stove._gas_openings[i],.2+.15*i) and not stove._burner_on[i],"released partial tap remains unlit "+str(i))
	var openings:=stove._gas_openings.duplicate()
	check(await _range_acquire(stove._starter),"starter can be reacquired with open gas")
	if player._grab.active():
		check(await hand.move_to(.003),"starter reaches below ignition threshold")
		check(stove.strikes==1 and not stove._burner_on.has(true),"subthreshold press cannot ignite")
		check(await hand.move_to(.007),"starter crosses ignition threshold")
		check(stove.strikes==2 and not stove._burner_on.has(false),"one crossing lights four unblocked rings")
		check(stove._gas_openings==openings,"ignition preserves four independent partial gas openings")
		if data.has("flame_mount"):
			for flame:Node3D in stove._flames:
				for draw:MeshInstance3D in flame.get_children():
					var base_y:float=flame.position.y+flame.scale.y*(draw.position.y+draw.get_aabb().position.y)
					check(is_equal_approx(base_y,float(data.flame_mount.port_y)),"partial flame base stays seated at measured port plane")
		check(await hand.move_to(.008) and await hand.move_to(.0065),"held starter moves above rearm threshold")
		check(stove.strikes==2,"held jitter cannot retrigger ignition")
		check(await hand.move_to(.001) and await hand.move_to(.007),"full release travel rearms within held gesture")
		check(stove.strikes==3 and stove._gas_openings==openings,"repeated strike preserves lit partial rings")
		click()
	await get_tree().create_timer(.2).timeout
	var saved:=stove.mechanism_snapshot()
	check(stove.valid_mechanism(saved) and saved.size()==4,"existing four-key mechanism schema remains authoritative")
	check(await _range_acquire(stove._knobs[0]),"lit gas tap remains selectable")
	if player._grab.active():
		check(await hand.move_to(0.),"mouse closes lit gas tap");click()
	print("RANGE CLOSED TAP: opening=",stove._gas_openings[0]," lit=",stove._burner_on[0])
	check(not stove._burner_on[0] and is_zero_approx(stove._gas_openings[0]),"closing gas extinguishes only its ring")
	check(stove._burner_on[1] and stove._gas_openings[1]==openings[1],"opposite ring remains unchanged")
	stove.restore_mechanism(saved)
	check(await _range_acquire(stove._starter),"starter acquired before reload")
	if player._grab.active():await hand.move_to(.003)
	var strikes:=stove.strikes
	stove.restore_mechanism(saved);player._grab.validate()
	check(not player._grab.active() and stove._starter.position==stove._starter_home and stove.strikes==strikes,"restore revokes hand,releases starter and never replays ignition")
	check(stove.mechanism_snapshot()==saved,"partial lit states reconstruct exactly")
	var bad:=saved.duplicate(true);bad.gas[0]=2.
	check(not stove.valid_mechanism(bad),"out-of-range saved gas rejected")
	stove.restore_mechanism({"door":0.,"broiler":0.,"gas":[.3,0.,0.,0.],"lit":[false,false,false,false]})
	stove.set_jet_blocked(0,true)
	check(await _range_acquire(stove._starter),"starter acquired for blocked-jet control")
	if player._grab.active():await hand.move_to(.008);click()
	await get_tree().create_timer(.35).timeout
	check(not stove._burner_on[0] and is_equal_approx(stove._gas_openings[0],.3),"blocked jet cough retains unlit partial gas authority")
	stove.clear_jet(0)
	check(await _range_acquire(stove._starter),"starter acquired after existing service clears jet")
	if player._grab.active():await hand.move_to(.008);click()
	await get_tree().create_timer(.2).timeout
	check(stove._burner_on[0] and is_equal_approx(stove._gas_openings[0],.3),"serviced jet ignites without replacing flow")
	stove._possessed=true
	check(not stove.starter_grip().begin.call() and not stove.gas_grip(0).begin.call(),"possession rejects new manual custody")
	stove._possessed=false
	var disk_state:=stove.mechanism_snapshot()
	household.capture_now()
	check(RealityState.save_game(),"validated campaign storage writes range state through existing household owner")
	check(await _range_acquire(stove._starter),"starter acquired before disk reload")
	if player._grab.active():await hand.move_to(.003)
	stove._set_gas_opening(0,0.)
	var disk_strikes:=stove.strikes
	RealityState.load_game();await get_tree().physics_frame
	check(RealityState.can_continue() and stove.mechanism_snapshot()==disk_state,"campaign disk reload reconstructs partial lit and unlit gas values")
	check(not player._grab.active() and stove._starter.position==stove._starter_home and stove.strikes==disk_strikes,"disk reload releases held starter without ignition replay")
	player.position=Vector3(1.05,0,-1.4);player.camera.look_at(Vector3(0,.6,0))
	await get_tree().process_frame;await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(directory.path_join("range_native_loaded.png"))==OK,"loaded replacement capture written")
	var snapshot:=stove.mechanism_snapshot()
	household.shutdown();household.free();RealityState.save_path=original_save_path
	hand.free();stove.free();player.free();sun.free();environment.free()
	FileAccess.open(directory.path_join("range_input.json"),FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT","scope":"Loaded native range with actual player pointer/mouse input,ignition threshold,flow retention,service fault and campaign disk reload through an isolated one-range household registry. No installed-room clearance,full household reconstruction,performance or artistic acceptance.","checks":checks,"failures":failures,"snapshot":snapshot},"\t"))
	print("RANGE INPUT: ",checks," checks; ",failures.size()," failures")
	get_tree().quit(0 if failures.is_empty() else 1)
