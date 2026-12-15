extends RefCounted
## Shared half of a telephone dream. Only Moon runs the simulation.
## No resident reply, selected option or private result travels here.
var id = -1
var ready = 0
var lead = 0
var age = 0.
var count = 0
var dial = 0.
var progress = 0.
var done = false
var serial = 0
var holds = [false, false]


func clear():
	if id >= 0:
		serial += 1
	id = -1
	ready = 0
	age = 0.
	count = 0
	dial = 0.
	progress = 0.
	done = false
	holds = [false, false]


func packet():
	return [id, ready, lead, age, count, dial, progress, done, serial, holds[0], holds[1]]


func accept(a):
	if not a is Array or a.size() != 11 or not a[9] is bool or not a[10] is bool:
		return false
	for i in [0, 1, 2, 4, 8]:
		if not a[i] is int:
			return false
	for i in [3, 5, 6]:
		if not a[i] is float or not is_finite(a[i]):
			return false
	if (
		a[0] < -1
		or a[0] > 5
		or a[1] not in [0, 1, 2, 3]
		or a[2] not in [0, 1]
		or a[4] < 0
		or a[4] > 3
		or not a[7] is bool
		or a[8] < 0
	):
		return false
	if (a[0] == -1) != (a[1] == 0) or (a[7] and a[1] != 3):
		return false
	id = a[0]
	ready = a[1]
	lead = a[2]
	age = a[3]
	count = a[4]
	dial = a[5]
	progress = a[6]
	done = a[7]
	serial = a[8]
	holds = [a[9], a[10]]
	return true


func invite(which, seat, totals):
	if ready == 3 or (id >= 0 and id != which):
		return
	id = which
	ready |= 1 << seat
	if ready == 3:
		lead = which % 2 if totals[0] == totals[1] else int(totals[1] < totals[0])
		age = -1.25
		dial = .5 if id == 4 else 0.


func gold():
	return dial >= .32 and dial <= .68


func strike(seat):
	if ready != 3 or age < 0. or done:
		return
	var main = seat == lead
	match id:
		0:
			if main and holds[1 - lead] and count < 3 and age >= count * .84:
				count += 1
		1:
			if not main and progress <= 0.:
				progress = 1.
			elif main and progress > .10 and progress < .92:
				count += 1
				progress = 0.
				done = count == 2
		3:
			if main and gold():
				count = 1
		4:
			if main and holds[1 - lead] and gold() and progress >= .57:
				count += 1
				progress = 0.
				done = count == 3
		5:
			if count == 0:
				count = 1 << seat
				progress = 1.
			elif not (count & (1 << seat)):
				done = true


func advance(dt):
	if ready != 3 or done:
		return
	age += dt
	if age < 0.:
		return
	var main = holds[lead]
	var support = holds[1 - lead]
	match id:
		0:
			if count == 3:
				progress = minf(1., progress + dt / 4.) if not main and not support else 0.
				done = progress >= 1.
		1:
			progress = maxf(0., progress - dt / 1.65)
		2:
			dial = clampf(dial + dt * (.36 if main else -.24), 0., 1.)
			if support and gold():
				progress = minf(1., progress + dt / 1.3)
			elif support:
				progress = maxf(0., progress - dt)
			done = progress >= 1.
		3:
			if count == 0:
				dial = .5 - .5 * cos(age * 1.85)
			elif support:
				progress = minf(1., progress + dt / 2.)
				done = progress >= 1.
		4:
			if not support:
				dial = .5 + .46 * sin(age * 2.2)
			progress = fmod(progress + dt / 2.1, 1.)
		5:
			progress = maxf(0., progress - dt / .78)
			if progress <= 0.:
				count = 0


func direction(seat):
	var main = seat == lead
	if age < 0.:
		return "Listen for the line…"
	match id:
		0:
			if count == 3:
				return "Both release F7   •   Four seconds of quiet"
			return (
				"F7   Erase each mark as it appears"
				if main
				else "Hold F7   •   Keep the clock still"
			)
		1:
			return (
				"F7   Jump while the paper is folded"
				if main
				else "F7   Fold a bridge for each jump"
			)
		2:
			return (
				"Hold F7 to tune up   •   Release to tune down"
				if main
				else "Hold F7 only while Juno’s light is gold"
			)
		3:
			if count:
				return "Let the street in…" if main else "Hold F7   •   Fade in the street"
			return "F7   Stop the record in gold" if main else "Wait for the needle to stop"
		4:
			return (
				"F7   Catch each low piece over gold"
				if main
				else "Hold F7   •   Steady the saucer in gold"
			)
		5:
			return "Both tap F7 together   •   Expose both photographs"
	return ""
