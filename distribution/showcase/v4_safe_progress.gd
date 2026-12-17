extends "v4_walk.gd"
func story_scope():
	return ["v4_safe_progress","Simulate failed writes after a real save and check reloads in isolated APPDATA"]

func block(path):
	var sha = FileAccess.get_sha256(path)
	verify(not sha.is_empty() and DirAccess.make_dir_absolute(path+".tmp")==OK,"block replacement "+path)
	return sha

func run():
	var book = load("res://showcase/v4/closet.gd").new()
	verify(book.apply([],1),"save identity")
	var old = block(book.file)
	verify(not book.apply([],2) and book.gender==1 and old==FileAccess.get_sha256(book.file),"keep last outfit")
	var bank = load("res://showcase/v4/ticket_book.gd").new()
	bank.restore("user://pocket.cfg")
	verify(bank.win("Needle Drop",3) and bank.buy("duck"),"award and spend")
	var saved = bank.get_script().new()
	saved.restore(bank.path)
	verify(saved.balance==2 and saved.stock=={"duck":1} and saved.best=={"Needle Drop":3},"reload tickets and toy")
	old = block(bank.path)
	verify(not bank.buy("lamp") and not bank.win("Moth Hunt",2),"blocked award and purchase")
	verify(old==FileAccess.get_sha256(bank.path) and bank.balance==2 and bank.stock==saved.stock and bank.best==saved.best,"receipt and shelf stay unchanged")
	var duet = load("res://showcase/v4/daily.gd").new()
	duet.day = 12
	duet._path = "user://duet.cfg"
	duet._seal()
	verify(duet._stamped and duet._album.get_value("marks","12")==1,"solo stamp")
	old = block(duet._path)
	duet.peer = 2
	duet._seal()
	verify(duet._stamped and duet._album.get_value("marks","12")==1 and old==FileAccess.get_sha256(duet._path),"duet failure keeps prior stamp")
	duet._retry_save = 0.
	duet.day = 13
	duet._stamped = false
	duet._seal()
	verify(not duet._stamped and not duet._album.has_section_key("marks","13"),"no false next day stamp")
	var card = load("res://showcase/v4/songpost.gd").new()
	card.file_path = "user://music.cfg"
	verify(card.store(456,123),"save postcard")
	old = block(card.file_path)
	verify(not card.store(0,0) and card.private_album==123 and card.private_sample==456 and old==FileAccess.get_sha256(card.file_path),"failed filing keeps both tunes")
	card.walk.free() # No street to own the market guide in this fixture.
	var ride = load("res://showcase/v4/negative.gd").new()
	ride.demo = {"book":book}
	ride.print_data = [[4,4,2,1,0],-1,false,true,true]
	ride.save_visit()
	var photo = ConfigFile.new()
	verify(photo.load(ride.FILE)==OK and photo.get_value("ride","print")==ride.print_data,"reload portrait")
	old = block(ride.FILE)
	ride.print_data = []
	ride.save_visit()
	verify(old==FileAccess.get_sha256(ride.FILE) and "Could not save" in book.toast,"keep previous negative and explain")
	ride.free()
	_save_checks()
	quit(failures)
