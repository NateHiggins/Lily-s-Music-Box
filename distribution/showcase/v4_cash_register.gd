extends "v4_walk.gd"
func story_scope():
	return ["v4_cash_register", "Purchases and deliveries survive instant quit and failed writes"]

func wallet(path):
	var w = load("res://showcase/errands.gd").new()
	# The street normally parents these during installation.
	for child in [w.bag,w.change,w.layer,w.caption,w.strip]:
		w.add_child(child)
	w.memory.save_path = path
	w.memory.restore(w)
	return w

func run():
	var path = "user://cash.json"
	var w = wallet(path)
	w.merchant = 0
	w.visit()
	verify(w.pennies==2 and w.owned.has(0),"buy one lily")
	w.free()
	w = wallet(path)
	verify(w.pennies==2 and w.owned.has(0),"lily and cost survive immediate close")
	verify(w.pay(1) and w.pennies==2,"free cabinet")
	verify(w.pay(2),"accept one paid game")
	w.free()
	w = wallet(path)
	verify(w.pennies==1,"credit survives immediate close")
	w.nearby = "Peter Wren"
	w.location = 0
	w.visit()
	var order = w.order
	verify(order>=0 and w.client==w.nearby,"take a job")
	w.free()
	w = wallet(path)
	verify(w.client=="Peter Wren" and w.order==order and w.address==0,"job saved")
	w.merchant = order
	w.visit()
	w.free()
	w = wallet(path)
	verify(w.fetched and w.pennies==1,"paid collection saved without charge")
	w.nearby = "Peter Wren"
	w.location = 0
	w.selected = order
	w.visit()
	w.free()
	w = wallet(path)
	verify(w.pennies==4 and w.finished.get("Peter Wren")==1 and w.client=="","delivery paid exactly once")
	w.free()

	w = wallet(path)
	verify(w.stamp_plate(74) and w.pennies==3,"one penny for apartment plate")
	w.free()
	w = wallet(path)
	verify(w.memory.plate==74 and w.pennies==3,"plate and payment reload together")
	verify(not w.stamp_plate(74) and w.pennies==3,"no duplicate charge")
	w.free()

	path = "user://blocked.json"
	w = wallet(path)
	w.memory.checkpoint(w)
	var before = FileAccess.get_sha256(path)
	verify(DirAccess.make_dir_absolute(path+".bak")==OK,"simulate failed backup")
	w.merchant = 0
	w.visit()
	verify(w.pennies==3 and not w.owned.has(0),"no lost money or free item")
	verify(not w.pay(2) and w.pennies==3,"no credit without saved payment")
	verify(not w.stamp_plate(74) and w.pennies==3 and w.memory.plate==0,"no plate or charge when blocked")
	w.nearby = "Peter Wren"
	w.location = 0
	w.visit()
	verify(w.client=="" and w.order==-1,"no phantom job")
	w.client="Peter Wren"
	w.address=0
	w.order=0
	w.nearby=""
	w.selected=4
	w.visit()
	verify(not w.fetched and w.selected==4,"failed collection restores hands")
	w.nearby="Peter Wren"
	w.fetched=true
	w.selected=0
	w.visit()
	verify(w.pennies==3 and w.client==w.nearby and w.order==0 and w.fetched and w.selected==0,"failed delivery stays ready")
	verify(not w.finished and not w.requests,"no phantom thank you")
	verify(FileAccess.get_sha256(path)==before,"blocked wallet unchanged")
	w.free()
	_save_checks()
	quit(failures)
