extends Node3D
const Shifts = preload("res://showcase/neighbour_shifts.gd")
const Arcade = preload("res://showcase/encore.gd")
const Errands = preload("res://showcase/errands.gd")
var failures := 0


func check(ok, message):
	if not ok:
		if failures<6: push_error(message)
		failures += 1


func _ready():
	run.call_deferred()


func run():
	RealityState.persistence_enabled = false
	var seen = {}
	var all_ids = Shifts.Tailor.OUTFITS.keys()
	for id in all_ids:
		check(id in Shifts.FIRST_FAVOUR,"No first errand "+id)
		var jobs = {}
		for completed in Errands.JOBS.size():
			jobs[Shifts.favour(Shifts.title(id),completed,Errands.JOBS.size())] = true
		check(jobs.size()==Errands.JOBS.size(),"Repeated request "+id)
	for h in 24:
		var ids = Shifts.roster(h, "", -1)
		for id in ids:
			check(all_ids.has(id) and ids.count(id)==1,"Bad shift "+str(h))
			seen[id] = true
		for id in all_ids:
			for address in 4:
				var held = Shifts.roster(h, Shifts.title(id), address)
				check(held[0]!=held[1] and held[2] not in Shifts.REGULARS and held[2] not in held.slice(0,2),"Double booked "+str(held))
				if address < 2: check(held[address]==id,"Missed delivery")
				if address == 2: check(id in held.slice(0,2),"Missed arcade")
				if address == 3: check(held[2]==id or id in Shifts.REGULARS,"Missed club")
	check(seen.size()==all_ids.size(), "Missing cast")
	var shifts = Shifts.new()
	var pair = []
	for id in ["cal_dwyer", "transient_guests_b"]:
		while not shifts._ready_to_wear(id) and not shifts.refused.has(id):
			await get_tree().process_frame
		var actor = Shifts.Visitor.new()
		actor.owns_resident_interaction = false
		actor.externally_driven = true
		actor.setup(Shifts.title(id),id,"",CastBodies.cast_model(id))
		add_child(actor)
		check(actor.cast_body!=null and actor.cast_body.ready_ok,id+" failed to mount")
		actor.set_route_motion(true, 0., .82)
		await get_tree().process_frame
		for place in ["street","market","club","gallery"]:
			actor.set_route_motion(false,0.,0.)
			Shifts.gesture(actor,false,false,place,Vector3.FORWARD,.1)
			await get_tree().process_frame
			check(actor._animation_player.is_playing(),place+" gesture missing")
		actor.hide()
		pair.append(actor)
	var bag = {"passers":pair, "hall":{"walkers":pair.duplicate()}, "nearby":pair[0].display_name, "remaining":0.}
	shifts._reverse_pair(bag)
	check(pair[0].resident_id=="cal_dwyer","Interrupted interaction")
	bag.nearby = ""
	shifts._reverse_pair(bag)
	check(pair[1].resident_id=="cal_dwyer" and bag.hall.walkers==pair,"Failed route exchange")
	for actor in pair:
		actor.queue_free()
	print("SHIFT CHECK ",seen.size()," scheduled, ",failures," failed")
	get_tree().quit(1 if failures else 0)
