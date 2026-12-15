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
