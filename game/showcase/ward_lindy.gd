extends Node3D
## H84. A tabletop Lindy act, driven by the record's actual performance time.
## Pairs of (seconds, dance count). The drummer pushes ahead after the break.
const CUES = [
	[2.378,0],[5.418,16],[8.413,32],[11.4,48],[14.39,64],[17.34,80],
	[20.31,96],[23.253,112],[26.20,128],[29.17,144],[32.13,160],[35.522,176],
	[35.523,192],[37.108,200],[38.843,208],[39.663,212],[40.473,216],[42.038,224],
	[43.613,230],[45.773,239],[46.108,240],[46.788,244],[47.663,248],[50.173,256],
	[51.828,264],[53.728,272],[55.088,280],[56.128,286],[57.108,288],
	[60.303,304],[63.252,320],[63.253,352],[65.248,362],[66.573,368],
	[67.533,372],[67.783,375],[68.428,380],[68.68,381]
]
var band
var music = AudioStreamPlayer.new()
var pair = []
var clock = 0.
var count = 0.
var done = false
var footlights = []
var sign
var sparks = []


func mount(host,put):
	band=host
	host.add_child(self)
	position=Vector3(-2.67,.84,-3.17)
	put.call(-2.67,.42,-3.17,2.57,.84,1.19,0)
	put.call(-2.67,.803,-3.17,2.64,.071,1.27,2)
	put.call(-2.67,1.96,-3.91,2.72,2.56,.13,0)
	put.call(-2.67,3.11,-3.16,2.68,.23,1.47,1)
	for side in [-1,1]:
		for j in 4:
			put.call(-2.67+side*(1.18+.052*j),1.93,-3.67+.17*j,.061,2.18,.25,1 if j%2 else 0)
		put.call(-2.67+side*1.31,1.91,-2.59,.056,2.18,.056,2)
	for i in 15:
		var x = (i-7)*.15
		var h = .23+.056*posmod(i*i+7*i,11)
		put.call(-2.67+x,.84+.5*h,-3.8,.143,h,.055,1)
		for j in floori(h/.11):
			put.call(-2.67+x,.9+j*.105,-3.761,.041,.054,.023,2 if (j+i)%3 else 3)
	# Cut tin stars and a scalloped fly valance frame the leaps.
	for i in 17:
		var x=(i-8)*.144
		put.call(-2.67+x,2.977+.062*cos(i*PI*.5),-3.74,.149,.193,.16,1)
		put.call(-2.67+x,2.881+.062*cos(i*PI*.5),-3.74,.149,.018,.18,2)
	for j in 17:
		var cx=sin(j*5.4)*1.006
		var y=1.91+.81*sin(j*2.86)
		put.call(-2.67+cx,y,-3.813,.052,.011,.02,2)
		put.call(-2.67+cx,y,-3.812,.012,.083,.02,2)
	for side in [-1,1]:
		for k in [-1,1]:
			var star=pivot(self,Vector3.ZERO)
			band.box(star,0,0,0,.133,.017,.018,"Gold")
			band.box(star,0,0,0,.018,.185,.018,"Pearl")
			sparks.append([star,side,k])
	for i in 6:
		footlights.append(band.ball(self,(i-2.5)*.39,-.115,.62,.072,.072,.052,"Gold"))
	sign=band.title(self,"HIGH HEELS ON POLISHED OAK",Vector3(0,2.27,.76),2.56)
	band.title(self,"L I N D Y    •    H 8 4",Vector3(0,-.41,.62),1.6)
	for side in [-1,1]:
		pair.append(make_partner(side))
	add_child(music)
	music.volume_db=-10.
	if AudioServer.get_bus_index("Music")>=0:music.bus="Music"
	music.finished.connect(finish)
	animate(0.)


func toggle():
	if music.playing:
		music.stop()
		band.conductor.lindy_live=false
		done=false
		clock=0.
		return "The floor is yours."
	if not music.stream:
		music.stream=AudioStreamOggVorbis.load_from_file("res://showcase/high_heels.ogg")
	if not music.stream:return "The record needs a new needle."
	for bell in band.bells:bell.stop()
	band.conductor.lindy_live=true
	done=false
	clock=0.
	music.play()
	return "High Heels on Polished Oak"


func finish():
	done=true
	band.conductor.lindy_live=false


func _exit_tree():
	# Only the mounted tabletop pair owns the street mix. A departing
	# player uses this rig too, even during someone else's live show.
	if not pair.is_empty() and is_instance_valid(band) and is_instance_valid(band.conductor):
		band.conductor.lindy_live=false


func pivot(parent,at):
	var node=Node3D.new()
	parent.add_child(node)
	node.position=at
	return node


func make_partner(side, fitted=false):
	var root=pivot(self,Vector3.ZERO)
	var torso=pivot(root,Vector3(0,-.192,0))
	var sun=side>0
	var head=pivot(torso,Vector3(0,.486,0))
	if not fitted:
		band.ball(head,0,0,0,.43,.43,.31,"Black")
		band.ball(head,0,0,.024,.386,.384,.31)
	if sun:
		if not fitted:
			for j in 13:
				var ray=pivot(head,Vector3.ZERO)
				ray.rotation.z=j*TAU/13.
				band.box(ray,0,.204,0,.09,.09,.056,"Gold").rotation.z=PI*.25
			band.ball(head,0,.104,.127,.359,.043,.075,"Black")
		for j in 9:
			band.ball(torso,(j-4)*.029,.24+.003*(j-4)*(j-4),.102,.03,.03,.03)
		for j in 8:
			band.ball(torso,0,.019*j,0,.456-.037*j,.086,.279-.013*j,"Black")
		band.ball(torso,0,-.021,0,.444,.038,.261,"Gold")
	else:
		if not fitted:
			band.ball(head,-.043,0,.041,.332,.349,.296,"Black")
			band.ball(head,.026,0,.061,.32,.346,.291)
			var hat=pivot(head,Vector3(-.03,.178,0))
			hat.rotation.z=.22
			band.ball(hat,0,0,0,.406,.046,.31,"Black")
			band.box(hat,0,.066,0,.24,.144,.22)
			band.box(hat,0,.041,0,.249,.044,.23,"Gold")
		band.box(torso,0,.173,.012,.13,.238,.19,"Gold")
		for d in [-1,1]:
			band.ball(torso,d*.056,.267,.133,.11,.067,.041,"Black").rotation.z=d*.28
		for i in 3:band.ball(torso,0,.081+i*.051,.116,.024,.024,.021)
	if not fitted:
		band.face(head,0,.005,.208 if not sun else .18,2.22)
		band.ball(head,0,-.079,.185,.113,.062,.032,"Black")
		band.ball(head,0,-.088,.201,.064,.017,.009,"Gold")
		band.ball(head,0,-.044,.209,.041,.028,.043,"Black")
	band.ball(torso,0,.16,0,.25,.36,.192,"Black")
	var hands=[]
	var shoes=[]
	var legs=[]
	for d in [-1,1]:
		hands.append(band.arm(torso,Vector3(.097*d,.25,0),d,.38))
		var foot=pivot(root,Vector3.ZERO)
		shoes.append(foot)
		band.ball(foot,.024*d,0,0,.182,.079,.123,"Black")
		band.ball(foot,.053*d,.018,.011,.104,.048,.106,"Gold" if sun else "Pearl")
		legs.append([band.bar(root,Vector3.ZERO,Vector3.UP,.05),band.bar(root,Vector3.ZERO,Vector3.UP,.05),band.ball(root,0,0,0,.052,.052,.052,"Black")])
	return {"side":side,"root":root,"torso":torso,"head":head,"hands":hands,"shoes":shoes,"legs":legs}


func animate(delta):
	if music.playing:
		clock=maxf(clock,music.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency())
	elif done:
		clock=72.
	count=0.
	for k in range(1,CUES.size()):
		var a=CUES[k-1]
		var b=CUES[k]
		count=lerpf(a[1],b[1],clampf((clock-a[0])/(b[0]-a[0]),0.,1.))
		if clock<b[0]:break
	for i in footlights.size():
		footlights[i].scale.y=.04+.055*(float(clock>.106+.38*i) if clock<2.378 else absf(sin(count*PI*.5+i)))
	sign.modulate=Color("ffe7ae") if music.playing else Color("e5bfb4")
	for dancer in pair:pose(dancer)
	var elapsed=INF
	for cue in [2.378,35.523,40.473,47.663,50.173,57.108,68.428]:
		if cue<=clock:elapsed=clock-cue
	for spark in sparks:
		var star=spark[0]
		star.visible=elapsed<.35
		if not star.visible:continue
		var progress=elapsed/.35
		star.position=Vector3(spark[1]*(.65 if count>=377. else absf(pair[0].root.position.x))+spark[2]*(.215+.122*progress),.098+.19*sin(progress*PI*.71),.252)
		star.scale=Vector3.ONE*maxf(.01,1.-progress)
	# Match the two wrist targets in stage space while partners pull apart.
	var dx=pair[1].root.position.x-pair[0].root.position.x
	if ((count>=64. and count<192.) or (count>=256. and count<352.)) and absf(dx)>.46 and floori(count/16.)%4!=3:
		var hand=(pair[0].root.position+pair[1].root.position)*.5+Vector3(0,.063,.101)
		if floori(count/16.)%4==1:hand.y+=.49*pow(sin(PI*fposmod(count,8.)/8.),2.)
		for dancer in pair:
			var index=0 if dancer.side*dx>0 else 1
			dancer.hands[index].global_position=to_global(hand+Vector3(.029*dancer.side*signf(dx),0,0))


func pose(d, footwork=null):
	var q=count
	var u=fposmod(q,16.)
	var t=fposmod(q,8.)
	var side=d.side
	var x=side*(.59+.128*cos(t*PI*.25))
	var z=side*.042
	var jump=0.
	var crouch=0.
	var spin=0.
	var flip=0.
	var wave=0.
	var split=smoothstep(377.,380.,q)
	var lean=-side*.11*cos(t*PI*.5)
	if q<64.:
		wave=sin(PI*t/8.) if (floori(q/8.)%2==0)==(side>0) else 0.
		if not music.playing:lean=.07*sin(band.age*2.+side)
	elif q>=192. and q<256.:
		var v=fposmod(q,32.)
		var transfer=smoothstep(16.,24.,v)
		var arc=sin(PI*clampf((v-16.)/8.,0.,1.))
		var coiled=smoothstep(9.,15.,v)-smoothstep(24.,29.,v)
		var start=1 if q<224. else -1
		x=side*start*(.712-.38*coiled)*(1.-2.*transfer)
		z=side*arc*.145
		if (side>0)==(q<224.):
			jump=1.01*arc
			flip=TAU*transfer
			x+=.28*sin((v-16.)*PI*.25)*arc
		else:
			crouch=.187*arc
			wave=arc
		crouch+=.118*maxf(0.,1.-absf(v-24.42))
	elif q>=352.:
		spin=side*TAU*minf((q-352.)/8.,2.)
		wave=smoothstep(375.,379.,q)
		jump=.274*sin(PI*clampf((q-375.)/5.,0.,1.))
		x=side*(.69-.085*split)
		lean*=1.-split
	else:
		match floori(q/16.)%4:
			0,2:
				var phase=PI*(smoothstep(2.,7.,u)+smoothstep(10.,15.,u))
				x*=cos(phase)
				z+=side*.275*sin(phase)
				lean=-.26*x
			1:
				spin=side*TAU*smoothstep(1.,7.,t) if (u<8.)==(side>0) else 0.
			3:
				x+=.15*sin(t*PI*.25)
				wave=pow(sin(t*PI*.25),2.)
				lean=.24*sin(t*PI*.25)
	var bob=.036*absf(sin(PI*q))*(1.-split)
	d.root.position=Vector3(x,.647+bob+jump-crouch-.394*split,z)
	d.root.rotation.z=flip
	d.torso.rotation=Vector3(0,spin,lean)
	d.head.rotation.z=-.47*lean
	for i in 2:
		var dir=2*i-1
		d.hands[i].position=Vector3(dir*(.314+.045*sin(q*PI*.5)),.131+.13*dir*sin(q*PI*.5)+.43*wave,.109)
		# A band on one clock shares footwork in rig space. The caller
		# supplies a dancer from this frame, before any floor offsets.
		if footwork != null:
			d.shoes[i].transform=footwork.shoes[i].transform
			for j in 3:
				d.legs[i][j].transform=footwork.legs[i][j].transform
			continue
		var kick=maxf(0.,sin(PI*clampf((t-4.*i)/1.94,0.,1.)))*(1.-split)
		if clock<2.378 and music.playing:kick=.37*maxf(0.,sin((clock-.108)*PI/.38))*i
		var air=clampf(jump*4.,0.,1.)
		var foot=Vector3(dir*(.131+.124*kick+.335*split),.042-d.root.position.y,.067*kick)
		foot.y+=.18*kick+.057*maxf(0.,dir*sin(PI*q))*(1.-split)
		foot=foot.lerp(Vector3(dir*.323,-.28+.069*dir,0),air)
		d.shoes[i].position=foot
		d.shoes[i].rotation.z=dir*(.36*kick+.42*split)
		var hip=Vector3(dir*.061,-.192,0)
		var knee=(hip+foot)*.5+Vector3(dir*.042,.072*kick,.081+.074*kick)*(1.-split)
		band.connect_ends(d.legs[i][0],hip,knee,.052)
		band.connect_ends(d.legs[i][1],knee,foot,.052)
		d.legs[i][2].position=knee
