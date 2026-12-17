extends OrisonV2RuntimeRoot
## A detached composition for the three reachable showcase spaces. Native V2
## owners still supply the room, weather, street, collision, actors and optics.
var programme: Dictionary
var visiting_patrons: Array:
	get: return programme.patrons
const PhotoFixture := preload("res://scripts/props/photo_darkroom_light.gd")
var _load_window_closed := false
var _cast_stock: Array[Resource] = []
# Composition adds nodes all through its long stages. As one arrives, at most
# every 250 ms of wall time, answer the window, so Windows does not mark the
# build Not Responding. No process or physics tick runs.
const LOAD_ANSWER_USEC := 250000
var _load_answered_usec := 0

# The player never meets these five residents at home. Give their existing route
# owner its actual venue graph and bind the same actor, visit, seating, collision
# and wardrobe. The native bar director starts their walk to their reserved seats.
class VenueGuest extends "res://scripts/characters/orison_v2_resident_route.gd":
	# The arcade walkers use the same evening looks as the regulars.
	const EVENING_CLOTHES := preload("res://showcase/supper_club.gd").OUTFITS

	func _dress_unseen() -> void:
		# Campaign wardrobe changes follow the calendar; this staged cast holds
		# the costume fitted during setup, even when the roof clock jumps.
		pass

	func mount_bar(host: Node3D) -> bool:
		world = host
		activity = "visit"
		var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source_path))
		if not valid_route_header(source,resident): return false
		_point("street", world.bar_region.to_global(Vector3(0,0,0)))
		_bar_route = preload("res://scripts/characters/orison_v2_bar_route.gd").new()
		if not _bar_route.attach(self): return false
		_capsule.radius = .28
		_capsule.height = 1.40
		force_destination = "harukiya_bar"
		destination = force_destination
		desired_id = _bar_route._approach_id
		current_id = desired_id
		actor = preload("res://scripts/characters/orison_v2_resident_presentation.gd").new()
		actor.setup(str(source.name),resident,str(source.unit),CastBodies.model_for(resident))
		actor.externally_driven = true
		actor.face_interacting_player = true
		add_child(actor)
		actor.global_position = graph.get_point_position(current_id)
		set_physics_process(false)
		if actor.cast_body == null or not actor.cast_body.wear(EVENING_CLOTHES[resident]):
			return false
		preload("res://showcase/supper_club.gd").dress(actor.cast_body)
		return actor._model != null and _bar_route.bind_actor()

class StreetMoths extends "res://scripts/building/orison_v2_commensals.gd":
	func _build_v2_roaches(_part: Dictionary, _reach: float) -> void:
		pass

func _ready() -> void:
	get_tree().root.close_requested.connect(_on_load_window_closed, CONNECT_ONE_SHOT)
	if DisplayServer.get_name() != "headless":
		get_tree().node_added.connect(_answer_while_loading)
	if not _contact_precision.bind(get_world_3d()):
		startup_failed=true;startup_failure_reason="V2 native contact precision unavailable";return
	# Refuse the source boundary before creating campaign services, imported
	# geometry or any actor. Child _ready errors cannot close startup for us.
	if not preload("res://scripts/building/orison_v2_street_frame.gd").valid_source_header(_read_street_frame()):
		startup_failed = true
		startup_failure_reason = "missing or invalid street coordinate frame"
		return
	var started := Time.get_ticks_usec()
	_startup_started_usec=started
	startup_milestones.clear()
	# The veil hides the world while it is built. Hold 3D off for the whole build,
	# switched once here, before anything has rendered, and once back before the
	# first real draw: toggling it frees the 3D buffers, so it must not happen
	# between draws that cache uniform sets on them.
	_loading_3d_held = DisplayServer.get_name() != "headless" and not get_viewport().disable_3d
	if _loading_3d_held:
		get_viewport().disable_3d = true
	_present_loading(true)
	var contact_precision := preload("res://scripts/building/orison_v2_contact_precision.gd").new()
	contact_precision.name="V2ContactPrecision"
	add_child(contact_precision)
	campaign_clock = CampaignClock.new()
	if not campaign_clock.bind_state():
		startup_failed = true
		push_error("ORISON V2 RUNTIME: valid campaign calendar required")
		return
	frame_contract = FrameContract.load_default()
	if not frame_contract.errors.is_empty():
		startup_failed = true
		push_error("ORISON V2 RUNTIME: invalid shared-frame contract: %s" %
				[frame_contract.errors])
		return
	add_to_group("building_root")
	add_to_group("orison_v2_runtime")
	var atmosphere := Atmosphere.new()
	atmosphere.name = "WakingAtmosphere"
	add_child(atmosphere)
	day_night_director = atmosphere.director
	_blockout = BLOCKOUT.instantiate()
	_blockout.show_clearance_anchors = false
	_blockout.show_reservation_volumes = false
	_blockout.production_materials = true
	_exterior_resolver = ExteriorResolver.load_default()
	_connection = WorldConnection.prepare(
			WorldConnection.read_object(_blockout.layout_path),
			WorldConnection.read_object(ExteriorCell.GEOMETRY_PATH),
			_exterior_resolver, WorldConnection.read_object(WorldConnection.CONFIG_PATH))
	if _connection.is_empty():
		_blockout.free()
		_blockout = null
		startup_failed = true
		push_error("ORISON V2 RUNTIME: front-door world connection refused")
		return
	_blockout.transform = _connection.interior_transform
	_blockout.space_geometry_exclusions.assign([_connection.excluded_space, "F01_REAR_APRON"])
	add_child(_blockout)
	if not _blockout.failures.is_empty():
		startup_failed = true
		return
	layout = _blockout.layout
	var service_alley := preload("res://scripts/building/orison_v2_service_alley.gd").new()
	service_alley.name = "ServiceAlley"
	_blockout.add_child(service_alley)
	for level: Dictionary in layout.get("levels", []):
		floor_nodes[str(level.id)] = _blockout
	adapter = Adapter.new(_blockout)
	if not adapter.resolves_required_uniquely():
		startup_failed = true
		push_error("ORISON V2 RUNTIME: unresolved or duplicate required anchor")
		return
	if not _redistribute_first_floor():
		startup_failed = true
		push_error("ORISON V2 RUNTIME: first-floor redistribution refused")
		return
	_record_startup_milestone("layout_ready")
	if await _stop_between_stages(): return
	_mount_envelope()
	if startup_failed: return
	if await _stop_between_stages(): return
	await _mount_route()
	if startup_failed or _load_window_closed:
		_cast_stock.clear()
		return
	print("SHOWCASE WORLD mounted player, street, carrier ",Time.get_ticks_msec())
	var lamp_air := preload("res://scripts/building/orison_v2_lamp_atmosphere.gd").new()
	lamp_air.name = "LampAtmosphere"
	add_child(lamp_air)
	if not lamp_air.setup(player, atmosphere.environment):
		_refuse("carried lamp field")
		return
	# Native fixture installation replaces and frees children. Collect only the
	# owners before touching any of their original meshes.
	var fixtures: Array[LightFixtureProp] = []
	for candidate: Node in find_children("*","Node3D",true,false):
		if candidate is LightFixtureProp and not candidate is PhotoFixture:
			fixtures.append(candidate)
	var old_brackets: Array[Node] = []
	for mesh: Node in bar_region.find_children("*","MeshInstance3D",true,false):
		if str(mesh.get_meta("bar_fixture_mount_part","")).begins_with("F01_BAR_LT_"):
			old_brackets.append(mesh)
	for bracket in old_brackets:
		bracket.free()
	for factory: RefCounted in [preload("res://scripts/building/orison_v2_native_fixed_lighting.gd").new(),
			preload("res://scripts/building/orison_v2_native_front_lighting.gd").new()]:
		if not factory.prepare():
			_refuse("fixture catalogue")
			return
		for prop in fixtures:
			if factory._instances.has(str(prop.name)) and not factory.install_on(prop):
				_refuse("native practical " + str(prop.name))
				return
	period_aircraft = preload("res://scripts/building/orison_v2_aircraft.gd").mount(self,_blockout,layout,adapter)
	commensals = StreetMoths.new()
	commensals.name = "StreetLampMoths"
	add_child(commensals)
	commensals.compose(self,_blockout,layout)
	print("SHOWCASE WORLD installed visible fixture stock ",Time.get_ticks_msec())
	if await _stop_between_stages(): return
	var guests_ok := _mount_guests()
	_cast_stock.clear()
	if not guests_ok:
		return
	if await _stop_between_stages(): return
	atmosphere.bind_weather(self)
	_record_startup_milestone("showcase_weather_ready")
	preload("res://scripts/building/orison_v2_owner_building_finishes.gd").new().apply(self)
	preload("res://scripts/building/v2_legacy_material_stock.gd").apply(self)
	var embedded := preload("res://scripts/building/v2_embedded_surface_stock.gd").new()
	add_child(embedded)
	var uv := preload("res://scripts/building/orison_v2_uv_material_policy.gd").new()
	add_child(uv)
	uv.setup(self)
	preload("res://showcase/ward_paving.gd").install(_blockout)
	var companion_body := DreamCritterController.new()
	companion_body.name = "TardigradeCompanion"
	add_child(companion_body)
	companion_body.setup(null, 240304)
	companion_body.bind_companion(self, player)
	if _loading_3d_held:
		get_viewport().disable_3d = false
		_loading_3d_held = false
	startup_ms = float(Time.get_ticks_usec() - started) / 1000.
	_record_startup_milestone("startup_complete")
	get_tree().root.close_requested.disconnect(_on_load_window_closed)
	print("[ORISON V2 RUNTIME] ready startup_ms=%.3f" % startup_ms)

func _answer_while_loading(_node: Node) -> void:
	if not is_inside_tree():
		return
	if startup_ms > 0.0:
		get_tree().node_added.disconnect(_answer_while_loading)
		return
	var now := Time.get_ticks_usec()
	if now - _load_answered_usec < LOAD_ANSWER_USEC:
		return
	_load_answered_usec = now
	DisplayServer.process_events()


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_answer_while_loading):
		get_tree().node_added.disconnect(_answer_while_loading)
	super()


func _on_load_window_closed() -> void:
	_load_window_closed = true
	get_tree().quit()

func _stop_between_stages() -> bool:
	# Native mounting stays on the main thread. Let the OS deliver a queued
	# title-bar close before beginning the next complete construction stage.
	await get_tree().process_frame
	return _load_window_closed

func _refuse(part: String) -> void:
	_cast_stock.clear()
	startup_failed = true
	startup_failure_reason = "Showcase could not mount " + part
	push_error(startup_failure_reason)

func _mount_envelope() -> void:
	# The roof hatches keep their hardware and weather seals. Guest routes
	# start inside Harukiya, so apartment and laundry doors have no riders.
	var doors := {}
	for identity: String in ["ROOF_PUBLIC_DOOR", "ROOF_SERVICE_DOOR", "F01_REAR_SERVICE_DOOR"]:
		doors[identity] = DomesticDoors.SPECS[identity]
	if not DomesticDoors.new().mount_specs(adapter, layout, doors):
		_refuse("exterior doors")
		return
	preload("res://scripts/building/orison_v2_window_joinery.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_exterior_masonry.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_front_restoration.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_fire_repairs.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_edge_support.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_bulkhead_caps.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_service_weathering.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_light_court_structure.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_light_court_skylight.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_court_roof_bridge.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_public_weathering.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_base_flashings.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_membrane.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_front_court_roof.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_foundations.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_ceiling_top_closures.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_ground_core_transfer.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_rear_wing_a_support.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_rear_wing_c_support.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_first_upper_hall_seats.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_upper_wall_seats.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_remaining_upper_transfers.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_house_tank.gd").mount(_blockout)
	preload("res://scripts/building/orison_v2_roof_coping.gd").mount(_blockout)
	elevator = preload("res://scripts/building/orison_v2_elevator.gd").new().mount(adapter,layout)
	if elevator == null:
		_refuse("visible lift and roof plant")
		return
	var drive := preload("res://scripts/building/orison_v2_lift_drive.gd").new()
	if not drive.configure(elevator) or not adapter.mount_consumer("ROOF_LIFT_DRIVE",drive):
		_refuse("roof lift drive")
		return
	var ballcock := RoofTankBallcockProp.new()
	ballcock.prop_type = "tank_ballcock"
	_mount("ROOF_TANK_BALLCOCK",ballcock)
	if not _mount_roof_fans():
		_refuse("rooftop ventilation")
		return
	if not preload("res://scripts/building/orison_v2_roof_drainage.gd").new().mount(self):
		_refuse("roof drainage")
		return
	var lighting := RoomLighting.new()
	if not lighting.mount_roof(adapter,self):
		_refuse("roof lighting")
		return
	_record_startup_milestone("showcase_roof_ready")

func _mount_roof_fans() -> bool:
	const Ventilation := preload("res://scripts/building/orison_v2_ventilation.gd")
	# The visible sheet metal is fabricated in building coordinates. The
	# motors retain their own roof audio. Interior registers and their
	# individual emitters, sleeves and branch colliders are never mounted.
	var ducts := Node3D.new()
	ducts.name = "RoofVentilation"
	_blockout.add_child(ducts)
	var stock := Ventilation.FabricatedDucts.instantiate()
	var factory := Ventilation.new()
	for id: String in Ventilation.VARIANTS:
		var fan := Ventilation.Fan.new()
		fan.riser = "V-" + id
		fan.fan_variant = Ventilation.VARIANTS[id]
		fan.prop_type = "exhaust_fan"
		if not adapter.mount_consumer("ROOF_VENT_FAN_" + id, fan):
			fan.free()
			stock.free()
			return false
		fan.bind_registers([])
		factory._draw(ducts, id + "SheetMetal", stock.get_node(id + "_metal"), "metal")
		factory._draw(ducts, id + "Seams", stock.get_node(id + "_cast_iron"), "cast_iron")
	stock.free()
	return true

func _mount_route() -> void:
	# The native exterior shop and Vantry use these three lightweight authorities.
	objective_tracker = ObjectiveTracker.new()
	objective_tracker.name = "ObjectiveTracker"
	objective_tracker.presentation_enabled = false
	add_child(objective_tracker)
	work_orders = WorkOrders.new()
	work_orders.name = "WorkOrders"
	work_orders.setup(objective_tracker)
	work_orders.bind_job_library(MaintenanceJobLibrary.load_default())
	add_child(work_orders)
	maintenance_inventory = MaintenanceInventory.new()
	maintenance_inventory.name = "MaintenanceInventory"
	maintenance_inventory.setup()
	add_child(maintenance_inventory)
	light_rig = LightRig.new()
	light_rig.name = "LightRig"
	light_rig.glow_intensity = get_node("WakingAtmosphere").environment.glow_intensity
	get_node("WakingAtmosphere").add_child(light_rig)
	# Retain every light and its personality; rank three local shadow casters
	# (Lily, shadow_budget_20261130: "Cut to 3 everywhere and accept the flatter lobby and hall").
	# Keep smaller platform budgets and explicit diagnostic overrides intact.
	light_rig.set_budgets(light_rig._active_budget,mini(light_rig._shadow_budget,3))
	player = PlayerController.new()
	player.name = "Player"
	player.position = _connection.arrival.position
	add_child(player)
	player.enable_low_step_probe()
	player_avatar=preload("res://scripts/player/toon_player_avatar.gd").new()
	player_avatar.name="ReflectedPlayer";player_avatar.holder=player;player.add_child(player_avatar)
	if not player_avatar.native_ready:
		startup_failed=true;push_error("ORISON V2 RUNTIME: owner player rig refused");return
	# The first-person rubber-hose arm draws a hand on whatever the player works.
	var hose_arm: Node3D=preload("res://scripts/player/first_person_hose_arm.gd").new()
	hose_arm.name="FirstPersonHoseArm";player.camera.add_child(hose_arm)
	if not hose_arm.bind(player):
		startup_failed=true;push_error("ORISON V2 RUNTIME: first-person hose arm refused");return
	player_avatar.refresh_hand()
	if await _stop_between_stages(): return
	# Read in parallel with this synchronous stage. Drain every request before
	# the next yield, even if the exterior refuses to mount.
	_blockout.set_meta("paving_surfaces", {})
	var pending := _warm_cast()
	var exterior_ok := _compose_exterior()
	for path in pending:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_cast_stock.append(ResourceLoader.load_threaded_get(path))
	if not exterior_ok:
		startup_failed = true
		push_error("ORISON V2 RUNTIME: exterior composition failed")
		return
	_record_startup_milestone("exterior_complete")
	if await _stop_between_stages(): return
	print("SHOWCASE WORLD mounting Vantry ",Time.get_ticks_msec())
	service_set_carrier = preload("res://scripts/device/companion_world_carrier.gd").new()
	service_set_carrier.name = "ServiceSetCarrier"
	await service_set_carrier.setup(player, player.camera, work_orders)
	if not bool(service_set_carrier.get("world_ready")):
		startup_failed = true
		startup_failure_reason = str(service_set_carrier.get("failure"))
		return
	print("SHOWCASE WORLD Vantry flight ready ",Time.get_ticks_msec())
	player.carried_device = service_set_carrier

# Start only the models booked for this visit. All scene creation, fitting and
# seating stay on the main thread with the existing native dressers.
func _warm_cast() -> Array[String]:
	var pending: Array[String] = []
	if DisplayServer.get_name() == "headless":
		return pending
	for guest: String in visiting_patrons:
		var model := CastBodies.model_for(guest)
		if CastBodies.is_cast_path(model):
			_request_costume(pending, model, VenueGuest.EVENING_CLOTHES.get(guest, []))
	const Staff := preload("res://scripts/characters/harukiya_cast.gd")
	for id: String in ["lily", "stacy"]:
		_request_costume(pending, "res://assets/characters/%s/%s.gltf" % [id, id], Staff.PARTS)
	_request_costume(pending, CastBodies.cast_model("adela_voss"), ["p_top", "p_feet", "p_head"])
	return pending

func _request_costume(pending: Array[String], model: String, pieces: Array) -> void:
	var paths: Array[String] = [model]
	for piece: String in pieces:
		paths.append(model.get_basename() + "__" + piece + ".gltf")
	for path in paths:
		if not pending.has(path) and ResourceLoader.exists(path):
			if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
				pending.append(path)

func _mount_guests() -> bool:
	seat_gestures = preload("res://scripts/player/seat_gestures.gd").new()
	seat_gestures.name = "SeatGestures"
	seat_gestures.world = self
	add_child(seat_gestures)
	if not seat_gestures.mount_bar(bar_region):
		_refuse("Harukiya seat registry")
		return false
	_seat_juno_in_lounge()
	for guest: String in visiting_patrons:
		var route := VenueGuest.new()
		route.name = guest.to_pascal_case() + "Routine"
		route.resident = guest
		route.source_path = ResidentRoute.ROUTES[guest]
		add_child(route)
		print("SHOWCASE WORLD seating ",guest)
		if not route.mount_bar(self):
			_refuse(guest + " native bar route")
			return false
		resident_routes[guest] = route
	conversations = ResidentConversations.new()
	add_child(conversations)
	var panel := CaseDialoguePanel.new()
	conversations.add_child(panel)
	conversations.setup(panel, Callable(self,"player_unit"), Callable(self,"resident_is_home"))
	harukiya_counter = preload("res://scripts/props/harukiya_counter_glass.gd").new()
	harukiya_counter.name = "HarukiyaCounterGlass"
	if not harukiya_counter.configure(self,bar_region,conversations):
		_refuse("Harukiya performers")
		return false
	finale = preload("res://scripts/game/finale_director.gd").new()
	finale.name = "FinaleDirector"
	finale.world = self
	add_child(finale)
	_record_startup_milestone("showcase_company_ready")
	return true


## Juno's own place (counter_01) faces into the bar, so from the public floor
## she shows only her back. In the showcase only, she and Nadia (who is not
## in the showcase) exchange their whole native place rows before any guest
## route mounts, so the bar route walks Juno to lounge_03 and claims it
## through the registry's own reserve/occupy. The campaign data is untouched.
func _seat_juno_in_lounge() -> void:
	var registry: Node = bar_region.get("resident_places")
	var places: Dictionary = registry.get("places") if registry != null else {}
	if not places.has("juno_kells") or not places.has("nadia_quell") or "nadia_quell" in visiting_patrons:
		push_warning("SHOWCASE WORLD: Juno keeps her counter seat")
		return
	var counter: Dictionary = places.juno_kells
	places.juno_kells = places.nadia_quell
	places.nadia_quell = counter
	print("SHOWCASE WORLD Juno place ", places.juno_kells.get("seat_id", "?"), " (Nadia's row takes ", counter.get("seat_id", "?"), ")")


func resident_whereabouts(npc: String) -> Dictionary:
	if npc in visiting_patrons or npc in ["stacy","lily","adela_voss"]:
		return {"place":"harukiya_bar","activity":"work" if npc not in visiting_patrons else "visit"}
	return {}
