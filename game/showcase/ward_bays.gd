extends RefCounted
## Original seven-step walkups and plate glass. Fit only when the surrounding
## tiles have chosen all trade entrances. No change to the door survey.
var shops = preload("res://showcase/ward_shopboards.gd").new()
var workshops = preload("res://showcase/ward_workshops.gd").new()
var houses={}
var windows={}
var sashes={}
var shades=0
var rails=0
var boxes=0
var finished={}
var porches=0
var cabinets=0
var decks=[]
var styles=[0,0,0,0]
var last=Vector2i(999,999)


func index(w,city):
	clear_entries(city)
	for box in city.data.colliders:
		if not is_equal_approx(box[4],1.2):continue
		if not is_equal_approx(minf(box[3],box[5]),2.1) or not is_equal_approx(maxf(box[3],box[5]),2.31):continue
		var at=w.to_local(city.to_global(Vector3(box[0],box[1]-.6,box[2])))
		if at.length()>248.:continue
		var axis=Vector3.RIGHT if box[3]>box[5] else Vector3.BACK
		houses.get_or_add(tile(at),[]).append([at,axis])
		landings.append([at,axis])
	for group in city.data.panes:
		if group["class"]=="sash":
			for pane in group["items"]:
				if pane[1]<5.25 or pane[1]>10. or pane[5]!=1. or pane[6]!=1.:continue
				var point=w.to_local(city.to_global(Vector3(pane[0],pane[1],pane[2])))
				if point.length()>206.:continue
				var code=absi(hash(Vector2i(roundi(pane[7]*100.),1929)))
				if code%7>2:continue
				var frame=Transform3D(Basis(Vector3.UP,atan2(pane[3],pane[4])),point)
				sashes.get_or_add(tile(point),[]).append([frame,code])
		if group["class"]!="store":continue
		for pane in group["items"]:
			var at=w.to_local(city.to_global(Vector3(pane[0],pane[1],pane[2])))
			if at.length()>248.:continue
			var base=Transform3D(Basis(Vector3.UP,atan2(pane[3],pane[4])),at)
			windows.get_or_add(tile(at),[]).append([base,group["size"][0]*pane[5],floori(pane[7])])
	pair_windows()
	workshops.index(w,city)


func tile(at):
	return Vector2i(floori(at.x/24.),floori(at.z/24.))


func dress(w):
	if last==w.pivot or w.todo>0:return
	# Frontages can overlap the seam, so wait only for the eight neighbours
	# of each tile. A walker can change districts before the far queue drains.
	for x in range(w.pivot.x-1,w.pivot.x+2):
		for z in range(w.pivot.y-1,w.pivot.y+2):
			var cell=Vector2i(x,z)
			if finished.has(cell):continue
			if not houses.has(cell) and not windows.has(cell) and not recesses.has(cell) and not sashes.has(cell) and not workshops.walls.has(cell):continue
			if ready(w,cell):finish(w,cell)
	if w.queue.is_empty():last=w.pivot


func ready(w,cell):
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			if not w.drawn.has(Vector2i(x,z)):return false
	return true


func finish(w,cell):
	if finished.has(cell):return
	finished[cell]=true
	w.last_pool=Vector3.INF
	for sash in sashes.get(cell,[]):shutters(w,sash)
	for house in houses.get(cell,[]):stoop(w,house[0],house[1])
	for recess in recesses.get(cell,[]):joinery(w,recess[0],recess[1],recess[2])
	workshops.fit(w,cell)
	for pane in windows.get(cell,[]):display(w,pane[0],pane[1],pane[2])
	if not w.groups.is_empty():w.flush(39.)


func stoop(w,at,axis):
	var hit=w.trace(at+Vector3.UP*2.-axis*1.37,at+Vector3.UP*2.+axis*1.37)
	if not hit:hit=w.trace(at+Vector3.UP*2.+axis*1.37,at+Vector3.UP*2.-axis*1.37)
	if not hit or hit.normal.abs().dot(axis)<.96:return
	var normal=hit.normal
	var base=Transform3D(Basis(Vector3.UP,atan2(normal.x,normal.z)),at-normal*1.145)
	for door in w.fitted.values():
		if skipped.has(door) or narrow.has(door):continue
		if door.distance_squared_to(base.origin)<2.72*2.72:return
	var seed_id=absi(hash(Vector2i(roundi(at.x*10.),roundi(at.z*10.))))+floori(absf(at.z)*.15)+floori(absf(at.x)*.15)
	porches+=1
	# The original flat iron top rails run from the seventh riser to the first.
	for s in [-1,1]:
		var x=.971*s
		var rail=base*Transform3D(Basis(Vector3.RIGHT,.465),Vector3(x,1.66,1.177))
		w.mark(rail,0,0,0,.059,.055,2.346,0)
		w.mark(rail,0,.033,0,.046,.016,2.335,1)
		for j in 7:
			var depth=.29+.30*j
			var foot=(7.-j)*1.2/7.+.106
			var top=2.18-(depth-.15)*.502
			w.mark(base,x,(foot+top)*.5,depth,.041,top-foot,.04,0)
			w.mark(base,x,foot+.12,depth,.063,.079,.063,1)
			if j%2==0:
				var rose=base*Transform3D(Basis(Vector3.RIGHT,PI*.25),Vector3(x,foot+.4,depth))
				w.mark(rose,0,0,0,.046,.124,.124,1)
		w.mark(base,x,.716,2.19,.107,.902,.107,0)
		w.mark(base,x,1.164,2.19,.161,.071,.161,1)
		w.mark(base,x,1.226,2.19,.097,.087,.097,0)
		w.mark(base,x,1.28,2.19,.059,.042,.059,4)
		w.mark(base,.588*s,2.43,.044,.104,2.55,.129,2)
	w.mark(base,0,3.736,.066,1.38,.105,.214,2)
	w.mark(base,0,3.817,.111,1.53,.072,.261,1)
	# Inner panels and a glazed fanlight sit inside the half-metre recess.
	w.mark(base,0,2.425,-.372,1.073,2.46,.118,2 if seed_id%2 else 6)
	for x in [-.239,.239]:
		for y in [1.7,2.641]:
			w.mark(base,x,y,-.304,.401,.736,.025,1)
			w.mark(base,x,y,-.284,.36,.692,.025,2 if seed_id%2 else 6)
		w.mark(base,x,3.386,-.297,.419,.372,.032,4 if seed_id%4==0 else 5)
		w.mark(base,x,3.386,-.266,.022,.371,.032,0)
	w.mark(base,0,2.18,-.26,.41,.101,.064,1)
	w.mark(base,0,2.18,-.222,.353,.047,.016,0)
	w.mark(base,.405,2.361,-.232,.073,.089,.117,1)
	var side=-1 if seed_id%2==0 else 1
	var lamp=base*Transform3D(Basis.IDENTITY,Vector3(.91*side,2.86,0))
	w.mark(lamp,0,.17,.04,.16,.53,.085,0)
	w.mark(lamp,0,.39,.26,.057,.068,.49,0)
	w.mark(lamp,0,.266,.42,.041,.214,.042,1)
	w.mark(lamp,0,-.082,.42,.224,.393,.224,4)
	for y in [.146,-.307]:
		w.mark(lamp,0,y,.42,.322,.071,.322,0)
	for k in [-1,1]:
		w.mark(lamp,k*.111,-.08,.532,.022,.422,.028,1)
	w.sockets.append(lamp*Vector3(0,-.42,.87))
	# Different front steps carry the morning edition, the milk round or a
	# little tied parcel. Keep the centre of every tread clear.
	var bundle=base*Transform3D(Basis(Vector3.UP,side*.12),Vector3(-side*.616,3.*1.2/7.,1.545))
	match seed_id%3:
		0:
			for j in 4:
				w.mark(bundle,0,.016+.029*j,0,.39,.027,.245,5 if j%2==0 else 3)
			w.mark(bundle,.064,.063,0,.028,.135,.255,2)
		1:
			for j in [-1,1]:
				w.mark(bundle,j*.078,.1,0,.121,.2,.121,5)
				w.mark(bundle,j*.078,.224,0,.071,.09,.071,5)
				w.mark(bundle,j*.078,.268,0,.082,.019,.082,1)
		2:
			w.mark(bundle,0,.11,0,.37,.22,.235,2)
			w.mark(bundle,-.044,.11,0,.022,.23,.25,5)
			w.mark(bundle,0,.11,.026,.38,.231,.016,5)
	if seed_id%3==0 or at.distance_to(Vector3(-7.,.75,-207.68))<1.:
		decks.append(base*Transform3D(Basis.IDENTITY,Vector3(side*.48,4.*1.2/7.,1.26)))

func display(w,base,width,seed_id):
	# Subtract shopfront cases from each pane first. Split the remainder
	# into small lighted displays without losing the room above the counter.
	var gaps=[Vector2(-width*.5+.05,width*.5-.05)]
	for door in w.fitted.values()+w.preserved:
		if skipped.has(door):continue
		var pt=base.affine_inverse()*door
		if absf(pt.z)>1. or absf(pt.x)>width*.5+1.86:continue
		var free=[]
		for span in gaps:
			if pt.x-1.77>span.x:free.append(Vector2(span.x,minf(span.y,pt.x-1.77)))
			if pt.x+1.77<span.y:free.append(Vector2(maxf(span.x,pt.x+1.77),span.y))
		gaps=free
	for span in gaps:
		var length=span.y-span.x
		if length<1.13:continue
		var count=ceili(length/2.68)
		var pitch=length/count
		for j in count:
			var centre=span.x+pitch*(j+.5)
			var frame=base*Transform3D(Basis.IDENTITY,Vector3(centre,-1.19,.147))
			var facing=base.basis.z
			var check=frame.origin+Vector3.UP*.48
			var hit=w.trace(check+facing*.81,check-facing*.42)
			if not hit or hit.normal.dot(facing)<.97 or hit.position.distance_to(check)>.23:continue
			cabinet(w,frame,pitch-.025,seed_id+j,shops.panes.get(base.origin,posmod(seed_id+j+2,4)))


func cabinet(w,f,width,n,kind):
	cabinets+=1
	styles[kind]+=1
	var trim=[2,6,0,6][kind]
	w.mark(f,0,.48,.026,width,.96,.082,trim)
	w.mark(f,0,.486,.072,width-.139,.82,.032,0)
	for y in [.033,.944]:
		w.mark(f,0,y,.146,width+.018,.066,.31,1)
		w.mark(f,0,y+.047,.192,width-.066,.026,.208,2)
	w.mark(f,0,.879,.213,width-.156,.026,.04,4)
	for side in [-1,1]:
		w.mark(f,side*(width*.5-.048),.49,.161,.063,.86,.171,trim)
		w.mark(f,side*(width*.5-.048),.49,.25,.021,.83,.022,1)
	var usable=width-.24
	match kind:
		0:
			# Cloth-bound books, brass spine bands and little title slips.
			var count=floori(usable/.115)
			for j in count:
				var x=(j-(count-1)*.5)*.115
				var h=.295+.053*posmod(n+7*j,6)
				w.mark(f,x,.089+h*.5,.171,.104,h,.15,[2,6,3,5][(n+j)%4])
				w.mark(f,x,.058+h,.251,.098,.027,.012,1)
				w.mark(f,x,.12+h*.42,.251,.071,.074,.012,5 if (n+j)%4!=3 else 2)
		1:
			# Dispensing chemist, paired shelves with amber and porcelain jars.
			for tier in 2:
				var y=.093+.38*tier
				w.mark(f,0,y,.166,usable+.09,.026,.2,1)
				var count=floori(usable/.185)
				for j in count:
					var x=(j-(count-1)*.5)*.185
					var h=.133+.027*((n+j+tier)%3)
					w.mark(f,x,y+.012+h*.5,.181,.135,h,.12,[2,5,6][(j+tier)%3])
					w.mark(f,x,y+.038+h,.181,.08,.062,.076,1)
					w.mark(f,x,y+.09,.247,.088,.054,.014,5 if (j+tier)%3!=1 else 2)
		2:
			# Miniature lighted skyline and roof masts.
			var count=floori(usable/.226)
			for j in count:
				var x=(j-(count-1)*.5)*.226
				var floors=2+posmod(n+j*7,5)
				var h=.101*floors
				w.mark(f,x,.089+h*.5,.164,.213,h,.126,6 if j%2 else 2)
				if floors==6:w.mark(f,x,h+.14,.17,.019,.11,.019,1)
				for k in floors:
					for s in [-1,1]:
						if (j+s+k+n)%3!=0:
							w.mark(f,x+s*.047,.14+.101*k,.233,.048,.045,.015,4 if (j+k)%4 else 5)
		3:
			# Tied hat boxes and luggage, with paired metal catches.
			var count=floori(usable/.421)
			for j in count:
				var x=(j-(count-1)*.5)*.421
				for k in (1+posmod(n+j,2)):
					var y=.216+k*.27
					w.mark(f,x,y,.176,.395,.243,.16,2 if j%2 else 3)
					w.mark(f,x,y+.053,.259,.386,.014,.013,1)
					w.mark(f,x,y-.016,.267,.092,.032,.018,0)
					for s in [-1,1]:
						w.mark(f,x+s*.129,y,.27,.033,.24,.019,1)
						w.mark(f,x+s*.129,y+.05,.284,.048,.058,.013,5)

# Cats doze on newspaper steps. One shared set of parts wakes to follow a
# visitor and taps the five-note phrase back on a little collar bell.
var kitten:Node3D
var head:Node3D
var paw:Node3D
var eyes=[]
var tail=[]
var bell
var perch=-1
var awake=0.
var heard=false
var answer=[]
var tick=0.
var note=0
var rings=0


func cat(row):
	kitten=Node3D.new()
	row.add_child(kitten)
	row.ball(kitten,0,.159,0,.325,.306,.229,"Black")
	row.ball(kitten,0,.141,.076,.193,.26,.117)
	for s in [-1,1]:
		row.ball(kitten,.093*s,.034,.072,.129,.068,.123)
	paw=row.ball(kitten,.129,.107,.086,.091,.091,.092)
	head=Node3D.new()
	head.position.y=.33
	kitten.add_child(head)
	row.ball(head,0,0,0,.387,.312,.247,"Black")
	for s in [-1,1]:
		var ear=row.box(head,.124*s,.107,0,.119,.119,.089,"Black")
		ear.rotation.z=PI*.25
		row.ball(head,.068*s,-.054,.093,.136,.095,.081)
		var eye=row.ball(head,.067*s,.026,.115,.097,.106,.038)
		eyes.append(eye)
		row.ball(eye,0,0,.48,.28,.78,.36,"Black")
		for j in [-1,1]:
			row.bar(head,Vector3(s*.105,-.05,.12),Vector3(s*.248,-.055+.036*j,.105),.009,"Pearl")
	row.ball(head,0,-.033,.149,.046,.032,.036,"Black")
	row.ball(kitten,0,.219,.139,.052,.057,.05,"Gold")
	for j in 9:tail.append(row.ball(kitten,0,0,0,.056,.056,.056,"Black" if j<7 else "Pearl"))
	bell=row.chime(kitten,659.)
	bell.volume_db=-19.


func watch(w,delta,pos):
	wind(w,pos)
	var nearest=-1
	var d=13.*13.
	for i in decks.size():
		var place=decks[i]
		var range2=pos.distance_squared_to(place.origin)
		if range2>=d or place.basis.z.dot(pos-place.origin)<.04:continue
		nearest=i
		d=range2
	if nearest<0:
		if kitten and kitten.visible:
			kitten.hide()
			bell.stop()
			perch=-1
		return
	if not kitten:cat(w.row)
	var base=decks[nearest]
	if nearest!=perch:
		perch=nearest
		kitten.show()
		kitten.transform=base
		awake=0.
		heard=false
		answer=[]
		bell.stop()
	var eye=w.row.eye
	var look=base.affine_inverse()*eye
	var target=base*Vector3(0,.32,0)
	var near=d<12.25 and w.row.watching.dot(eye.direction_to(target))>.953
	if near:
		# A coarse stair box fills the space over the treads. Test only
		# between the visitor and the open edge of the steps.
		var apron=base*Vector3(0,.74,1.18)
		near=w.trace(eye,apron).is_empty()
	awake=move_toward(awake,1. if near else 0.,delta*3.6)
	if d>25.:heard=false
	if awake>=.99 and not heard and not w.row.busy:
		heard=true
		answer=w.galleries.piano.phrase.duplicate()
		if answer.is_empty():answer=[7,4]
		tick=0.
		note=0
	tick-=delta
	if note<answer.size() and tick<=0. and not w.row.busy:
		bell.pitch_scale=pow(2.,(answer[note]-7.)/12.)
		bell.play()
		tick=.32 if note%2==0 else .205
		note+=1
		rings+=1
	var t=floor(w.row.age*12.)/12.
	head.position.y=.244+.102*awake+.007*sin(t*3.)
	head.rotation.y=clampf(atan2(look.x,look.z),-.87,.87)*awake
	head.rotation.x=.38-.38*awake-awake*clampf(atan2(look.y-.3,look.z),0.,.75)
	for eye_part in eyes:eye_part.scale.y=.014+.092*awake
	paw.position.y=.105+.089*awake+maxf(tick,0.)*.26
	for j in tail.size():
		var a=j*.235
		tail[j].position=Vector3(.128+.158*sin(a),.046+.146*(1.-cos(a))+.047*sin(t*4.-a)*a,-.026)

# Keep the frontage reservation even where the ornamental shutter would
# hide a flight of stairs. A real workroom always takes precedence.
var skipped={}
var landings=[]
var recesses={}
var doors=0
var clocks=[]


var narrow={}


func beside_steps(base):
	for house in landings:
		var offset=base.affine_inverse()*house[0]
		if absf(offset.x)>2.72 or absf(offset.y)>1.41 or absf(offset.z-1.145)>.19:continue
		if absf(house[1].dot(base.basis.z))>.96:return offset.x
	return INF


# Preserve the exact public entrance, address and walking destination. A
# single shop door can sit slightly off centre beside the stair cheeks.
func fit_side_entry(w,base,site):
	var landing=beside_steps(base)
	if landing==INF:return false
	if not site:
		skipped[base.origin]=true
		return true
	var shift=-signf(landing)*maxf(0.,1.935-absf(landing))
	if absf(shift)>.54:return false
	var f=base*Transform3D(Basis.IDENTITY,Vector3(shift,0,0))
	narrow[base.origin]={"site":site,"frame":f,"landing":landing,"shift":shift}
	w.windows+=1
	w.sockets.append(f*Vector3(0,2.45,.91))
	var paint=6 if site.kind%3!=0 else 2
	w.mark(f,0,1.568,.055,1.52,3.136,.118,0)
	w.mark(f,0,1.153,.129,1.214,2.306,.064,paint)
	for s in [-1,1]:
		w.mark(f,s*.69,1.542,.134,.107,3.084,.194,3)
		w.mark(f,s*.66,.166,.159,.161,.332,.25,1)
		w.mark(f,s*.61,1.461,.197,.021,2.26,.055,7)
		w.mark(f,s*.254,.47,.174,.438,.61,.039,1)
		w.mark(f,s*.254,.47,.198,.391,.563,.025,paint)
		w.mark(f,s*.688,2.288,.265,.111,.32,.122,4)
	w.mark(f,0,1.554,.185,.999,1.28,.054,1)
	w.mark(f,0,1.554,.219,.948,1.228,.028,0)
	w.mark(f,.506*signf(landing),1.012,.265,.058,.269,.102,1)
	for j in 7:
		var rise=.179+.15*cos(float(j+site.kind)*1.56)
		w.mark(f,(j-3)*.112,1.03+rise*.5,.247,.056,rise,.022,1)
	for y in [1.468,1.84]:w.mark(f,0,y,.246,.77,.019,.02,1)
	w.mark(f,0,2.892,.174,1.493,.421,.112,paint)
	for y in [2.325,2.663,3.124]:
		w.mark(f,0,y,.208,1.553,.052,.139,1)
	var hood=f*Transform3D(Basis(Vector3.RIGHT,.23),Vector3(0,3.215,.12))
	for j in 9:
		var tone=5 if j%2 else paint
		w.mark(hood,(j-4)*.18,0,.349,.179,.052,.712,tone)
		w.mark(hood,(j-4)*.18,-.052,.684,.179,.119,.05,tone)
	w.mark(f,0,3.112,.461,1.211,.033,.087,4)
	var signs=[site.title,"OPEN   •   "+site.address,["DYES","ICE","BOOKS","CAFE","POST","SUITS","CLOCKS","STEAM","FILES","PRINT","MUSIC","BAGS","GROW","DANCE","PRESS","FILM"][site.kind]]
	for i in 3:
		var label=w.row.title(w,signs[i],f*Vector3(0,[2.897,2.497,1.658][i],.291),[1.526,1.308,.859][i])
		label.basis=f.basis
		label.modulate=Color("76ffdf" if i==1 else "ffdc95")
		label.visibility_range_end=33. if i!=2 else 14.
		if i==1:site.sign=label
		if i==0:w.labels.append(label)
	return true


func pair_windows():
	var panes=[]
	for group in windows.values():panes.append_array(group)
	for left in panes:
		var a=left[0]
		for right in panes:
			if a.basis.z.dot(right[0].basis.z)<.99:continue
			var d=a.affine_inverse()*right[0].origin
			# Store glass ends 30 cm inside each side of the 1.2 m recess.
			if absf(d.z)>.02 or absf(d.y)>.02 or absf(d.x-(left[1]+right[1])*.5-1.8)>.01:continue
			var base=a*Transform3D(Basis.IDENTITY,Vector3(left[1]*.5+.9,0,0))
			var shop = shops.assign(left,right,base)
			recesses.get_or_add(tile(base.origin),[]).append([base,left[2],shop])
			break


func joinery(w,f,n,shop):
	for other in w.fitted.values()+w.preserved:
		if skipped.has(other):continue
		var p=f.affine_inverse()*other
		if absf(p.z)<.9 and absf(p.x)<2.28:return
	var hit=w.trace(f.origin+f.basis.z*.88,f.origin-f.basis.z*.25)
	if not hit or hit.normal.dot(f.basis.z)<.94:return
	doors+=1
	shops.write(w,shop,w.fitted.values()+w.preserved,skipped)
	var trim=6 if shop.trade%2 else 2
	w.mark(f,0,-.26,-.186,1.169,2.96,.089,trim)
	for x in [-.543,.543]:
		w.mark(f,x,-.26,-.112,.048,2.91,.065,1)
	for y in [-1.62,-.575,1.08]:
		w.mark(f,0,y,-.114,1.05,.072,.075,1)
	for s in [-1,1]:
		w.mark(f,s*.242,-1.103,-.129,.43,.831,.032,1)
		w.mark(f,s*.242,-1.103,-.105,.369,.779,.035,trim)
	w.mark(f,0,-.728,-.049,.377,.065,.117,1)
	w.mark(f,.421,-.363,-.061,.058,.337,.079,1)
	w.mark(f,0,.252,-.125,.908,1.412,.05,0)
	if shop.trade==1:
		shops.apothecary(w,f)
		return
	if shop.trade==2:
		shops.skyline(w,f)
		return
	if shop.trade==3:
		for i in 5:
			w.mark(f,0,-.266+i*.236,-.071,.76,.167,.044,5 if i%2 else 4)
		w.mark(f,0,.216,-.031,.037,1.234,.047,1)
		return
	# A small four-sided shop regulator. Segmented dial, pendulum and
	# separate hands on the same showcase time as the street and music.
	w.mark(f,0,.521,-.089,.807,.802,.031,1)
	w.mark(f,0,.521,-.069,.76,.758,.018,5)
	for i in 12:
		var hour=f*Transform3D(Basis(Vector3.BACK,i*TAU/12.),Vector3(0,.521,-.044))
		w.mark(hour,0,.303,0,.024,.085 if i%3==0 else .044,.015,0)
	var body=Node3D.new()
	w.add_child(body)
	body.transform=f
	var hands=[]
	for length in [.209,.294]:
		var pivot=Node3D.new()
		body.add_child(pivot)
		pivot.position=Vector3(0,.521,-.013+.024*hands.size())
		w.row.box(pivot,0,length*.5,0,.033,length,.022)
		hands.append(pivot)
	var rod=Node3D.new()
	body.add_child(rod)
	rod.position=Vector3(0,.112,-.026)
	w.row.box(rod,0,-.201,0,.018,.4,.018,"Gold")
	w.row.ball(rod,0,-.411,0,.162,.162,.045,"Gold")
	body.hide()
	clocks.append({"body":body,"hands":hands,"rod":rod,"phase":n*.1,"stamp":-1.})


func wind(w,pos):
	var demo = w.row.conductor.demo
	var time = (
		demo.public_minute() if demo.has_method("public_minute") else demo.preview_clock.minute_of_day()
	)
	var public_time = demo.neighbourhood_seconds() if demo.has_method("neighbourhood_seconds") else -1.
	var beat = public_time if public_time >= 0. else w.row.age
	for clock in clocks:
		var body=clock.body
		var close=pos.distance_squared_to(body.position)<26.*26. and body.basis.z.dot(pos-body.position)>0.
		if body.visible!=close:body.visible=close
		if not close:continue
		if clock.stamp!=time:
			clock.stamp=time
			clock.hands[0].rotation.z=-time*TAU/720.
			clock.hands[1].rotation.z=-time*TAU/60.
		clock.rod.rotation.z=.374*sin(beat*PI+clock.phase)

# Two corner hydrants were directly in front of the new single doors.
# Shift only their local V3 instances. The original batches and shape
# indices stay in order for the walk graph and the building survey.
const CURBS=[
	[Vector3(-173.936,-2.065,106.65),Vector3(-172.96,-2.05,106.65)],
	[Vector3(86.2,.15,-77.35),Vector3(85.,.15,-77.35)]
]
var fittings=[]


func clear_entries(city):
	var body=city.get_node_or_null("MidgroundCollision")
	if not body:return
	for pair in CURBS:
		var stem=pair[0]+Vector3.UP*.4
		var shape
		for part in body.get_children():
			if part is CollisionShape3D and part.position.is_equal_approx(stem):
				shape=part
				break
		if not shape:continue
		var parts=[]
		for draw in city.get_children():
			if not draw is MultiMeshInstance3D or not str(draw.name).contains("furn_hydrant"):continue
			var stock=draw.multimesh
			for i in stock.instance_count:
				var pose=stock.get_instance_transform(i)
				if pose.origin.is_equal_approx(pair[0]):
					parts.append([stock,i,pose])
					break
		if parts.is_empty():continue
		for item in parts:
			var pose=item[2]
			pose.origin=pair[1]
			item[0].set_instance_transform(item[1],pose)
		shape.position=pair[1]+Vector3.UP*.4
		fittings.append([pair,parts,shape])

# Dress residential sashes when their street tile settles. A scalloped
# shade, an iron flower guard or a row of crockery belongs to one pane.
# Reject the high galleries, corner gaps and the ground-floor trades.
func shutters(w, entry):
	var frame=entry[0]
	var code=entry[1]
	var face=frame.basis.z
	var hit=w.trace(frame.origin+face*.91,frame.origin-face*.49)
	if not hit or hit.normal.dot(face)<.96 or hit.collider.name!="MidgroundCollision":return
	frame.origin=hit.position
	for x in [-.51,.51]:
		var at=frame*Vector3(x,-.7,0.)
		var support=w.trace(at+face*.81,at-face*.12)
		if not support or support.position.distance_to(at)>.05:return
	var colour=[6,2,0][posmod(code,3)]
	if code%3==0:
		var shade=frame*Transform3D(Basis(Vector3.RIGHT,.47),Vector3(0,.834,.028))
		for j in range(-4,5):
			var tone=colour if j%2 else 5
			w.mark(shade,.154*j,0,.411,.154,.046,.823,tone)
			w.mark(shade,.154*j,-.073,.808,.151,.129,.04,tone)
		for s in [-1,1]:
			w.mark(frame,s*.619,.54,.084,.059,.62,.11,0)
			w.mark(frame,s*.615,.33,.388,.044,.046,.74,1)
		shades+=1
		return
	for x in [-.397,.397]:
		w.mark(frame,x,-1.011,.121,.055,.355,.212,0)
		var brace=frame*Transform3D(Basis(Vector3.RIGHT,-.66),Vector3(x,-1.027,.267))
		w.mark(brace,0,0,0,.049,.047,.466,1)
	w.mark(frame,0,-.868,.231,1.129,.062,.477,0)
	if code%3==1:
		w.mark(frame,0,-.739,.246,1.051,.217,.365,colour)
		w.mark(frame,0,-.631,.246,1.122,.044,.404,1)
		w.mark(frame,0,-.609,.246,1.005,.037,.306,2)
		var planter=frame.translated_local(Vector3(0,-.847,.242))
		w.blocks.flowers.scatter(w.blocks,planter.scaled_local(Vector3(.714,.624,.62)),code)
		boxes+=1
	else:
		# Three different stoneware crocks behind a wrought-iron rail.
		for j in [-1,0,1]:
			var h=.221+.072*posmod(j+code,3)
			var x=j*.293
			w.mark(frame,x,-.834+h*.5,.221,.196,h,.188,5 if j==0 else colour)
			w.mark(frame,x,-.827+h,.221,.221,.047,.214,1)
			w.mark(frame,x,-.798+h,.221,.164,.023,.178,2)
		for k in 7:w.mark(frame,(k-3)*.172,-.598,.435,.018,.508,.027,0)
		w.mark(frame,0,-.342,.435,1.112,.043,.058,1)
		for s in [-1,1]:w.mark(frame,s*.517,-.342,.214,.041,.039,.44,0)
		rails+=1
