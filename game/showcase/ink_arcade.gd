extends "res://showcase/ink_stage.gd"

var revue := false
var counter
var anchors := []
func build():
	var room=get_parent()
	counter=room.counter
	instrument(Vector3(16.76,.04,53.84),-PI*.5,.97,"Nickel Revue")
	var bank=act("Banker",Vector3(11.32,0,44.76),1.,PI*.5)
	box(bank,0,.68,0,.71,1.36,.54)
	box(bank,0,1.19,0,.75,.69,.59,"Gold")
	box(bank,0,1.18,.3,.65,.59,.037,"Nickel")
	title(bank,"CHANGE",Vector3(0,.725,.28),.53)
	face(bank,0,1.328,.318,3.)
	var whiskers=cast(bank,"Whiskers",Vector3(0,1.115,.358),.65)
	var hat=cast(bank,"Hat",Vector3.UP*1.53,.8)
	box(bank,0,.91,.329,.385,.075,.045,"Pearl")
	box(bank,0,.912,.354,.357,.042,.012)
	var coin=cast(bank,"DiscGold",Vector3.ZERO,.145)
	for j in 4:
		var penny=cast(bank,"DiscPearl",Vector3.ZERO,.061)
		cues.append(func():
			var t=fposmod(b-1.-j*.12,8.)
			penny.visible=t<1.22
			penny.position=Vector3((j-1.5)*t*.081,.912-.427*t+.164*sin(t*PI),.35+.11*sin(t*PI))
			penny.rotation.x=t*7.)
	box(bank,0,.416,.361,.52,.08,.22,"Nickel")
	cues.append(func():
		var t=fposmod(b,8.)
		hat.position.y=1.53+.163*snap
		coin.visible=t<=1.
		coin.position=Vector3(0,.915+.19*sin(PI*t),.69-.36*t)
		whiskers.rotation.z=.18*sin(PI*b)+.16*pulse)
	var guards=StaticBody3D.new()
	add_child(guards)
	for at in [bank.position,lead.position]:
		room.post._wall(guards,at+Vector3.UP,Vector3(.73,2.,1.48 if at.x>14. else .79))
	for i in room.FAMILIES.size()+room.bill.machines.size():
		var name_tag=room.FAMILIES[i] if i<7 else "Guest_"+room.bill.machines[i-7].id
		var machine=room.get_node(name_tag)
		var cap=act(name_tag,machine.position+Vector3.UP*(room.HEIGHTS[i] if i<7 else 1.72),1.,machine.rotation.y)
		anchors.append(cap)
		var sleeves=cast(cap,"Sleeves",Vector3.ZERO)
		for side in [-1,1]:
			var hand=arm(sleeves,Vector3(.375*side,-.31,0),side,.54)
			cues.append(func():
				var distance=eye.distance_to(cap.position)
				var greeting=1.-smoothstep(3.35,5.1,distance)
				if revue:greeting=maxf(greeting,smoothstep(.33,.83,sin(b*PI*.5+i)))
				var open=greeting*smoothstep(.94,1.62,distance) if not busy else 0.
				var reach=lerpf(hand.scale.x/.54,open,1.-exp(-dt*14.))
				hand.visible=reach>.055
				hand.scale=Vector3.ONE*.54*maxf(.01,reach)
				var steal=1. if room.target>=0 and room.target!=i else 0.
				var invite=Vector3(side*(.672+.088*lift),-.174+.128*sin(b*PI+i)+.16*steal,.23+.15*steal)
				hand.position=Vector3(side*.375,-.31,0).lerp(invite,reach)
				hand.rotation.z=side*(.65+.63*lift))
	_midway()
	cues.append(func():revue=not busy and fposmod(age,160.)<10.)


func _midway():
	var bank=get_node("Banker")
	for i in 9:
		var ticket=cast(bank,"Ticket",Vector3(0,.35,.46))
		box(ticket,0,0,0,.126,.086,.014,"Pearl")
		box(ticket,0,0,.011,.075,.041,.008)
		cast(ticket,"Mitt",Vector3(.014,-.059,0),.132)
		cues.append(func():
			var step=fposmod(b*.41+i*.123,1.18)
			ticket.visible=revue or not busy and fposmod(b,8.)<3.
			ticket.position=Vector3(step*.59,.084+.317*exp(-4.*step)+.086*absf(sin(step*12.+age*5.)),.46+.42*step)
			ticket.rotation.z=.41*sin(b*PI+i))
	var runner=act("Runaway",Vector3(11.85,2.41,51.66),1.,PI*.5)
	for j in 7:
		var link=ball(runner,0,0,0,.143,.14,.123,"Black" if j%2 else "Pearl")
		if j==0:face(link,0,.35,.44,7.)
		cues.append(func():
			var u=clampf((fposmod(age,160.)-1.-j*.091)/6.,0.,1.)
			link.position=Vector3(-3.94*u,.56*sin(u*PI)+.12*sin(u*24.),0))
	var watch=anchors[0]
	var scoreboard=cast(watch,"Record",Vector3(0,.19,0))
	box(scoreboard,0,0,0,.76,.32,.22)
	face(scoreboard,0,.172,.09,2.13)
	var digits=title(scoreboard,"000000",Vector3(0,0,.126),.64)
	for i in 6:
		var wheel=cast(scoreboard,"Wheel",Vector3(.096*(i-2.5),-.109,.125),.079)
		cues.append(func():wheel.rotation.z=(floor(age*9.)*float(counter.score>=counter.best and counter.running)+counter.score)*.52)
	var wyrm=cast(watch,"Spectator",Vector3(0,-.056,.29))
	face(wyrm,0,0,0,1.67)
	for s in [-1,1]:
		var cover=cast(wyrm,"Mitt",Vector3(.095*s,0,.061),.21,PI if s>0 else 0.)
		cues.append(func():cover.visible=counter.board.over!="" and not revue)
	var usher=cast(anchors[3],"Hat",Vector3(0,.119,.04),.55)
	face(usher,0,-.11,.178,2.92)
	var hush=arm(usher,Vector3(-.28,-.34,.19),1,.45)
	var moth=cast(anchors[4],"Admirer",Vector3(0,.134,.122))
	cast(moth,"DiscNickel",Vector3(.26,0,0),.27,-.73)
	face(moth,0,0,0,1.74)
	for s in [-1,1]:
		var wing=ball(moth,.102*s,0,-.054,.149,.28,.062)
		cues.append(func():wing.rotation.y=s*(.65+.56*sin(age*9.)))
	var camera=cast(anchors[2],"Camera",Vector3(0,.177,.04))
	box(camera,0,0,0,.538,.33,.268)
	var folds=cast(camera,"Bellows",Vector3(0,0,.139),Vector3(.28,.234,.25))
	folds.rotation.x=PI*.5
	cast(folds,"DiscBlack",Vector3.UP,1.).rotation.x=PI*.5
	var cloth=arm(camera,Vector3(-.21,0,0),1,.27)
	var bones=cast(camera,"Negative",Vector3(0,.446,0))
	ball(bones,0,.137,0,.174,.151,.112)
	for s in [-1,1]:
		ball(bones,.037*s,.144,.056,.047,.056,.023,"Black")
		bar(bones,Vector3(-.122,.033*s,0),Vector3(.122,-.11*s,0),.031,"Pearl")
	var bear=act("Prize",Vector3(16.63,1.85,43.32),.83,-PI*.5)
	box(bear,0,0,0,.79,.068,.53)
	ball(bear,0,.25,0,.415,.508,.389,"Nickel")
	ball(bear,0,.598,0,.492,.424,.412,"Nickel")
	for s in [-1,1]:ball(bear,.204*s,.754,0,.149,.149,.074)
	face(bear,0,.637,.197,2.1)
	ball(bear,0,.521,.22,.095,.064,.06,"Black")
	var purse=arm(bear,Vector3(-.153,.293,0),1,.42)
	box(purse,.11,.164,0,.31,.473,.03,"Pearl")
	var trap=act("Trapeze",Vector3(14,5.45,47.65))
	for s in [-1,1]:bar(trap,Vector3(s*.43,0,0),Vector3(s*.43,-1.31,0),.021)
	box(trap,0,-1.31,0,.98,.043,.044,"Pearl")
	var acrobat=cast(trap,"Tumbler",Vector3(0,-1.31,0))
	ball(acrobat,0,.29,0,.244,.487,.22,"Black")
	face(acrobat,0,.426,.096,2.27)
	for s in [-1,1]:
		bar(acrobat,Vector3(0,.235,0),Vector3(s*.32,0,0),.04,"Pearl")
		cast(acrobat,"Mitt",Vector3(.32*s,0,0),.28)
	var light=SpotLight3D.new()
	trap.add_child(light)
	light.rotation.x=-PI*.5
	light.spot_range=7.
	light.spot_angle=19.
	light.light_color=Color("fff3de")
	var fuse=act("Grille",Vector3(11.14,1.76,49.43),.69,PI*.5)
	face(fuse,0,.25,.069,2.65)
	var sweat=ball(fuse,.306,.28,.121,.064,.103,.052)
	var hanger=act("Hanger",fuse.position,1.,fuse.rotation.y)
	box(hanger,0,.21,-.06,.07,.64,.052)
	cast(hanger,"DiscGold",Vector3(0,0,.076),.105)
	box(hanger,0,-.226,0,.76,.043,.168,"Gold")
	for j in get_parent().bill.machines.size():
		if get_parent().bill.machines[j].game!="pinball":continue
		var game=counter.machines[3+j]
		var mourner=cast(anchors[7+j],"Undertaker",Vector3(0,.66,0))
		var hat=cast(mourner,"Hat",Vector3.UP*.116,.69)
		face(mourner,0,0,.11,2.19)
		var broom=arm(mourner,Vector3.ZERO,1,.31)
		bar(broom,Vector3(.15,-.85,0),Vector3(.15,.47,0),.065,"Pearl")
		cast(broom,"Grille",Vector3(.15,-.85,0),.51)
		var state=[game.balls,-10.]
		var roll=cast(mourner,"Receipt",Vector3(-.39,-.22,.13))
		box(roll,0,-.29,0,.15,.58,.014,"Pearl")
		for i in 5:box(roll,0,-.093*i-.065,.01,.102,.021,.012)
		bar(roll,Vector3(-.077,-.58,.026),Vector3(.077,-.58,.026),.064,"Pearl")
		var drum=cast(mourner,"DiscPearl",Vector3(0,-.166,.052),.31)
		cast(drum,"Wheel",Vector3(0,0,.085),.88)
		cues.append(func():
			if state[0]>game.balls:state[1]=age
			state[0]=game.balls
			var grief=1.-smoothstep(.73,2.42,age-state[1])
			var time=age-state[1]
			roll.scale.y=.01+smoothstep(0.,.38,time)*(1.-smoothstep(.89,2.26,time))*(1.+.084*sin(11.*time))
			roll.visible=roll.scale.y>.025
			roll.rotation.x=-.21+.21*sin(6.*time)
			hat.rotation.x=grief*.75
			hat.position.y=.116+.13*grief
			drum.visible=revue
			drum.scale=Vector3.ONE*(.27+.058*pulse)
			broom.rotation.z=grief*sin(age*7.)+.5*snap*float(revue))
	cues.append(func():
		digits.text="%06d"%maxi(counter.score,counter.best)
		scoreboard.rotation.z=.054*sin(age*23.) if counter.score>.8*counter.best and counter.running else 0.
		wyrm.position.x=.14*counter.board.heading.x if counter.running else .18*lift
		var close=1.-smoothstep(.82,2.,eye.distance_to(watch.position))
		wyrm.position.y=-.056+.05*counter.board.heading.y-.157*close
		wyrm.position.z=.29+.067*close
		hush.position=Vector3(-.136,-.39+.073*lift,.32)
		hush.rotation.z=1.31
		moth.rotation.y=.54+.29*lift
		folds.scale.y=.158+.17*float(counter.printing)+.059*pulse
		cloth.position=Vector3(.102*lift,0,.17+folds.scale.y)
		bones.visible=counter.printing
		var peeking=watching.dot(eye.direction_to(bear.position))<.78
		purse.position=Vector3(-.123,.306+.125*lift*float(peeking),.286)
		bear.rotation.z=-.17*float(peeking)
		trap.rotation.x=.48*sin(b*.74)
		acrobat.rotation.x=b*PI*.5
		runner.visible=revue
		light.visible=revue
		var t=fposmod(age,160.)
		var dip=-.14*smoothstep(7.48,7.91,t)+1.08*smoothstep(7.91,8.48,t)-1.06*smoothstep(8.85,9.54,t)+.12*smoothstep(9.54,9.98,t)
		fuse.rotation.z=lerpf(fuse.rotation.z,.046*lift+(dip if revue else 0.),1.-exp(-dt*16.))
		var drip=fposmod(age*1.14,1.)
		sweat.position.y=.22-.50*drip*drip
		sweat.scale=Vector3(.079,.118,.067)*(.03+smoothstep(0.,.25,drip)*(1.-smoothstep(.82,1.,drip))))
