extends Control
## One glass plate per penny machine. Idle plates draw once. Each credit owns
## fresh logic and can use only the six bundled newspaper illustrations.
signal local_prize(cabinet: Control, machine: String, amount: int)

const Device := preload("res://showcase/input_device.gd")
const Face := preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const Games := [preload("res://scripts/phoneos/cart_maze.gd"),
	preload("res://scripts/phoneos/cart_shards.gd"),preload("res://scripts/phoneos/cart_pairs.gd"),
	preload("res://scripts/minigames/otis.gd"),preload("res://scripts/minigames/dead_letters.gd")]
signal print_solved(print_id: String)

const PRINTS := ["cat_alone","cat_tins","frost","graf","lightning","pack_ice"]
const TITLES := ["The Velvet Labyrinth","The Mutoscope","Sand-Glass Memory","Run the Car","The Postmaster’s Trial"]
const RULES := ["Tilt the maze. Roll the ball to the gold ring.",
	"Tilt the board. Slide each piece into place.",
	"Flip 2 cards. Find 8 matching pairs.","Pick up riders. Take them to their floors.",
	"Find the name. No match? Pick the DEAD box."]
const GOLD := Color("#f1c376")
const CREAM := Color("#fff2cf")
const INK := Color("#171325")
const JADE := Color("#6fe3c3")
const FRAME := Rect2(36,60,648,432)
const LIMIT := 120.
enum { CARD, READY, PLAY, BELL }
var phase := CARD
var earned_tickets := -1
var hotseat = preload("res://showcase/hotseat.gd").new()
var choice := 0
var game
var dial := 0
var left := LIMIT
var notice := ""
var last_print := ""
var best_seconds := INF
var memory_best := INF
var corrections := PackedStringArray()
const DIRECTORY := {"1D":"Mrs Teresa Vale","3B":"Omar Bell · Union","6A":"Sacha Reed · Parent","2B":"Lena Ortiz · Sewing"}
const EMBLEMS := ["SUN","MOON","STAR","EYE","DIAMOND","WAVE","CROSS","RING"]
var bins := []
var drag := false
var mouse_tilt := Vector2.ZERO
var tilt := Vector2.ZERO
var view: SubViewport
var club_face

var box: Node3D
var deck: Node3D
var plate: MeshInstance3D

func target_point(at:Vector2) -> Vector3:
	if deck: return deck.to_global(Vector3((at.x-354.)*.0018,(255.-at.y)*.0018,0))
	return box.to_global(Vector3((at.x-360.)*.001,1.55-at.y*.001,.295))

func pointer(cam:Camera3D, at:Vector2) -> Vector2:
	var normal := deck.global_basis.z if deck else box.global_basis.z
	var hit = Plane(normal,target_point(Vector2(354,255))).intersects_ray(cam.global_position,cam.project_ray_normal(at))
	if hit==null: return Vector2(-100,-100)
	if deck:
		var pos := deck.to_local(hit)
		return Vector2(354.+pos.x/.0018,255.-pos.y/.0018)
	var local := box.to_local(hit)
	return Vector2(360.+1000.*local.x,1550.-1000.*local.y)

var linkage := {}
var stroke := 0.
var correct := false

func _drive(delta: float) -> void:
	if choice<3:
		var pivot := Vector3(0,1.295,.29)
		var axis := Basis.from_euler(Vector3(-tilt.y,tilt.x,0.)*.003)
		plate.transform = Transform3D(axis,pivot-axis*pivot+Vector3.BACK*(tilt.length()*.00165))
	elif choice==3:
		var travel := .051*(float(game.at)-1.) if game else 0.
		for part in linkage.Car: part.position.y = travel
		for part in linkage.Weight: part.position.y = -travel
	else:
		stroke = maxf(0.,stroke-delta)
		var swing := sin(PI*stroke/.44)
		for key in ["Head","Stamp"]:
			var pivot := Vector3(.252,1.435,.32) if key=="Head" else Vector3(.218,1.42,.34)
			var angle := (.24 if correct else -.32) if key=="Head" else .74
			var axis := Basis(Vector3.BACK,angle*swing)
			for part in linkage[key]: part.transform = Transform3D(axis,pivot-axis*pivot)

func mount(parent: Node, glass: MeshInstance3D, index: int) -> void:
	choice = [0,3,4][index]
	box = glass.get_parent()
	plate = glass
	for part in box.get_children():
		if part is MeshInstance3D:
			var key := str(part.name).get_slice("_",1)
			if not linkage.has(key): linkage[key] = []
			linkage[key].append(part)
	if not glass.mesh:
		parent.add_child(self)
		hide()
		set_process(false)
		return
	view = SubViewport.new()
	view.disable_3d = true
	view.size = Vector2i(720,510)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(view)
	view.add_child(self)
	size = Vector2(view.size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var screen := ShaderMaterial.new()
	screen.shader = preload("res://showcase/cabinet_screen.gdshader")
	screen.set_shader_parameter("height",.51)
	screen.set_shader_parameter("picture",view.get_texture())
	glass.material_override = screen
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_process(false)

static func ticket_tier(value: int, first: int, second: int, third: int) -> int:
	return int(value >= first) + int(value >= second) + int(value >= third)


# Only the transition to the local result pays. Drawing that result, changing
# controls or resuming a paused cabinet must never mint another set.
func _finish_tickets(machine: String, amount: int) -> void:
	if phase != BELL or earned_tickets >= 0:
		return
	earned_tickets = amount
	if hotseat.count > 1:
		hotseat.best_hand_tickets = maxi(hotseat.best_hand_tickets, amount)
		earned_tickets = hotseat.best_hand_tickets if hotseat.complete() else 0
	if earned_tickets > 0:
		local_prize.emit(self, machine, earned_tickets)


func _penny_tickets(done: bool) -> int:
	match choice:
		0, 1:
			if done:
				var elapsed: float = (hotseat.TURN if hotseat.count > 1 else LIMIT) - left
				return 3 if elapsed < 45. else 2
		2:
			if done:
				return 3 if game.moves <= 12 else 2
			return int(game.matched >= 4)
		3: return ticket_tier(game.delivered, 1, 3, 6)
		4: return ticket_tier(game.filed, 4, 6, 8)
	return 0


func reset(active: bool) -> void:
	club_face = null
	earned_tickets = -1
	if not active: hotseat.reset()
	phase = READY if active else CARD
	game = null
	drag = false
	tilt = Vector2.ZERO
	mouse_tilt = Vector2.ZERO
	notice = ""
	stroke = 0.
	_drive(0.)
	set_process(false)
	if plate.mesh: view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _print_art(id: String) -> Texture2D:
	if not id in PRINTS: return null
	last_print = id
	return load("res://assets/ui/newspaper/pictures/f_"+id+".webp") as Texture2D

func begin() -> void:
	reset(true)
	hotseat.start()
	left = hotseat.TURN if hotseat.count > 1 else LIMIT
	dial = 0
	game = Games[choice].new()
	corrections.clear()
	if choice < 3:
		var available := PRINTS.duplicate()
		available.erase(last_print)
		if hotseat.picture: available = [hotseat.picture]
		game.start(available,_print_art)
		if choice != 2: game.layout(FRAME)
		hotseat.layout(self)
	elif choice == 3:
		if not game.load_data(): return
		# A timed shift without the campaign's knowledge-granting quirk.
		game.rules.shift_seconds = left
		game.start(hotseat.seed_value,[])
		dial = 1
	else:
		if not game.load_deck(): return
		game.gone.clear() # No campaign knowledge on a public practice tray.
		game.start(hotseat.seed_value)
		bins = game.units()
		bins.append(game.DEAD)
	phase = PLAY
	set_process(true)
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

func _process(delta: float) -> void:
	if phase != PLAY:
		_drive(delta)
		if stroke<=0.: set_process(false)
		return
	left = maxf(0.,left-delta)
	if choice < 2:
		var steer := Input.get_vector("move_left","move_right","move_forward","move_back")
		var arrows := Vector2(int(Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_UP)))
		if arrows != Vector2.ZERO: steer = arrows.normalized()
		if drag: steer = mouse_tilt
		tilt = tilt.move_toward(steer*22.,delta*125.)
		game.tilt_ax = tilt.x
		game.tilt_ay = tilt.y
	if choice != 4: game.tick(delta)
	_drive(delta)
	var done := false
	match choice:
		0,1,2: done = game.state == game.State.WON
		3: done = not game.running
		4: done = game.done()
	if done or left <= 0.:
		phase = BELL
		set_process(stroke>0.)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		if hotseat.count > 1:
			hotseat.finish(self, done)
		_finish_tickets(TITLES[choice], _penny_tickets(done))
		if hotseat.count > 1:
			queue_redraw()
			return
		notice = "Time’s up!"
		if done and choice < 3:
			notice = ["Ball in!", "Picture complete", "8 pairs!"][choice]
		if choice == 1 and done and last_print in PRINTS:
			print_solved.emit(last_print)
		if choice == 2 and done:
			memory_best = minf(memory_best,LIMIT-left)
			notice = "%d moves   ·   %.1fs   ·   Best %.1fs"%[game.moves,LIMIT-left,memory_best]
		if choice == 3: notice = "%d rides   ·   %d missed" % [game.delivered,game.gave_up]
		if choice == 4:
			notice = "%d right   ·   %d wrong   ·   %d sent" % [game.filed,game.missed,game.at]
			if game.filed==game.tray.size(): best_seconds = minf(best_seconds,LIMIT-left)
	queue_redraw()

func handle(event: InputEvent, pos: Vector2) -> void:
	if hotseat.select_hand(self, event, choice < 3): return
	if event is InputEventMouseMotion:
		if drag: mouse_tilt = ((pos-FRAME.get_center())/170.).limit_length()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		drag = false
		return
	if not event.is_pressed() or event.is_echo(): return
	var key: int = event.physical_keycode if event is InputEventKey else 0
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var mouse: int = event.button_index if event is InputEventMouseButton else -1
	var click := mouse == MOUSE_BUTTON_LEFT
	var turn := 0
	if key == KEY_Q or pad == JOY_BUTTON_LEFT_SHOULDER: turn = -1
	if key == KEY_E or pad == JOY_BUTTON_RIGHT_SHOULDER: turn = 1
	var direction := Vector2i.ZERO
	if key in [KEY_W,KEY_UP] or pad == JOY_BUTTON_DPAD_UP or mouse == MOUSE_BUTTON_WHEEL_UP: direction.y = -1
	if key in [KEY_S,KEY_DOWN] or pad == JOY_BUTTON_DPAD_DOWN or mouse == MOUSE_BUTTON_WHEEL_DOWN: direction.y = 1
	if key in [KEY_A,KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT: direction.x = -1
	if key in [KEY_D,KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT: direction.x = 1
	var accept := key in [KEY_ENTER,KEY_SPACE] or pad == JOY_BUTTON_A
	if click and not Rect2(0,0,720,510).has_point(pos): return
	if choice < 3 and turn and phase != PLAY:
		if hotseat.passing(): return
		hotseat.reset(hotseat.count)
		choice = posmod(choice+turn,3)
		reset(true)
		return
	if phase != PLAY:
		if choice < 3 and phase == READY and click and pos.y>=251 and pos.y<=315:
			choice = clampi(int((pos.x-30.)/220.),0,2)
			reset(true)
		elif accept or click: begin()
		return
	if choice < 2:
		if click:
			drag = true
			mouse_tilt = ((pos-FRAME.get_center())/170.).limit_length()
		if direction != Vector2i.ZERO:
			game.key("left" if direction.x<0 else "right" if direction.x>0 else "up" if direction.y<0 else "down")
		if accept:
			game.recentre()
			tilt = Vector2.ZERO
	elif choice == 2:
		if click and FRAME.has_point(pos):
			var cell := (pos-FRAME.position)*4./FRAME.size
			game.cursor = int(cell.y)*4+int(cell.x)
			accept = true
		if direction != Vector2i.ZERO: game.key("left" if direction.x<0 else "right" if direction.x>0 else "up" if direction.y<0 else "down")
		if accept: game.key("ok")
	elif choice == 3:
		dial = clampi(dial-direction.y,0,game.top())
		if click:
			if not Rect2(44,73,292,408).has_point(pos): return
			dial = clampi(7-int((pos.y-73.)/51.),0,game.top())
		if accept or click: game.call_to(dial)
	else:
		dial = posmod(dial+direction.x+direction.y*5,bins.size())
		if click and Rect2(20,165,680,270).has_point(pos):
			dial = int((pos.y-165)/54)*5+int((pos.x-20)/136)
			accept = true
		if accept and not game.done():
			var label := str(game.face_of(game.current())[0])
			var result: Dictionary = game.file_into(bins[dial])
			if not result.right: corrections.append(label+"  →  "+str(result.belonged).to_upper())
			stroke = .44
			correct = result.right
			notice = "Right!" if result.right else "Right box   "+str(result.belonged).to_upper()
			if game.done(): _process(0.)

func hint() -> String:
	var back := Device.pick("Esc   Leave","B   Leave")
	var play := Device.pick("Enter / click","A")
	var text := play+"   Play"
	if phase == PLAY:
		match choice:
			0,1: text = Device.pick(
				"Arrows, WASD or drag   Tilt   ·   Enter   Level",
				"Stick or D-pad   Tilt   ·   A   Level")
			2: text = Device.pick("Arrows", "D-pad") + "   Pick a card   ·   " + play + "   Flip"
			3: text = Device.pick("↑ ↓ / wheel", "D-pad") + "   Pick a floor   ·   " + play + "   Go"
			4: text = Device.pick("Arrows", "D-pad") + "   Pick a box   ·   " + play + "   Send"
	if choice < 3 and phase != PLAY:
		text += Device.pick("   ·   Q / E   Pick game","   ·   LB / RB   Pick game")
	return hotseat.guide(self, text+"   ·   "+back, Device.is_pad(), choice < 3)

func _line(words: String, y: float, height:=24, color:=CREAM, x:=0., width:=720., ornate:=false) -> void:
	var font: Font = Face if ornate else ThemeDB.fallback_font
	var points := height
	while points>10 and font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>width-4:
		points -= 1
	draw_string(font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_CENTER,width,points,color)

func _draw() -> void:
	if club_face:
		club_face.paint(self)
		return
	draw_rect(Rect2(0,0,720,510),INK)
	for i in [7,14]: draw_rect(Rect2(i,i,720-2*i,510-2*i),GOLD,false,2.)
	if phase == BELL and hotseat.count > 1:
		hotseat.draw(self)
		return
	if phase == CARD or phase == READY:
		if choice==3:
			_line("RUN THE CAR",143,34,GOLD,30,215,true)
			_line("VANTRY   •   LIFT",207,22,JADE,30,215)
			_line("1   Pick up riders",162,26,CREAM,370,315)
			_line("2   Take them to",209,24,CREAM,370,315)
			_line("their floors",247,24,CREAM,370,315)
			_line("TWO MINUTES" if hotseat.count == 1 else "PENNY CUP",296,28,GOLD,370,315,true)
			if hotseat.count > 1: _line(hotseat.rule(choice),336,21,CREAM,362,325)
			_line(("%d PLAYERS  ·  60s EACH" % hotseat.count) if hotseat.count > 1 else ("PLAY" if phase==READY else "TRY IT"),368,29,JADE,370,315)
			return
		var caption: String = ["THE GILDED MOTH","RUN THE CAR","POSTMASTER’S TRIAL"][maxi(0,choice-2)]
		_line("✦     V A N T R Y     ✦",83,26,JADE)
		_line(caption,174,36,GOLD,0,550 if choice==4 else 720,true)
		_line(TITLES[choice] if choice<3 else "Sort 8 letters",219,29)
		if choice < 3:
			for i in 3:
				draw_rect(Rect2(32+i*220,251,216,64),GOLD if i==choice else Color("#503044"))
				_line(["MAZE","PICTURE","MEMORY"][i],292,23,INK if i==choice else CREAM,32+i*220,216)
		else:
			for i in 7:
				var x := 144.+i*72.
				draw_rect(Rect2(x-26,253,52,62),GOLD if i==3 else JADE,false,3.)
				draw_polyline(PackedVector2Array([Vector2(x-25,268),Vector2(x,289),Vector2(x+25,268)]),GOLD,3.)
		_line(RULES[choice],368,23)
		var footer := "STEP UP TO PLAY" if phase==CARD else "PLAY   •   TWO MINUTES"
		if choice==4 and is_finite(best_seconds): footer = "PERFECT TRAY   ·   BEST %.1f s"%best_seconds
		if choice==2 and is_finite(memory_best): footer = "EIGHT PAIRS   ·   BEST %.1f s"%memory_best
		if hotseat.count > 1:
			_line(hotseat.rule(choice),411,20,GOLD)
			footer = "PENNY CUP   ·   %d PLAYERS   ·   60s EACH" % hotseat.count
		_line(footer,450,28,JADE,0,720,true)
		return
	if phase==BELL and choice==4:
		var perfect: bool = game.filed==game.tray.size()
		_line("PERFECT DELIVERY" if perfect else ("TRAY COMPLETE" if game.done() else "TIME UP"),196,37,GOLD,30,650,true)
		_line(notice,265,26,CREAM,30,660)
		if perfect:
			_line("Time %.1f s    ·    Best this visit %.1f s" % [LIMIT-left,best_seconds],328,24,JADE)
		elif corrections.is_empty():
			_line("Send all 8 before the bell.",328,23,JADE)
		else:
			_line("THE RIGHT BOXES",309,21,JADE)
			for i in corrections.size():
				_line(corrections[i],348+34*(i/2),21,CREAM,30+(i%2)*330,316)
		return
	if phase==BELL and choice<3:
		_line(TITLES[choice]+"    ·    "+notice,44,24,GOLD,22,676,true)
		# The clock stops on victory, so the maze cannot finish fading on its own.
		if game.state==game.State.WON:
			var art: Texture2D = game.reveal_tex if choice==2 else game.art_tex
			if art:
				var ratio := minf(FRAME.size.x/art.get_width(),FRAME.size.y/art.get_height())
				var size_px := art.get_size()*ratio
				draw_texture_rect(art,Rect2(FRAME.get_center()-size_px*.5,size_px),false)
				return
		game.draw(self,FRAME,ThemeDB.fallback_font)
		return
	_line(TITLES[choice],45,22,GOLD,24,217 if choice==3 else 322 if choice==4 else 507,true)
	_line("%d:%02d" % [int(ceil(left))/60,int(ceil(left))%60],46,25,JADE,354 if choice==4 else 555,130)
	if choice<3:
		game.draw(self,FRAME,ThemeDB.fallback_font)
		if choice==2:
			for i in 16:
				if game.facing[i] and not game.revealed[i]:
					_emblem(Vector2(117+162*(i%4),114+108*(i/4)),game.deck[i])
	elif choice==3: _lift()
	else: _mail()
	if phase==BELL:
		draw_rect(Rect2(373 if choice==3 else 20,193,322 if choice==3 else 680,123),INK)
		_line("THE BELL",243,32,GOLD,373 if choice==3 else 0,322 if choice==3 else 720,true)
		_line(notice,287,19,CREAM,373 if choice==3 else 0,322 if choice==3 else 720)

# The metal shutters uncover a high-contrast pictogram on the glass.
func _emblem(c: Vector2, id: int) -> void:
	draw_rect(Rect2(c-Vector2(73,47),Vector2(146,94)),INK)
	var tone := JADE if id%2 else GOLD
	var a := c-Vector2(0,9)
	match id:
		0,1,7:
			draw_circle(a,24,tone)
			if id==1: draw_circle(a+Vector2(11,-7),20,INK)
			if id==7: draw_circle(a,14,INK)
			if id==0:
				for n in 8:
					var ray := Vector2.from_angle(n*PI/4.)
					draw_line(a+ray*26.,a+ray*32.,tone,4.)
		2,4:
			var polygon := PackedVector2Array()
			for n in (10 if id==2 else 4):
				polygon.append(a+Vector2.UP.rotated(n*TAU/(10. if id==2 else 4.))*(14. if id==2 and n%2 else 32.))
			draw_colored_polygon(polygon,tone)
		3:
			draw_colored_polygon(PackedVector2Array([a+Vector2(-40,0),a+Vector2(0,-22),a+Vector2(40,0),a+Vector2(0,22)]),tone)
			draw_circle(a,13,INK)
			draw_circle(a,6,CREAM)
		5:
			for j in 3:
				var wave := PackedVector2Array()
				for x in range(-36,37): wave.append(a+Vector2(x,(j-1)*15+sin(x*.13)*6))
				draw_polyline(wave,tone,5.)
		6:
			draw_line(a-Vector2(25,0),a+Vector2(25,0),tone,15.)
			draw_line(a-Vector2(0,25),a+Vector2(0,25),tone,15.)
	_line(EMBLEMS[id],c.y+39,16,CREAM,c.x-70,140)

func _lift() -> void:
	for i in 8:
		var y := 73.+(7-i)*51.
		draw_rect(Rect2(44,y,291,47),GOLD if i==dial else Color("#3a2535"))
		_line(game.label_of(i),y+33,25,INK if i==dial else CREAM,50,80)
	draw_rect(Rect2(255,67,106,417),Color("#32202e"))
	_line("Waiting   %d" % game.waiting.size(),119,24,Color("#ef805d"),358,320)
	_line("Go to these floors",200,23,GOLD,358,320)
	var stops := PackedStringArray()
	for rider in game.aboard: stops.append(game.label_of(int(rider.to)))
	_line("   ".join(stops) if stops.size() else "—",255,32,JADE,358,320)
	_line("Rides   %d" % game.delivered,308,24,CREAM,358,320)
	_line("Going to   "+game.label_of(game.target),358,24,GOLD,358,320)

func _mail() -> void:
	if not game.done():
		draw_rect(Rect2(30,56,449,92),Color("#ae8151"))
		draw_rect(Rect2(25,52,449,91),CREAM)
		draw_rect(Rect2(30,57,439,81),Color("#ab4f42"),false,2.)
		var face: Array = game.face_of(game.current())
		var clues := face.slice(2)
		var address := str(face[0])
		if not address.ends_with(" "+str(face[1])): address += "     "+str(face[1])
		_line(address,76,20,INK,34,424)
		for row in clues.size():
			_line(str(clues[row]),115+(row-(clues.size()-1)*.5)*17,15,INK,34,424)
	for i in bins.size():
		var x := 20.+(i%5)*136
		var y := 165.+(i/5)*54
		var unit: String = bins[i]
		draw_rect(Rect2(x+2,y,132,51),JADE if i==dial else Color("#403044"))
		var ink := INK if i==dial else CREAM
		_line(unit.to_upper(),y+21,19,ink,x,136)
		var names: Array = game.names_at(unit)
		var nameplate: String = DIRECTORY.get(unit," / ".join(names) if names.size() else "No name")
		_line(nameplate,y+43,19,ink,x,136)
	if phase==BELL: return
	var response := notice+"    ·    " if notice!="" else ""
	var tally := "%d / %d sent    ·    %d right" % [game.at,game.tray.size(),game.filed]
	_line(response + tally,473,22,JADE if correct else GOLD,24,672)
