extends Node3D
## The opt-in Tuesday break borrows the live staff bodies from HarukiyaCast.
const Walk := preload("res://scripts/characters/harukiya_show_walk.gd")
const Paths := preload("res://scripts/characters/harukiya_rehearsal_paths.gd")
const Props := preload("res://scripts/characters/harukiya_rehearsal_props.gd")
const ADELA := "adela_voss"
const STACY := "stacy"
const LILY := "lily"
const MARKS := {
	STACY: Vector3(-1.55, -2.787313, -31.955),
	LILY: Vector3(-2.03, -2.8, -34.175),
	ADELA: Vector3(-1.47, -2.8, -33.365),
}
const LINES := [
	{"speaker":STACY, "text":"House rule. Nobody eats standing up unless they're on wages."},
	{"speaker":ADELA, "text":"Do we count?"},
	{"speaker":STACY, "text":"Sit down."},
	{"speaker":ADELA, "text":"Promising."},
]
const SEAT_SECONDS := 1.55
const ADELA_WAIT := Vector3(-.75, -2.8, -33.455)
const ROOM_WAIT_SECONDS := 9.

enum Phase { IDLE, REQUESTED, WALK, SAUCER, PULL, SIT, TALK, RISE, OUT, RESET_CHAIR, WAIT, WAIT_FOR_ROOM }
var phase := Phase.IDLE
var last_refusal := ""
var cast_owner: Node3D
var _frame: Node3D
var _visitor: Node3D
var _cast := {}
var _homes := {}
var _moved := {}
var _dialogue_tree: Dictionary
var _visit: Dictionary
var _date := ""
var _motor: RefCounted
var _mark := ""
var _seconds := 0.
var _blend := 0.
var _pull := 0.
var _props: RefCounted
var _paths := Paths.new()
var _saucer_done := false
var _seated_done := false
var _waiting_for := ""
var _last_wait_position := Vector3.INF
var _last_room_probe := 0.


func _ready() -> void:
	set_physics_process(false)


func busy() -> bool:
	return phase != Phase.IDLE


func can_offer(player: Node3D) -> bool:
	return not busy() and _available(player, true)


func request(player: Node3D) -> bool:
	if not can_offer(player):
		return false
	_visitor = player
	last_refusal = ""
	_visit = RealityState.data
	_date = cast_owner.conversations.today()
	phase = Phase.REQUESTED
	set_physics_process(true)
	return true


func _available(player: Node3D, allow_dialogue := false) -> bool:
	if not is_instance_valid(player) or cast_owner.finale or cast_owner.stage_busy():
		return false
	var talk: ResidentConversations = cast_owner.conversations
	if player.call_locked:
		var owned := talk.owns_dialogue_input(player as PlayerController)
		var our_panel := is_same(talk.dialogue._tree, _dialogue_tree) if not _dialogue_tree.is_empty() else talk._active_resident == STACY
		if not allow_dialogue or not owned or not our_panel:
			return false
	var clock: RefCounted = cast_owner.world.campaign_clock
	if clock == null or clock.day_info().get("day") != "tue" or clock.minute_of_day() >= 21 * 60:
		return false
	var performance: Array = talk.mystery.get(ADELA, {}).get("threads", [])
	if not performance.any(func(thread):
			return thread.id == "av_set" and talk._thread_in_scene(thread, talk.today(), talk.minute_now())):
		return false
	if not cast_owner.counter.on_shift() or not cast_owner.lily_is_here() or not cast_owner._adela_is_here():
		return false
	for id: String in MARKS:
		var actor: Node3D = cast_owner._actor_for(id)
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			return false
	var offset: Vector3 = player.global_position - cast_owner.counter.global_position
	return absf(offset.y) < 1.5 and offset.slide(Vector3.UP).length() <= 5.


func _physics_process(delta: float) -> void:
	if not is_same(_visit, RealityState.data) or cast_owner.finale:
		shutdown()
		return
	var talk: ResidentConversations = cast_owner.conversations
	var staging := phase in [Phase.REQUESTED, Phase.WALK, Phase.SAUCER, Phase.PULL, Phase.SIT, Phase.TALK, Phase.WAIT_FOR_ROOM]
	var owns_exchange := not _dialogue_tree.is_empty()
	var dialogue_matches := owns_exchange and talk.performance_active() and is_same(talk.dialogue._tree, _dialogue_tree)
	var interrupted := not dialogue_matches if owns_exchange else talk.dialogue.attention_active()
	if staging and (not _available(_visitor, dialogue_matches) or talk.today() != _date or interrupted):
		last_refusal = "attendance or input changed"
		_return_cast()
	_seconds += delta
	match phase:
		Phase.REQUESTED:
			_begin()
		Phase.WALK, Phase.OUT:
			_walk(delta)
		Phase.SAUCER:
			_props.place_saucer(_cast[STACY], clampf(_seconds / 1.1, 0., 1.))
			if _seconds >= 1.1:
				_saucer_done = true
				phase = Phase.TALK
		Phase.PULL:
			_pull = smoothstep(0., 1., _seconds / 1.05)
			_props.move_chair(_cast[LILY], _pull)
			if _seconds >= 1.05:
				_props.move_chair(_cast[LILY], 1., 0.)
				_leg(ADELA, false)
		Phase.SIT:
			_blend = move_toward(_blend, 1., delta / SEAT_SECONDS)
			_props.sit(_blend)
			if _blend >= 1.:
				_seated_done = true
				phase = Phase.TALK
		Phase.TALK:
			if not _seated_done and talk.dialogue.current_node_id == ResidentConversations.performance_node_id(2):
				phase = Phase.PULL
				_seconds = 0.
		Phase.RISE:
			_blend = move_toward(_blend, 0., delta / SEAT_SECONDS)
			_props.sit(_blend)
			if _blend <= 0.:
				_props.release_seat()
				_next_return()
		Phase.RESET_CHAIR:
			_pull = move_toward(_pull, 0., delta / 1.05)
			_props.move_chair(_cast[LILY], _pull, 1. if _cast[LILY].visible else 0.)
			if _pull <= 0.:
				_props.move_chair(_cast[LILY], 0., 0.)
				_next_return()
		Phase.WAIT:
			if _seconds >= .75:
				_next_return()
		Phase.WAIT_FOR_ROOM:
			if _seconds > ROOM_WAIT_SECONDS:
				_return_cast()
			elif _seconds - _last_room_probe >= .25 and _visitor.global_position.distance_to(_last_wait_position) >= .04:
				_leg(_waiting_for, false)


func _begin() -> void:
	_frame = cast_owner.world.adapter.root
	for id: String in MARKS:
		var actor: Node3D = cast_owner._actor_for(id)
		if actor.storey_held or actor.attention.pipeline.work_hands != null or actor.attention.pipeline.sewing_seat != null:
			last_refusal = "%s presentation already held" % id
			shutdown()
			return
		_cast[id] = actor
		_homes[id] = actor.global_transform
	_props = Props.new()
	if not _clear_at(null, _frame.to_global(Props.CHAIR_MARK)) or not _props.mount(self, _frame):
		last_refusal = "rehearsal fixtures could not be placed"
		shutdown()
		return
	_leg(STACY, false)


func _clear_at(actor: Node3D, point: Vector3) -> bool:
	if is_instance_valid(_visitor):
		var offset := _visitor.global_position - point
		if absf(offset.y) < 1.5 and offset.slide(Vector3.UP).length() < .55:
			return false
	for other: Node3D in _cast.values():
		if other == actor or not other.visible:
			continue
		var offset := other.global_position - point
		if absf(offset.y) < 1.2 and offset.slide(Vector3.UP).length() < .55:
			return false
	return true


func _leg(id: String, returning: bool) -> void:
	var actor: Node3D = _cast[id]
	var mark: Vector3 = ADELA_WAIT if id == ADELA and _dialogue_tree.is_empty() else MARKS[id]
	var target: Vector3 = _homes[id].origin if returning else _frame.to_global(mark)
	var route: PackedVector3Array = _paths.find_path(cast_owner.bar_region, actor.global_position, target)
	_motor = Walk.new()
	_motor.clearance = _clear_at
	var started: bool = not route.is_empty() and _motor.begin(actor, route)
	if not started:
		last_refusal = "no clear route for %s" % id if route.is_empty() else "%s could not borrow the walk clip" % id
		_motor = null
		if returning:
			phase = Phase.WAIT
			_seconds = 0.
		elif route.is_empty() and _dialogue_tree.is_empty():
			if phase != Phase.WAIT_FOR_ROOM:
				cast_owner.counter.show_notice("Make a little room at the end of the bar.")
				_seconds = 0.
			phase = Phase.WAIT_FOR_ROOM
			_waiting_for = id
			_last_wait_position = _visitor.global_position
			_last_room_probe = _seconds
		else:
			_return_cast()
		return
	_mark = id
	if not returning:
		last_refusal = ""
	_moved[id] = true
	phase = Phase.OUT if returning else Phase.WALK
	_seconds = 0.


func _walk(delta: float) -> void:
	var actor: Node3D = _cast[_mark]
	if phase == Phase.OUT and not actor.visible:
		actor.global_transform = _homes[_mark]
		_moved.erase(_mark)
		_release_motor()
		_next_return()
		return
	_motor.advance(delta)
	if not _motor.arrived:
		if phase == Phase.WALK and _seconds > 13.:
			last_refusal = "%s walk interrupted by %s" % [_mark, _motor.blocked_by]
			_return_cast()
		return
	_release_motor()
	_seconds = 0.
	if phase == Phase.OUT:
		actor.global_transform = _homes[_mark]
		_moved.erase(_mark)
		_next_return()
	elif _mark == STACY:
		_props.turn(actor, _frame.to_global(Props.SAUCER_MARK))
		_leg(LILY, false)
	elif _mark == LILY:
		_props.turn(actor, _props.chair.global_position)
		_leg(ADELA, false)
	elif _dialogue_tree.is_empty():
		_open_exchange()
	elif _props.prepare_seat(actor):
		phase = Phase.SIT
	else:
		last_refusal = "Adela's seat pose could not be bound"
		_return_cast()


func _open_exchange() -> void:
	var talk: ResidentConversations = cast_owner.conversations
	var lines := LINES.duplicate(true)
	lines[0]["continue_when"] = func(): return _saucer_done
	lines[2]["continue_when"] = func(): return _seated_done
	_props.turn(_cast[ADELA], _cast[STACY].global_position)
	if talk.start_performance_sequence(STACY, lines, _visitor, [LILY]):
		_dialogue_tree = talk.dialogue._tree
		phase = Phase.SAUCER
	else:
		_return_cast()


func _return_cast() -> void:
	_release_motor()
	_close_dialogue()
	if _blend > 0.:
		phase = Phase.RISE
	else:
		_next_return()


func _next_return() -> void:
	if _moved.has(ADELA):
		_return_leg(ADELA)
	elif _pull > 0.:
		phase = Phase.RESET_CHAIR
	elif _moved.has(LILY):
		_return_leg(LILY)
	elif _moved.has(STACY):
		_return_leg(STACY)
	else:
		shutdown()


func _return_leg(id: String) -> void:
	var actor: Node3D = _cast[id]
	if not actor.visible:
		actor.global_transform = _homes[id]
		_moved.erase(id)
		_next_return()
	else:
		_leg(id, true)


func _close_dialogue() -> void:
	var talk: ResidentConversations = cast_owner.conversations
	if not _dialogue_tree.is_empty() and is_same(talk.dialogue._tree, _dialogue_tree):
		talk.cancel_performance()
	_dialogue_tree = {}


func _release_motor() -> void:
	if _motor != null:
		_motor.release()
		_motor = null


func shutdown() -> void:
	_release_motor()
	_close_dialogue()
	if _props != null:
		_props.release()
		_props = null
	for id: String in _moved:
		if is_instance_valid(_cast[id]):
			_cast[id].global_transform = _homes[id]
	_moved.clear()
	_cast.clear()
	_homes.clear()
	_visitor = null
	_visit = {}
	_blend = 0.
	_pull = 0.
	_saucer_done = false
	_seated_done = false
	_waiting_for = ""
	_last_wait_position = Vector3.INF
	phase = Phase.IDLE
	set_physics_process(false)
