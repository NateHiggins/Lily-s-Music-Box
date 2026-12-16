extends RefCounted
## ¡Relevo! One step is 1/30 second. Save s including input edges to resume
## between any two ticks. Integer glass coordinates, fixed actor order and
## authored entrances keep a replay independent of scene nodes and wall time.
const LIMIT = 18000
const CAST = ["colibri", "jaguar", "sol", "luna"]
const HEALTH = [92, 104, 130, 98]
const SPEED = [8, 8, 6, 7]
const STRIKE = 16
const JUMP = 32
const SPECIAL = 64
const RING = 1260
const MOVES = ["jab", "hook", "kick"]
const CONTACT = [2, 3, 5]
const LENGTH = [8, 10, 14]
const REACH = [84, 96, 116]
const DAMAGE = [9, 13, 20]
# Five rings in each district. The payroll gang enters from alternating
# wings in small groups. The next set opens only when every player can move.
const CARD = [
	"ccc", "ccsc", "sccsc", "hccs", "cshccs",
	"ssccs", "cshssc", "hscsch", "scschss", "shcshsc",
	"hchcsc", "sshcshc", "hhcsshc", "hcshchss", "bc"
]
const KINDS = {"c": "clerk", "s": "skater", "h": "heavy", "b": "boss"}
const BODY = {"c": 40, "s": 31, "h": 84, "b": 390}
const LANES = [407, 358, 466, 388, 334, 433, 486]
var s: Dictionary = {}


func begin(mask: int) -> void:
	s = {
		"tick": 0, "phase": "play", "zone": 0, "wave": 0, "camera": 0., "mask": 0,
		"go": false, "score": 0, "heroes": [], "foes": [], "drops": [], "effects": [],
		"events": [], "lives": 3, "chain": 0, "until": 0, "last": -1, "serial": 4,
		"pending": "", "delay": 0, "collapse": 0, "boss_stage": 0, "rescues": 0,
	}
	for i in 4:
		var h = _body(i, CAST[i], 200 - 38 * i, LANES[i], HEALTH[i])
		h.meter = 45
		s.heroes.append(h)
	_occupy(mask & 15)
	_arena()


func _body(id, kind, x, y, hp):
	return {
		"id": id, "kind": kind, "x": x, "y": y, "z": 0, "face": 1,
		"hp": hp, "max_hp": hp, "pose": "idle", "age": 0, "flash": 0, "meter": 0,
		"chain": 0, "down": 0, "rescue": 0, "safe": 0, "slide": 0, "wait": 0,
		"held": 0, "helped": 0, "buffer": 0, "until": 0, "move": "", "hits": 0,
	}


func _occupy(mask):
	for h in s.heroes:
		var seat = 1 << h.id
		if not ((s.mask ^ mask) & seat):
			continue
		h.held = 0
		h.buffer = 0
		h.rescue = 0
		h.slide = 0
		if mask & seat and s.tick:
			# Rejoin at a safe foot position. Leaving cannot refill a health bar.
			h.x = int(s.camera) + 140 + 42 * h.id
			h.y = LANES[h.id]
			h.z = 0
			h.safe = 30
			_pose(h, "idle" if h.hp else "down")
			_fx(h, "star", 45)
	s.mask = mask


func _crew():
	var count = 0
	for i in 4:
		if s.mask & (1 << i):
			count += 1
	return count


func _arena():
	s.zone = floori(s.wave / 5.)
	s.go = false
	s.pending = CARD[s.wave]
	# Only future entrances scale with the crew. A late player cannot replace
	# a wounded enemy or reset a wave that somebody else has almost finished.
	for i in _crew() - 1:
		s.pending += ["cs", "sc", "hc"][s.zone]
	s.delay = 0
	for i in mini(2 + _crew(), s.pending.length()):
		_enter(true)
	_event("bell")


func _enter(initial):
	var code = s.pending[0]
	s.pending = s.pending.substr(1)
	var id = s.serial
	s.serial += 1
	var left = (id + s.wave) % 3 == 0 and s.wave > 0 and code != "b"
	var x = 34 if left else 924
	if initial:
		x += (1 if left else -1) * (id % 3) * 92
	var hp = BODY[code]
	if code == "b":
		hp += 184 * (_crew() - 1)
	elif code == "h":
		hp += 8 * s.zone
	var f = _body(id, KINDS[code], int(s.camera) + x, LANES[(id - 4) % 7], hp)
	f.face = 1 if left else -1
	f.wait = 12 + id % 9
	s.foes.append(f)
	s.delay = 29 + id % 17


func _event(kind):
	if kind not in s.events:
		s.events.append(kind)


func _fx(body, kind, z, life = 10):
	if s.effects.size() >= 16:
		s.effects.pop_front()
	s.effects.append({
		"kind": kind, "x": body.x, "y": body.y, "z": z, "face": body.face,
		"age": 0, "life": life,
	})


func _drop(x, y, kind):
	if s.drops.size() >= 16:
		s.drops.pop_front()
	s.drops.append({"x": x, "y": y, "z": 10, "kind": kind, "age": 0})


func _pickup(h):
	for i in range(s.drops.size() - 1, -1, -1):
		var item = s.drops[i]
		if absi(h.x - item.x) > 38 or absi(h.y - item.y) > 28 or h.z > 40:
			continue
		if item.kind == "food":
			if h.hp >= h.max_hp:
				continue
			h.hp = mini(h.max_hp, h.hp + 32)
			_fx(h, "heal", 78, 16)
		else:
			s.score += 50
			h.meter = mini(100, h.meter + 8)
			_fx(h, "coin", 80, 14)
		_event("coin")
		s.drops.remove_at(i)


func _pose(body, name):
	body.pose = name
	body.age = 0


func _walk(body, moving):
	var name = "walk" if moving else "idle"
	if body.pose != name:
		_pose(body, name)


func _bounds(body):
	var edge = int(s.camera)
	body.x = clampi(body.x, edge + 30, edge + 930)
	body.y = clampi(body.y, 320, 500)


func _tick(body):
	body.age += 1
	body.flash = maxi(0, body.flash - 1)
	body.safe = maxi(0, body.safe - 1)
	body.wait = maxi(0, body.wait - 1)
	body.x += body.slide
	body.slide -= signi(body.slide) * mini(2, absi(body.slide))
	_bounds(body)


func _target(body, actors, players):
	var best
	var closest = 100000
	for other in actors:
		if not other.hp or (players and not (s.mask & (1 << other.id))):
			continue
		var d = absi(other.x - body.x) + 2 * absi(other.y - body.y)
		if players:
			# The gang fans out rather than attacking one corner in lockstep.
			d += 55 if (body.id + other.id) % 4 else 0
			d += 90 if other.safe else 0
		if d < closest:
			closest = d
			best = other
	return best


func _defeat(h, f):
	_pose(f, "down")
	f.down = 1
	f.slide = 14 * h.face
	s.score += 500 if f.kind == "boss" else 100
	_event("ko")
	_fx(f, "ko", 78, 16)
	_drop(f.x, f.y, "food" if f.id % 4 == 0 else "coin")


func _hit(h, f, damage, force):
	var direction = signi(f.x - h.x) if f.x != h.x else h.face
	f.hp = maxi(0, f.hp - damage)
	f.flash = 5
	s.chain = mini(99, s.chain + 1)
	s.until = s.tick + 54
	var relay = s.last >= 0 and s.last != h.id
	s.last = h.id
	s.score += 10 + mini(s.chain, 20) + (15 if relay else 0)
	if h.pose != "special":
		h.meter = mini(100, h.meter + (13 if relay else 9))
	_fx(f, "big" if force > 9 else "hit", 61)
	_event("hit")
	if not f.hp:
		_defeat(h, f)
		return
	if f.kind == "boss":
		var threshold = [2, 1, 0][s.boss_stage] * f.max_hp
		if f.hp * 3 <= threshold:
			s.boss_stage += 1
			s.pending += "ss" if s.boss_stage == 1 else "hc"
			_fx(f, "ring", 0, 17)
			_event("bell")
	elif f.kind != "heavy" or f.pose not in ["charge", "slam"]:
		f.slide = force * direction
		_pose(f, "hurt")
		f.wait = 10 if force > 9 else 5


func _strike(h, damage, reach, depth, force, radial = false):
	for f in s.foes:
		if not f.hp or absi(f.y - h.y) > depth:
			continue
		var dx = (f.x - h.x) * h.face
		if dx <= reach and dx >= (-reach if radial else -24):
			_hit(h, f, damage, force)


func _special(h):
	var age = h.age
	match h.id:
		0: # Colibrí turns her delivery route into a flying elbow.
			if age < 13:
				h.z = 3 * age * (13 - age)
				h.x += 8 * h.face
			elif age == 13:
				h.z = 0
				_fx(h, "ring", 0)
				_strike(h, 52, 144, 72, 15, true)
		1: # Jaguar runs the platform, catching opponents in the rush.
			if age >= 3 and age <= 16:
				h.x += 14 * h.face
				if age % 4 == 3:
					_fx(h, "speed", 42)
					_strike(h, 18, 89, 55, 6, true)
		2: # Sol stamps the floor of the foundry.
			if age == 12:
				_fx(h, "ring", 0, 16)
				_strike(h, 48, 188, 100, 16, true)
		3: # Luna's three sweeping kicks.
			if age in [3, 9, 15]:
				_fx(h, "speed", 34)
				_strike(h, 19, 142, 65, 4 if age < 15 else 13, true)
	_bounds(h)
	if age >= 20:
		_pose(h, "idle")


func _revive(h, health):
	h.hp = health
	h.down = 0
	h.rescue = 0
	h.safe = 69
	h.slide = 0
	h.z = 0
	_pose(h, "idle")
	_fx(h, "rescue", 65, 22)
	_event("bell")


func _help(h, buttons):
	if not (buttons & STRIKE):
		return false
	for mate in s.heroes:
		if mate.hp or not (s.mask & (1 << mate.id)) or mate.helped == s.tick:
			continue
		if absi(h.x - mate.x) > 62 or absi(h.y - mate.y) > 36:
			continue
		mate.helped = s.tick
		mate.rescue += 1
		_walk(h, false)
		if mate.rescue >= 30:
			_revive(mate, 65)
			h.meter = 100
			s.rescues += 1
			s.score += 200
		return true
	return false


func _start_punch(h):
	var target = _target(h, s.foes, false)
	if target and absi(target.x - h.x) <= 135 and absi(target.y - h.y) <= 52:
		if target.x != h.x:
			h.face = signi(target.x - h.x)
		h.y += clampi(target.y - h.y, -10, 10)
	h.chain = h.chain % 3 + 1 if h.until >= s.tick else 1
	h.until = s.tick + 24
	h.buffer = 0
	_pose(h, MOVES[h.chain - 1])


func _hero(h, buttons):
	var pressed = buttons & ~h.held
	h.held = buttons
	h.buffer = 5 if pressed & STRIKE else maxi(0, h.buffer - 1)
	var dx = int(bool(buttons & 2)) - int(bool(buttons & 1))
	var dy = int(bool(buttons & 8)) - int(bool(buttons & 4))
	if h.pose == "special":
		_special(h)
		return
	# A full meter is also an escape from a bad corner.
	if pressed & SPECIAL and h.meter >= 100:
		h.meter = 0
		h.slide = 0
		h.z = 0
		h.safe = 26
		h.chain = 0
		if dx:
			h.face = dx
		_pose(h, "special")
		_event("special")
		_fx(h, "star", 62)
		return
	if h.pose == "hurt" and h.age < 9:
		return
	if h.pose == "dive":
		h.z = maxi(0, h.z - 19)
		h.x += h.face * 6
		if h.age == 5:
			_strike(h, 24, 105, 41, 12)
			_fx(h, "ring", 0)
		if h.age >= 12:
			_pose(h, "idle")
		return
	if h.pose == "jump":
		h.z = maxi(0, h.age * (22 - h.age))
		h.x += 6 * dx
		h.y += 3 * dy
		if dx:
			h.face = dx
		if h.age >= 22:
			_pose(h, "idle")
		elif h.age >= 7 and (h.buffer or buttons & STRIKE):
			h.buffer = 0
			_pose(h, "dive")
		return
	if h.pose in MOVES:
		var combo = h.chain - 1
		if h.age == CONTACT[combo]:
			h.x += 8 * h.face
			_strike(h, DAMAGE[combo] + (2 if h.id == 2 else 0), REACH[combo],
				36, 12 if combo == 2 else 4)
		if h.age < LENGTH[combo]:
			if h.age > CONTACT[combo]:
				h.x += dx * 2
				h.y += dy * 2
			return
	if dx:
		h.face = dx
	if pressed & JUMP:
		_pose(h, "jump")
		_event("jump")
	elif _help(h, buttons):
		h.buffer = 0
	elif (buttons & STRIKE or h.buffer) and not s.go:
		_start_punch(h)
	else:
		h.x += dx * (9 if s.go else SPEED[h.id])
		h.y += dy * (6 if h.id == 0 else 5)
		_walk(h, dx or dy)


func _hurt(h, f):
	if h.safe or not h.hp or f.hits & (1 << h.id):
		return
	if h.z > (24 if f.pose == "slam" else 62):
		return
	f.hits |= 1 << h.id
	var damage = {"clerk": 8, "skater": 10, "heavy": 14, "boss": 17}[f.kind]
	h.hp = maxi(0, h.hp - damage)
	h.meter = mini(100, h.meter + 14)
	h.safe = 33
	h.flash = 8
	h.chain = 0
	h.slide = f.face * 10
	h.z = 0
	s.chain = 0
	s.last = -1
	_fx(h, "hit", 50)
	_event("hurt")
	if not h.hp:
		h.down = 1
		_pose(h, "down")
		_event("ko")
	else:
		_pose(h, "hurt")


func _swing(f):
	var age = f.age
	if age >= 18:
		f.wait = 24 if f.kind != "boss" else 18 - s.boss_stage * 4
		_pose(f, "idle")
		return
	if f.pose == "rush":
		f.x += f.face * (14 if f.kind == "skater" else 17)
		_bounds(f)
		if age % 4 == 0:
			_fx(f, "speed", 42)
	elif age != 2:
		return
	if f.pose == "slam":
		_fx(f, "ring", 0, 14)
		_event("special")
	for h in s.heroes:
		if not (s.mask & (1 << h.id)):
			continue
		var dx = (h.x - f.x) * f.face
		var dy = absi(h.y - f.y)
		if f.pose == "slam":
			if absi(dx) <= (165 if f.kind == "boss" else 124) and dy <= 65:
				_hurt(h, f)
		elif dx >= -22 and dx <= 88 and dy <= 32:
			_hurt(h, f)


func _enemy(f):
	if f.pose == "hurt" and f.wait > 0:
		return
	if f.pose == "charge":
		if not f.wait:
			_pose(f, f.move)
			f.hits = 0
		return
	if f.pose in ["rush", "slam", "jab"]:
		_swing(f)
		return
	var target = _target(f, s.heroes, true)
	if not target:
		return
	var dx = target.x - f.x
	var dy = target.y - f.y
	var speed = 5 if f.kind == "skater" else 3
	var reach = 70
	var depth = 24
	var windup = 15
	var action = "jab"
	if f.kind == "heavy":
		reach = 99
		depth = 45
		windup = 23
		action = "slam"
	elif f.kind == "skater" or f.kind == "boss":
		reach = 290
		action = "rush"
		windup = 19
		if f.kind == "boss":
			speed += 1 + s.boss_stage
			windup = 24 - s.boss_stage * 3
			if absi(dx) < 135:
				action = "slam"
				depth = 61
	if dx:
		f.face = signi(dx)
	if absi(dx) <= reach and absi(dy) <= depth and f.wait == 0:
		_pose(f, "charge")
		f.move = action
		f.wait = windup
		_fx(f, "warning", 127, windup)
		return
	# Sidestep into a free lane. An attack commits to a line, so stepping
	# out during the wind-up always dodges it.
	var vx = 0
	if absi(dx) > 55:
		vx = speed * f.face
	var vy = clampi(dy, -3, 3)
	for other in s.foes:
		if other.id >= f.id or not other.hp:
			continue
		if absi(f.x - other.x) < 45 and absi(f.y - other.y) < 23:
			vx -= f.face
			vy += 2 if f.y >= other.y else -2
	f.x += vx
	f.y += vy
	_walk(f, vx or vy)


func _world():
	for i in range(s.effects.size() - 1, -1, -1):
		var effect = s.effects[i]
		effect.age += 1
		if effect.age >= effect.life:
			s.effects.remove_at(i)
	for i in range(s.drops.size() - 1, -1, -1):
		var item = s.drops[i]
		item.age += 1
		var bounce = item.age % 20
		item.z = 10 + floori(bounce * (20 - bounce) / 9.)
		if item.age >= 450 or item.x < s.camera - 45:
			s.drops.remove_at(i)
	if s.until < s.tick:
		s.chain = 0
		s.last = -1


func _life():
	var fallen
	var living = 0
	for h in s.heroes:
		if not (s.mask & (1 << h.id)):
			continue
		if h.hp:
			living += 1
			continue
		h.down += 1
		if h.helped < s.tick:
			h.rescue = maxi(0, h.rescue - 2)
		if not fallen or h.down > fallen.down:
			fallen = h
	s.collapse = 0 if living else s.collapse + 1
	if fallen and (s.collapse >= 45 or fallen.down > 270 and not fallen.rescue):
		if s.lives:
			s.lives -= 1
			_revive(fallen, fallen.max_hp)
			s.collapse = 0
		elif not living:
			s.phase = "lost"
			_event("bell")


func _clear():
	_event("bell")
	s.score += 250
	if s.wave == CARD.size() - 1:
		s.phase = "won"
		for h in s.heroes:
			if s.mask & (1 << h.id) and h.hp:
				_pose(h, "won")
				h.z = 0
		return
	s.go = true
	# Follow the spill of pay envelopes. A bite and a clear run before
	# the new district, even if a friend spent the last spare tag.
	var edge = int(s.camera)
	for i in 7:
		var kind = "food" if i == 4 else "coin"
		_drop(edge + 755 + i * 144, LANES[(i + s.wave) % 7], kind)
	if s.wave % 5 == 4:
		s.lives = mini(3, s.lives + 1)
		for h in s.heroes:
			if h.hp and s.mask & (1 << h.id):
				h.hp = mini(h.max_hp, h.hp + 36)


func _scroll():
	var edge = int(s.camera)
	var leader = edge
	for h in s.heroes:
		if h.hp and s.mask & (1 << h.id):
			leader = maxi(leader, h.x)
	var goal = (s.wave + 1) * RING
	s.camera = float(clampi(leader - 370, edge, mini(edge + 10, goal)))
	for h in s.heroes:
		if s.mask & (1 << h.id):
			_bounds(h)
	if int(s.camera) == goal:
		s.wave += 1
		_arena()


func step(inputs: Array, mask: int) -> void:
	s.events.clear()
	if s.phase != "play":
		return
	_occupy(mask & 15)
	if not s.mask:
		return
	s.tick += 1
	_world()
	for h in s.heroes:
		if not (s.mask & (1 << h.id)):
			continue
		_tick(h)
		if h.hp:
			_hero(h, inputs[h.id])
			_bounds(h)
			_pickup(h)
	for f in s.foes:
		_tick(f)
		if f.hp:
			_enemy(f)
			_bounds(f)
		else:
			f.down += 1
			f.z = maxi(0, f.down * (14 - f.down))
	for i in range(s.foes.size() - 1, -1, -1):
		if s.foes[i].down >= 17:
			s.foes.remove_at(i)
	_life()
	if s.phase != "play":
		return
	if s.go:
		_scroll()
	elif s.pending != "":
		s.delay = maxi(0, s.delay - 1)
		if not s.delay and s.foes.size() < 8:
			_enter(false)
	elif s.foes.is_empty():
		_clear()
	if s.tick >= LIMIT and s.phase == "play":
		s.phase = "lost"
		_event("bell")
