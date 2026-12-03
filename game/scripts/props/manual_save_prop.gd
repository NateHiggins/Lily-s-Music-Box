class_name ManualSaveProp
extends Node3D
## The manual save as an act in the world (order w1f8b8a77ed18, Lily's rulings
## access_manual_save_20261201, manual_save_bed_part_20261201,
## manual_save_desk_part_20261201 and manual_save_slips_20261201).
##
## Two props in 4B, built by art/blender/scripts/build_manual_save_props.py:
##   bedside_alarm: turn the alarm clock's winding key one full turn by hand.
##     The alarm hand goes to morning, the game is kept, and the field-slip
##     printer issues the bed slip. Its hour and minute hands keep campaign time.
##   day_ledger: press the dater's plunger home onto the day-book's page. The
##     campaign date is stamped on the page, the game is kept, and the printer
##     issues the desk slip. The plunger springs back when released.
##
## Direct manipulation only (RUL-013): the key is a hinge, the plunger a slide;
## nothing is clicked into happening. The save is RealityState.save_game(); on
## a refusal nothing prints and RealityState's own notice ("PROGRESS COULD NOT
## BE SAVED") tells the player. The bedside reload is not touched here. The
## stamped day and the set alarm are kept under the save key "manual_save".

const DATA_PATH := "res://data/orison_v2/manual_save_props.json"
const SAVE_KEY := "manual_save"
const FONT_SIZE := 64
const CAP := 0.70
## The alarm is set for morning: half past six.
const MORNING_MINUTE := 6 * 60 + 30
const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
## The slips as ruled (manual_save_slips_20261201), each with a crude picture.
const BED_SLIP := {"title": "RE NIGHT",
	"body": "CLOCK WOUND STOP THE DAY IS\nKEPT STOP\n\n     _     _\n    (_)___(_)\n     /  |  \\\n    |   o-- |\n     \\_____/\n     /     \\",
	"condition": "DAY KEPT / FOR MORNING", "stamp": "SERVICE NOTE"}
const DESK_SLIP := {"title": "RE LEDGER",
	"body": "DAY STAMPED STOP THE DAY IS\nKEPT STOP\n\n        ( )\n         |\n     +---+---+\n     | |   | |\n     |_|___|_|\n    [_________]",
	"condition": "DAY KEPT / ON FILE", "stamp": "SERVICE NOTE"}

## "bedside_alarm" or "day_ledger"; set before add_child.
@export var kind := "bedside_alarm"
## Where the player stands to read the ledger's page (desk stance), world space.
var reader_from := Vector3.INF
var clock: CampaignClock
var ready_ok := false
var errors: Array[String] = []
var spec: Dictionary = {}
var pivots: Dictionary = {}
var _materials: Dictionary = {}
var _fonts: Dictionary = {}
var _hand := false
var _key_turn := 0.0
var _plunger_travel := 0.0
var _pressed_home := false
var _spring: Tween
var _impression: Label3D
var _clock_due := 0.0
var last_save_ok := false
var last_slip_printed := false
signal manipulation_changed
signal kept(kind: String, ok: bool)


func _ready() -> void:
	ready_ok = _build()
	if not ready_ok:
		for e in errors: push_error("MANUAL SAVE: " + e)
		set_process(false)
		return
	if kind == "bedside_alarm":
		preload("res://scripts/props/manipulation_area.gd").install(pivots.WindKey, key_grip)
		_show_alarm()
		_show_time()
	else:
		preload("res://scripts/props/manipulation_area.gd").install(pivots.Plunger, plunger_grip)
		_build_impression()
		_show_impression()
		set_process(false)


func _process(delta: float) -> void:
	_clock_due -= delta
	if _clock_due <= 0.0:
		_clock_due = 1.0
		_show_time()


# --- building ---------------------------------------------------------------

func _build() -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (data is Dictionary) or int(data.get("schema_version", 0)) != 1 or not data.props.has(kind):
		errors.append("manual save data missing for " + kind)
		return false
	spec = data.props[kind]
	var packed := load(str(data.asset)) as PackedScene
	if packed == null:
		errors.append("manual save stock missing")
		return false
	var model := packed.instantiate()
	var root := model.find_child(str(spec.root), true, false) as Node3D
	if root == null:
		model.free()
		errors.append("manual save assembly missing: " + kind)
		return false
	for row: Dictionary in spec.parts:
		var source := root.get_node_or_null(NodePath(str(row.name))) as MeshInstance3D
		if source == null or source.mesh == null:
			errors.append("manual save part missing: " + str(row.name))
			continue
		var material := _finish(str(row.material), Color.from_string(str(row.get("tint", "ffffff")), Color.WHITE))
		if material == null:
			continue
		var draw := MeshInstance3D.new()
		draw.name = str(row.name)
		draw.mesh = source.mesh
		draw.material_override = material
		if bool(row.moving):
			var component := str(row.component)
			if not pivots.has(component):
				var pivot := Node3D.new()
				pivot.name = component
				add_child(pivot)
				pivot.transform = source.transform
				pivot.set_meta("rest", source.transform)
				pivots[component] = pivot
			pivots[component].add_child(draw)
		else:
			add_child(draw)
			draw.transform = source.transform
	model.free()
	for row: Dictionary in spec.get("labels", []):
		if bool(row.get("stamped", false)):
			continue
		var numeral := _label(str(row.font), float(row.height))
		numeral.text = str(row.text)
		numeral.modulate = Color.from_string(str(row.color), Color.BLACK)
		numeral.position = Vector3(float(row.at[0]), float(row.at[1]), float(row.at[2]))
		numeral.visibility_range_end = 8.0
		add_child(numeral)
	var needed := ["WindKey", "HourHand", "MinuteHand", "AlarmHand"] if kind == "bedside_alarm" else ["Plunger"]
	for component: String in needed:
		if not pivots.has(component):
			errors.append("manual save moving part missing: " + component)
	return errors.is_empty()


func _finish(key: String, tint: Color) -> Material:
	var id := key + "|" + tint.to_html()
	if _materials.has(id):
		return _materials[id]
	var result: Material
	if key == "glassish":
		result = preload("res://scripts/building/orison_v2_architectural_materials.gd").new().material_for("Glazing", "domestic")
	elif MatLib.SETS.has(key):
		var mat := MatLib.get_mat(key).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.albedo_color = tint
		result = mat
	else:
		errors.append("unregistered manual save finish: " + key)
	_materials[id] = result
	return result


func _label(font_path: String, height: float) -> Label3D:
	var label := Label3D.new()
	if not _fonts.has(font_path):
		_fonts[font_path] = load(font_path)
	label.font = _fonts[font_path]
	label.font_size = FONT_SIZE
	label.pixel_size = height / (FONT_SIZE * CAP)
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return label


# --- the alarm clock ----------------------------------------------------------

## The winding key: one full turn about the drum's axis keeps the day.
func key_grip() -> Dictionary:
	var key: Node3D = pivots.get("WindKey")
	if not ready_ok or key == null:
		return {}
	return {"owner": self, "part": key, "frame": self, "kind": "hinge", "control": "dial",
		"axis": Vector3(0, 0, -1), "minimum": 0.0, "maximum": TAU, "minimum_lever": 0.012,
		"read": func(): return _key_turn,
		"owns": func(): return _hand,
		"begin": func():
			if _hand or RealityState.save_write_blocked:
				return false
			_hand = true
			return true,
		"write": func(angle: float):
			if not _hand:
				return
			_set_key(clampf(angle, 0.0, TAU))
			if _key_turn >= TAU - 0.02:
				_wound(),
		"end": func():
			_hand = false
			manipulation_changed.emit()}


func _set_key(angle: float) -> void:
	_key_turn = angle
	var key: Node3D = pivots.WindKey
	key.transform = (key.get_meta("rest") as Transform3D) * Transform3D(Basis(Vector3(0, 0, -1), angle), Vector3.ZERO)


## A full turn: the alarm goes to morning, the day is kept, the slip prints.
## The key is a ratchet: after a full turn it stands where it began.
func _wound() -> void:
	_set_key(0.0)
	var state := saved_state()
	state.alarm_set = true
	_write_state(state)
	_show_alarm()
	_keep(BED_SLIP)


func _hand_basis(angle: float) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), angle), Vector3.ZERO)


func _show_time() -> void:
	if kind != "bedside_alarm" or not ready_ok:
		return
	var date: Dictionary = clock.local_datetime() if clock != null else {}
	if date.is_empty():
		return
	var minutes := float(date.hour) * 60.0 + float(date.minute)
	var hour: Node3D = pivots.HourHand
	var minute: Node3D = pivots.MinuteHand
	hour.transform = (hour.get_meta("rest") as Transform3D) * _hand_basis(-fposmod(minutes, 720.0) / 720.0 * TAU)
	minute.transform = (minute.get_meta("rest") as Transform3D) * _hand_basis(-fposmod(minutes, 60.0) / 60.0 * TAU)


## Unset, the alarm hand stands at twelve; set, at morning.
func _show_alarm() -> void:
	var hand: Node3D = pivots.AlarmHand
	var minutes := float(MORNING_MINUTE) if bool(saved_state().alarm_set) else 0.0
	hand.transform = (hand.get_meta("rest") as Transform3D) * _hand_basis(-fposmod(minutes, 720.0) / 720.0 * TAU)


func alarm_hand_minutes() -> float:
	return hand_minutes("AlarmHand")


## Where a hand points on the dial, in minutes of the twelve-hour round (the
## minute hand reads its sixty-minute round as twelfths of 720).
func hand_minutes(component: String) -> float:
	var hand: Node3D = pivots[component]
	var rest := hand.get_meta("rest") as Transform3D
	var turned := (rest.affine_inverse() * hand.transform).basis
	var angle := -atan2(turned.x.y, turned.x.x)
	return fposmod(angle / TAU * 720.0, 720.0)


# --- the ledger and the dater -------------------------------------------------

## The dater's plunger: pressed home, the die meets the page and the day is
## stamped and kept. Released, its spring returns it.
func plunger_grip() -> Dictionary:
	var plunger: Node3D = pivots.get("Plunger")
	if not ready_ok or plunger == null:
		return {}
	var travel := float(spec.plunger.travel_m)
	return {"owner": self, "part": plunger, "frame": self, "kind": "slide", "axis": Vector3.DOWN,
		"minimum": 0.0, "maximum": travel, "gesture_screen_axis": Vector2.DOWN,
		"read": func(): return _plunger_travel,
		"owns": func(): return _hand,
		"begin": func():
			if _hand or RealityState.save_write_blocked:
				return false
			if _spring != null and _spring.is_valid():
				_spring.kill()
			_hand = true
			_pressed_home = false
			return true,
		"write": func(value: float):
			if not _hand:
				return
			_set_plunger(clampf(value, 0.0, travel))
			if _plunger_travel >= travel - 0.0005 and not _pressed_home:
				_pressed_home = true
				_stamped(),
		"end": func():
			_hand = false
			_spring = create_tween()
			_spring.tween_method(_set_plunger, _plunger_travel, 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			manipulation_changed.emit()}


func _set_plunger(value: float) -> void:
	_plunger_travel = value
	var plunger: Node3D = pivots.Plunger
	plunger.transform = (plunger.get_meta("rest") as Transform3D).translated(Vector3.DOWN * value)


func _stamped() -> void:
	var date: Dictionary = clock.local_datetime() if clock != null else {}
	var state := saved_state()
	if not date.is_empty():
		state.stamped_day = CampaignWeather.date_key(date)
	_write_state(state)
	_show_impression()
	_keep(DESK_SLIP)


func _build_impression() -> void:
	var row: Dictionary = {}
	for label: Dictionary in spec.get("labels", []):
		if bool(label.get("stamped", false)):
			row = label
	if row.is_empty():
		return
	_impression = _label(str(row.font), float(row.height))
	_impression.name = "StampedDate"
	_impression.modulate = Color.from_string(str(row.color), Color.DARK_RED)
	_impression.visibility_range_end = 6.0
	add_child(_impression)
	_impression.position = Vector3(float(row.at[0]), float(row.at[1]), float(row.at[2]))


## The impression lies flat on the page and reads the right way for the
## player standing at the desk: its lines run across their view, top away.
func _orient_impression() -> void:
	if _impression == null or not _impression.is_inside_tree():
		return
	var at := _impression.global_position
	var away := Vector3.FORWARD
	if reader_from.is_finite():
		away = (at - reader_from).slide(Vector3.UP)
	if away.length() < 0.01:
		away = Vector3.FORWARD
	away = away.normalized()
	var right := away.cross(Vector3.UP).normalized()
	_impression.global_basis = Basis(right, away, Vector3.UP)


func _show_impression() -> void:
	if _impression == null:
		return
	var day := str(saved_state().stamped_day)
	_impression.visible = not day.is_empty()
	if day.is_empty():
		return
	var parts := day.split("-")
	_impression.text = "%d %s %s" % [int(parts[2]), MONTHS[clampi(int(parts[1]) - 1, 0, 11)], parts[0]]
	_orient_impression()


func impression_text() -> String:
	return _impression.text if _impression != null and _impression.visible else ""


# --- keeping the day ----------------------------------------------------------

## The state this owner keeps: whether the alarm is set, and the last stamped day.
static func default_state() -> Dictionary:
	return {"alarm_set": false, "stamped_day": ""}


static func saved_state() -> Dictionary:
	var value: Variant = RealityState.data.get(SAVE_KEY, {})
	var state := default_state()
	if value is Dictionary and valid(value):
		state.alarm_set = bool(value.alarm_set)
		state.stamped_day = str(value.stamped_day)
	return state


static func _write_state(state: Dictionary) -> void:
	RealityState.data[SAVE_KEY] = {"alarm_set": bool(state.alarm_set), "stamped_day": str(state.stamped_day)}


## A saved manual_save field: exactly the set alarm and the stamped day.
static func valid(value: Variant) -> bool:
	if value is not Dictionary or value.size() != 2:
		return false
	if value.get("alarm_set") is not bool or value.get("stamped_day") is not String:
		return false
	var day: String = value.stamped_day
	if day.is_empty():
		return true
	var parts := day.split("-")
	if parts.size() != 3 or day.length() != 10 or not day.replace("-", "").is_valid_int():
		return false
	return day == "%04d-%02d-%02d" % [int(parts[0]), int(parts[1]), int(parts[2])] \
			and CampaignClock._valid_date_values({"year": int(parts[0]), "month": int(parts[1]), "day_of_month": int(parts[2])})


## Saves through the one save authority; prints the slip only when it held.
func _keep(slip: Dictionary) -> void:
	last_save_ok = RealityState.save_game()
	last_slip_printed = false
	if last_save_ok:
		last_slip_printed = _print_slip(slip)
	kept.emit(kind, last_save_ok)


## The confirmation of the player's own act is a genuine field copy, not a
## courtesy slip: it prints even over an unfinished automatic page (the
## teletype gives a field copy that priority). A call holding the set, or an
## unpowered set, prints nothing; the save itself has already held.
func _print_slip(slip: Dictionary) -> bool:
	var player := get_tree().get_first_node_in_group("player_controller") as PlayerController
	if player == null or player.call_locked or not is_instance_valid(player.carried_device) \
			or not player.carried_device.has_method("print_telegram_card"):
		return false
	return bool(player.carried_device.call("print_telegram_card", slip.duplicate(true)))


func manipulation_target(hit: Dictionary) -> Dictionary:
	var collider: Variant = hit.get("collider")
	if kind == "bedside_alarm" and pivots.has("WindKey") and collider is Node and pivots.WindKey.is_ancestor_of(collider):
		return key_grip()
	if kind == "day_ledger" and pivots.has("Plunger") and collider is Node and pivots.Plunger.is_ancestor_of(collider):
		return plunger_grip()
	return {}


func mechanism_snapshot() -> Dictionary:
	return {"key_turn": _key_turn, "plunger": _plunger_travel, "state": saved_state()}
