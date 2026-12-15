extends RefCounted
## The host samples both positions. Only the six discoveries persist.
const PLACE = [
	"Court clock", "Paper post", "Radio Service", "Sunday bench", "Mender’s bench", "Photo Supplies"
]
const ZONE = ["street", "street", "arcade", "street", "street", "arcade"]
const RANGE = [2.65, 2.3, 1.95, 1.76, 1.76, 1.95]
const WAIT = [4., 1.35, 1.25, 1.5, 1.5, 1.45]
var sites = []
var quiet = [Vector3.INF, Vector3.INF]


func reset():
	quiet = [Vector3.INF, Vector3.INF]


static func valid(s):
	if s.visits < 0 or s.visits >= (1 << s.cases) or s.echo.size() != 6:
		return false
	for t in s.echo:
		if not t is float or not is_finite(t) or t < -1. or t > 86401.:
			return false
	return true


func close_to(p, i):
	return (
		sites.size() == 6
		and not p.is_empty()
		and p[0] == ZONE[i]
		and p[1].distance_to(sites[i]) <= RANGE[i]
	)


func advance(delta, table):
	if sites.size() != 6:
		return false
	var s = table.state
	var old = s.visits
	for i in s.cases:
		var nearby = false
		for j in 2:
			var p = table.players[j]
			if not close_to(p, i):
				if i == 0:
					quiet[j] = Vector3.INF
				continue
			if i == 0 and not (s.visits & 1):
				if quiet[j].distance_to(p[1]) > .13 or p[3]:
					quiet[j] = p[1]
					continue
			nearby = true
		if not nearby:
			s.echo[i] = -1.
			continue
		s.echo[i] = minf(86400., maxf(0., s.echo[i]) + delta)
		if s.echo[i] >= WAIT[i]:
			s.visits |= 1 << i
	return old != s.visits
