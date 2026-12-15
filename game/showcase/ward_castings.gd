extends RefCounted
## Dress the existing iron castings in the ward's streamed material batches.
## Keep the two service faces readable from either side of the kerb.
var stock = {}
var count = {"mailbox":0, "callbox":0}


func survey(parent, world):
	for branch in ["CityNearFurniture", "Midground"]:
		var owner_node = world.find_child(branch, true, false)
		if not owner_node:
			continue
		var seen = {}
		for item in owner_node.get_children():
			if not item is MultiMeshInstance3D or not str(item.name).contains('furn_'):
				continue
			var kind = str(item.name).get_slice("furn_",1).get_slice("__",0)
			if not count.has(kind) or seen.has(kind):
				continue
			seen[kind] = true
			var frame = parent.global_transform.affine_inverse() * item.global_transform
			for i in item.multimesh.instance_count:
				var pose = frame * item.multimesh.get_instance_transform(i)
				var at = pose.origin
				if at.length() > 248.:
					continue
				var tile = Vector2i(floori(at.x/24.),floori(at.z/24.))
				stock.get_or_add(tile,[]).append([pose,kind])


func fit(ward, base, kind):
	if not count.has(kind):
		return
	count[kind] += 1
	if base.origin.length()>42.:
		var at=base*Vector3(0,1.18 if kind=="mailbox" else 1.45,0)
		var grid=Vector2i(floori(at.x/8.),floori(at.z/8.))
		boxes.get_or_add(grid,[]).append({"at":at,"basis":base.basis,"music":kind=="callbox","edition":-1,"stock":0,"site":null})
	var mail = kind=="mailbox"
	var width = .5 if mail else .4
	var depth = .4 if mail else .32
	var bottom = .9 if mail else 1.2
	var top = 1.45 if mail else 1.7
	var centre = (top+bottom)*.5
	var gauge = .115 if mail else .247
	var enamel = 6 if mail else 0
	# Bolted plinth, collar and stepped drip cap.
	ward.mark(base,0,.051,0,.34,.10,.34,0)
	ward.mark(base,0,.12,0,gauge+.057,.042,gauge+.057,1)
	for y in [.19,bottom-.077]:
		ward.mark(base,0,y,0,gauge+.034,.035,gauge+.034,0)
	for y in [bottom,top]:
		ward.mark(base,0,y,0,width+.038,.042,depth+.038,1)
	ward.mark(base,0,centre,0,width+.009,top-bottom-.029,depth+.009,enamel)
	for j in 4:
		ward.mark(base,0,top+.036+j*.022,0,width+.057-j*.092,.024,depth+.054-j*.061,enamel)
	if not mail:
		ward.mark(base,0,top+.151,0,.067,.073,.067,4)
		ward.mark(base,0,top+.19,0,.098,.015,.098,0)
	for side in [-1,1]:
		var face = base * Transform3D(Basis(Vector3.UP,PI if side<0 else 0.),Vector3(0,centre,0))
		for j in [-1,1]:
			ward.mark(face,j*(width*.5-.016),0,depth*.5+.011,.019,top-bottom-.08,.017,1)
		for j in 4:
			ward.mark(face,width*.5+.009,.036*j-.045,0,.016,.015,depth*.6,1)
		if mail:
			# Hood over a recessed letter slot and a folded ivory envelope.
			ward.mark(face,0,.131,.213,.369,.066,.015,0)
			ward.mark(face,0,.174,.229,.393,.022,.061,1)
			ward.mark(face,0,-.068,.214,.298,.173,.013,1)
			ward.mark(face,0,-.068,.224,.281,.156,.01,5)
			for j in [-1,1]:
				var flap = face * Transform3D(Basis(Vector3.BACK,.49*j),Vector3(j*.067,-.035,.233))
				ward.mark(flap,0,0,0,.155,.012,.007,0)
			ward.mark(face,0,-.075,.236,.037,.041,.012,2)
		else:
			# Brass circular dial and porcelain receiver in its cradle.
			ward.mark(face,0,.132,.202,.213,.036,.038,5)
			for j in [-1,1]:
				ward.mark(face,.102*j,.113,.201,.045,.07,.054,5)
				ward.mark(face,.102*j,.077,.2,.06,.02,.068,1)
			for j in 10:
				var alpha = j*TAU/10.
				var dial = face * Transform3D(Basis(Vector3.BACK,alpha),Vector3(0,-.061,.18))
				ward.mark(dial,0,.092,0,.063,.044,.023,1)
				ward.mark(dial,0,.092,.014,.02,.02,.008,0)
			ward.mark(face,0,-.061,.178,.074,.074,.017,5)

# One dialled connection across all boxes. Reuse the address's actual
# instruments and musical phase, including any tune left by the player.
var boxes = {}
var voices = []
var line
var beat = -1
var strikes = 0


func select_box(w,eye):
	var grid = Vector2i(floori(eye.x/8.),floori(eye.z/8.))
	var distance = 3.05
	var best
	for i in range(grid.x-1,grid.x+2):
		for j in range(grid.y-1,grid.y+2):
			for box in boxes.get(Vector2i(i,j),[]):
				var offset = box.at-eye
				var d = offset.length()
				if d>distance or d<.32:continue
				var ray = offset/d
				if ray.dot(w.row.watching)<.97 or not w.trace(eye,box.at-ray*.31).is_empty():continue
				distance=d
				best=box
	return best


func offer(b,box,c):
	if box.edition==b.edition and box.stock==c.sites.size():return box.site
	box.edition=b.edition
	box.stock=c.sites.size()
	box.site=null
	var cost=INF
	for site in c.sites:
		if box.music!=(site.venue>=0):continue
		var d=box.at.distance_to(site.base.origin)
		if d>116.:continue
		var preferred=c.roost.sessions.has(site.key) if box.music else c.outbox.has(site.key)
		if preferred:d-=160.
		elif c.paid.has(site.key):d+=110.
		if site.key in b.recent_tips:d+=90. if preferred else 220.
		if d<cost:
			box.site=site
			cost=d
	return box.site


func caption(box,c):
	var place = box.site.title+"  "+box.site.address
	if box.music:
		return ("Listen in" if c.roost.sessions.has(box.site.key) else "Find free music")+"   ·   "+place
	if c.outbox.has(box.site.key):return "Collect a letter at "+place
	return ("Return shift" if c.paid.has(box.site.key) else "2¢ shift")+"   ·   "+place


func dial(b,box,c):
	if not box.music or not c.roost.sessions.has(box.site.key):return
	if voices.is_empty():
		for i in 3:
			var speaker=AudioStreamPlayer3D.new()
			speaker.bus="World"
			speaker.max_distance=6.
			speaker.unit_size=2.
			speaker.volume_db=-6.
			b.add_child(speaker)
			voices.append(speaker)
	line=box
	beat=-1
	for i in 3:
		voices[i].position=box.at
		voices[i].stream=c.roost.sessions[box.site.key].samples[i]


func listen(c,pos):
	if not line:return
	if pos.distance_squared_to(line.at)>36. or c.guide.band!=c.guide.COMPANY or c.guide.playhouse!=line.site or c.roost.active==line.site:
		for speaker in voices:speaker.stop()
		line=null
		return
	var step=floori(c.roost.phase(line.site)*2.)
	if beat==step:return
	beat=step
	for i in 3:
		if c.Salon.plays(line.site,i,step):
			voices[i].pitch_scale=c.Salon.pitch(line.site,i,step)
			voices[i].play()
			strikes+=1


# One spring flag per service, reused by the nearest street fitting.
var flags = {}


func flag(b,box,delta):
	var kind=box.music
	if not flags.has(kind):
		var pivot=Node3D.new()
		b.add_child(pivot)
		b.ward.row.box(pivot,0,.12,0,.039,.24,.036,"Gold")
		b.ward.row.box(pivot,0,.284,0,.54,.191,.048,"Gold")
		b.ward.row.box(pivot,0,.284,0,.512,.166,.053,"Black")
		var words=[]
		for side in [-1,1]:
			var face=b.ward.row.title(pivot,"MUSIC",Vector3(0,.284,side*.031),.485)
			face.modulate=Color("ffd584")
			face.rotation.y=PI if side<0 else 0.
			words.append(face)
		flags[kind]={"node":pivot,"words":words,"box":null,"timer":0.}
	var f=flags[kind]
	if not f.node.visible or f.box!=box:
		f.box=box
		f.timer=0.
	f.node.show()
	f.timer=minf(.5,f.timer+delta)
	var spring=1.-exp(-12.*f.timer)*cos(17.*f.timer)
	f.node.transform=Transform3D(box.basis.scaled(Vector3(1.,maxf(.01,spring),1.)),box.at+Vector3.UP*(.392 if kind else .356))
	var c=b.ward.calls
	var text="MUSIC" if kind else "WORK"
	if kind and c.roost.sessions.has(box.site.key):text="LIVE"
	if not kind and c.outbox.has(box.site.key):text="POST"
	for face in f.words:
		if face.text!=text:face.text=text


func signal_nearby(b,delta):
	var c=b.ward.calls
	var near={}
	var eye=b.ward.row.eye
	if not c.letter_to and c.guide.band<0 and not c.room:
		var grid=Vector2i(floori(eye.x/8.),floori(eye.z/8.))
		for i in range(grid.x-1,grid.x+2):
			for j in range(grid.y-1,grid.y+2):
				for box in boxes.get(Vector2i(i,j),[]):
					var d=eye.distance_squared_to(box.at)
					if d>49.:continue
					if near.has(box.music) and eye.distance_squared_to(near[box.music].at)<d:continue
					if offer(b,box,c):near[box.music]=box
	for kind in flags:
		if not near.has(kind):flags[kind].node.hide()
	for box in near.values():flag(b,box,delta)
