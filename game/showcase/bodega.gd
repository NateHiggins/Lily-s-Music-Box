extends "res://showcase/grocery_cast.gd"
## Half Baked Grocery. Local coordinates follow the existing SHOP_BODEGA
## instance. One player, one street camera, and the native pair of doors.
const Device := preload("res://showcase/input_device.gd")
const Board := preload("res://scripts/device/wyrm_stack_board.gd")
var stock := preload("res://showcase/grocery_stock.gd").new()
var rear := preload("res://showcase/bodega_rear.gd").new()
var street
var body: PlayerController
var door: DoorProp
var inside := false
var close_by := false
var front := Vector3.ZERO
var held := false

func install(host,world) -> void:
	street = host
	body = street.player
	conductor = street.get_parent().orchestra
	var shop: Node3D = world.exterior_cell.instance_node("SHOP_BODEGA")
	door = world.exterior_cell.interaction_leaf("SHOP_BODEGA_STOREFRONT_LEAF")
	name = "HalfBaked"
	# V3 uses the suspended balance instead of the three-piece countertop
	# scale. Keep the authored fixtures intact in the campaign scene.
	for draw in shop.find_children("*","MeshInstance3D",true,false):
		if draw.get_meta("authored_record_id","") in ["counter_scale_head","counter_scale_column","counter_scale_base"]:
			draw.hide()
		# Use only the opaque architectural boxes. Keep glass, the door,
		# cutouts and moving fixtures open to the street in both directions.
		if draw.get_meta("authored_record_id", "") in [
			"left_party_wall", "right_party_wall", "shop_floor", "shop_ceiling",
			"facade_left_pier", "facade_right_pier", "facade_head",
			"left_bulkhead", "right_bulkhead"
		]:
			var box: AABB = draw.get_aabb().grow(-.012)
			if box.has_volume():
				var solid := BoxOccluder3D.new()
				solid.size = box.size
				var screen := OccluderInstance3D.new()
				screen.name = "GroceryScreen"
				screen.occluder = solid
				screen.position = box.get_center()
				draw.add_child(screen)
	shop.add_child(self)
	front = street.bar.to_local(global_position)
	add_child(stock)
	stock.setup()
	for fixture in shop.find_children("*","Light3D",true,false):
		fixture.light_color=Color("fff3de")
		fixture.light_energy*=.74
	setup_cast()
	add_child(rear)
	rear.setup()
	_dress()
	_blade()

func _blade() -> void:
	# The fascia faces the opposite pavement. The blade reads down the block.
	var brass := Color("a67938")
	var mint := Color("43ffc0")
	var bracket := joint(self,Vector3(-1.38,3.19,0),-PI*.5)
	form(bracket,Vector3(.94,.53,0),Vector3(2.02,.06,.07),brass)
	form(bracket,Vector3(.02,.42,0),Vector3(.12,.48,.18),brass)
	var blade := joint(bracket,Vector3(1.16,0,0))
	form(blade,Vector3.ZERO,Vector3(1.44,.75,.11),Color("103327"))
	for side in [-1.,1.]:
		form(blade,Vector3(side*.49,.45,0),Vector3(.035,.17,.035),brass)
		var stripe = form(blade,Vector3(0,side*.34,0),Vector3(1.38,.029,.122),mint)
		stripe.material_override.emission_energy_multiplier=2.6
		form(blade,Vector3(side*.68,0,0),Vector3(.028,.68,.122),mint)
		var letters := Label3D.new()
		blade.add_child(letters)
		letters.font=preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
		letters.text="OPEN"
		letters.font_size=96
		letters.pixel_size=.0045
		letters.outline_size=0
		letters.modulate=Color("ffdb80")
		letters.double_sided=false
		letters.rotation.y=PI if side<0. else 0.
		letters.position.z=side*.066
	var spill := OmniLight3D.new()
	add_child(spill)
	spill.position=Vector3(-1.05,2.48,1.54)
	spill.light_color=Color("83ffd5")
	spill.light_energy=2.1
	spill.omni_range=4.3
	spill.light_specular=.35

func approach(local: Vector3) -> bool:
	var spot := local-front
	var here := absf(spot.x)<2.19 and spot.z<-.01 and spot.z> -10.
	close_by = absf(spot.x)<1.46 and absf(spot.z)<2.33
	if close_by and not held:
		if door.request_passage(body): held = true
	if held:
		if close_by:
			door.hold_passage(body)
		else:
			door.release_passage(body)
			held = false
	if inside != here:
		inside = here
		if is_instance_valid(street.escort):
			street.escort.narrow = inside
	return inside

func confine(local: Vector3) -> Vector3:
	var spot := local-front
	if inside:
		spot.x = clampf(spot.x,-1.83,1.83)
		spot.z = maxf(spot.z,-9.67)
		return front+spot
	return local


enum Mode { ROAM, TALK, SORT, PLAY, RESULT }
var mode := Mode.ROAM
var sleep := .18
var drowse_time := 0.
var blink := 0.
var awake := 0.
var spike := 0.
var pending_spike := 0.
var refractory := 0.
var steam := 0.
var ring := 0.
var drawer_time := -1.
var pressed := 0.
var reach := ""
var reach_time := 0.

func _reach(item: String) -> void:
	reach=item
	reach_time=.61

func reach_mark() -> Vector3:
	return rear.slip_mark() if reach=="ice" else rear.pipe_mark()
var counter_age := 0.
var mode_time := 0.
var start_pose := Transform3D.IDENTITY
var start_fov := 76.
var thought := ""
var thought_time := 0.
var story: Label3D
var slip: Label3D
var ledger: Node3D
var menu_slot := 0
var order := []
var sorted_count := 0
var game := Board.new()
var move_age := 0.
var drift_age := 0.
var shimmer := false
var inventory := ["TEA","TONICS","COFFEE"]
var action := ""
var past_milk := 0.
var seen := false
var elapsed_inside := 0.
var deliveries := 0
var pressure_cue := false
var sounds := {}
var eyelids := ShaderMaterial.new()
var overlay: ColorRect
var brush: Node3D
var milk: Node3D
var copies := {}
var carried: Node3D
var loose: Node3D
var carrying := false
var drop_time := -1.
var drop_start := Vector3.ZERO
var drop_end := Vector3.ZERO
var was_inside := false

# A foil crown and dairy seal on the single sealed quart. Build before
# duplicating the grip model so the same bottle reaches the counter.
func _delivery_seal(jar: Node3D) -> void:
	var red := Color("ae1824")
	var gold := Color("efb844")
	var crown := tin(jar,Vector3.UP*.327,.106,.032,red)
	crown.name = "RedCap"
	tin(jar,Vector3.UP*.312,.108,.006,gold)
	tin(jar,Vector3.UP*.344,.075,.003,MILK)
	tin(jar,Vector3.UP*.346,.056,.003,red)
	tin(jar,Vector3.UP*.133,.143,.109,red)
	for edge in [.081,.185]:
		tin(jar,Vector3.UP*edge,.145,.006,gold)
	# Four rays on both sides of the band, readable without colour.
	for yaw in [-PI*.35, PI*.65]:
		var face := joint(jar,Vector3.UP*.133,yaw)
		var seal := form(face,Vector3(0,0,.071),Vector3(.069,.069,.006),MILK)
		seal.rotation.z = PI*.25
		form(face,Vector3(0,0,.075),Vector3(.036,.036,.005),INK).rotation.z = PI*.25
		form(face,Vector3(0,0,.079),Vector3(.013,.073,.004),gold)
		form(face,Vector3(0,0,.080),Vector3(.057,.013,.004),gold)
	# The enamel shelf ticket stays put when the player picks up the quart.
	var plate := joint(self,jar.position + Vector3(-.208,-.060,-.044),-PI*.5)
	plate.name = "DairyTicket"
	form(plate,Vector3(0,.035,-.042),Vector3(.27,.045,.086),INK)
	form(plate,Vector3.ZERO,Vector3(.34,.14,.018),gold)
	form(plate,Vector3(0,0,.011),Vector3(.321,.122,.009),red)
	stock.label("MILK",plate.position + Vector3(-.019,0,0),-PI*.5,.252)


func _dress() -> void:
	var provisions := preload("res://showcase/bodega_provisions.gd").new()
	add_child(provisions)
	provisions.setup()
	guard(Vector3(1.38,0,-1.42),Vector3(.41,.78,.41))
	guard(Vector3(-1.89,0,-8.3),Vector3(.42,.82,.81))
	guard(Vector3(1.871,0,-2.11),Vector3(.512,1.33,1.746))
	guard(Vector3(-1.38,0,-6.45),Vector3(.341,2.5,.53))
	# The only mobile bottle is sealed and distinct from the arguing four.
	loose=bottle(self,Vector3(1.6,1.14,-4.796),false)
	loose.name="DeliveryQuart"
	_delivery_seal(loose)
	milk=loose
	brush=feather_duster()
	for item in [milk,brush]:
		var copy: Node3D=item.duplicate()
		copies[item]=copy
		conductor.demo.gloves.camera.add_child(copy)
		copy.hide()
		for mesh in copy.find_children("*","MeshInstance3D",true,false):
			mesh.layers=preload("res://scripts/player/first_person_hose_arm.gd").DRAW_LAYERS
			var paint: StandardMaterial3D=mesh.material_override.duplicate()
			paint.emission_energy_multiplier=.78 if paint.albedo_color.a==1. else .07
			mesh.material_override=paint
	carried=copies[milk]
	story=stock.label("",Vector3(-1.193,2.234,-2.097),PI*.5,1.)
	story.font=preload("res://assets/fonts/oldstandardtt/OldStandard-Bold.ttf")
	story.font_size=64
	story.pixel_size=.00096
	story.outline_size=14
	story.modulate=INK
	story.outline_modulate=MILK
	story.visible=false
	ledger=joint(self,Vector3(-.38,1.46,-2.1),PI*.5)
	form(ledger,Vector3.ZERO,Vector3(.69,.132,.015),INK)
	form(ledger,Vector3(0,0,.009),Vector3(.675,.119,.006),MILK)
	slip=Label3D.new()
	ledger.add_child(slip)
	slip.position.z=.014
	slip.modulate=INK
	slip.font=preload("res://assets/fonts/courier_prime/CourierPrime-Bold.ttf")
	slip.font_size=54
	slip.pixel_size=.00054
	slip.outline_size=0
	ledger.visible=false
	overlay=ColorRect.new()
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	eyelids.shader=preload("res://showcase/grocery_lids.gdshader")
	overlay.material=eyelids
	street.hud.add_child(overlay)
	overlay.move_to_front()
	overlay.hide()
	for item in [["drawer","mechanical/pipe_knock",till],["tile","mechanical/metal_tick",till],["hiss","cellular/cellular_relay_hiss",rear],["ring","mechanical/elevator_bell",rear],["glass","objects/glass_slide",self],["tick","objects/clock_tick",pendulum],["bell","mechanical/elevator_bell",chink],["slap","objects/book_tap",body],["el","events/distant_rain_people_train",chink]]:
		var sound := AudioStreamPlayer3D.new()
		sound.stream=load("res://assets/audio/freesound/processed/"+item[1]+".ogg")
		item[2].add_child(sound)
		sound.volume_db=-15.
		sound.max_distance=12.
		sound.unit_size=2.
		sounds[item[0]]=sound
	sounds.hiss.position=Vector3(-1.78,.75,-8.23)
	sounds.ring.position=Vector3(-1.51,1.55,-7.45)
	sounds.tick.volume_db=-26.
	sounds.tile.volume_db=-22.
	for hz in [146.83,220.,277.18,349.23]:
		var chord=AudioStreamPlayer3D.new()
		add_child(chord)
		chord.stream=_vowel(hz)
		chord.unit_size=1.9
		chord.max_distance=8.
		if AudioServer.get_bus_index("Music")>=0: chord.bus="Music"
		chord.position=Vector3(1.49,1.41,-5.58)
		chord.volume_db=-16.
		octave.append(chord)

# One voiced "wah" per tin. Shift emphasis from the low closed vowel
# to the two open vowel resonances, then let the quartet cut off together.
func _vowel(hz: float) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate=12000
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(19200)
	var phase := 0.
	var low := roundi(720./hz)
	var high := roundi(1190./hz)
	for i in 9600:
		var t := i/12000.
		phase+=TAU*hz*(1.+.004*sin(t*32.+hz)-.049*exp(-29.*t))/12000.
		var opened := smoothstep(.03,.2,t)*(1.-smoothstep(.55,.79,t))
		var envelope := smoothstep(.0,.051,t)*(1.-smoothstep(.53,.8,t))
		var tone := sin(phase)+.43*sin(phase*2.)+opened*(.83*sin(phase*low)+.43*sin(phase*high))
		data.encode_s16(i*2,roundi(10240.*tone*envelope))
	wave.data=data
	return wave

func _remark(words: String,seconds:=3.) -> void:
	thought=words
	thought_time=seconds

func _freeze(next: Mode) -> void:
	if mode==Mode.ROAM:
		start_pose=body.camera.transform
		start_fov=body.camera.fov
		body.velocity=Vector3.ZERO
		body.set_physics_process(false)
		street.zoom=false
		counter_age=0.
	mode=next
	mode_time=0.

func _free() -> void:
	if mode==Mode.ROAM: return
	mode=Mode.ROAM
	body.camera.transform=start_pose
	body.camera.fov=start_fov
	body.velocity=Vector3.ZERO
	body.set_physics_process(true)
	ledger.hide()
	story.hide()
	till.show_face()
	fallen=0.
	weigh=0.
	past_milk=0.
	pressed=0.

func _talk() -> void:
	reach_time=0.
	_freeze(Mode.TALK)
	menu_slot=0
	ledger.show()
	story.show()
	till.emote("sly",8.)
	_read()

func _read() -> void:
	pressed=.21
	if mode==Mode.TALK:
		weigh=-1. if menu_slot==0 else 1.
		till.emote("sly" if menu_slot==0 else "worried",9.)
		story.text="You look like trouble." if menu_slot==0 else "I just had that drawer fixed."
		slip.text = (
			"TALLY   /   NIGHT CLERK\n"
			+ ("> Sort boxes    Pop drawer" if menu_slot == 0 else "  Sort boxes  > Pop drawer")
		)
	elif mode==Mode.SORT:
		weigh=menu_slot-1.
		var tabs := PackedStringArray()
		for i in 3: tabs.append("["+inventory[i]+"]" if i==menu_slot else " "+inventory[i]+" ")
		slip.text="DELIVERY   %d / 3    •    %s\n%s"%[sorted_count+1,inventory[order[sorted_count]]," ".join(tabs)]
		story.text="Pick the shelf with the same name."

func _credit() -> void:
	_freeze(Mode.PLAY)
	game.reset(Time.get_date_dict_from_system().day+1929+deliveries)
	game.spawn_piece()
	till.show_face()
	till.display_board(game.levels(true))
	ledger.hide()
	story.text="WYRM STACK    •    Fill a column to clear it"
	move_age=0.
	drift_age=0.
	weigh=0.
	sounds.bell.play()

func _accept() -> void:
	pressed=.22
	sounds.tile.play()
	match mode:
		Mode.TALK:
			if menu_slot==1:
				_free()
				drawer_time=.67
				till.emote("shocked")
				return
			_freeze(Mode.SORT)
			var day: int=Time.get_date_dict_from_system().day
			order=[posmod(day,3),posmod(day+2,3),posmod(day+1,3)]
			sorted_count=0
			menu_slot=0
			_read()
		Mode.SORT:
			if menu_slot!=order[sorted_count]:
				till.emote("worried")
				story.text="That's not where that goes."
				weigh=-1.
				return
			sorted_count+=1
			till.emote("hearts",1.3)
			if sorted_count==3:
				deliveries+=1
				_credit()
			else: _read()
		Mode.PLAY:
			game.pulse()
			till.display_board(game.levels(shimmer))
		Mode.RESULT:
			_credit()
		Mode.ROAM:
			match action:
				"counter": _talk()
				"quart","brush":
					loose=brush if action=="brush" else milk
					carried=copies[loose]
					carrying=true
					loose.hide()
					carried.show()
					if loose==brush:
						_remark("Whiskers has an understudy. Try the broom.")
					else:
						sounds.glass.position=milk.position
						sounds.glass.play()
						_remark("A quart of milk. Try not to wake the others.")
				"phone":
					_reach(action)
					ring=1.
					sounds.ring.play()
					_remark("A whisper on the wire. Try the ledger at the counter.",4.)
				"radiator":
					_reach(action)
				"broom":
					sweeping=1.
					_remark("CLATTER    /    Union rules. No amateurs." if carrying and loose==brush else "CLATTER    /    You missed a spot. It moved.")
				"milk":
					gossip=1.
					_remark("MILK    /    Shh. She's still awake.")
				"gus":
					_reach(action)
					firing=1.
					_remark("Gus bets a gumball the telephone knows.")
				"ice":
					_reach(action)
					_remark("On the ice slip, in pencil    /    Sort the ledger. Mind the drawer.",5.)
				"drop": _drop()

func _drop() -> void:
	if not carrying: return
	carrying=false
	carried.hide()
	drop_time=0.
	var start := to_local(body.camera.global_position)
	drop_start=start+global_basis.inverse()*body.camera.global_basis*Vector3(.165,-.25,-.55)
	drop_end=to_local(body.global_position)
	drop_end.x=clampf(drop_end.x+.21,-.06,1.03)
	drop_end.z=clampf(drop_end.z-.29,-9.17,-1.23)
	drop_end.y=.089
	loose.show()

func _startle() -> void:
	if refractory>0. or mode!=Mode.ROAM: return
	pending_spike+=1.

func _wake() -> void:
	sleep=.06
	awake=.55
	blink=0.
	dream=0.
	drowse_time=0.
	sounds.slap.play()
	for note in octave: note.stop()
	for can in cans: can.hide()
	_remark("Wide awake.",1.1)

func handle(event: InputEvent) -> bool:
	if not inside: return false
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else 0
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	if mode!=Mode.ROAM and (key in [KEY_Q,KEY_ESCAPE] or pad==JOY_BUTTON_B):
		_free()
		return true
	if Device.is_pause(event) or Device.is_escape(event): return false
	if key==KEY_F or pad==JOY_BUTTON_Y:
		_wake()
		return true
	if mode==Mode.ROAM and carrying and (key==KEY_Q or pad==JOY_BUTTON_B):
		_drop()
		return true
	if key in [KEY_E,KEY_ENTER] or event.is_action_pressed("interact") or Device.is_use(event) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (mode!=Mode.ROAM and key==KEY_SPACE):
		_accept()
		return true
	var dir := Vector2i.ZERO
	if mode in [Mode.TALK,Mode.SORT] and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: dir = Vector2i.UP
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: dir = Vector2i.DOWN
	if key in [KEY_A,KEY_LEFT] or pad==JOY_BUTTON_DPAD_LEFT: dir=Vector2i.LEFT
	if key in [KEY_D,KEY_RIGHT] or pad==JOY_BUTTON_DPAD_RIGHT: dir=Vector2i.RIGHT
	if key in [KEY_W,KEY_UP] or pad==JOY_BUTTON_DPAD_UP: dir=Vector2i.UP
	if key in [KEY_S,KEY_DOWN] or pad==JOY_BUTTON_DPAD_DOWN: dir=Vector2i.DOWN
	if dir!=Vector2i.ZERO:
		if mode==Mode.PLAY: game.steer(dir)
		elif mode in [Mode.TALK,Mode.SORT]:
			menu_slot=posmod(menu_slot+dir.x+dir.y,2 if mode==Mode.TALK else 3)
			_read()
	return mode!=Mode.ROAM

func _sight(at: Vector3, distance: float, tolerance: float) -> float:
	var line := at-eye
	var alignment := watching.dot(line.normalized())
	if line.length()>distance or alignment<tolerance: return -1.
	return alignment-.03*line.length()

func _targets() -> void:
	var offers := {
		"counter":[till.position,2.35,.73],
		"phone":[Vector3(-1.51,1.46,-7.45),2.62,.82],
		"radiator":[Vector3(-1.73,.63,-8.31),2.5,.83],
		"broom":[Vector3(-1.155,.85,-4.33),2.28,.84],
		"gus":[Vector3(1.38,1.42,-1.42),2.37,.77],
		"milk":[Vector3(-.52,1.17,-3.12),1.94,.87],
		"ice":[to_local(rear.slip.global_position)-Vector3.UP*.14,2.,.79]}
	if not carrying and drop_time<0.:
		offers.quart=[milk.position+Vector3.UP*.13,2.08,.78]
		offers.brush=[brush.position+Vector3.UP*.24,2.08,.84]
	var best := -1.
	action="drop" if carrying else ""
	for key in offers:
		var item: Array=offers[key]
		var score := _sight(item[0],item[1],item[2])
		if score>best:
			action=key
			best=score

func _focus(delta: float) -> void:
	counter_age+=delta
	var aim := global_transform*Transform3D(Basis(Vector3.UP,PI*.5),Vector3(.31,1.654,-2.097))
	var target := body.global_transform.affine_inverse()*aim
	var progress := smoothstep(.0,.52,counter_age)
	body.camera.transform=start_pose.interpolate_with(target,progress)
	body.camera.fov=lerpf(start_fov,51. if mode==Mode.PLAY else 52.,progress)
	# Reserve a margin for the occupied glove beside the foreground slip.
	if ledger.visible:
		var size := get_viewport().get_visible_rect().size
		var fraction := .50 if carrying else .66
		var width := 2.*.6825*tan(deg_to_rad(26.))*size.x/maxf(size.y,1.)
		ledger.scale=Vector3.ONE*minf(1.,fraction*width/.69)
	if mode!=Mode.PLAY: return
	move_age+=delta
	drift_age+=delta
	if drift_age>=.65:
		drift_age-=.65
		game.drift()
	if move_age>=.24:
		move_age-=.24
		game.step()
		shimmer=not shimmer
		till.display_board(game.levels(shimmer))
		sounds.tile.play()
		if "clear" in game.events:
			till.emote("hearts",.62)
			sounds.bell.play()
		game.events.clear()
	if game.over!="":
		mode=Mode.RESULT
		till.show_face()
		till.emote("worried")
		story.text="SHIFT OVER    •    %d columns cleared"%game.clears

func _trip(delta: float) -> void:
	# Sudden increases matter. A steady high level never chains collapses.
	var previous := spike
	spike=move_toward(spike,0.,delta*2.)
	refractory=maxf(0.,refractory-delta)
	if drawer_time>=0.:
		drawer_time-=delta
		drawer_out=smoothstep(.0,.074,drawer_time)*(1.-smoothstep(.44,.67,drawer_time))
		if drawer_time<=0.:
			drawer_time=-1.
			sounds.drawer.play()
			_startle()
	if eye.z< -7.54 and not pressure_cue:
		pressure_cue=true
		steam=1.
		sounds.hiss.play()
		_startle()
	var nearby := eye.distance_to(Vector3(-.55,1.25,-3.09))<2.37
	if nearby and _sight(Vector3(-.55,1.25,-3.09),2.5,.69)<0.:
		past_milk+=delta
		if past_milk>1.67:
			if gossip<.8:
				sounds.glass.position=quartet[0].position
				sounds.glass.play()
			gossip=1.
	elif nearby and past_milk>1.67:
		past_milk=0.
		sounds.glass.play()
		_startle()
	else: past_milk=0.
	spike+=pending_spike
	pending_spike=0.
	if (spike-previous)/maxf(delta,.016)>6. and refractory<=0.:
		if sleep>.6 and not carrying and street.house.open_case<6:
			street.house.dream(true)
			sleep=.12
			refractory=24.
		spike=0.

func _sleep(delta: float) -> void:
	sleep=minf(1.,sleep+delta*(.048 if eye.z< -4. else .021))
	if awake>0.: return
	if sleep>=1. and not carrying and street.house.open_case<6:
		street.house.dream(true)
		sleep=.12
		dream=0.
		return
	if sleep>.75:
		if drowse_time<=0.:
			blink=.4
			drowse_time=4.75
			for i in octave.size(): octave[i].play(i*.008)
		drowse_time-=delta
		dream=maxf(smoothstep(.75,.96,sleep),smoothstep(.0,.08,blink))
	blink=maxf(0.,blink-delta)
	if elapsed_inside>19. and not seen and deliveries==0:
		seen=true
		firing=1.
		_remark("Gus points to the telephone by the icebox.")

func advance(delta: float) -> void:
	if inside!=was_inside:
		was_inside=inside
		if not inside:
			if carrying: _drop()
			milk.position=Vector3(1.6,1.14,-4.796)
			brush.position=Vector3(-1.43,1.105,-5.31)
			milk.rotation=Vector3.ZERO
			brush.rotation=Vector3.ZERO
			reach_time=0.
			rear.flutter=0.
			gum.hide()
			firing=0.
			for note in octave: note.stop()
			drop_time=-1.
			overlay.hide()
			pressure_cue=false
			seen=false
			dream=0.
			sleep=.18
			elapsed_inside=0.
			music_clock=0.
			blink=0.
			drowse_time=0.
			gossip=0.
			past_milk=0.
			spike=0.
			pending_spike=0.
			drawer_time=-1.
			drawer_out=0.
			for sound in sounds.values(): sound.stop()
			sounds.bell.play()
		else:
			sounds.bell.play()
			music_clock=0.
			till.emote("sly",3.)
	if not inside and not close_by: return
	sample_cast(delta)
	music_clock+=delta
	mode_time+=delta
	thought_time-=delta
	pressed=maxf(0.,pressed-delta)
	awake=maxf(0.,awake-delta)
	steam=maxf(0.,steam-delta*.65)
	ring=maxf(0.,ring-delta*.45)
	fear=maxf(0.,fear-delta*4.)
	gossip=maxf(0.,gossip-delta*.83)
	firing=maxf(0.,firing-delta)
	sweeping=maxf(0.,sweeping-delta*.53)
	rear.flutter=maxf(0.,rear.flutter-delta*1.7)
	if reach_time>0.:
		var before:=reach_time
		reach_time=maxf(0.,reach_time-delta)
		if before>.36 and reach_time<=.36:
			if reach=="ice": rear.flutter=1.
			elif reach=="radiator":
				steam=1.
				sounds.hiss.play()
				_startle()
	rear.sample(age,steam,ring)
	var train := smoothstep(40.,43.,fmod(elapsed_inside,45.))*(1.-smoothstep(44.,45.,fmod(elapsed_inside,45.)))
	stock.sample(age,dream,train)
	if not inside: return
	if floori(elapsed_inside*2.1)!=floori((elapsed_inside+delta)*2.1):
		sounds.tick.pitch_scale=1.02 if floori(elapsed_inside*2.1)%2 else .87
		sounds.tick.play()
	if train>0. and not sounds.el.playing: sounds.el.play()
	sounds.el.volume_db=lerpf(-54.,-6.,train)
	if train<=0. and sounds.el.playing: sounds.el.stop()
	elapsed_inside+=delta
	if drop_time>=0.:
		drop_time+=delta
		var amount := minf(1.,drop_time/.414)
		loose.position=drop_start.lerp(drop_end,amount*amount)
		loose.rotation.z=amount*PI*.5
		if amount>=1.:
			if loose==milk:
				sounds.glass.position=milk.position
				sounds.glass.play()
			else: sounds.slap.play()
			drop_time=-1.
	if mode!=Mode.ROAM:
		_focus(delta)
	else:
		_targets()
		_trip(delta)
		if mode==Mode.ROAM: _sleep(delta)
	var darkness := smoothstep(.75,1.,sleep)*.42
	var closing := sin(PI*clampf(blink/.4,0.,1.))
	overlay.visible=mode==Mode.ROAM and (darkness>0. or blink>0.)
	if overlay.visible: eyelids.set_shader_parameter("weight",lerpf(darkness,1.,closing))

func prompt() -> String:
	var use := Device.pick("E","A")
	var back := Device.pick("Q","B")
	var wake := Device.pick("F","Y")
	if not inside: return "Half Baked Grocery   •   Walk in"
	match mode:
		Mode.TALK,Mode.SORT:
			return (
				Device.pick("A / D or wheel", "D-pad")
				+ "   Pick   •   "
				+ Device.pick("E or click", "A")
				+ "   OK   •   "
				+ back
				+ "   Back"
			)
		Mode.PLAY:
			return (
				Device.pick("WASD", "D-pad")
				+ "   Steer   •   "
				+ use
				+ "   Turn and drop   •   "
				+ back
				+ "   Leave"
			)
		Mode.RESULT: return use+"   Play again     •     "+back+"   Leave"
	var names := {
		"counter": "Talk to Tally",
		"quart": "Take milk",
		"brush": "Take feather duster",
		"drop": "Put down duster" if loose == brush else "Put down milk",
		"ice": "Read the ice slip",
		"broom": "Tap the broom",
		"phone": "Listen to the phone",
		"radiator": "Tap pipe",
		"gus": "Ask Gus",
		"milk": "Listen to the milk"
	}
	var text := (
		"%s    %s" % [use, names[action]]
		if action in names
		else "Look at the till   •   " + use + "   Ask Tally for a job"
	)
	if carrying and action!="drop": text+="    •    "+back+"   Put down"
	if thought_time>0.: text=thought+"     •     "+text
	if sleep>.68: text+="     •     "+wake+"   Tap cheeks to wake up"
	return text
