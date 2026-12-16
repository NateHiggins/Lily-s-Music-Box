extends Node3D
## Shared walking directions for the night post and the four house bands.
## Build a reverse breadth-first field over surveyed, directed player sweeps.
const STEPS = [1,256,-1,-256]
const ADDRESSES = ["B161","H91","H94","H114"]
const HOSTS = ["Sunday Best", "Rent Party", "Night Press", "Night Press"]
# Fallback landings until the destination lot streams in.
const LANDINGS = [Vector3(85.91,0,137.15), Vector3(76.19,0,-217.75),
	Vector3(-91.87,-1,-217.8), Vector3(0,0,239.5)]
var calls
var ward
var links = PackedByteArray()
var queue = PackedInt32Array()
var distance = PackedInt32Array()
var cursor = 0
var tail = 0
var target = -1
var destination = Vector3.ZERO
var ahead = Vector3.ZERO
var remaining = 0.
var ready_path = false
const COMPANY = 4
const JUKEBOX = 5
var stair_head = Vector3.ZERO
var crossing = Vector3.ZERO
var kerbs = {}
var playhouse
var band = -1
var freight_stop
var held_band = -1
var held_playhouse
var markers = []
var age = 0.
var cooldown = 0.
var last_pos = Vector3.INF
var route = PackedVector3Array()


func install(host):
	calls = host
	ward = calls.home.exterior
	ward.add_child(self)
	hide()


func choose(from_address):
	if band>=0:
		band = -1
		cooldown = 0.
		ready_path = false
		hide()
		return
	var request = calls.shop.get_parent().errands.next_request()
	if request:
		band = request.house
		cooldown = 0.
		return
	var source = ADDRESSES.find(from_address)
	var at = ward.to_local(calls.viewer.global_position) if not calls.room else calls.current.base.origin
	var best = INF
	for j in range(1,5):
		var i = (source+j)%4
		if calls.chorus.size()<4 and calls.chorus.has(i):
			continue
		var cost = j if source>=0 else at.distance_squared_to(LANDINGS[i])
		if cost<best:
			best = cost
			band = i
	cooldown = 0.


# When a keeper hands over a letter, remember any trip already in progress.
# Side trips chosen afterwards can end independently of that original trip.
func begin_post():
	held_band = band
	held_playhouse = playhouse if band == COMPANY else null
	band = -1
	cooldown = 0.


func finish_post(address):
	if held_band == COMPANY and held_playhouse.address == address:
		held_band = -1
	if band < 0:
		band = held_band
		playhouse = held_playhouse
	held_band = -1
	held_playhouse = null
	cooldown = 0.


func lead_to_bar():
	var street = calls.shop
	var stair = Vector3(street.STAIR.get_center().x,-.09,street.STAIR.position.y-.92)
	stair_head = ward.to_local(street.bar.to_global(stair))
	# The outdoor survey ends in the road. The bar owns the pavement.
	stair.z = 21.6
	crossing = ward.to_local(street.bar.to_global(stair))
	band = JUKEBOX
	cooldown = 0.


func title_text():
	if freight_stop:return freight_stop.title
	if not freight_stop and band==JUKEBOX:return "Harukiya   ·   Neon stairs"
	if band==COMPANY:return playhouse.title+"  "+playhouse.address
	return HOSTS[band]+"  "+ADDRESSES[band]


# A temporary assignment must not replace a local post or music request.
func freight_to(site):
	if site == freight_stop:
		return
	freight_stop = site
	cooldown = 0.
	target = -1
	ready_path = false
	route.clear()
	hide()


func goal():
	if freight_stop:
		return freight_stop.base * Vector3(0,0,1.45)
	if not freight_stop and band==JUKEBOX:return stair_head
	if calls.letter_to and band < 0:
		return calls.letter_to.base * Vector3(0,0,1.45)
	if band==COMPANY:
		for site in calls.sites:
			if site.address==playhouse.address:return site.base * Vector3(0,0,1.45)
		return playhouse.base * Vector3(0,0,1.45)
	for site in calls.sites:
		if site.address==ADDRESSES[band]:
			return site.base * Vector3(0,0,1.45)
	return LANDINGS[band]


func cell_position(i):
	return Vector3((i%256-128)*2,0,(i/256-128)*2)


func nearest(at, known):
	var origin = (128+roundi(at.z*.5))*256 + 128+roundi(at.x*.5)
	var result = -1
	var best = 20.
	for dz in [0,-1,1,-2,2]:
		for dx in [0,-1,1,-2,2]:
			var i = origin + dx + dz*256
			if i<0 or i>=links.size() or not links[i] or (known and distance[i]<0):
				continue
			var p = cell_position(i)
			p.y = at.y
			var d = at.distance_squared_to(p)
			if d>=best:
				continue
			if d>.04 and not ward.trace(at+Vector3.UP*1.12,p+Vector3.UP*1.12).is_empty():
				continue
			result = i
			best = d
	return result


# 41st has a separate pavement surface. The original survey missed
# both directions on the north kerb. Use the observed walkable crossings
# and check full capsule clearance over the step on the live street.
func join_avenue():
	for z in [6,8,10,12]:
		check_link(Vector2i(-22,z),0)
	for x in [-20,-18,-16,26,28]:
		check_link(Vector2i(x,4),1)
		check_link(Vector2i(x,6),3)
	# The survey omits the entire strip at z14 in front of the arcade.
	# Bridge just the four metres east of the steps. Restore the original
	# graph unless the whole crossing is clear in both directions.
	var mid = (128 + 7) * 256 + 128 + 11
	if links[mid] == 0:
		var north = links[mid - 256]
		var south = links[mid + 256]
		links[mid] = 16
		for z in [12, 14]:
			check_link(Vector2i(22, z), 1)
			check_link(Vector2i(22, z + 2), 3)
		if (links[mid] & 10) != 10 or not (links[mid - 256] & 2 and links[mid + 256] & 8):
			links[mid] = 0
			links[mid - 256] = north
			links[mid + 256] = south
			for i in [mid - 256, mid, mid + 256]:
				kerbs.erase(cell_position(i))


func check_link(start_cell,k):
	var start=(128+start_cell.y/2)*256+128+start_cell.x/2
	var dest=start+STEPS[k]
	if not links[start] or not links[dest] or links[start] & (1<<k):
		return
	var a=ward.blocks.ground(cell_position(start))
	var b=ward.blocks.ground(cell_position(dest))
	if not a or not b or absf(a.position.y-b.position.y)>.25:return
	var pose=calls.viewer.global_transform
	pose.origin=ward.to_global(a.position+Vector3.UP*.04)
	if calls.viewer.test_move(pose,Vector3.UP*.3):return
	pose.origin.y+=.30
	if calls.viewer.test_move(pose,ward.global_basis*(b.position-a.position)):return
	links[start] |= 1<<k
	var origin = cell_position(start)
	if not kerbs.has(origin):
		kerbs[origin] = []
	kerbs[origin].append(cell_position(dest))


# The baked two-metre street survey predates the market and garden fittings.
# Clip intersected grid edges once after adding the kerb crossings, keeping
# the original one-way restrictions everywhere else. A box can block a
# whole edge even when both endpoints are clear.
func avoid_furniture():
	var clearance = calls.viewer.BODY_RADIUS + calls.viewer.safe_margin
	for footprint in ward.service.footprints:
		var bounds = footprint.grow(clearance)
		var lo = Vector2i((bounds.position * .5).ceil())
		var hi = Vector2i((bounds.end * .5).floor())
		# Include the approach edge from the west and north of each box.
		for z in range(maxi(-128, lo.y - 1), mini(127, hi.y + 1)):
			for x in range(maxi(-128, lo.x - 1), mini(127, hi.x + 1)):
				var i = (128 + z) * 256 + 128 + x
				if z >= lo.y:
					links[i] &= ~1
					links[i + 1] &= ~4
				if x >= lo.x:
					links[i] &= ~2
					links[i + 256] &= ~8
				if z >= lo.y and x >= lo.x:
					links[i] = 0


func begin(to):
	if links.is_empty():
		links = Marshalls.base64_to_raw(preload("res://showcase/ward_links.gd").DATA).decompress(65536,FileAccess.COMPRESSION_DEFLATE)
		join_avenue()
		avoid_furniture()
	destination = to
	target = nearest(crossing if not freight_stop and band==JUKEBOX else to,false)
	cursor = 0
	ready_path = false
	hide()
	route.clear()
	queue.resize(65536)
	distance.resize(65536)
	distance.fill(-1)
	if target<0:
		tail = 0
		return
	queue[0] = target
	tail = 1
	distance[target] = 0


func expand():
	var end = cursor+1450
	while cursor<tail and cursor<end:
		var index = queue[cursor]
		cursor+=1
		for k in 4:
			var prev = index-STEPS[k]
			if distance[prev]<0 and links[prev] & (1<<k):
				distance[prev] = distance[index]+1
				queue[tail] = prev
				tail += 1


func follow(at):
	if not freight_stop and band==JUKEBOX and at.distance_to(stair_head)<5.85 and absf(at.x-stair_head.x)<1.55:
		ahead = stair_head
		remaining = at.distance_to(stair_head)
		ready_path = true
		route.clear()
		route.append(at.lerp(stair_head,.5))
		route.append(stair_head)
		draw_notes(at)
		return
	var i = nearest(at,true)
	ready_path = false
	route.clear()
	if i<0:
		hide()
		return
	var first = cell_position(i)
	first.y = at.y
	remaining = distance[i]*2.+at.distance_to(first)
	if not freight_stop and band==JUKEBOX:remaining+=crossing.distance_to(stair_head)
	var last = 0
	for step in 7:
		if i==target:
			if not freight_stop and band==JUKEBOX:route.append(crossing)
			route.append(destination)
			break
		route.append(cell_position(i))
		var best = INF
		var next = -1
		for k in 4:
			var n = i+STEPS[k]
			if not (links[i] & (1<<k)) or distance[n]!=distance[i]-1:
				continue
			var score = cell_position(n).distance_squared_to(destination) + (0. if last==STEPS[k] else 12.)
			if score<best:
				best = score
				next = n
		if next<0:
			hide()
			return
		last = next-i
		i = next
	# Look past a nearby sample only where a player's body fits the shortcut.
	ahead = route[0]
	# A protruding kerbstone can obstruct a low sweep in either direction.
	# Once lined up with the tested crossing, stay on that edge until over it.
	if route.size()>1 and kerbs.has(ahead) and route[1] in kerbs[ahead]:
		var along = ahead.direction_to(route[1])
		var offset = Vector3(at.x-ahead.x,0,at.z-ahead.z)
		if offset.dot(along)>=-.32 and absf(offset.dot(along.cross(Vector3.UP)))<.28:
			ahead = route[1]
			ready_path = true
			draw_notes(at)
			return
	var pose = calls.viewer.global_transform
	pose.origin += Vector3.UP*.09
	# A diagonal can round a corner leaving the previous sample behind
	# a jamb. Test the farthest clear landing first, independently of the
	# view back to that older sample.
	for j in range(route.size()-1,-1,-1):
		var p=route[j]
		var delta = Vector3(p.x-at.x,0,p.z-at.z)
		if delta.length()>5.2:continue
		if delta.length_squared()<.04:continue
		# Match the survey's rising sweep at curbs. A level capsule would
		# strike the step and keep pointing back to the player's own feet.
		var probe=at+delta
		var floor_hit=ward.trace(probe+Vector3.UP*.45,probe-Vector3.UP*.59)
		if floor_hit.is_empty() or floor_hit.normal.y<.92:continue
		delta.y=floor_hit.position.y-at.y
		if absf(delta.y)>.34:continue
		if calls.viewer.test_move(pose,ward.global_basis*delta):
			# A square curb can hit the capsule before a diagonal has risen.
			# For one grid edge only, try the controller's lift then traverse.
			if delta.y<=.0 or delta.y>.30 or delta.length()>2.2:continue
			var raised = calls.viewer.global_transform
			var lift = Vector3.UP*.30
			if calls.viewer.test_move(raised,lift):continue
			raised.origin += lift
			if calls.viewer.test_move(raised,ward.global_basis*Vector3(delta.x,0,delta.z)):continue
		if delta.length()>2.:
			var middle=at+delta*.5
			var support=ward.trace(middle+Vector3.UP*.4,middle-Vector3.UP*.4)
			if support.is_empty() or support.normal.y<.92:continue
		ahead = floor_hit.position
		break
	if at.distance_to(destination)<2.65:
		ahead = destination
		remaining = at.distance_to(destination)
	ready_path = true
	draw_notes(at)


func draw_notes(at):
	if markers.is_empty():
		var glow = StandardMaterial3D.new()
		glow.albedo_color = Color("ffca64")
		glow.emission_enabled = true
		glow.emission = Color("ffc05a")
		glow.emission_energy_multiplier = 1.6
		for j in 6:
			var note = Node3D.new()
			add_child(note)
			for mesh in calls.home.conductor.parts.get("Quaver",[]):
				var draw = MeshInstance3D.new()
				draw.mesh = mesh
				draw.material_override = glow
				draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				note.add_child(draw)
			markers.append(note)
	show()
	for j in markers.size():
		var note = markers[j]
		note.hide()
		if j>=route.size():
			continue
		var point = route[j]
		if Vector2(point.x-at.x,point.z-at.z).length()<1.4:
			continue
		point.y = at.y
		var floor_hit = ward.trace(point+Vector3.UP*1.1,point-Vector3.UP*2.)
		if floor_hit.is_empty() or floor_hit.normal.y<.92:
			continue
		note.position = floor_hit.position + Vector3.UP*.28
		note.show()


func update(delta):
	if not freight_stop and not calls.letter_to and band<0:
		hide()
		ready_path = false
		return
	var pos = ward.to_local(calls.viewer.global_position)
	if not freight_stop and band==JUKEBOX and pos.distance_to(stair_head)<1.25:
		band = -1
		ready_path = false
		cooldown = 0.
		hide()
		return
	age += delta
	cooldown -= delta
	if cursor<tail:
		expand()
	if cooldown<=0. or last_pos.distance_squared_to(pos)>.9:
		var to = goal()
		if target<0 or destination.distance_to(to)>.1:
			begin(to)
		follow(pos)
		cooldown = .22 if ready_path else .04
		last_pos = pos
	for j in markers.size():
		var note = markers[j]
		if not note.visible:continue
		note.rotation.y = atan2(pos.x-note.position.x,pos.z-note.position.z)
		note.rotation.z = .13*sin(age*4.-j)
		note.scale = Vector3.ONE*(.58+.22*maxf(0.,sin(age*4.-j*1.1)))


func direction():
	if not ready_path:
		return "Finding the footpath"
	var v = calls.viewer.to_local(ward.to_global(ahead))
	var turn = "left" if v.x<0 else "right"
	if absf(v.z)>absf(v.x)*1.35:
		turn = "ahead" if v.z<0 else "behind"
	return "%d m   •   %s" % [roundi(remaining),turn]
