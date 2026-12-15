extends Node
## One audible master. When the house band takes over, follow its transport.
const Calendar = preload("res://showcase/programme.gd")
const TRACKS = [
	["under_the_canopy","bloom_in_the_quiet","a_threat_in_the_blue"],
	["stripes_of_velvet","amber_rivers"],
	["glass_orchard","the_third_thread"],
	["golden_hour_blinds","the_discipline_of_shadows","kindness_for_the_unseen"]
]
var sides := [0,0,0,0]
var demo
var parts := {}
var sleeve := CylinderMesh.new()
var tread=preload("res://showcase/ink_tread.gd").new()
var neighbours=preload("res://showcase/quarter.gd").new()
var deck
var road
var horizon
var hall
var player := AudioStreamPlayer3D.new()
var track := ""
var score := {}
var stamps := {}
var pitches := []
var keys := PackedFloat32Array()
var hands := [3,9]
var beat := 0.
var kick := 0.
var snare := 0.
var voice := 0.
var lips := Vector2.ZERO
var harmony := Vector2.ZERO
var fall_age := -1.
var last_phase := 0
# The score uses the same mouth alphabet as the people on stage.
const SHAPES = {"A":Vector2(.73,.07),"B":Vector2(1.,.25),"C":Vector2(1.,.58),
	"D":Vector2(.92,1.),"E":Vector2(.69,.67),"F":Vector2(.46,.45),
	"G":Vector2(.85,.22),"H":Vector2(.87,.4),"X":Vector2(.75,0.)}
var weather := ""
var raining := false
var wind := 0.
var speed := 1.
var busy := false
var room := -1
# The audio thread can clear playing a frame before the finished signal.
# Only that signal or an explicit stop may release the current record.
var record_active := false
var lindy_live := false
var return_to := {}

func setup(host):
	demo=host
	for row in TRACKS:
		for id in row:
			record_cache[id]=load("res://assets/audio/music/library/%s.ogg"%id).duplicate()
	if not preload("res://showcase/ink_band.gd").load_castings("res://showcase/ink_city.glb",parts):
		set_process(false)
		return
	sleeve.height=1.
	sleeve.top_radius=.5
	sleeve.bottom_radius=.5
	sleeve.radial_segments=16
	sleeve.rings=31
	sleeve.material=parts.StemBlack[0].surface_get_material(0)
	keys.resize(13)
	deck=install(preload("res://showcase/ink_roof.gd"),demo.world.adapter.root)
	road=install(preload("res://showcase/ink_street.gd"),demo.world.bar_region)
	horizon=install(preload("res://showcase/ink_skyline.gd"),demo.world.adapter.root)
	player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.panning_strength=.48
	player.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	if AudioServer.get_bus_index("Music")>=0: player.bus="Music"
	add_child(neighbours)
	neighbours.setup(self)
	add_child(tread)
	tread.setup(self)
	add_child(player)
	player.volume_db=-65.
	player.finished.connect(func():
		record_active=false
		if room>=0:
			return_to.erase(room)
			sides[room]=(sides[room]+1)%TRACKS[room].size())

func install(script,parent):
	var stage=script.new()
	parent.add_child(stage)
	stage.conductor=self
	stage.build()
	stage.visible=false
	return stage

func arrange(id,session=null):
	if track==id:return
	track=id
	if session!=null:
		var live=session._transport.score
		score={"attacks":live.attacks,"voices":live.voices,"beats":session._feel.beats,"bpm":session._feel.bpm}
	else:score=Calendar.arrangement(id)
	stamps.clear()
	for key in ["kick","snare","piano","voice","beats"]: stamps[key]=PackedFloat64Array()
	pitches.clear()
	for cue in score.attacks:
		if stamps.has(cue.instrument):
			stamps[cue.instrument].append(cue.time)
			if cue.instrument=="piano": pitches.append(int(cue.get("midi",60)))
	for who in ["adela_voss","lily"]:
		stamps[who]=PackedFloat64Array()
		for cue in score.voices.get(who,[]):
			stamps[who].append(cue.start)
			stamps.voice.append(cue.start)
	stamps.voice.sort()
	stamps.beats=PackedFloat64Array(score.beats)
	hands=[3,9]

func hit(key,t,rate):
	var times=stamps[key]
	var i=times.bsearch(t,false)-1
	var decay=exp(-rate*(t-times[i])) if i>=0 else 0.
	var attack=smoothstep(0.,.07,t-times[i+1]+.07) if i+1<times.size() else 0.
	return maxf(decay,attack)

func mouth(who,t):
	var index=stamps[who].bsearch(t,false)-1
	var rest=Vector2(.72,0.)
	if index<0:return rest
	var cue=score.voices[who][index]
	if t>=cue.end:return rest
	var shape=SHAPES.get(cue.value,rest)
	var weight=smoothstep(0.,.036,minf(t-cue.start,cue.end-t))
	return rest.lerp(shape,weight*float(cue.get("strength",1.)))

var record_cache := {}
var horizon_step := 0.
var weather_step := 0.

func sample(t: float):
	lips=mouth("adela_voss",t)
	harmony=mouth("lily",t)
	var times=stamps.beats
	var i=times.bsearch(t,false)-1
	beat=(t-times[0])*score.bpm/60. if times.size()>0 else t*score.bpm/60.
	if i>=0:
		beat=i+(t-times[i])/(times[i+1]-times[i] if i+1<times.size() and times[i+1]>times[i] else 60./maxf(1.,score.bpm))
	kick=maxf(hit("kick",t,11.),.44*exp(-6.*absf(wrapf(beat,-1.,1.))))
	snare=maxf(hit("snare",t,14.),.42*exp(-7.*absf(wrapf(beat+1.,-1.,1.))))
	voice=hit("voice",t,5.)
	keys.fill(0.)
	var selected=[false,false]
	var j=stamps.piano.bsearch(t+.108,false)-1
	while j>=0 and t-stamps.piano[j]<.42:
		var key=posmod(pitches[j]-48,13)
		var elapsed=t-stamps.piano[j]
		var amount=smoothstep(-.066,0.,elapsed)*exp(-9.*maxf(0.,elapsed))
		var side=0 if key<6 else 1
		if not selected[side]:
			hands[side]=key
			selected[side]=true
		keys[key]=maxf(keys[key],amount)
		j-=1

static func wet_weather(labels: String) -> bool:
	var tokens=labels.split(" ",false)
	return "rain" in tokens or "thunderstorm" in tokens

func _process(delta):
	if not is_instance_valid(demo.world) or not is_instance_valid(deck) or not get_viewport().get_camera_3d():return
	var bar=demo.bar_scene
	var street=demo.street_scene
	var gallery=bar.post.encore if is_instance_valid(bar) and is_instance_valid(bar.post) else null
	if is_instance_valid(street):
		if street.phase==2 and last_phase==1:fall_age=0.
		last_phase=street.phase
	if fall_age>=0.:fall_age+=delta
	var playing=is_instance_valid(bar) and bar.ink_band.live
	var outside=not is_instance_valid(bar) and not (is_instance_valid(street) and street.subway.inside)
	if is_instance_valid(gallery) and (not is_instance_valid(hall) or hall.get_parent()!=gallery):
		hall=install(preload("res://showcase/ink_arcade.gd"),gallery)
	deck.visible=outside and not is_instance_valid(street)
	# Street props are still in view when walking through the glass arcade.
	# The threshold hands audio and rain to the interior independently.
	var in_portal = is_instance_valid(gallery) and gallery.to_local(demo.player.global_position).z<38.8
	road.visible=is_instance_valid(street) and (outside or in_portal)
	horizon.visible=outside or playing
	if is_instance_valid(hall):hall.visible=is_instance_valid(gallery)
	busy=is_instance_valid(gallery) and (gallery.counter.mode>=0 or gallery.counter.music.playing)
	weather_step-=delta
	if weather_step<=0. or demo._travel_age>=0. or demo.bill_elapsed>=0.:
		weather_step=.1
		weather=""
		for label in demo.STOP_WEATHER:
			var value=demo.manager.current.get(demo.STOP_WEATHER[label],false)
			if (float(value)>.01 if value is float else bool(value)):weather+=label.to_lower()+" "
		if demo._stop_holds():
			var stop=demo._stops[demo._sky_index]
			weather+=(str(stop.title)+" "+str(stop.get("id",""))).to_lower()
		# A rainbow or a dust storm can be completely dry.
		raining=wet_weather(weather)
	speed=demo._tour_rate if demo._touring else demo._sky_speed
	wind=1. if demo._travel_age>=0 or "tornado" in weather else .72 if "storm" in weather or "wind" in weather else .15
	var next=-1
	if deck.visible and demo.ready_for_input: next=2 if demo._scoping else 0
	elif outside and road.visible and not lindy_live: next=1
	elif is_instance_valid(gallery) and not busy: next=3
	if room!=next and record_active:
		player.volume_db=move_toward(player.volume_db,-62.,delta*155.)
		if player.volume_db<=-61. or next<0:
			return_to[room]=player.get_playback_position()
			player.stop()
			record_active=false
	if not record_active:
		room=next
		if room>=0:
			arrange(TRACKS[room][sides[room]])
			if not record_cache.has(track):
				record_cache[track]=load("res://assets/audio/music/library/%s.ogg"%track).duplicate()
			var record=record_cache[track]
			record.loop=false
			player.stream=record
			player.volume_db=-60.
			player.play(return_to.get(room,0.))
			record_active=true
	if player.playing:
		var stage=[deck,road,horizon,hall][room]
		if is_instance_valid(stage):
			player.global_position=stage.lead.global_position+Vector3.UP
		var talking=(is_instance_valid(demo._tour_voice) and demo._tour_voice.playing) or (is_instance_valid(demo._remarks) and demo._remarks._voice.playing)
		if is_instance_valid(street) and is_instance_valid(street.escort): talking=talking or street.escort._voice.playing
		if room==next:
			# Keep a bed across the block, bringing the physical band forward
			# over its last few metres. The telescope is a remote listening point.
			var distance=player.global_position.distance_to(get_viewport().get_camera_3d().global_position)
			var gain=0. if room==2 else 5.*(1.-smoothstep(1.6,10.,distance))
			player.volume_db=move_toward(player.volume_db,-30. if talking else -16.+gain,delta*56.)
		sample(maxf(0.,player.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()))
	elif playing:
		arrange("live/"+bar.show_id,bar.session)
		sample(maxf(0.,bar.ink_band.last))
	else:
		kick=0.
		snare=0.
		voice=0.
		lips=Vector2(.72,0.)
		harmony=lips
		keys.fill(0.)
	for stage in [deck,road,horizon,hall]:
		if not is_instance_valid(stage) or not stage.visible:continue
		if stage == horizon:
			# The far skyline reads as held cels from the street. Preserve native
			# timing in the telescope, for the fall reaction and all live cuts.
			horizon_step+=delta
			if road.visible and not playing and (fall_age<0. or fall_age>3.) and horizon_step<1./12.:continue
			stage.tick(horizon_step)
			horizon_step=0.
		else:
			stage.tick(delta)
