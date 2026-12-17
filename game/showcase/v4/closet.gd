extends RefCounted
## A local collection, independent of the host's purse and the season.
## Append to FORMS and keep the keys stable. Only appearance indices travel.
const FILE = "user://v4_closet.cfg"
const GENDER = [
	"Unspecified",
	"Woman",
	"Man",
	"Nonbinary",
	"Genderfluid",
	"Agender",
	"Bigender",
	"Genderqueer",
	"Demigirl",
	"Demiboy",
	"Androgyne",
	"Pangender"
]
const HEIGHT = ["Pocket", "Tiny", "Petite", "Short", "Classic", "Tall", "Towering", "Giant"]
const BUILD = ["Willowy", "Slim", "Classic", "Soft", "Broad", "Round", "Stout"]
const CUT = ["Dinner suit", "Swing dress", "Sailor", "Bellhop", "Opera cape", "Overalls"]
const TRIM = ["Bare", "Bow tie", "Ruff", "Pearls", "Scarf", "Medallion"]
const GROUP = ["Stage", "Animal", "Alien", "Legend", "Object"]
const NEED = [
	"Available",
	"Wave with F6",
	"Deliver the milk",
	"Win the arcade relay",
	"Ride the train",
	"Get the tune at Overlook",
	"Finish the dream dial at the bar",
	"Furnish 4B",
	"Answer Mina",
	"Answer Peter",
	"Answer Juno",
	"Answer Cal",
	"Answer Omar",
	"Answer Mae",
	"Find the clock in the court",
	"Watch the letter fly",
	"Listen at Radio Service",
	"Visit the Sunday bench",
	"Find the mended cup",
	"See both photos",
	"Sink all the pool balls",
	"Print a Night Edition in a club",
	"Print all 4 issues in one club"
]
const FORMS = [
	["moon", "Crescent", 0, 0],
	["sun", "Daybreak", 0, 0],
	["human", "Ingenue", 0, 0],
	["human2", "Crooner", 0, 0],
	["cat", "Alley cat", 1, 0],
	["hare", "Jackrabbit", 1, 1],
	["fox", "Red fox", 1, 2],
	["bear", "Honey bear", 1, 3],
	["frog", "Bullfrog", 1, 4],
	["bat", "Fruit bat", 1, 5],
	["owl", "Barn owl", 1, 6],
	["panda", "Panda", 1, 7],
	["stag", "Stag", 1, 8],
	["seal", "Harbour seal", 1, 9],
	["bee", "Bumblebee", 1, 10],
	["elephant", "Elephant", 1, 11],
	["cyclops", "One from Io", 2, 0],
	["antenna", "Venusian", 2, 1],
	["saucer", "Flying saucer", 2, 4],
	["trio", "Three moons", 2, 6],
	["comet", "Comet", 2, 9],
	["saturn", "Saturnian", 2, 13],
	["imp", "Imp", 3, 0],
	["faun", "Faun", 3, 2],
	["unicorn", "Unicorn", 3, 5],
	["dragon", "River dragon", 3, 7],
	["sphinx", "Sphinx", 3, 12],
	["seraph", "Seraph", 3, 13],
	["bulb", "Light bulb", 4, 0],
	["bottle", "Milk bottle", 4, 2],
	["die", "Ivory die", 4, 3],
	["clock", "Alarm clock", 4, 8],
	["radio", "Wireless", 4, 10],
	["record", "Gramophone disc", 4, 11],
	["cup", "Teacup", 4, 12],
	["camera", "Box camera", 4, 13],
	["moth", "Midnight moth", 1, 14],
	["pigeon", "Letter pigeon", 1, 15],
	["magnet", "Polaris", 2, 16],
	["cloud", "Rainmaker", 3, 17],
	["kitsune", "Gilded kitsune", 3, 18],
	["projector", "Projectionist", 4, 19],
	["eight", "Lucky Eight", 4, 20],
	["inkwell", "Inkpot", 4, 21],
	["news", "Flying Gazette", 4, 22]
]
const OPTIONS = [FORMS, HEIGHT, BUILD, CUT, TRIM]
var outfit = []
var gender = 0
var earned = 1
var file = FILE
var toast = ""
var timer = 0.


static func valid(a):
	if not a is Array:
		return false
	if a.is_empty():
		return true
	if a.size() != 5:
		return false
	for j in 5:
		if not a[j] is int or a[j] < 0 or a[j] >= OPTIONS[j].size():
			return false
	return true


func owns(i):
	return bool(earned & (1 << FORMS[i][3]))


func load_profile():
	var f = ConfigFile.new()
	if f.load(file) != OK:
		return
	earned = (int(f.get_value("stage", "stamps", 1)) & ((1 << NEED.size()) - 1)) | 1
	gender = clampi(int(f.get_value("stage", "gender", 0)), 0, GENDER.size() - 1)
	var a = f.get_value("stage", "look", [])
	if valid(a) and (a.is_empty() or owns(a[0])):
		outfit = a


func save_profile():
	var f = ConfigFile.new()
	f.set_value("stage", "stamps", earned)
	f.set_value("stage", "look", outfit)
	f.set_value("stage", "gender", gender)
	return preload("res://showcase/v4/profile_write.gd").commit(file, f)


# Keep the stored unlock marker intact while the call receipt is playing.
func toast_text(pad):
	if pad and toast.begins_with("F5   New   •   "):
		return "My look   •   " + toast.trim_prefix("F5   New   •   ")
	return toast


func award(i, quiet = false):
	if i < 1 or i >= NEED.size() or earned & (1 << i):
		return
	earned |= 1 << i
	var names = PackedStringArray()
	for entry in FORMS:
		if entry[3] == i:
			names.append(entry[1])
	if not quiet:
		toast = "F5   New   •   " + ", ".join(names)
		timer = 5.
	if not save_profile():
		toast = "Could not save wardrobe"
		timer = 5.


func apply(a, g):
	if not valid(a) or (not a.is_empty() and not owns(a[0])) or g < 0 or g >= GENDER.size():
		return false
	var old = outfit
	var old_gender = gender
	outfit = a.duplicate()
	gender = g
	if save_profile():
		return true
	outfit = old
	gender = old_gender
	return false
