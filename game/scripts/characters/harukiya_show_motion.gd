extends RefCounted
## How the trio carry themselves through the song: where each one looks and
## for how long, how the body moves with the beat and the swell, and the face
## that goes with it. Every answer is a function of song time and authored
## seeds, so a seek to any frame gives the same performance.
##
## The looks are plain authored rules. A singer works the room and finds her
## partner when the harmony comes in; a player watches her hands, checks the
## band and glances out at the house. Nothing here chooses words or decides
## anything about the story.
const PHRASE_GAP := 1.0
const Momentum := preload("res://scripts/characters/momentum.gd")
## The head starts this late after the eyes, and turns at a person's pace: a
## glance in a third of a second, a quarter turn in a little under one.
const HEAD_LAG := .08
## The eyes' own travel to a new mark.
const EYE_SECONDS := .09
const HOUSE := "house"
const WORK := "work"

## Per performer: [kind, weight, shortest, longest] while singing, and while not.
const HABITS := {
	"adela_voss": {
		"singing": [["house", 6.0, 2.4, 5.0], ["work", 1.2, 1.0, 2.0], ["lily", 1.0, 1.4, 2.6], ["stacy", .4, 1.0, 1.8]],
		"playing": [["work", 3.0, 2.2, 4.5], ["house", 2.0, 2.0, 4.0], ["lily", 1.4, 1.4, 2.8], ["stacy", 1.0, 1.2, 2.4]],
	},
	"lily": {
		"singing": [["adela_voss", 3.0, 1.6, 3.4], ["house", 2.5, 2.0, 4.0], ["work", 1.0, 1.0, 2.0]],
		"playing": [["work", 3.0, 1.8, 4.0], ["stacy", 1.4, 1.2, 2.4], ["adela_voss", 1.8, 1.4, 3.0], ["house", 1.8, 1.8, 3.6]],
	},
	"stacy": {
		"singing": [["work", 2.4, 1.6, 3.6], ["adela_voss", 2.0, 1.4, 3.0], ["house", 1.6, 1.8, 3.6], ["lily", 1.0, 1.2, 2.4]],
		"playing": [["work", 2.4, 1.6, 3.6], ["adela_voss", 2.0, 1.4, 3.0], ["house", 1.6, 1.8, 3.6], ["lily", 1.0, 1.2, 2.4]],
	},
}
## Body: [sway degrees, beat bob degrees, nod degrees, head tilt degrees].
const BODY := {
	"adela_voss": [2.6, 1.0, 1.6, 6.0],
	"lily": [2.2, 1.4, 3.2, 4.0],
	"stacy": [1.6, 2.4, 3.8, 3.0],
}

var feel: RefCounted
var duration := 0.0
var phrases := {}
var looks := {}
var _base := {}


func prepare(feel_map: RefCounted, voices: Dictionary, song_seconds: float, base_poses: Dictionary) -> void:
	feel = feel_map
	duration = song_seconds
	_base = base_poses
	for id: String in ["adela_voss", "lily"]:
		phrases[id] = _phrases(voices.get(id, []))
	phrases["stacy"] = []
	for id: String in HABITS:
		looks[id] = _schedule(id)


static func _phrases(cues: Array) -> Array:
	var spans: Array = []
	for cue: Dictionary in cues:
		var start := float(cue.start)
		var end := float(cue.end)
		if spans.is_empty() or start - float(spans[-1][1]) > PHRASE_GAP:
			spans.append([start, end])
		else:
			spans[-1][1] = maxf(float(spans[-1][1]), end)
	return spans


## The phrase being sung at `seconds`, or an empty array.
func phrase(id: String, seconds: float) -> Array:
	for span: Array in phrases.get(id, []):
		if seconds < float(span[0]):
			return []
		if seconds <= float(span[1]):
			return span
	return []


func _singing_anyone(seconds: float) -> bool:
	return not phrase("adela_voss", seconds).is_empty() or not phrase("lily", seconds).is_empty()


func _schedule(id: String) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash("harukiya_show_looks:" + id)
	var rows: Array = []
	var at := 0.0
	var house_turn := random.randi_range(0, 31)
	var previous := ""
	while at < duration + 4.0:
		var singing := not phrase(id, at + .2).is_empty() if id != "stacy" else _singing_anyone(at + .2)
		var table: Array = HABITS[id]["singing" if singing else "playing"]
		var choice: Array = _pick(table, random, previous)
		# The harmony coming in is a cue the two singers share.
		if id == "adela_voss" and _entry_near("lily", at, 1.2):
			choice = ["lily", 1.0, 1.6, 2.6]
		var length := random.randf_range(float(choice[2]), float(choice[3]))
		var row := {"start": at, "end": at + length, "kind": str(choice[0]), "house": house_turn}
		if row.kind == HOUSE:
			house_turn += random.randi_range(1, 5)
		rows.append(row)
		previous = row.kind
		at += length
	return rows


static func _pick(table: Array, random: RandomNumberGenerator, previous: String) -> Array:
	var total := 0.0
	for row: Array in table:
		total += float(row[1]) * (.35 if str(row[0]) == previous and previous != HOUSE else 1.0)
	var roll := random.randf() * total
	for row: Array in table:
		roll -= float(row[1]) * (.35 if str(row[0]) == previous and previous != HOUSE else 1.0)
		if roll <= 0.0:
			return row
	return table[-1]


func _entry_near(id: String, seconds: float, window: float) -> bool:
	for span: Array in phrases.get(id, []):
		if absf(float(span[0]) - seconds) < window:
			return true
	return false


func _look_at(id: String, seconds: float) -> int:
	var rows: Array = looks.get(id, [])
	var lo := 0
	var hi := rows.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if float(rows[mid].end) <= seconds:
			lo = mid + 1
		else:
			hi = mid
	return mini(lo, rows.size() - 1)


## Where one look points now. `points` holds the band's heads, each one's
## work point and the house: listeners' heads in a stable order.
func _point(id: String, row: Dictionary, points: Dictionary) -> Vector3:
	var kind := str(row.kind)
	if kind == WORK:
		return points.work[id]
	if kind == HOUSE:
		var house: Array = points.house
		if house.is_empty():
			return points.eyeline
		return house[int(row.house) % house.size()]
	return points.heads.get(kind, points.eyeline)


## Head target, the eyes' target (they arrive first), how much the head
## follows, and the kind of look, for this performer now.
func gaze(id: String, seconds: float, points: Dictionary) -> Dictionary:
	var rows: Array = looks[id]
	var index := _look_at(id, seconds)
	var row: Dictionary = rows[index]
	var now := _point(id, row, points)
	var head := now
	var eyes := now
	var into := seconds - float(row.start)
	if index > 0:
		var before := _point(id, rows[index - 1], points)
		var from: Vector3 = points.heads.get(id, before)
		var turn := (before - from).angle_to(now - from)
		var lasting := Momentum.turn_seconds(turn)
		# The eyes go first; the head gathers speed a beat later and slows
		# onto the new mark, never at one rate and never in one frame.
		if into < HEAD_LAG + lasting:
			head = before.lerp(now, Momentum.settle_curve((into - HEAD_LAG) / lasting))
		if into < EYE_SECONDS:
			eyes = before.lerp(now, Momentum.settle_curve(into / EYE_SECONDS))
	var kind := str(row.kind)
	var weight := .38 if kind == WORK else .62 if kind == HOUSE else .58
	# A nod rides the beat: the head dips toward the downbeat and recovers.
	var body: Array = BODY[id]
	var level: float = feel.level(seconds)
	var nod: float = float(body[2]) * (.35 + .65 * level) * (feel.pulse(seconds, 4.0) - .35)
	var eye: Vector3 = points.heads.get(id, now)
	var reach := maxf(head.distance_to(eye), .4)
	head -= Vector3.UP * reach * tan(deg_to_rad(nod))
	return {"head": head, "eyes": eyes, "weight": weight, "kind": kind}


## The trio pose for this moment: the base contact pose with the beat in it.
func pose(id: String, seconds: float) -> Dictionary:
	var result: Dictionary = (_base[id] as Dictionary).duplicate(true)
	var body: Array = BODY[id]
	var level: float = feel.level(seconds)
	var swing := .45 + .55 * level
	var sway: float = feel.sway(seconds, .15 if id == "lily" else .0 if id == "stacy" else .3)
	var bob: float = feel.pulse(seconds, 3.5)
	var spine: Dictionary = result.spine
	spine.side = float(spine.side) + float(body[0]) * swing * sway
	spine.forward = float(spine.forward) + float(body[1]) * swing * (bob - .3)
	spine.twist = float(spine.twist) + 2.5 * sin(seconds * .21 + float(hash(id) % 7))
	var head: Dictionary = result.get("head", {"turn": 0.0, "nod": 0.0, "tilt": 0.0}).duplicate()
	var sung := phrase(id, seconds)
	var tilt := float(body[3]) * .35 * sin(seconds * .17 + float(hash(id) % 5))
	if not sung.is_empty():
		# Into the line: lean in as it builds, the head turns over on the long notes.
		var through := clampf((seconds - float(sung[0])) / maxf(float(sung[1]) - float(sung[0]), .5), 0.0, 1.0)
		spine.forward = float(spine.forward) + (3.0 + 3.0 * level) * sin(PI * through)
		var side := 1.0 if int(float(sung[0]) * 10.0) % 2 == 0 else -1.0
		tilt += side * float(body[3]) * smoothstep(.15, .6, through) * (1.0 - smoothstep(.85, 1.0, through))
	head.tilt = float(head.get("tilt", 0.0)) + tilt
	result["head"] = head
	if id == "lily":
		# Standing: the weight rolls from foot to foot and the knees give on the beat.
		var hips: Dictionary = result.hips
		hips.shift_x = float(hips.get("shift_x", 0.0)) + .018 * swing * sway
		hips.tilt = float(hips.get("tilt", 0.0)) + 2.2 * swing * sway
		for side: String in ["left", "right"]:
			var limb: Dictionary = result[side]
			var give := 2.5 * swing * bob
			limb.thigh = [float(limb.thigh[0]) + give, float(limb.thigh[1])]
			limb.shin = [float(limb.shin[0]) + give * 1.6, float(limb.shin[1])]
	return result


## The face for this moment: an authored expression and its intensity.
func face(id: String, seconds: float, look_kind: String) -> Array:
	var level: float = feel.level(seconds)
	var sung := not phrase(id, seconds).is_empty()
	match id:
		"adela_voss":
			if look_kind == "lily":
				return ["recognition", .9]
			if sung:
				return ["amusement", .45 + .4 * level]
			return ["interest", .55]
		"lily":
			if look_kind == "adela_voss" or look_kind == "stacy":
				return ["amusement", .85]
			if sung:
				return ["amusement", .5 + .3 * level]
			return ["interest", .5]
		_:
			if look_kind == "adela_voss" or look_kind == "lily":
				return ["amusement", .8]
			if look_kind == HOUSE:
				return ["amusement", .5]
			return ["interest", .45 + .2 * level]
