extends RefCounted
## Separate from campaign and cabinet records. Keep one previous complete write.
const PATH = "user://orison_neighbourhood.json"
var save_path := PATH
var greetings := {}
var helped := {}
var papers := []
var previous := ""
var writable := true
var timer := 0.


func snapshot(bag):
	var data = {
		"version": 1, "coins": bag.pennies, "goods": bag.owned.keys(),
		"client": bag.client, "order": bag.order, "address": bag.address,
		"fetched": bag.fetched, "finished": bag.finished,
		"greetings": greetings, "helped": helped.keys()
	}
	if papers:
		data.papers = papers
	return JSON.stringify(data)


func restore(bag):
	for path in [save_path, save_path + ".tmp", save_path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary or not data.has("version"):
			continue
		if data.version != 1:
			writable = false
			return
		if not (data.get("coins") is float and data.get("goods") is Array
			and data.get("greetings") is Dictionary and data.get("helped") is Array
			and data.get("finished") is Dictionary):
			continue
		bag.pennies = clampi(int(data.coins), 0, 99999999)
		for id in data.goods:
			if id is float and int(id) in range(12):
				bag.owned[int(id)] = true
		papers.clear()
		if data.get("papers") is Array:
			for key in data.papers.slice(0, 730):
				if key is String and valid_paper(key) and key not in papers:
					papers.append(key)
		for key in data.greetings:
			if data.greetings[key] is float:
				greetings[key] = clampi(int(data.greetings[key]), 0, 999999)
		for key in data.helped:
			if key is String:
				helped[key] = true
		for key in data.finished:
			if data.finished[key] is float:
				bag.finished[key] = clampi(int(data.finished[key]), 0, 999999)
		if (data.get("client") is String and data.client != ""
			and data.get("order") is float and int(data.order) in range(12)
			and data.get("address") is float and int(data.address) in range(4)):
			bag.client = data.client
			bag.order = int(data.order)
			bag.address = int(data.address)
			bag.fetched = data.get("fetched") == true
		if path == save_path:
			previous = snapshot(bag)
		return


func valid_paper(key: String) -> bool:
	if key.get_slice(":", 0) not in ["record", "speaker"] or key.count(":") != 1:
		return false
	var day := key.get_slice(":", 1)
	if day < "1928-11-10" or day > "1929-11-09" or not day.match("????-??-??"):
		return false
	if not day.replace("-", "").is_valid_int():
		return false
	var month := int(day.substr(5, 2))
	var number := int(day.right(2))
	var limits := [0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return month in range(1, 13) and number >= 1 and number <= limits[month]


func tick(bag, delta):
	timer -= delta
	if timer <= 0.:
		timer = .75
		checkpoint(bag)


func checkpoint(bag):
	if not writable:
		return
	var text = snapshot(bag)
	if text == previous:
		return
	var file = FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file:
		file.store_string(text)
		file.flush()
		file.close()
	if not file or FileAccess.get_file_as_string(save_path + ".tmp") != text:
		push_warning("Could not save neighbourhood")
		return
	var dir = DirAccess.open("user://")
	if previous != "" and dir.file_exists(save_path):
		if dir.file_exists(save_path + ".bak"):
			dir.remove(save_path + ".bak")
		if dir.rename(save_path, save_path + ".bak") != OK:
			return
	if dir.rename(save_path + ".tmp", save_path) == OK:
		previous = text
