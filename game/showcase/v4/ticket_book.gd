extends RefCounted
## A strip of tickets lives on this player's PC. No money or club balance
## moves when someone redeems a ticket, puts a toy away or gives a gift.
const GROUPS = ["Toys", "Baubles", "Gifts", "Fireworks"]
const STALLS = [
	["duck", "bear", "pinwheel", "jack", "train", "carousel"],
	["lamp", "cat", "rocket", "globe", "crown", "music_box"],
	["sweet", "rose", "parcel", "balloon"],
	["star", "bloom", "comet"]
]
# Show name, cost and enamel sign.
const LIST = {
	"duck": ["Bath duck", 1, "bird"],
	"bear": ["Honey bear", 2, "bear"],
	"pinwheel": ["Pinwheel", 3, "petals"],
	"jack": ["Jack in a box", 5, "pal"],
	"train": ["Night train", 8, "train"],
	"carousel": ["Little merry-go-round", 12, "circus"],
	"lamp": ["Red lantern", 2, "lamp"],
	"cat": ["Lucky cat", 3, "cat"],
	"rocket": ["Tin rocket", 4, "rocket"],
	"globe": ["Snow globe", 6, "globe"],
	"crown": ["Gold crown", 8, "crown"],
	"music_box": ["Music box", 10, "note"],
	"sweet": ["Salt water taffy", 1, "candy"],
	"rose": ["A red rose", 1, "flower"],
	"parcel": ["Mystery gift", 2, "gift"],
	"balloon": ["Balloon bunch", 3, "balloons"],
	"star": ["Gold stars", 1, "stars"],
	"bloom": ["Rose sky", 2, "petals"],
	"comet": ["Comet parade", 3, "rocket"]
}
const MAX_COUNT = 99
const LIMIT = 99999
const THANKS = ["pinwheel", "cat", "music_box"]
var thanked = 0
var last_thanks = ""
var path = ""
var balance = 0
var stock = {}
var hidden = []
var given = {}
var best = {}
var can_save = false
var revision = 0


func restore(file):
	# A different profile must not inherit friends or a writable flag.
	balance = 0
	thanked = 0
	last_thanks = ""
	can_save = false
	given = {}
	best = {}
	stock = {}
	hidden = []
	path = file
	var book = ConfigFile.new()
	var status = book.load(path)
	if status == ERR_FILE_NOT_FOUND:
		can_save = true
		return
	if status != OK or book.get_value("strip", "version", -1) != 1:
		return
	balance = clampi(int(book.get_value("strip", "balance", 0)), 0, LIMIT)
	for id in LIST:
		var count = int(book.get_value("toys", id, 0))
		if count > 0:
			stock[id] = mini(count, 1 if is_toy(id) else MAX_COUNT)
			if is_toy(id) and book.get_value("packed", id, false):
				hidden.append(id)
	for field in ["friends", "wins"]:
		if book.has_section(field):
			var memo = given if field == "friends" else best
			for key in book.get_section_keys(field):
				memo[key] = clampi(int(book.get_value(field, key, 0)), 0, LIMIT)
	thanked = clampi(int(book.get_value("strip", "thanks", 0)), 0, THANKS.size())
	can_save = true
	revision += 1
	# Old books already have hashed names. Catch up once, without a new gift.
	if friend_count() >= 3 * (thanked + 1) and thanked < THANKS.size():
		_commit(balance, stock, hidden, given, best)


func friend_count() -> int:
	return _count(given)


func _count(friends) -> int:
	var total = 0
	for key in friends:
		if friends[key] > 0 and key.length() == 64 and key.is_valid_hex_number(false):
			total += 1
	return total


func next_present(toys, step):
	if step >= THANKS.size():
		return ""
	for choice in [THANKS[step]] + STALLS[0] + STALLS[1]:
		if not toys.has(choice):
			return choice
	for choice in STALLS[3]:
		if toys.get(choice, 0) < MAX_COUNT:
			return choice
	return ""


func _commit(coins, toys, packed, friends, wins):
	if not can_save:
		return false
	var book = ConfigFile.new()
	# Save the spent gift, new friend and return present in the same rename.
	var paid = thanked
	var present = ""
	if paid < THANKS.size() and _count(friends) >= 3 * (paid + 1):
		toys = toys.duplicate()
		while paid < THANKS.size() and _count(friends) >= 3 * (paid + 1):
			var prize = next_present(toys, paid)
			if not prize:
				break
			toys[prize] = toys.get(prize, 0) + 1
			present = prize
			paid += 1
	book.set_value("strip", "thanks", paid)
	book.set_value("strip", "version", 1)
	book.set_value("strip", "balance", coins)
	for key in toys:
		book.set_value("toys", key, toys[key])
	for id in packed:
		book.set_value("packed", id, true)
	for key in friends:
		book.set_value("friends", key, friends[key])
	for key in wins:
		book.set_value("wins", key, wins[key])
	if not preload("res://showcase/v4/profile_write.gd").commit(path, book):
		return false
	thanked = paid
	last_thanks = present
	balance = coins
	stock = toys
	hidden = packed
	given = friends
	best = wins
	revision += 1
	return true


func win(machine, count):
	var payout = mini(LIMIT - balance, count)
	if machine.is_empty() or payout < 1 or count > 5:
		return false
	var wins = best.duplicate()
	wins[machine] = maxi(wins.get(machine, 0), payout)
	return _commit(balance + payout, stock, hidden, given, wins)


func is_toy(id):
	return id in STALLS[0] or id in STALLS[1]


func room():
	var ids = []
	for id in STALLS[0] + STALLS[1]:
		if stock.get(id, 0) and not id in hidden:
			ids.append(id)
	return ids


func buy(id):
	if not LIST.has(id) or balance < LIST[id][1]:
		return false
	var count = stock.get(id, 0)
	if count >= (1 if is_toy(id) else MAX_COUNT):
		return false
	var toys = stock.duplicate()
	toys[id] = count + 1
	return _commit(balance - LIST[id][1], toys, hidden, given, best)


func use(id, friend = ""):
	if not LIST.has(id) or not stock.get(id, 0):
		return false
	if is_toy(id):
		var packed = hidden.duplicate()
		if id in hidden:
			packed.erase(id)
		else:
			packed.append(id)
		return _commit(balance, stock, packed, given, best)
	var friends = given.duplicate()
	if id in STALLS[2]:
		if friend.strip_edges().is_empty():
			return false
		var key = friend.sha256_text()
		friends[key] = mini(LIMIT, 1 + friends.get(key, 0))
	var toys = stock.duplicate()
	toys[id] -= 1
	if not toys[id]:
		toys.erase(id)
	return _commit(balance, toys, hidden, friends, best)
