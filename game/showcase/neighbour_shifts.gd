extends RefCounted
## The street and grocery share two bodies with the arcade. The third
## shift walks the club aisle, separate from the five reserved tables.
const Tailor = preload("res://showcase/supper_club.gd")
const Routine = preload("res://scripts/characters/resident_routines.gd")
# First favour, indexed into Errands.LINES. Later visits rotate the stock.
const FIRST_FAVOUR = {
	"teresa_vale":5, "jonah_price":3, "mina_vale":7, "nadia_quell":0,
	"sacha_reed":4, "rhea_sato":5, "juno_kells":6, "iris_bell":9,
	"omar_bell":1, "cam_ortiz":2, "lena_ortiz":8, "malcolm_reed":11,
	"evelyn_marsh":3, "noel_price":8, "peter_wren":3, "mae_kessler":7,
	"cal_dwyer":6, "transient_guests_a":0, "transient_guests_b":10,
}
const NAMES = {"transient_guests_a":"Travelling Guest", "transient_guests_b":"Visiting Guest"}
# Civil hour -> avenue, grocery, aisle. Each row also gives the two
# promenade walkers when their outdoor routes are parked.
const DAY = [
	["teresa_vale","jonah_price","mina_vale"],
	["nadia_quell","sacha_reed","rhea_sato"],
	["juno_kells","iris_bell","jonah_price"],
	["omar_bell","cam_ortiz","transient_guests_b"],
	["mina_vale","teresa_vale","sacha_reed"],
	["lena_ortiz","malcolm_reed","omar_bell"],
	["evelyn_marsh","noel_price","teresa_vale"],
	["peter_wren","lena_ortiz","mae_kessler"],
	["mae_kessler","evelyn_marsh","nadia_quell"],
	["transient_guests_a","transient_guests_b","malcolm_reed"],
	["evelyn_marsh","peter_wren","cal_dwyer"],
	["cal_dwyer","jonah_price","noel_price"],
	["omar_bell","iris_bell","transient_guests_a"],
	["rhea_sato","mina_vale","mae_kessler"],
	["malcolm_reed","sacha_reed","iris_bell"],
	["noel_price","cal_dwyer","rhea_sato"],
	["nadia_quell","mae_kessler","mina_vale"],
	["jonah_price","omar_bell","sacha_reed"],
	["cam_ortiz","juno_kells","nadia_quell"],
	["transient_guests_b","transient_guests_a","teresa_vale"],
	["iris_bell","rhea_sato","mina_vale"],
	["sacha_reed","noel_price","transient_guests_b"],
	["teresa_vale","nadia_quell","transient_guests_a"],
	["mina_vale","omar_bell","cal_dwyer"],
]
const REGULARS = ["cam_ortiz","juno_kells","lena_ortiz","evelyn_marsh","peter_wren"]
var hour := -1
var elapsed := 0.
var shared_seconds := -1.
var stamp := INF
var waiting := {}
var _loading := {}
var pending_id := ""
var current_ids := []
var previous_hour := -1
var previous_day := -1
var previous_client := ""
var previous_address := -1
var refused := {}


# Skip the campaign's home dressing. A guest arrives in their one fitted look.
class Visitor extends "res://scripts/characters/orison_v2_resident_presentation.gd":
	func _build_cast_body() -> bool:
		var body = CastPresentation.new()
		body.name = "CastBody"
		body.configure(resident_id, model_path, Tailor.OUTFITS[resident_id])
		add_child(body)
		if not body.ready_ok:
			return false
		_animation_player = body.drive_with_clips()
		if not _animation_player:
			return false
		cast_body = body
		_model = body.model
		attention = body.attention
		Tailor.dress(body)
		return true


static func title(id):
	return NAMES.get(id, id.capitalize())


static func favour(client, completed, count):
	for id in FIRST_FAVOUR:
		if title(id) == client:
			return posmod(FIRST_FAVOUR[id] + completed * 5, count)
	return posmod(client.hash() + completed * 5, count)


static func roster(h, client, address):
	var ids = DAY[posmod(h,24)].duplicate()
	# A delivery is a promise. Keep the requester in the agreed room
	# through a change of shift, a poster jump and a saved-game reload.
	if client == "" or address < 0 or address > 3:
		return ids
	for id in Tailor.OUTFITS:
		if title(id) != client:
			continue
		if address == 3 and id in REGULARS:
			return ids
		var slot = [0,1,0,2][address]
		if address == 2 and ids[1] == id:
			slot = 1
		var other = ids.find(id)
		if other >= 0 and other != slot:
			var substitute = ids[slot]
			if other == 2 and substitute in REGULARS:
				substitute = "mina_vale" if not ids.has("mina_vale") else "rhea_sato"
				if ids.has(substitute):
					substitute = "cal_dwyer"
			ids[other] = substitute
		ids[slot] = id
		break
	return ids


static func shared_time(demo) -> float:
	if demo and demo.has_method("neighbourhood_seconds"):
		return demo.neighbourhood_seconds()
	return -1.


# A conversation holds only this player's copy of the walker. Catch up on
# foot afterwards, taking the short way around the loop without reversing.
static func rejoin(previous: float, target: float, period: float, delta: float) -> float:
	var gap := wrapf(target - previous, -.5 * period, .5 * period)
	if gap < 0. and gap > -.1:
		return previous
	if gap >= 0. and gap <= delta * 1.65:
		return target
	return previous + delta * (.4 if gap < 0. else 1.65)


# Resolve close passes in world space. Use coordinate order to break ties
# so that a pair standing either side of an aisle see the same decision.
static func closest(point: Vector3, viewer: Vector3, visitors: Array) -> Vector3:
	var pickup := viewer
	var best := point.distance_squared_to(viewer)
	for guest: Vector3 in visitors:
		var gap := point.distance_squared_to(guest)
		if gap < best or (gap == best and guest < pickup):
			best = gap
			pickup = guest
	return pickup


func advance(bag, delta):
	var sky = bag.demo.preview_clock
	if bag.demo.bill_elapsed >= 0. and shared_seconds < 0.:
		return
	# The sky holds a composed instant below the roof. Give the neighbours
	# a compressed day there, anchored anew whenever the poster changes.
	if stamp != sky.position_minutes:
		stamp = sky.position_minutes
		elapsed = 0.
	elapsed += delta
	var scene_time = shared_seconds if shared_seconds >= 0. else sky.minute_of_day() * 2. + elapsed
	var civil = -1.
	if bag.demo is Object and bag.demo.has_method("civil_minute"):
		civil = bag.demo.civil_minute()
	var day = floori(civil / 1440.) if civil >= 0. else 0
	hour = posmod(floori(civil / 60. if civil >= 0. else scene_time / 120.), 24)
	# Dress the offstage promenade while a new arrival is still on the roof.
	if bag.location < 0 or (bag.location > 3 and (shared_seconds < 0. or bag.location != 4)):
		return
	if current_ids.is_empty() or previous_client != bag.client or previous_address != bag.address or hour != previous_hour or previous_day != day:
		previous_client = bag.client
		previous_address = bag.address
		# Stagger the rota so a regular visitor at the same hour sees new faces.
		previous_day = day
		current_ids = roster(hour + 5 * day, bag.client, bag.address)
		previous_hour = hour
	var active = current_ids.slice(2) if bag.location == 3 else current_ids.slice(0,2)
	if pending_id != "" and pending_id not in active:
		if _ready_to_wear(pending_id) or refused.has(pending_id):
			waiting.erase(pending_id)
			pending_id = ""
	var ids = current_ids
	if bag.location == 3:
		if is_instance_valid(bag.mina):
			_exchange(bag, 2, ids[2], bag.mina)
		return
	# A poster jump can reverse the pair. Exchange both routes together
	# once neither actor is visible, without mounting either model twice.
	if bag.passers.size() == 2 and bag.passers[0].resident_id == ids[1] and bag.passers[1].resident_id == ids[0]:
		_reverse_pair(bag)
		return
	for i in bag.passers.size():
		if i > 1:
			break
		if _exchange(bag, i, ids[i], bag.passers[i]):
			break


func _can_leave(bag, old):
	if old.display_name == bag.nearby or (bag.remaining > 0. and bag.nearby != ""):
		return false
	if not old.is_visible_in_tree():
		return true
	var eye = bag.demo.player.camera
	var at = old.global_position + Vector3.UP
	if eye.global_position.distance_to(at) < 2.8:
		return false
	for offset in [Vector3.ZERO, Vector3.UP*.85, Vector3.DOWN*.9, eye.global_basis.x*.42, -eye.global_basis.x*.42]:
		if eye.is_position_in_frustum(at+offset):
			return false
	return true


func _reverse_pair(bag):
	var first = bag.passers[0]
	var second = bag.passers[1]
	if not _can_leave(bag,first) or not _can_leave(bag,second):
		return
	var pose = first.transform
	first.transform = second.transform
	second.transform = pose
	for key in ["walk_time","yield_lane","promenade"]:
		var a = first.get_meta(key,0.)
		first.set_meta(key,second.get_meta(key,0.))
		second.set_meta(key,a)
	bag.passers.reverse()
	for i in 2:
		bag.hall.walkers[i] = bag.passers[i]


func _exchange(bag, slot, id, old):
	if old.resident_id == id or refused.has(id) or not _can_leave(bag, old):
		return false
	if slot < 2 and bag.passers.size() >= 2 and bag.passers[1-slot].resident_id == id:
		return false
	if pending_id != "" and pending_id != id:
		return false
	pending_id = id
	if not _ready_to_wear(id):
		if refused.has(id):
			waiting.erase(id)
			pending_id = ""
		return false
	var next = Visitor.new()
	next.owns_resident_interaction = false
	next.externally_driven = true
	next.setup(title(id), id, "", CastBodies.cast_model(id))
	next.transform = old.transform
	next.process_mode = old.process_mode
	next.visible = old.visible
	for key in ["walk_time","yield_lane","promenade"]:
		if old.has_meta(key):
			next.set_meta(key,old.get_meta(key))
	old.get_parent().add_child(next)
	waiting.erase(id)
	pending_id = ""
	if not next.cast_body:
		next.queue_free()
		refused[id] = true
		push_error("Cannot dress visitor " + id)
		return false
	if slot == 2:
		next.set_meta("ready_for_aisle",true)
		bag.mina = next
	else:
		bag.hall.walkers[slot] = next
		bag.passers[slot] = next
	old.hide()
	old.queue_free()
	print("SHIFT ",hour," route ",slot," ",id)
	return true


func _ready_to_wear(id):
	if not _request_outfit(id):
		return false
	collect_outfits()
	return not refused.has(id) and not waiting[id].values().has(null)


func _request_outfit(id):
	if not waiting.has(id):
		var model = CastBodies.cast_model(id)
		var files = [model]
		for piece in Tailor.OUTFITS[id]:
			files.append(model.get_basename()+"__"+piece+".gltf")
		waiting[id] = {}
		for path in files:
			if ResourceLoader.load_threaded_request(path,"PackedScene") != OK:
				refused[id] = true
				push_error("Missing visitor resource " + path)
				return false
			waiting[id][path] = null
			_loading[path] = id
	return true


# A shift can go offstage while its model is still arriving. Each accepted
# request needs a matching get even when the player has left the promenade.
func collect_outfits(retiring := false):
	if _loading.is_empty() and not retiring:
		return
	for path in _loading.keys():
		if not retiring and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var id = _loading[path]
		_loading.erase(path)
		var piece = ResourceLoader.load_threaded_get(path)
		if retiring or not waiting.has(id):
			continue
		if piece == null:
			refused[id] = true
			push_error("Failed visitor import " + path)
		else:
			waiting[id][path] = piece
	if retiring:
		waiting.clear()
		pending_id = ""


static func gesture(actor, moving, speaking, place, viewer, delta):
	var action = "walk" if moving else ("talk" if speaking else place)
	if speaking:
		var d = viewer - actor.global_position
		actor.global_rotation.y = lerp_angle(actor.global_rotation.y, atan2(d.x,d.z), minf(1.,delta*6.))
	if actor.get_meta("shift_action","") == action:
		return
	actor.set_meta("shift_action", action)
	if moving or actor.mina_animation:
		return
	var id = actor.resident_id
	if id in NAMES:
		id = "transient_guests"
	var traits = Routine.CHARACTER_ROLES.get(id,{})
	var role = "wait"
	match action:
		"market": role = traits.get("busy","busy")
		"street": role = traits.get("idle","glance")
		"club": role = traits.get("settle","idle")
		"gallery": role = "look_up" if traits.get("idle") != "glance" else "glance"
	# Keep the gestures inside a standing pedestrian's clearance.
	if role == "settle": role = "wait"
	if role == "reach": role = "busy"
	actor.play_case_role(Routine.ROLES[role])
