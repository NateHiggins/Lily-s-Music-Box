extends RefCounted
## Quarter-hour trains, two real minutes to the neighbourhood hour.
## Each row is three hours of arrivals by resident seat, repeated after noon.
## Lark, Moss and Bell Car work shorter, six-hour rotations.
const MANIFEST = [
	22,24,23,25, 26,27,5,28, 29,30,14,31,
	18,7,2,32, 16,8,0,19, 11,6,1,21,
	22,24,3,34, 35,13,12,36, 37,15,10,38,
	39,20,17,40, 41,42,4,43, 44,33,9,21,
]
const HEADWAY = 30.
const ALIGHT = 8.26
const STREET = 20.
const ENTRANCE = Vector3(-6.5,.005,12.04) # Harukiya frame, like grocery.front and gateway
const BOARD = 16.93
const PATH_TIME = 11.74
const GATE = 4.38
const AWAY = 0
const PLATFORM = 1
const PAVEMENT = 2
const HOME = 3
var slots = {}

func _init():
	for slot in MANIFEST.size():
		var seat = MANIFEST[slot]
		if not slots.has(seat): slots[seat] = slot

# Posters and sky tours can move one player's preview by months. A linked
# train and its riders instead share a continuous two-minutes-per-hour day.
static func shared_seconds(demo):
	if demo is Object and demo.has_method("neighbourhood_seconds"):
		return demo.neighbourhood_seconds()
	return -1.


static func local_seconds(demo):
	if demo is Object and demo.has_method("local_train_seconds"):
		return demo.local_train_seconds()
	return demo.preview_clock.minute_of_day() * 2. + demo.errands.shifts.elapsed


static func seconds(demo):
	var shared = shared_seconds(demo)
	return shared if shared >= 0. else local_seconds(demo)


# Skip needs the full eight hours plus the walk back. Trade return
# seats with the following rider so every train still takes one home.
static func return_offset(i):
	if i in [21,22,24]:return 10
	if i==3:return 35
	if i==34:return 33
	return 34

func ticket(i, now):
	var period = 24 if i in [21,22,24] else 48
	var start = fposmod(now-slots[i]*HEADWAY,period*HEADWAY)
	var left = return_offset(i)*HEADWAY+BOARD-start
	if start<ALIGHT or left<=0.:return Vector2(AWAY,0.)
	if start<STREET:return Vector2(PLATFORM,start-ALIGHT)
	if left<PATH_TIME:return Vector2(PLATFORM,-left)
	var duration = 32. if i in [9,10,11] else 21.
	if start<STREET+duration:return Vector2(PAVEMENT,start-STREET)
	if left<PATH_TIME+duration:return Vector2(PAVEMENT,minf(-.0001,PATH_TIME-left))
	return Vector2(HOME,minf(start-STREET-duration,left-PATH_TIME-duration))

# Vector4 stores position and heading. Each gate has a separate approach.
static func platform(t,side):
	var x = .84*side
	var door = 1.31+3.04*side
	var path = [
		Vector4(door,0,-4.03,0), Vector4(door,0,-2.58,1.04),
		Vector4(x,0,-.74,3.66), Vector4(x,0,5.,7.06),
		Vector4(x,4.2,13.,11.06), Vector4(x,4.2,15.72,PATH_TIME)
	]
	return sample_path(path,t,side)

static func sample_path(path,t,side):
	for j in range(1,path.size()):
		var end = path[j]
		if t>end.w and j<path.size()-1:continue
		var start = path[j-1]
		var p = start.lerp(end,clampf((t-start.w)/(end.w-start.w),0.,1.))
		var dx = end.x-start.x
		var dz = end.z-start.z
		var yaw = atan2(dx,dz) if absf(dx)+absf(dz)>.001 else PI
		return Vector4(p.x,p.y,p.z,yaw+(PI if side<0. else 0.))
	return Vector4.ZERO

func pavement(i,road,t,side):
	var base = ENTRANCE
	var front = road.grocery.front
	var lane = base.z + (1.52 if side>0. else 2.08)
	var start_x = base.x+.64*side
	var shop = i in [9,10,11]
	# Over the threshold at Half Baked, or the Orison stoop. The two
	# pavements exchange ink through paired street drains.
	var end_x = front.x if shop else 0.
	var end_z = front.z if shop else 10.19
	var crossing = i in [1,2,5,13,14,15,16,17,19,20] or i>=28
	if crossing:
		end_x = -2.44
		end_z = 14.36
	var rest_x = -4.72+float(i%4)*.69
	var pause = 4.+float(i%3)*.81
	var length = 32. if shop else 21.
	var path = [
		Vector4(start_x,.01,base.z-.57,0.),
		Vector4(start_x,.01,lane,1.93),
		Vector4(rest_x,.01,lane,pause),
		Vector4(rest_x,.01,lane,pause+3.),
		Vector4(end_x,.01,lane,length-2.3 if shop else 12.5),
		Vector4(end_x,.01,end_z,length if shop else 14.)
	]
	if not shop:
		if crossing and t>14.:
			var bar = i in [1,2,13] or i>=40
			var x = 5.08 if bar else road.gateway.x
			path = [Vector4(2.52,.01,24.85,14.),Vector4(x,.01,25.41,17.6),
				Vector4(x,.01,28.16,21.)]
		elif not crossing:
			path[5].w = 21.
			path.insert(5,Vector4(end_x,.01,12.35,14.))
			path.insert(6,Vector4(end_x,.01,12.35,19.))
	var pose = sample_path(path,t,side)
	var waiting = (t>=pause and t<pause+3.) or (not shop and not crossing and t>=14. and t<=19.)
	if waiting:
		pose.w = PI + .53*sin((t+i)*1.68)
	var fade = minf(smoothstep(0.,.51,t),smoothstep(0.,.79,length-t))
	if crossing:fade = minf(fade,smoothstep(0.,.48,absf(t-14.)))
	# A late arrival sees the remainder of a curbside gesture. On the way
	# back the route runs in reverse, so the far edge begins the hold.
	var start = 14. if t >= 14. else pause
	var end = 19. if t >= 14. else pause + 3.
	var gesture = (t - start if side > 0. else end - t) if waiting else 0.
	return [pose, waiting, fade, gesture]


func update(owner, i, a, road, now, shared = false):
	var trip = ticket(i,now)
	var n = a.node
	a.curb = 0.
	if trip.x==HOME:
		if a.travelling:
			if is_instance_valid(a.home):
				n.reparent(a.home,false)
			n.position = a.base
			n.scale = a.size
			n.rotation.y = a.yaw
			a.draw.set_instance_shader_parameter("stride",0.)
			a.travelling = false
		if trip.y<.7 or a.get("unfolding",false):
			a.unfolding = trip.y<.7
			n.scale = a.size*Vector3(1.,maxf(.001,smoothstep(0.,.7,trip.y)),1.)
		return HOME
	if trip.x==AWAY or (trip.x==PLATFORM and not road.subway.inside) or (trip.x==PAVEMENT and road.subway.inside):
		n.hide()
		return AWAY
	if not a.travelling:
		if n.get_parent()!=owner:n.reparent(owner,false)
		a.waiting = false
		a.travelling = true
	var side = -1. if trip.y<0. else 1.
	var t = absf(trip.y)
	var pose
	var frame
	var waiting = false
	var fade = 1.
	if trip.x==PLATFORM:
		frame = road.subway.station
		pose = platform(t,side)
		if pose.z>5. and pose.z<13.: pose.y = ceilf(pose.y/.175)*.175
		fade = minf(smoothstep(0.,.2,t),smoothstep(0.,.4,PATH_TIME-t))
	else:
		frame = road.bar
		var sample = pavement(i,road,t,side)
		pose = sample[0]
		waiting = sample[1]
		fade = sample[2]
		if shared and sample[3] < 1.45:
			a.curb = sample[3] / 1.45
	var stride = 0. if waiting else sin(now*10.+i)
	# Fold wide outlines at the doors. Nell travels pocket-sized and
	# returns to her full skyline silhouette at her outdoor haunt.
	var size = a.size
	if i==6:size = Vector3.ONE*.26
	if trip.x==PLATFORM:
		size.x *= lerpf(.53,1.,smoothstep(.65,1.67,t))
		# Pull in elbows only while passing between the wicket posts.
		size.x *= lerpf(.76,1.,smoothstep(.18,.86,absf(t-GATE)))
		size.y *= .92
	n.scale = size*Vector3(1.,maxf(.001,fade),1.)
	n.global_position = frame.to_global(Vector3(pose.x,pose.y+.04*absf(stride),pose.z))
	n.global_rotation.y = frame.global_rotation.y+pose.w
	a.draw.set_instance_shader_parameter("stride",stride)
	if waiting and not a.waiting and not shared: owner.call_on(i)
	a.waiting = waiting
	return trip.x
