extends RefCounted
## Pure save-shape and calendar inspection. Domain owners retain their validators.
## Worker use primes DoorKeyring sources on the main thread before dispatch.

static func validate(candidate: Dictionary, supported_version: int) -> Dictionary:
	var version: Variant = candidate.get("version", 0)
	if not _whole_number(version) or float(version) < 0.0:
		return {"ok": false, "code": "save_invalid_read_only", "detail": "Invalid save version."}
	if float(version) > supported_version:
		return {"ok": false, "code": "future_save_read_only", "version": int(version)}
	if candidate.has("demo") and not preload("res://scripts/game/demo_build.gd").valid(candidate.demo):
		return _invalid_shape("demo")
	if candidate.has("lamp_optics") and not preload("res://scripts/lamp/lamp_optical_snapshot.gd").valid(candidate.lamp_optics):
		return _invalid_shape("lamp_optics")
	if candidate.has("companion") and not preload("res://scripts/device/companion_campaign_state.gd").valid(candidate.companion):
		return _invalid_shape("companion")
	if candidate.has("prologue") and not preload("res://scripts/game/prologue_state.gd").valid(candidate.prologue):
		return _invalid_shape("prologue")
	if candidate.has("caretaker_economy") and not preload("res://scripts/game/caretaker_economy.gd").valid(candidate.caretaker_economy):
		return _invalid_shape("caretaker_economy")
	if candidate.has("price_reception"):
		var reception: Variant = candidate.price_reception
		if reception is not Dictionary or reception.size() != 2 or reception.get("day") is not String or reception.get("visit") is not String:
			return _invalid_shape("price_reception")
		var day: String = reception.day
		var parts := day.split("-")
		if parts.size() != 3 or day.length() != 10 or not day.replace("-", "").is_valid_int():
			return _invalid_shape("price_reception")
		var year := int(parts[0])
		var month := int(parts[1])
		var dom := int(parts[2])
		if day != "%04d-%02d-%02d" % [year, month, dom] or not CampaignClock._valid_date_values({"year": year, "month": month, "day_of_month": dom}):
			return _invalid_shape("price_reception")
	if candidate.has("door_keys") and not preload("res://scripts/game/door_keyring.gd").valid(candidate.door_keys):
		return _invalid_shape("door_keys")
	if candidate.has("household_larders") and not preload("res://scripts/game/kitchen_larder.gd").valid(candidate.household_larders):
		return _invalid_shape("household_larders")
	if candidate.has("keys_book") and not preload("res://scripts/game/keys_sales.gd").valid(candidate.keys_book):
		return _invalid_shape("keys_book")
	if candidate.has("photo_bench") and not preload("res://scripts/game/photo_sales.gd").valid(candidate.photo_bench):
		return _invalid_shape("photo_bench")
	if candidate.has("pawn_book") and not preload("res://scripts/game/pawn_sales.gd").valid(candidate.pawn_book):
		return _invalid_shape("pawn_book")
	if candidate.has("shoe_book") and not ShoeSales.valid(candidate.shoe_book):
		return _invalid_shape("shoe_book")
	if candidate.has("laundry_book") and not LaundrySales.valid(candidate.laundry_book):
		return _invalid_shape("laundry_book")
	if candidate.has("mending_book") and not LaundrySales.valid(candidate.mending_book):
		return _invalid_shape("mending_book")
	if candidate.has("parcel_errands") and not ParcelErrands.valid(candidate.parcel_errands):
		return _invalid_shape("parcel_errands")
	if candidate.has("otis_fountain") and not preload("res://scripts/props/otis_fountain.gd").valid(candidate.otis_fountain):
		return _invalid_shape("otis_fountain")
	if candidate.has("field_slips") and not _valid_field_slips(candidate.field_slips):
		return _invalid_shape("field_slips")
	if candidate.has("manual_save") and not preload("res://scripts/props/manual_save_prop.gd").valid(candidate.manual_save):
		return _invalid_shape("manual_save")
	if candidate.has("bath_routines") and not preload("res://scripts/props/bath_routines_4b.gd").valid(candidate.bath_routines):
		return _invalid_shape("bath_routines")
	if candidate.has("luncheonette_served") and not preload("res://scripts/props/luncheonette_counter.gd").valid(candidate.luncheonette_served):
		return _invalid_shape("luncheonette_served")
	if candidate.has("mail_orders") and not preload("res://scripts/game/mail_orders.gd").valid(candidate.mail_orders):
		return _invalid_shape("mail_orders")
	if candidate.has("resident_gifts") and not preload("res://scripts/game/resident_gifts.gd").valid(candidate.resident_gifts):
		return _invalid_shape("resident_gifts")
	if candidate.has("item_use") and not preload("res://scripts/game/item_use.gd").valid(candidate.item_use):
		return _invalid_shape("item_use")
	if candidate.has("resident_errands") and not preload("res://scripts/game/resident_errands.gd").valid(candidate.resident_errands):
		return _invalid_shape("resident_errands")
	if candidate.has("carried_case") and not preload("res://scripts/game/carried_case.gd").valid(candidate.carried_case):
		return _invalid_shape("carried_case")
	if candidate.has("paper_pocket") and not preload("res://scripts/game/paper_pocket.gd").valid(candidate.paper_pocket):
		return _invalid_shape("paper_pocket")
	if CarriedCase.washer_is_packed(candidate) and not _valid_packed_washer(candidate):
		return _invalid_shape("carried_case washer custody")
	if not _valid_packed_books(candidate):
		return _invalid_shape("carried_case book custody")
	var household: Variant = candidate.get("v2_household_controls")
	var control_records: Variant = household.get("records") if household is Dictionary else null
	if not CarriedCase.valid_packed_inserts(candidate.get(CarriedCase.KEY, {}), control_records):
		return _invalid_shape("carried_case vent insert custody")
	if candidate.has("shop_stock") and not preload("res://scripts/game/shop_stock.gd").valid(candidate.shop_stock):
		return _invalid_shape("shop_stock")
	var stored_inventory: Variant = candidate.get("inventories")
	var inventory: Variant = PersonInventory.upgrade_legacy_roster(stored_inventory)
	if candidate.has("inventories") and not PersonInventory.valid(inventory):
		return _invalid_shape("inventories")
	if candidate.has("inventories") and candidate.has("door_keys") and int(candidate.door_keys.get("version", 0)) == 2 \
			and not PersonInventory.consistent(inventory, candidate.door_keys):
		return _invalid_shape("inventories spare")
	for key in ["cases", "building_personality", "work_orders", "maintenance_jobs",
			"maintenance_items", "open_shift_situations", "shop_buckets", "exterior_semantics",
			"organism_incidents", "core_loop", "first_shift", "dream", "sleep_pressure", "waking_residues",
			"night_register", "npc_observations", "porter_actor",
			"resident_trust", "conversation_visits", "waking_cell"]:
		if candidate.has(key) and candidate[key] is not Dictionary:
			return _invalid_shape(key)
	for key in ["portal_rules", "discovered_documents", "music_library", "heard_music_anecdotes",
			"knowledge_flags", "newspapers_collected"]:
		if candidate.has(key) and candidate[key] is not Array:
			return _invalid_shape(key)
	for key in ["current_case_id", "dream_seed", "last_waking_residue_id"]:
		if candidate.has(key) and candidate[key] is not String:
			return _invalid_shape(key)
	if candidate.has("intro_complete") and candidate.intro_complete is not bool:
		return _invalid_shape("intro_complete")
	if candidate.has("wyrm_stack_offered") and candidate.wyrm_stack_offered is not bool:
		return _invalid_shape("wyrm_stack_offered")
	for key in ["building_stability", "reality_coherence"]:
		if candidate.has(key) and not _finite_number(candidate[key]):
			return _invalid_shape(key)
	if candidate.has("dreams_had") and (not _whole_number(candidate.dreams_had) or float(candidate.dreams_had) < 0.0):
		return _invalid_shape("dreams_had")
	# These are maps of durable records, not arbitrary nested dictionaries.
	# Domain owners still validate IDs, vocabulary, quantities and chronology.
	for key in ["cases", "work_orders", "maintenance_jobs", "maintenance_items",
			"open_shift_situations", "shop_buckets", "exterior_semantics",
			"organism_incidents", "waking_residues"]:
		for record in candidate.get(key, {}).values():
			if record is not Dictionary:
				return _invalid_shape(key + " entry")
	for beliefs in candidate.get("npc_observations", {}).values():
		if not _array_of_records(beliefs):
			return _invalid_shape("npc_observations entry")
	var register: Dictionary = candidate.get("night_register", {})
	if register.has("lines") and not _array_of_records(register.lines):
		return _invalid_shape("night_register.lines")
	if candidate.has("temporal") and not preload("res://scripts/game/temporal_loop.gd").valid(candidate.temporal):
		return _invalid_shape("temporal")
	var checked := CampaignClock.validate_snapshot(candidate.get("campaign_clock", {}))
	if not checked.ok:
		return {"ok": false, "code": "campaign_clock_read_only", "detail": str(checked.error)}
	if not is_same(inventory, stored_inventory):
		var upgraded := candidate.duplicate()
		upgraded["inventories"] = inventory
		return {"ok": true, "data": upgraded}
	return {"ok": true}


static func _valid_packed_books(candidate: Dictionary) -> bool:
	var places: Dictionary = candidate.get(CarriedCase.KEY, {}).get("places", {})
	for item: String in places:
		if not item.begins_with(CarriedCase.BOOK_PREFIX):
			continue
		var place: Dictionary = places[item]
		var household: Variant = candidate.get("v2_household_controls")
		if household is not Dictionary or household.get("records") is not Dictionary:
			return false
		var collection: Variant = household.records.get(place.collection)
		if collection is not Dictionary or collection.get("kind") != "books":
			return false
		var library: Variant = collection.get("value")
		if library is not Dictionary or library.get("books") is not Dictionary:
			return false
		var copy: String = place.form.trim_prefix(CarriedCase.BOOK_PREFIX)
		var stock: Variant = library.books.get(copy)
		if stock is not Dictionary or stock.size() != 3 or stock.get("slot") != -1 or stock.get("opening") != 0.0 \
				or not preload("res://scripts/props/v2_library_movable.gd").valid_stock(stock.get("body")):
			return false
	return true


static func _valid_packed_washer(candidate: Dictionary) -> bool:
	var items: Variant = candidate.get("maintenance_items")
	var economy: Variant = candidate.get("caretaker_economy")
	var household: Variant = candidate.get("v2_household_controls")
	if items is not Dictionary or economy is not Dictionary or household is not Dictionary:
		return false
	var item: Variant = items.get(CarriedCase.MAINTENANCE_WASHER)
	var purchases: Variant = economy.get("purchases")
	var records: Variant = household.get("records")
	if item is not Dictionary or item.get("consumed") != false or item.get("shop_id") != "hardware_paint" \
			or purchases is not Dictionary or records is not Dictionary:
		return false
	var receipt: Variant = purchases.get("maintenance_supply:" + CarriedCase.MAINTENANCE_WASHER)
	var counter: Variant = records.get("FireMaintenanceCounter")
	if receipt is not Dictionary or receipt.get("cents") != 10 or receipt.get("merchant") != "hardware_paint" \
			or receipt.get("item") != CarriedCase.MAINTENANCE_WASHER \
			or counter is not Dictionary or counter.get("value") is not Dictionary:
		return false
	var stock: Variant = counter.value.get(CarriedCase.MAINTENANCE_WASHER)
	return stock is Dictionary and stock.get("parked") == true and not stock.has("fitted_station")


static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _array_of_records(value: Variant) -> bool:
	if value is not Array:
		return false
	for record in value:
		if record is not Dictionary:
			return false
	return true


static func _whole_number(value: Variant) -> bool:
	return _finite_number(value) and float(value) == floor(float(value))


static func _invalid_shape(key: String) -> Dictionary:
	return {"ok": false, "code": "save_invalid_read_only", "detail": "Invalid saved field: " + key + "."}


## Teaching slips already issued once: slip id -> true (shop_sale_point.gd).
static func _valid_field_slips(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	for key: Variant in value:
		if key is not String or value[key] is not bool:
			return false
	return true
