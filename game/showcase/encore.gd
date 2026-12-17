extends Node3D
const Thresholds := preload("res://showcase/arcade_thresholds.gd")
## The post-set promenade borrows the already resident Vantry Arcade. All
## fixtures and the two passing figures belong to this visit alone.
const Device := preload("res://showcase/input_device.gd")
const Preferences := preload("res://showcase/preferences.gd")
const Counter := preload("res://showcase/encore_counter.gd")
const Walker := preload("res://scripts/characters/orison_v2_resident_presentation.gd")
const Shifts := preload("res://showcase/neighbour_shifts.gd")
const START := Vector3(15.02,.05,56.8)
var MARKS := [Vector3(12.38,0,51.48),Vector3(15.62,0,50.84),Vector3(15.62,0,39.88),Vector3(12.38,0,47.53),
	Vector3(15.62,0,45.34),Vector3(15.62,0,55.38),Vector3(12.38,0,41.12)]
var TITLES := ["Wyrm Stack","Listen to records","Photo booth","Hushbreakers","The Gilded Moth","Run the Car","Postmaster’s Trial"]
const FAMILIES := ["Wyrm","Radio","Photo","Hush","Moth","Lift","Postman"]
const PLATES := [1.573,1.065,1.127,1.633,1.661,1.661,1.661]
const HEIGHTS := [2.04,1.8,2.11,2.13,2.08,2.10,2.07]
const TINTS := [Color("#17ab8c"),Color("#dd6719"),Color("#db3541"),Color("#9453d6"),
	Color("#ab4929"),Color("#e69b32"),Color("#178868")]
var post: Node
var player: PlayerController
var home: Transform3D
var eye: Transform3D
var counter: Counter
var ink_hall: Node
var prize_booth
var shops = preload("res://showcase/shop_row.gd").new()
var target := -1
var sign_index := -1
var frontage
var connected_front := false
var front_label: Label3D
var front_guard: StaticBody3D
var walkers: Array[AnimatedResident] = []
var attract := preload("res://showcase/cabinet_attract.gd").new()
var age := 0.
var theatres: Array[Control] = []
var bill: Dictionary
var bill_time := 0.
var house_bill := Label.new()
var following_game := false
var rain_layer := false
var arrivals := PackedStringArray()

func prepare(host: Node, from_street := false) -> bool:
	post = host
	player = post.player
	var passage: Node3D = post.world.passage_region
	if not is_instance_valid(passage) or not passage.cell_nodes.has("passage"): return false
	global_transform = passage.global_transform
	if not passage.has_node("StreetGallery"):
		var gallery := preload("res://showcase/gallery.gd").new()
		gallery.name = "Gallery"
		add_child(gallery)
		if not gallery.install(passage): return false
	frontage = passage.get_node_or_null("StreetGallery")
	if not frontage:frontage=get_node("Gallery")
	var guards := StaticBody3D.new()
	add_child(guards)
	# The native demising walls now bound the shops. Keep the street vestibule.
	var connected := from_street or _street_open()
	connected_front = connected
	if connected:
		for x in [10.86,17.14]:
			post._wall(guards,Vector3(x,1.5,33.5),Vector3(.12,4.,10.9))
		for x in [11.72,16.28]:
			post._wall(guards,Vector3(x,.48,38.8),Vector3(1.60,1.,.10))
		for x in [11.38,16.62]:
			post._wall(guards,Vector3(x,1.5,27.55),Vector3(2.12,4.,.1))
	else:
		post._wall(guards,Vector3(14,1.5,38.8),Vector3(7,4,.1))
	add_child(shops)
	shops.install(passage)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/station.glb"),"",state) != OK: return false
	var station := doc.generate_scene(state) as Node3D
	if not station: return false
	var boxes: Array[Node3D] = []
	var screens := {}
	for i in MARKS.size():
		var box := Node3D.new()
		box.name = FAMILIES[i]
		add_child(box)
		boxes.append(box)
		box.position = MARKS[i]
		box.rotation.y = PI*.5 if MARKS[i].x < 14. else -PI*.5
		post._wall(guards,MARKS[i]+Vector3.UP*HEIGHTS[i]*.5,Vector3(.61,HEIGHTS[i],.85))
		_label(box,TITLES[i].to_upper(),PLATES[i],.278,Color("#23150f"),.00073 if i>=4 else .00084)
		_light(box,Vector3(0,1.56,.64),Color("#ffdbad"),.58,1.8)
	for part: MeshInstance3D in station.find_children("*","MeshInstance3D",true,false):
		var fields := str(part.name).split("_",true,1)
		var i := FAMILIES.find(fields[0])
		var slot := fields[1]
		if slot.begins_with("Screen_"):
			screens[i] = part
			part.reparent(boxes[i],false)
			continue
		if i>=4 and slot.get_slice("_",0) in ["Car","Head","Stamp","Weight"]:
			slot = slot.split("_",true,1)[1]
		var key := slot.trim_prefix("Enamel_").trim_prefix("Glow_")
		var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.uv1_scale = Vector3.ONE / float(MatLib.SETS[key][3])
		mat.normal_scale = .12
		mat.roughness = .44
		part.material_override = mat
		if i >= 0:
			if slot.begins_with("Enamel_"): mat.albedo_color = TINTS[i]
			if slot.begins_with("Glow_"):
				mat.emission_enabled = true
				mat.emission = Color("#ffda9e")
				mat.emission_energy_multiplier = .7
			part.reparent(boxes[i],false)
			continue
		var is_post := fields[0] == "Post"
		if not is_post: mat.albedo_color = Color("#9d1e37")
		for z in [38.8]:
			for slot_no in (5 if is_post else 4):
				# Leave the two centre spans clear between the end posts.
				if slot_no == 2 or (not is_post and slot_no == 1): continue
				var rail := part.duplicate() as MeshInstance3D
				add_child(rail)
				rail.position = Vector3(10.96+slot_no*1.52,0,z)
	station.free()
	bill = post.world.programme
	var works := preload("res://showcase/arcade_works.gd").new()
	add_child(works)
	if not works.load_stock(): return false
	for entry in bill.machines:
		var at: Vector3 = preload("res://showcase/programme.gd").BAYS[entry.bay]
		var machine := Node3D.new()
		machine.name = "Guest_"+entry.id
		add_child(machine)
		machine.position = at
		machine.rotation.y = PI*.5 if at.x<14. else -PI*.5
		var pivot := MeshInstance3D.new()
		machine.add_child(pivot)
		screens[MARKS.size()] = pivot
		_light(machine,Vector3(0,1.56,.64),Color("#ffdbad"),.58,1.8)
		if entry.game=="pinball":
			post._wall(guards,at+machine.basis*Vector3(0,.9,.1),Vector3(1.10,1.8,.84))
		else:
			post._wall(guards,at+Vector3.UP*1.04,Vector3(.64,2.08,.88))
		var plate := _label(machine,"•   VISITING   •",2.14,.30,Color("#ffdb78"),.0017)
		plate.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		plate.outline_size = 14
		plate.no_depth_test = false
		_light(machine,Vector3(0,2.12,.24),Color("#ffd074"),1.25,1.2)
		MARKS.append(at)
		TITLES.append(entry.title)
	for i in 5:
		for side in [-1,1]:
			var tone := Color("#ffcc8a") if side < 0 else Color("#ffdeba")
			_light(self,Vector3(14+side*2.1,2.7,40.7+3.75*i),tone,.85,4.)
	counter = Counter.new()
	add_child(counter)
	counter.setup(post)
	counter.mount_skills(screens)
	var exhibition := passage.get_node_or_null("StreetGallery")
	if not exhibition: exhibition = get_node_or_null("Gallery")
	if exhibition:
		counter.machines[0].print_solved.connect(exhibition.stamp)
	for machine in counter.machines: works.attach(machine,"penny","")
	for i in bill.machines.size():
		var guest
		if bill.machines[i].game=="lily":
			guest = preload("res://showcase/lily_midway.gd").new()
			if bill.machines[i].bay == "east":
				counter.midway_mode = Counter.MOTH + counter.machines.size()
			theatres.append(guest)
		elif bill.machines[i].game=="pinball":
			guest = preload("res://showcase/paper_jam.gd").new()
			if bill.machines[i].bay == "west":
				counter.paper_mode = Counter.MOTH + counter.machines.size()
		else:
			guest = preload("res://showcase/guest_cabinet.gd").new()
		counter.machines.append(guest)
		guest.install(counter,screens[FAMILIES.size()+i],bill.machines[i])
		works.attach(guest,bill.machines[i].game,bill.machines[i].title)
	if post.get_parent().get_parent().get("stand") != null:
		var at := Vector3(12.38, 0, 50.22)
		var cabinet := Node3D.new()
		cabinet.name = "Relevo"
		add_child(cabinet)
		cabinet.position = at
		cabinet.rotation.y = PI * .5
		post._wall(guards, at + Vector3(.07, 1.02, 0), Vector3(.78, 2.04, .96))
		_light(cabinet, Vector3(0, 1.53, .79), Color("#ffdeb2"), .76, 1.85)
		var ring := preload("res://showcase/relevo.gd").new()
		counter.relevo_mode = MARKS.size()
		MARKS.append(at)
		TITLES.append("¡Relevo!   ·   Lucha libre   ·   1–4")
		counter.machines.append(ring)
		ring.stage(counter, cabinet, works)
		var pier := Vector3(15.62, 0, 49.45)
		var booth := Node3D.new()
		booth.name = "Orbit"
		add_child(booth)
		booth.position = pier
		booth.rotation.y = -PI * .5
		post._wall(guards, pier + Vector3.UP, Vector3(.68, 2., .9))
		_light(booth, Vector3(0, 1.65, .63), Color("#ffe4bc"), .8, 1.8)
		var orbit := preload("res://showcase/ring_toss.gd").new()
		counter.ring_mode = MARKS.size()
		MARKS.append(pier)
		TITLES.append("Brass Orbit   ·   Ring toss   ·   1–4")
		counter.machines.append(orbit)
		orbit.stage(counter, booth, works)
	add_child(attract)
	attract.setup(counter,screens)
	works.signals(counter,screens,boxes,attract)
	add_child(counter.controls)
	counter.controls.install(counter,works)
	return true

func _label(box: Node3D, words: String, y: float, z: float, tint: Color, pixel: float) -> Label3D:
	var label := Label3D.new()
	box.add_child(label)
	label.position = Vector3(0,y,z)
	label.pixel_size = pixel
	label.text = words
	label.font_size = 54
	label.modulate = tint
	label.outline_size = 0
	label.double_sided = false
	return label

func _light(parent: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	parent.add_child(lamp)
	lamp.position = at
	lamp.light_color = tint
	lamp.light_specular = .06
	lamp.light_energy = energy
	lamp.omni_range = reach

const TARDI_MARK := Vector3(11.84,0,45.47)

func _lamp_pool() -> void:
	# A flush enamel inlay gives the transparent membrane a dark field.
	# Leave the centre quiet. The feet need contrast through the glass.
	var pool := Node3D.new()
	add_child(pool)
	pool.position=TARDI_MARK
	pool.name="SpecimenMedallion"
	var heights := [.003,.004,.005,.006,.007]
	var radii := [.714,.7,.667,.626,.619]
	var colours := ["946534","171d32","225157","d29955","10172a"]
	for i in radii.size():
		var disk := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.radial_segments=64
		shape.top_radius=radii[i]
		shape.bottom_radius=radii[i]
		shape.height=.001
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color=Color(colours[i])
		enamel.roughness=.79
		enamel.metallic_specular=.12
		disk.mesh=shape
		disk.material_override=enamel
		disk.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.add_child(disk)
		disk.position.y=heights[i]
	var lamp := SpotLight3D.new()
	pool.add_child(lamp)
	lamp.light_color=Color("74dcff")
	lamp.light_specular=.39
	lamp.light_energy=1.32
	lamp.spot_range=1.48
	lamp.spot_angle=34.
	lamp.light_cull_mask|=(1<<14)|(1<<17)|(1<<25)
	lamp.position=Vector3(-.57,.56,.41)
	lamp.look_at(pool.global_position,Vector3.UP)

func furnish() -> void:
	front_label = _label(self, "STREET" if connected_front else "HARUKIYA", 2.45, 38.95,
			Color("#82ffea") if connected_front else Color("#ffbc86"), .005)
	front_label.position.x = 14.
	front_label.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	front_label.outline_size = 10
	post.hud.add_child(house_bill)
	house_bill.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	house_bill.offset_top = 18
	house_bill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	house_bill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	house_bill.add_theme_font_size_override("font_size",19)
	house_bill.add_theme_color_override("font_color",Color("#ffedbf"))
	house_bill.add_theme_constant_override("outline_size",5)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#140d20df")
	panel.content_margin_top = 7
	panel.content_margin_bottom = 7
	house_bill.add_theme_stylebox_override("normal",panel)
	preload("res://showcase/world_prompt.gd").mount(house_bill)
	_lamp_pool()
	for id: String in ["peter_wren","evelyn_marsh"]:
		var actor := Walker.new()
		actor.owns_resident_interaction = false
		actor.externally_driven = true
		actor.setup(id.capitalize(),id,"",CastBodies.model_for(id))
		add_child(actor)
		if actor.cast_body == null or not actor.cast_body.wear(post.world.VenueGuest.EVENING_CLOTHES[id]):
			actor.queue_free()
			continue
		preload("res://showcase/supper_club.gd").dress(actor.cast_body)
		walkers.append(actor)

func park() -> void:
	house_bill.hide()
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED

func enter(from_street := false) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	shops.admit()
	age = 0.
	target = -1
	sign_index = -1
	frontage.read_until = 0.
	# Direct arcade launches never create the street. Resolve this only
	# when admitting the visitor, after the roof has chosen its route.
	if connected_front and not _street_open() and not front_guard:
		front_guard=StaticBody3D.new()
		add_child(front_guard)
		post._wall(front_guard,Vector3(14,1.5,38.8),Vector3(7,4,.1))
		front_label.text="HARUKIYA"
		front_label.modulate=Color("#ffbc86")
	# The glass canopy shelters the promenade. The camera owns the near-field
	# particle layer, so keep the active sky and restore its visibility on exit.
	rain_layer = player.camera.get_cull_mask_value(19)
	player.camera.set_cull_mask_value(19,false)
	bill_time = 0.
	arrivals.clear()
	for entry in bill.machines:
		var at: Vector3 = preload("res://showcase/programme.gd").BAYS[entry.bay]
		var side := "On your right" if (at.x>14.) != from_street else "On your left"
		arrivals.append("%s   %s"%[side,entry.title])
	house_bill.text = "Visiting machines    ·    "+"     /     ".join(arrivals)
	home = player.global_transform
	eye = player.camera.transform
	if from_street:
		player.global_transform = Transform3D(global_basis.rotated(Vector3.UP,PI),to_global(Vector3(14.,.05,40.25)))
	else:
		player.global_transform = Transform3D(global_basis,to_global(START))
	player.camera.transform = Transform3D(Basis(Vector3.RIGHT,.18),Vector3.UP*PlayerController.STANDING_EYE)
	player.mouse_released = false
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	get_viewport().gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	post.hud.show()
	post.reticle.show()
	post.song_hint.hide()
	post.creatures.arcade_floor = to_global(TARDI_MARK+Vector3.UP*.0075)
	if post.escort:
		post.escort.narrow = true
		post.escort.reappear()
	_passers(0.)

func _passers(delta: float) -> void:
	age += delta
	var demo = post.get_parent().get_parent()
	var shared := Shifts.shared_time(demo)
	var visitors = demo.neighbourhood_walkers("arcade") if shared >= 0. else []
	for i in walkers.size():
		var actor := walkers[i]
		var chat := bool(actor.get_meta("shift_chat",false))
		var clock := float(actor.get_meta("promenade",age-delta))
		if shared >= 0.:
			if delta == 0. or not actor.has_meta("promenade"):
				clock = shared
			elif not chat:
				clock = Shifts.rejoin(clock, shared, 28., delta)
		elif not chat:
			clock += delta
		actor.set_meta("promenade",clock)
		var cycle := fmod(clock+3.+i*14.,28.)
		var t := fmod(cycle,14.)
		var z := lerpf(41.8,53.2,minf(t/12.,1.))
		var yaw := 0. if cycle<14. else PI
		if cycle>=14.: z = 95.-z
		var side := -1. if i==0 else 1.
		var base := 14.+.86*side
		var viewer := to_local(player.global_position)
		var passing := Shifts.closest(
			to_global(Vector3(base, 0., z)), player.global_position, visitors
		)
		var nearest := to_local(passing)
		var gap := absf(nearest.z - z)
		var toward := global_basis.inverse()*-player.camera.global_basis.z
		# Yield before entering the player's view of the cabinet, including
		# when the visitor stops to read the marquee without taking a seat.
		var pass_by := 1.-smoothstep(1.05,1.65,absf(nearest.x-base))
		var looking := smoothstep(.42,.88,toward.x*side)*smoothstep(-.95,-.4,(viewer.x-14.)*side)
		var avoid := pass_by * (1. - smoothstep(1.15, 2.65, gap))
		var lane := clampf(nearest.x-side*1.55,13.11,14.89)
		var target_x := lerpf(base,lane,avoid)
		var clear_lens := looking * (1. - smoothstep(1.15, 2.65, absf(viewer.z - z)))
		if clear_lens > avoid:
			target_x = lerpf(base, clampf(viewer.x-side*1.55,13.11,14.89), clear_lens)
		if side<0. and is_instance_valid(ink_hall):
			# Yield to the companion's whole walking oval and macro lens.
			var around := 1.-smoothstep(.84,1.94,absf(z-45.47))
			target_x=maxf(target_x,lerpf(base,13.55 if post.creatures.is_open() else 12.66,around))
			var clearance: float = maxf(ink_hall.chair_out,float(ink_hall.offered()))*(1.-smoothstep(.84,2.26,absf(z-46.15)))
			target_x=maxf(target_x,lerpf(base,13.63,clearance))
		var x := move_toward(actor.position.x,target_x,delta*3.5) if delta>0. else target_x
		actor.position = Vector3(x,0,z)
		actor.visible = Vector2(viewer.x-x,viewer.z-z).length() > .88 and (counter.mode<0 or absf(z-MARKS[counter.mode].z)>1.26)
		# The seated eye can be further out than the standing player.
		# Bend this aisle's path around the whole viewing cone, even if
		# the visitor pressed E from the middle of the gallery.
		if counter.mode>=0 and counter.mode!=Counter.PHOTO:
			var bay:Vector3 = MARKS[counter.mode]
			if (bay.x-14.)*side>0.:
				var clearance := 1.-smoothstep(1.05,2.35,absf(z-bay.z))
				actor.position.x = lerpf(actor.position.x,14.+.26*side,clearance)
		var last_yaw := actor.rotation.y
		actor.rotation.y = lerp_angle(yaw,side*PI*.5,smoothstep(11.65,12.5,t))
		actor.rotation.y = lerp_angle(actor.rotation.y,yaw+PI,smoothstep(13.25,14.,t))
		if chat:
			actor.rotation.y = last_yaw
		actor.set_route_motion(t<12. and not chat,0.,.95)
		Shifts.gesture(actor,t<12. and not chat,chat,"gallery",player.global_position,delta)

func _street_open() -> bool:
	return is_instance_valid(post.get_parent().get_parent().street_scene)

func leave(to_street := false) -> void:
	shops.depart()
	counter.close()
	player.camera.set_cull_mask_value(19,rain_layer)
	counter.music.stop()
	counter.current = -1
	park()
	if post.creatures.is_open(): post.creatures._close()
	post.creatures.arcade_floor = Vector3.INF
	if post.escort: post.escort.withdraw()
	player.global_transform = home
	player.camera.transform = eye
	post.encore = null
	if to_street and _street_open():
		post.get_parent().get_parent().return_to_street()
	else:
		post.show_floor()

func gesture() -> String:
	if counter.mode >= 0: return "cabinet" if counter.controls.visible else "menu"
	if post.creatures.is_open(): return "inspect"
	if shops.pose != "": return shops.pose
	if is_instance_valid(ink_hall):
		if ink_hall.pull>.01:return "chair"
		if ink_hall.offered():return "point"
	return "point" if target >= 0 or sign_index>=0 else "idle"

func _aim() -> int:
	if shops.inside(to_local(player.global_position)): return -1
	var camera := player.camera
	var forward := -camera.global_basis.z
	var best := -1
	var error := INF
	var nearest := INF
	for i in MARKS.size():
		var to := to_global(MARKS[i]+Vector3.UP*1.31) - camera.global_position
		var depth := forward.dot(to)
		if (MARKS[i].x-14.)*(to_local(camera.global_position).x-MARKS[i].x)>.0: continue
		if depth <= 0. or depth >= 3.3: continue
		var miss := (to-forward*depth).length()
		if miss >= .56: continue
		var angle := miss / depth
		if angle < error or (is_equal_approx(angle,error) and depth < nearest):
			best = i
			error = angle
			nearest = depth
	return best

func walk(delta: float) -> void:
	_passers(delta)
	if counter.mode >= 0 or post.creatures.is_open():
		post.hud.hide()
		return
	post.hud.show()
	for theatre in theatres:
		var glass: MeshInstance3D = theatre.get("plate")
		if player.camera.is_position_in_frustum(glass.to_global(Vector3(0,1.295,.295))):
			theatre.call("exhibit",delta)
	player.apply_look_rate(Input.get_vector("look_left","look_right","look_up","look_down"),delta*Preferences.gain())
	var at := to_local(player.global_position)
	var linked := _street_open()
	if linked and Thresholds.outside(at):
		var feet := player.global_transform
		var gaze := player.camera.transform
		var momentum := player.velocity
		leave(true)
		player.global_transform = feet
		player.camera.transform = gaze
		player.velocity = momentum
		player.reset_physics_interpolation()
		return
	if at.y < -1 or not shops.contains(at,linked):
		player.global_position = to_global(START)
		player.velocity = Vector3.ZERO
	var heading := (-player.global_basis.z).dot(global_basis.z)
	var front_exit := not linked and absf(at.x-14.) < 1.38 and at.z < 39.65 and heading < -.6
	var rear_exit := at.z > 56.95 and at.z < 57.62 and absf(at.x-START.x) < .46 and heading > .6
	if age > .35 and (front_exit or rear_exit) and Input.is_action_pressed("move_forward"):
		leave(front_exit and _street_open())
		return
	shops.walk(at,delta)
	target = _aim()
	frontage.read_until=maxf(0.,frontage.read_until-delta)
	sign_index=frontage.sightline(player.camera) if target<0 else -1
	house_bill.visible = not following_game and not arrivals.is_empty() and at.z>37. and at.z<42. and heading>.5 and target<0 and sign_index<0 and shops.hint=="" and bill_time<5.3
	if house_bill.visible:
		bill_time += delta
		house_bill.modulate.a = 1.-smoothstep(3.8,5.3,bill_time)
	var hint := "Vantry Arcade   ·   %s   ·   %d machines" % [bill.edition, MARKS.size()]
	if target >= 0:
		hint = Device.pick("E or click   ·   ","A   ·   ")+TITLES[target]
		var link = counter.club_game(target)
		if link:
			if link.display:
				hint += "   ·   " + link.display + "   ·   Step up free"
			else:
				hint += "   ·   Team of 2–4 free   ·   Play here 1¢"
		elif target!=Counter.RECORDS and post.get_parent().get_parent().get("errands")!=null: hint+="   ·   1¢"
	elif post.creatures.aim_target() == "Tardi":
		hint = Device.pick("E or click","A")+"   ·   Tardi"
	elif is_instance_valid(ink_hall) and ink_hall.offered():
		hint = Device.pick("E or click","A")+"   ·   Pull up a chair"
	elif sign_index>=0:
		hint=frontage.sign_hint(sign_index,post.world.passage_region.finish.hours_director,Device.pick("E or click","A"))
	elif not post.creatures.floor_movement_hint().is_empty():
		hint = post.creatures.floor_movement_hint()
	elif (at.z < 41. and heading < -.5) or (at.z > 55. and at.z < 57.62 and absf(at.x-START.x)<.46 and heading > .5):
		hint = "Street" if at.z < 41. and _street_open() else "Harukiya"
	elif following_game:
		# Keep local interactions and exits, but do not advertise another machine.
		hint = ""
	elif counter.current >= 0:
		hint = str(counter.catalog[counter.tracks[counter.current]].title)
	elif absf(at.x-14.)<1.2 and absf(heading)>.8 and not arrivals.is_empty() and not house_bill.visible and at.z>37. and at.z<55. and player.camera.global_basis.z.y<.45:
		var nearby := 7
		for slot in range(8, 7 + bill.machines.size()):
			if at.distance_to(MARKS[slot])<at.distance_to(MARKS[nearby]): nearby = slot
		var toward: Vector3 = player.camera.to_local(to_global(MARKS[nearby]+Vector3.UP*1.31))
		hint = "Visiting   •   "+TITLES[nearby]+"    "+("behind you" if toward.z>0 else ("to your left" if toward.x<0 else "to your right"))
	if is_instance_valid(prize_booth) and prize_booth.focused(player):
		var count: int = prize_booth.kiosk.bank.balance
		var total := "1 ticket" if count == 1 else "%d tickets" % count
		hint = Device.pick("E","A") + "   Pick a prize   ·   " + total
		house_bill.hide()
	post.hint.text = shops.hint if shops.hint != "" else hint

func pause() -> void:
	if get_tree().paused: return
	var demo = post.get_parent().get_parent()
	demo.show_pause_menu(leave,"Back to Harukiya")
	if counter.mode >= Counter.MOTH:
		counter.machines[counter.mode-Counter.MOTH].drag = false
		demo.pause_card.previous_mouse = Input.MOUSE_MODE_VISIBLE
	else:
		demo.pause_card.previous_mouse = Input.MOUSE_MODE_CAPTURED

# Club guests can step up to the glass without buying a solo credit.
# Once paid, retries during the same visit remain free as in normal play.
func _solo_game(purse: Node, which: int) -> bool:
	if not purse.pay(which):
		if purse.pennies > 0:
			counter.save_error_until = Time.get_ticks_msec() + 2100
		return false
	counter.save_error_until = 0
	counter.solo_credit = Callable()
	return true

func handle(event: InputEvent) -> bool:
	Device.observe(event)
	if counter.mode == Counter.HUSH:
		if counter.result!="" and (Device.is_escape(event) or Device.is_pad_back(event) or Device.is_pause(event)):
			counter.close()
			return true
		counter.handle(event)
		return true
	if Device.is_pause(event):
		pause()
		return true
	if counter.mode >= 0:
		counter.handle(event)
		return true
	if post.creatures.is_open(): return post.creatures.handle_overlay_input(event)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look(event.screen_relative*Preferences.gain())
		return true
	if not event.is_pressed() or event.is_echo(): return false
	if shops.studio and shops.studio.navigate(event): return true
	if Device.is_escape(event):
		pause()
	elif _street_open() and (event is InputEventKey and event.physical_keycode == KEY_Q or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y):
		leave(true)
	elif Device.is_pad_back(event):
		# A second Back after leaving a machine must not leave the hall.
		return true
	elif event is InputEventKey and event.physical_keycode == KEY_R or event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_SHOULDER:
		leave()
	elif Device.is_use(event) or event.is_action_pressed("interact") or event is InputEventKey and event.physical_keycode == KEY_E or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(prize_booth) and prize_booth.focused(player):
			prize_booth.kiosk.browse(true)
			return true
		if shops.use(): return true
		target = _aim()
		if target >= 0:
			var purse = post.get_parent().get_parent().get("errands")
			if counter.club_game(target) and purse != null:
				counter.solo_credit = _solo_game.bind(purse, target)
				counter.open(target)
			elif purse != null and target == Counter.HUSH and purse.pennies > 0:
				# A failed launch never debits the saved wallet.
				counter.open(target)
				if counter.result == "" and not purse.pay(target):
					counter.close()
			elif purse == null or purse.pay(target):
				counter.open(target)
		elif post.creatures.aim_target() == "Tardi": post.creatures.interact()
		elif is_instance_valid(ink_hall) and ink_hall.offered(): ink_hall.invite()
		else:
			sign_index=frontage.sightline(player.camera)
			if sign_index>=0:frontage.read_sign(sign_index)
	else: return false
	return true

