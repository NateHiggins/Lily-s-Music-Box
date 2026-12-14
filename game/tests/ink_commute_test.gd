extends Node3D

const Trips = preload("res://showcase/ink_commute.gd")
const Cast = preload("res://showcase/quarter.gd")
const Local = preload("res://showcase/ink_local.gd")
var errors = 0
var cast = Cast.new()
var subway = Local.new()

func check(ok,why):
	if ok:return
	if errors<5:push_error(why)
	errors+=1

func trace(a,_b):
	return {"position":Vector3(a.x,0.,a.z)}

func _ready():
	add_child(cast)
	cast.set_process(false)
	cast.setup({"parts":{},"deck":self,"demo":{}})
	for zone in range(1,5): cast.populate(zone,self)
	check(cast.actors.size()==45,"Roster missing")
	add_child(subway)
	subway.add_child(subway.entrance)
	var bar = Node3D.new()
	add_child(bar)
	bar.position.z = -9.795
	subway.entrance.global_position = bar.to_global(Trips.ENTRANCE)
	subway.build()
	var road = {"bar":bar,"gateway":Vector3(14,0,28),"subway":subway,"grocery":{"front":Vector3(16,0,10)}}
	var seen = {}
	var trips = cast.trips
	subway.inside = true
	for run in 96:
		var now = run*Trips.HEADWAY
		var arriving = []
		var leaving = []
		for i in cast.actors:
			var pass_it = trips.ticket(i,now+12.)
			if pass_it.x!=Trips.PLATFORM:continue
			if pass_it.y>0.: arriving.append(i)
			else: leaving.append(i)
		check(arriving.size()==1 and leaving.size()==1,"Double booking "+str(run))
		if arriving.size()!=1:continue
		var id = arriving[0]
		seen[id] = true
		var a = cast.actors[id]
		var actor = a.node
		var ret = now+Trips.HEADWAY*Trips.return_offset(id)
		for sample in [[now+7.,0],[now+9.,1],[now+18.,1],[now+23.,2],[now+27.,2],[now+36.,2],[now+55.,3],[ret-14.,2],[ret+6.,1],[ret+16.,1],[ret+18.,0]]:
			subway.inside = sample[1]==1
			var result = trips.update(cast,id,a,road,sample[0])
			check(result==sample[1],"Wrong stop "+str(id)+" "+str(sample))
			check(a.node==actor and a.mark.get_meta("seat")==id,"Lost identity")
			if sample[0]==now+23.:
				var curb = subway.entrance.to_local(actor.global_position)
				check(curb.z>1. and curb.z<2.5,"Lost kiosk frame")
			if result==Trips.HOME:check(actor.get_parent()==self and actor.position==a.base and not a.travelling,"Home missed")
			if result==Trips.AWAY:check(not actor.visible,"Ghost rider")
		subway.inside = true
	check(seen.size()==45,"Roster short")
	for id in 21:
		var row = Cast.PEOPLE[id]
		for minute in range(row[3]*60,row[4]*60):
			check(trips.ticket(id,minute*2.).x==Trips.HOME,"Missed shift "+str(id)+" at minute "+str(minute))
	var cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	for a in cast.actors.values(): a.node.hide()
	for frame in [8.9,10.52,12.38,14.35,16.2,18.4]:
		var t = trips.slots[0]*Trips.HEADWAY+frame
		subway.age = t
		subway.service(0.)
		for i in cast.actors:
			var a = cast.actors[i]
			var trip = trips.update(cast,i,a,road,t)
			a.node.visible = trip==Trips.PLATFORM
		cam.position = subway.station.position+Vector3(0.,1.41,4.34)
		cam.look_at(subway.station.position+Vector3(0,1.,-2.))
		if frame>13.:
			cam.position = subway.station.position+Vector3(-.26,1.41,2.)
			cam.look_at(subway.station.position+Vector3(.6,2.,7.5))
		for j in 3:await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SHOT_DIR")+"/trip-"+str(frame)+".jpg")
	print("COMMUTER CHECK ",seen.size()," residents, 96 services, ",errors," failures")
	get_tree().quit(1 if errors else 0)
