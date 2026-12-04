class_name PropServiceCards
extends RefCounted
## The researched service card for a fitting the hand has just moved, filled from that fitting's own live state
## (slice F2 of the 4B prologue work, order w900c267cb96c). Several fittings whose cards are in the researched book
## (prop_service_wire.json) never named them: their scripts fall back to FunctionalProp's NO CARD ON FILE slip, or
## have no card at all. This reads each owner's state and asks PropServiceWire for the card. It reads; it never moves
## or changes the owner. A slot with no honest state source leaves the card unfilled, and PropServiceWire then
## returns nothing, so no card prints. Owners that already name their own researched card are asked first.

const SHOWER_SCRIPT := "res://scripts/props/clawfoot_bath_prop.gd"
const SWITCH_SCRIPT := "res://scripts/building/switch_plate.gd"


## The card for `owner` (or the first ancestor that has one): the owner's own researched card if it names one,
## else the card read here from its state. Empty when there is no researched card for it.
static func card_for(owner: Node) -> Dictionary:
	var node := owner
	while node != null:
		var own := _own_card(node)
		if not own.is_empty():
			return own
		var read := _read_card(node)
		if not read.is_empty():
			return read
		node = node.get_parent()
	return {}


static func _own_card(node: Node) -> Dictionary:
	if not node.has_method("service_wire_card"):
		return {}
	var card: Variant = node.call("service_wire_card")
	# Only a card from the researched book carries a card_id; the generic slip does not.
	if card is Dictionary and not str((card as Dictionary).get("card_id", "")).is_empty():
		return card
	return {}


static func _read_card(node: Node) -> Dictionary:
	if _runs(node, SHOWER_SCRIPT) or (node is TapProp and str((node as TapProp).prop_type) == "shower"):
		return _shower(node as TapProp)
	if node is TapProp:
		return _basin(node as TapProp)
	if node is MedicineCabinetProp:
		return _medicine_cabinet(node as MedicineCabinetProp)
	if node is StoveProp:
		return _gas_range(node as StoveProp)
	if node is FridgeProp:
		return _icebox(node as FridgeProp)
	if node is RadiatorProp:
		return _radiator(node as RadiatorProp)
	if node is DoorProp:
		return _door(node as DoorProp)
	if _runs(node, SWITCH_SCRIPT):
		return _light_switch(node)
	return {}


static func _runs(node: Node, path: String) -> bool:
	var script := node.get_script() as Script
	while script != null:
		if script.resource_path == path:
			return true
		script = script.get_base_script()
	return false


static func _flow_words(flow: Dictionary) -> Dictionary:
	var hot := bool(flow.get("hot", false))
	var cold := bool(flow.get("cold", false))
	var valves := "HOT AND COLD OPEN" if hot and cold else ("HOT OPEN" if hot else ("COLD OPEN" if cold else "SHUT"))
	var water := "RUNNING" if float(flow.get("flow", 0.0)) > 0.0001 else "STILL"
	var level := float(flow.get("water_level", 0.0))
	if level > 0.01:
		water += " / BOWL %d PER CENT FULL" % roundi(clampf(level, 0.0, 1.0) * 100.0)
	return {"valves": valves, "water": water}


static func _shower(bath: TapProp) -> Dictionary:
	var flow := bath.get_flow_state()
	var words := _flow_words(flow)
	var mix := "NONE"
	if bool(flow.get("hot", false)) or bool(flow.get("cold", false)):
		mix = "%d DEGREES" % roundi(float(flow.get("temperature", 0.0)))
	return PropServiceWire.card("shower", {
		"curtain_state": "OPEN" if bath.is_curtain_open() else "DRAWN",
		"water_state": words.water,
		"mix_state": mix,
	})


## The bathroom basin only: a kitchen sink is mounted by the same script but is not the basin the card describes.
static func _basin(sink: TapProp) -> Dictionary:
	if str(sink.get("lavatory_profile")) in ["", "<null>"]:
		return {}
	var flow := sink.get_flow_state()
	var words := _flow_words(flow)
	return PropServiceWire.card("basin", {
		"valve_state": words.valves,
		"water_state": words.water,
		"stopper_state": "IN" if bool(flow.get("stopper", false)) else "OUT",
	})


static func _medicine_cabinet(cabinet: MedicineCabinetProp) -> Dictionary:
	var kept := cabinet.inventory_names()
	return PropServiceWire.card("medicine_cabinet", {
		"leaf_state": "OPEN" if cabinet.is_door_open() else "SHUT",
		"interior_state": "EMPTY" if kept.is_empty() else "%d ITEMS KEPT" % kept.size(),
	})


static func _gas_range(stove: StoveProp) -> Dictionary:
	var lit := 0
	for on: bool in stove._burner_on:
		lit += 1 if on else 0
	var cocks := 0
	for opening: float in stove._gas_openings:
		cocks += 1 if opening > 0.0001 else 0
	var gas := "COCKS SHUT" if cocks == 0 else "%d COCKS OPEN" % cocks
	if stove.blocked_burner >= 0 or not stove._service_obstructions.is_empty():
		gas += " / PORTS OBSTRUCTED"
	return PropServiceWire.card("gas_range", {
		"oven_state": "DOOR OPEN" if stove._open else "DOOR SHUT",
		"burner_state": "%d OF %d LIT" % [lit, stove._burner_on.size()],
		"gas_state": gas,
	})


static func _icebox(icebox: FridgeProp) -> Dictionary:
	return PropServiceWire.card("icebox", {
		"main_leaf_state": "OPEN" if icebox._open else "SHUT",
		"ice_leaf_state": "OPEN" if icebox._ice_open else "SHUT",
		"drip_pan_state": "DRAWN OUT" if icebox._tray_open else "IN PLACE",
	})


static func _radiator(radiator: RadiatorProp) -> Dictionary:
	var supply := clampf(radiator.supply_position, 0.0, 1.0)
	var heat := _heat_words(radiator.get_heat_state())
	if heat.is_empty():
		return {}
	return PropServiceWire.card("radiator", {
		"valve_state": "SHUT" if supply < 0.02 else ("FULL OPEN" if supply > 0.98 else "PART OPEN"),
		"vent_state": "GRADE %d" % radiator.vent_grade if is_instance_valid(radiator.native_vent_cap) else "CAP OFF",
		"heat_state": heat,
	})


## The sections' warmth from the heating balance, as feel_temperature and listen report it.
static func _heat_words(heat: Dictionary) -> String:
	if heat.is_empty():
		return ""
	var words := "WARM SECTIONS" if float(heat.get("heat", 0.0)) > 0.05 else "COOL SECTIONS"
	return words + (" / HAMMERING" if bool(heat.get("hammer", false)) else "")


static func _door(door: DoorProp) -> Dictionary:
	var leaf := "OPEN" if door.open else "SHUT"
	return PropServiceWire.card("door", {
		"leaf_state": leaf,
		"latch_state": "LOCKED" if door.leaf_state == "locked" else ("FREE" if door.open else "ON THE KEEPER"),
		"access_state": ("UNIT %s" % door.unit) if not door.unit.is_empty() else door.door_kind.replace("_", " ").to_upper(),
	})


## The circuit slot needs a breaker or fuse reading the plate does not have; the plate reports only whether it is
## seated. The fixtures are read from the switch system the plate is wired to.
static func _light_switch(plate: Node) -> Dictionary:
	var lamps: Dictionary = plate.call("power_snapshot")
	if lamps.is_empty():
		return {}
	var lit := 0
	for identity: String in lamps:
		lit += 1 if bool(lamps[identity]) else 0
	return PropServiceWire.card("light_switch", {
		"switch_state": "ON" if bool(plate.get("_pose_on")) else "OFF",
		"circuit_state": "PLATE SECURE" if bool(plate.get("mounting_secure")) else "PLATE LOOSE",
		"fixture_state": "%d OF %d LIT" % [lit, lamps.size()],
	})
