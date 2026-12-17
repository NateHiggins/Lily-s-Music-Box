extends "v4_walk.gd"
## Copies of historical QA saves only. Inject damage inside the isolated user directory.
func story_scope():
	return ["v4_profile_recovery", "Legacy wallets, tickets, outfits and private evening checkpoints"]

func put(path, data):
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func load_bag(path):
	# Exercise the shipping wallet without constructing the street HUD.
	var bag = {"memory":load("res://showcase/neighbourhood.gd").new(), "pennies":3,
		"owned":{}, "client":"", "order":-1, "address":-1, "fetched":false, "finished":{}}
	bag.memory.save_path = path
	bag.memory.restore(bag)
	return bag

func run():
	var old = "user://101bHome/"
	var finished = "user://111cCases/"
	var news = "user://116lReread/orison_neighbourhood.json"
	var original = FileAccess.get_file_as_string(news)
	var paid = ["record:1928-12-22","speaker:1928-12-23"]
	for fixture in [old,finished]:
		var table = load("res://showcase/v4/evening.gd").new()
		table.save_path = fixture+"v4_evening.cfg"
		table._load_home()
		var state = table.state
		var first = fixture == old
		verify(state.chapter==8 and state.purse==(1 if first else 13) and state.stock==(3 if first else 6) and state.cases==(0 if first else 6),fixture+" story")
		var closet = load("res://showcase/v4/closet.gd").new()
		closet.file = fixture+"v4_closet.cfg"
		closet.load_profile()
		verify(closet.outfit == [4,4,2,1,0] and closet.earned==(253 if first else 16381),fixture+" look and stamps")
		var bag = load_bag(fixture+"orison_neighbourhood.json")
		verify(bag.pennies==(3 if first else 21) and bag.memory.writable, fixture+" pocket")
	var bank = load("res://showcase/v4/ticket_book.gd").new()
	bank.restore("user://116hSpend/v4_closet_tickets.cfg")
	verify(bank.can_save and bank.stock=={"duck":1,"lamp":1,"globe":1} and bank.balance==0, "prior prizes and spent tickets")
	verify(bank.friend_count()==1 and bank.best=={"Needle Drop":3,"Moth Hunt":3}, "gift and high scores")
	var bag = load_bag(news)
	verify(bag.memory.papers==paid and bag.pennies==0 and bag.owned.has(3), "both paid papers at zero balance")
	var path = "user://damaged.json"
	# Valid JSON cut short of the required fields also simulates a damaged record.
	var damage = '{"version":1,"coins":49}'
	put(path,damage)
	bag = load_bag(path)
	bag.memory.tick(bag,1.)
	verify(not bag.memory.writable and FileAccess.get_file_as_string(path)==damage,"autosave never replaces the last damaged copy")
	path = "user://fallback.json"
	put(path,damage)
	put(path+".bak",original)
	put(path+".tmp",FileAccess.get_file_as_string(news+".bak"))
	bag = load_bag(path)
	verify(bag.memory.papers==paid and bag.pennies==0, "committed backup wins over abandoned purchase")
	bag.pennies += 3
	bag.memory.checkpoint(bag)
	verify(FileAccess.get_file_as_string(path+".bak")==original,"preserve readable backup on repair")
	verify(FileAccess.get_file_as_string(path+".damaged-"+damage.sha256_text())==damage,"keep damaged primary for recovery")
	bag = load_bag(path)
	verify(bag.pennies==3 and bag.memory.papers==paid, "restored papers and earnings survive second load")
	path = "user://newer.json"
	var future = '{"version":2,"coins":70}'
	put(path,future)
	put(path+".bak",original)
	bag = load_bag(path)
	bag.memory.tick(bag,1.)
	verify(not bag.memory.writable and FileAccess.get_file_as_string(path)==future,"newer versions stay untouched")
	path = "user://new_wallet.json"
	bag = load_bag(path)
	bag.memory.tick(bag,1.)
	verify(bag.memory.writable and FileAccess.file_exists(path) and bag.pennies==3, "new wallet starts at three")
	var first_save = FileAccess.get_sha256(path)
	bag.pennies = 2
	bag.memory.papers.append(paid[0])
	bag.memory.checkpoint(bag)
	verify(FileAccess.get_sha256(path+".bak")==first_save, "first purchase keeps the prior wallet")
	var after_first = FileAccess.get_sha256(path)
	bag.pennies = 0
	bag.memory.papers.append(paid[1])
	bag.owned[3] = true
	bag.memory.checkpoint(bag)
	verify(FileAccess.get_sha256(path+".bak")==after_first, "second purchase rotates one generation")
	bag = load_bag(path)
	verify(bag.pennies==0 and bag.owned.has(3) and bag.memory.papers==paid, "fresh purchase reload")
	path = "user://blocked.json"
	put(path,original)
	verify(DirAccess.make_dir_absolute(path+".bak")==OK, "simulate unavailable backup destination")
	bag = load_bag(path)
	bag.pennies += 8
	bag.memory.checkpoint(bag)
	verify(bag.memory.previous!=bag.memory.snapshot(bag) and FileAccess.get_file_as_string(path)==original,"failed backup does not commit a new balance")
	bag = load_bag(path)
	verify(bag.pennies==0 and bag.memory.papers==paid, "uncommitted changes ignored on reload")
	path = "user://truncated.json"
	put(path,original.left(32))
	bag = load_bag(path)
	bag.memory.tick(bag,1.)
	verify(not bag.memory.writable and FileAccess.get_file_as_string(path)==original.left(32),"truncated JSON retained")
	path = "user://interrupted.json"
	put(path+".tmp",original)
	bag = load_bag(path)
	bag.memory.tick(bag,1.)
	verify(bag.memory.papers==paid and bag.pennies==0 and FileAccess.file_exists(path),"recover legacy first write when no other copy exists")
	_save_checks()
	quit(failures)
