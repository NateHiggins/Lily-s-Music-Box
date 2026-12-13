extends Node3D
## The post-set promenade borrows the already resident Vantry Arcade. All
## fixtures and the two passing figures belong to this visit alone.
const Device := preload("res://showcase/input_device.gd")
const Preferences := preload("res://showcase/preferences.gd")
const Counter := preload("res://showcase/encore_counter.gd")
const Walker := preload("res://scripts/characters/orison_v2_resident_presentation.gd")
const START := Vector3(13.75,.05,56.8)
var MARKS := [Vector3(11.26,0,51.66),Vector3(16.74,0,51.1),Vector3(16.74,0,40.7),Vector3(11.26,0,47.72),
	Vector3(16.74,0,45.34),Vector3(16.74,0,55.38),Vector3(11.26,0,55.21)]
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
var tardi_home: Vector3
var counter: Counter
var target := -1
var walkers: Array[AnimatedResident] = []
var attract := preload("res://showcase/cabinet_attract.gd").new()
var age := 0.
var theatres: Array[Control] = []
var bill: Dictionary

func prepare(host: Node) -> bool:
	post = host
	player = post.player
	var passage: Node3D = post.world.passage_region
	if not is_instance_valid(passage) or not passage.cell_nodes.has("passage"): return false
	global_transform = passage.global_transform
	var gallery := preload("res://showcase/gallery.gd").new()
	gallery.name = "Gallery"
	add_child(gallery)
	if not gallery.install(passage): return false
	var guards := StaticBody3D.new()
	add_child(guards)
	# Only the two cross passages lead out of the show. Keep the shop
	# leaves and window collision in their original frames.
	for z in [38.8,57.55]:
		post._wall(guards,Vector3(14,1.5,z),Vector3(7,4,.1))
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
		for z in [38.8,57.55]:
			for slot_no in (5 if is_post else 4):
				var rail := part.duplicate() as MeshInstance3D
				add_child(rail)
				rail.position = Vector3(10.96+slot_no*1.52,0,z)
	station.free()
	bill = post.world.programme
	# Extra bays borrow the Moth chassis before its glass is connected.
	# Mesh resources are shared, but each cabinet gets its own paint and input.
	for entry in bill.machines:
		var at: Vector3 = preload("res://showcase/programme.gd").BAYS[entry.bay]
		var machine := Node3D.new()
		machine.name = "Guest_"+entry.id
		add_child(machine)
		machine.position = at
		machine.rotation.y = PI*.5 if at.x<14. else -PI*.5
		var tint := Color("#bc334e") if entry.game=="tram" else Color("#46359a")
		if entry.game=="pinball": tint = Color("#a32c2c")
		if entry.game=="lily": tint = Color("#0e796e")
		for original in boxes[Counter.MOTH].get_children():
			if not original is MeshInstance3D: continue
			var part := original.duplicate() as MeshInstance3D
			machine.add_child(part)
			if original==screens[Counter.MOTH]:
				screens[MARKS.size()] = part
			elif entry.game in ["lily","pinball"] and "Glow_" in part.name:
				part.material_override = original.material_override.duplicate()
				part.material_override.emission = Color("#92ffde") if entry.game=="lily" else Color("#ffc47b")
			elif "Enamel_" in part.name or "wood_dark" in part.name:
				part.material_override = original.material_override.duplicate()
				part.material_override.albedo_color = Color("#164746") if entry.game=="pinball" and "wood_dark" in part.name else tint
		_label(machine,entry.title.to_upper(),1.661,.278,Color("#23150f"),.00074)
		_light(machine,Vector3(0,1.56,.64),Color("#ffdbad"),.58,1.8)
		post._wall(guards,at+Vector3.UP*1.04,Vector3(.61,2.08,.85))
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
	for i in bill.machines.size():
		var guest
		if bill.machines[i].game=="lily":
			guest = preload("res://showcase/lily_midway.gd").new()
			theatres.append(guest)
		elif bill.machines[i].game=="pinball":
			guest = preload("res://showcase/paper_jam.gd").new()
		else:
			guest = preload("res://showcase/guest_cabinet.gd").new()
		counter.machines.append(guest)
		guest.install(counter,screens[FAMILIES.size()+i],bill.machines[i])
	add_child(attract)
	attract.setup(counter,screens)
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

func enter() -> void:
	home = player.global_transform
	eye = player.camera.transform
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
	tardi_home = post.creatures.specimen_floor
	post.creatures.specimen_floor = to_global(Vector3(11.45,0,45.4))
	_light(self,Vector3(11.8,.65,45.4),Color("#ffe3bc"),.8,1.55)
	if post.escort:
		post.escort.narrow = true
		post.escort.reappear()
	for id: String in ["peter_wren","evelyn_marsh"]:
		var actor := Walker.new()
		actor.owns_resident_interaction = false
		actor.externally_driven = true
		actor.setup(id.capitalize(),id,"",CastBodies.model_for(id))
		add_child(actor)
		if actor.cast_body == null or not actor.cast_body.wear(post.world.VenueGuest.EVENING_CLOTHES[id]):
			actor.queue_free()
			continue
		walkers.append(actor)
	_passers(0.)

func _passers(delta: float) -> void:
	age += delta
	for i in walkers.size():
		var actor := walkers[i]
		var cycle := fmod(age+3.+i*14.,28.)
		var t := fmod(cycle,14.)
		var z := lerpf(41.8,53.2,minf(t/12.,1.))
		var yaw := 0. if cycle<14. else PI
		if cycle>=14.: z = 95.-z
		var side := -1. if i==0 else 1.
		actor.position = Vector3(14.+1.96*side,0,z)
		var viewer := to_local(player.global_position)
		var gap := absf(viewer.z-z)
		if gap < 1.75 and absf(viewer.x-actor.position.x) < .58:
			actor.position.x -= side*.78*(1.-smoothstep(.6,1.75,gap))
		actor.rotation.y = lerp_angle(yaw,side*PI*.5,smoothstep(11.65,12.5,t))
		actor.rotation.y = lerp_angle(actor.rotation.y,yaw+PI,smoothstep(13.25,14.,t))
		actor.set_route_motion(t<12.,0.,.95)

func leave() -> void:
	counter.close()
	if post.creatures.is_open(): post.creatures._close()
	post.creatures.specimen_floor = tardi_home
	if post.escort: post.escort.withdraw()
	player.global_transform = home
	player.camera.transform = eye
	post.encore = null
	post.show_floor()
	queue_free()

func gesture() -> String:
	if counter.mode >= 0: return "menu"
	if post.creatures.is_open(): return "inspect"
	return "point" if target >= 0 else "idle"

func _aim() -> int:
	var camera := player.camera
	var forward := -camera.global_basis.z
	for i in MARKS.size():
		var to := to_global(MARKS[i]+Vector3.UP*1.31) - camera.global_position
		var depth := forward.dot(to)
		if depth > 0. and depth < 3.3 and (to-forward*depth).length() < .62: return i
	return -1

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
	if at.y < -1 or at.x < 10.6 or at.x > 17.4 or at.z < 38.6 or at.z > 57.8:
		player.global_position = to_global(START)
		player.velocity = Vector3.ZERO
	target = _aim()
	var hint := "Vantry Arcade   ·   %s   ·   %d machines" % [bill.edition, MARKS.size()]
	if target >= 0:
		hint = Device.pick("E or click   ·   ","A   ·   ")+TITLES[target]
	elif post.creatures.aim_target() == "Tardi":
		hint = Device.pick("E or click","A")+"   ·   Tardi"
	elif not post.creatures.floor_movement_hint().is_empty():
		hint = post.creatures.floor_movement_hint()
	elif at.z < 39.7 or at.z > 57.:
		hint = "End of the promenade"
	elif counter.current >= 0:
		hint = str(counter.catalog[counter.tracks[counter.current]].title)
	post.hint.text = hint + Device.pick("     R   Harukiya     Esc   Menu","     B   Harukiya     Start   Menu")

func pause() -> void:
	if get_tree().paused: return
	var demo = post.get_parent().get_parent()
	demo.show_pause_menu(leave,"Back to Harukiya")
	if counter.mode >= Counter.MOTH:
		counter.machines[counter.mode-Counter.MOTH].drag = false
		demo.pause_card.previous_mouse = Input.MOUSE_MODE_VISIBLE
	else:
		demo.pause_card.previous_mouse = Input.MOUSE_MODE_CAPTURED

func handle(event: InputEvent) -> bool:
	Device.observe(event)
	if counter.mode == Counter.HUSH:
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
	if Device.is_escape(event):
		pause()
	elif Device.is_pad_back(event) or event is InputEventKey and event.physical_keycode == KEY_R:
		leave()
	elif Device.is_use(event) or event is InputEventKey and event.physical_keycode == KEY_E or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		target = _aim()
		if target >= 0: counter.open(target)
		elif post.creatures.aim_target() == "Tardi": post.creatures.interact()
	else: return false
	return true

