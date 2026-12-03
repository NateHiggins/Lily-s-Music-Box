extends Node3D
## A part the hand draws out to find something: a notebook off a stack, a plug out of a
## drain. It won't move before its date, and it goes back when let go. Drawing it all the
## way out the first time grants its flag and prints what was found.

const Manipulation := preload("res://scripts/props/manipulation_area.gd")
const GESTURE_PIXELS := 220.0

var part: Node3D
var axis := Vector3.BACK
var reach := 0.1
var from_date := ""
var from_minute := 0
var flag := ""
var note: Dictionary = {}
var goods: Dictionary = {}
## A book read again prints what's in it now, each full draw. Empty for a one-time find.
var reader := Callable()
## Empty when it can always be drawn; false shuts it, as a closed shop does.
var open_check := Callable()
var travel := 0.0
var _held := false
var _read_this_pass := false
var _origin := Vector3.ZERO
var _clock := CampaignClock.new()


func configure(moving: Node3D) -> void:
	part = moving
	_origin = part.position
	Manipulation.install(part, grip)


func due() -> bool:
	if from_date == "":
		return true
	if not _clock.bind_state():
		return false
	var local := _clock.local_datetime()
	if local.is_empty():
		return false
	var today := "%04d-%02d-%02d" % [int(local.year), int(local.month), int(local.day)]
	return today > from_date or (today == from_date and _clock.minute_of_day() >= from_minute)


func grip() -> Dictionary:
	if part == null or not due() or (open_check.is_valid() and not bool(open_check.call())):
		return {}
	return {"owner": self, "part": part, "frame": self, "kind": "slide", "axis": axis,
		"minimum": 0.0, "maximum": reach, "gesture_travel_px": GESTURE_PIXELS, "gesture_screen_axis": Vector2.DOWN,
		"read": func(): return travel,
		"write": func(value: float):
			if _held:
				_move(value),
		"begin": func():
			if _held:
				return false
			_held = true
			_read_this_pass = false
			return true,
		"owns": func(): return _held,
		"end": func(): _held = false}


func _move(value: float) -> void:
	if not is_finite(value):
		return
	travel = clampf(value, 0.0, reach)
	part.position = _origin + axis * travel
	if travel >= reach - 0.000001:
		_found()


func _found() -> void:
	if reader.is_valid():
		if not _read_this_pass:
			_read_this_pass = true
			var player := get_tree().get_first_node_in_group("player_controller") as PlayerController
			if player != null:
				player.present_service_note(self, reader.call())
		return
	if flag == "" or not RealityState.grant_knowledge(flag):
		return
	if not goods.is_empty():
		PersonInventory.carry_goods(PersonInventory.PLAYER, str(goods.id), str(goods.name), str(goods.form))
	if not note.is_empty():
		# What was found is kept, not only printed once: it goes in the case's evidence folder.
		PaperPocket.file_evidence(flag, str(note.get("title", "")), str(note.get("body", "")))
	RealityState.commit()
	var player := get_tree().get_first_node_in_group("player_controller") as PlayerController
	if player != null and not note.is_empty():
		player.present_service_note(self, note)


func _physics_process(delta: float) -> void:
	if _held or travel <= 0.0:
		return
	travel = move_toward(travel, 0.0, delta * 0.16)
	part.position = _origin + axis * travel
