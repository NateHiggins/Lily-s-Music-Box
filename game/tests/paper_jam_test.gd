extends Node
const Bill := preload("res://showcase/programme.gd")
var table := preload("res://showcase/paper_jam.gd").new()
var failures := 0
var checks := []
var folder := OS.get_environment("ORISON_SHOWCASE_QA")

func check(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	if not ok:
		failures += 1
		push_error(label)

func key(k: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.pressed = down
	table.handle(event,Vector2.ZERO)

func _ready() -> void:
	var bill: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Bill.BASE))
	check(Bill.valid(bill),"house bill")
	var box := Node3D.new()
	add_child(box)
	var glass := MeshInstance3D.new()
	box.add_child(glass)
	if folder.is_empty(): folder = "user://"
	table.record_path = folder.path_join("pj-%d.cfg"%Time.get_ticks_usec())
	table.silent = true
	table.install(self,glass,bill.machines[1])
	for sound in table.tracks.values(): check(sound.stream!=null,"loaded "+sound.name)
	check(table.waltz.stream!=null,"waltz")
	check(table.cast!=null and table.click.stream!=null,"media")
	table.reset(true)
	key(KEY_SPACE,true)
	for tick in 75: table._step()
	key(KEY_SPACE,false)
	check(not table.waiting and table.speed.y<-900,"plunger")
	var entered := false
	for tick in 480:
		table._step()
		if table.ball.x<465: entered = true
	check(entered,"ball left shooter lane")
	for power in 101:
		table.reset(true)
		key(KEY_SPACE,true)
		table.charge = power*.01
		key(KEY_SPACE,false)
		check(table.skill==(power>=55 and power<=72),"spring band %d"%power)
		for tick in 7200:
			table._step()
			if table.waiting: break
		if table.balls!=2 or not table.waiting:
			print("DRAIN ",power," count ",table.balls," PTO ",table.rescued," at ",table.ball," stamp ",table.stamp)
		check(table.waiting and table.stamp=="POSITION ELIMINATED" and table.balls==2+int(table.rescued),"unattended ball drains %d"%power)
	table.reset(true)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	table.ball = Vector2(287,399)
	table.speed = Vector2.DOWN*100
	key(KEY_A,true)
	for tick in 12: table._step()
	check(table.speed.y < -300,"left flip")
	key(KEY_A,false)
	for p in table.PINS:
		table.ball = p+Vector2.DOWN*33
		table.speed = Vector2.UP*200
		table._step()
	check(table.points==1600 and table.overtime>0,"three stamps pay once")
	for i in 3: table._stamp(i)
	check(table.points==7000 and table.balls==4 and table.rescued,"overtime jackpot")
	table.reset(false)
	var saved := table.best
	table.best = 0
	table.read_record()
	check(table.best==saved and saved>=7000,"record reload")
	table.reset(true)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	table.gate_open = false
	table.ball = Vector2(485,506)
	table.speed = Vector2.DOWN*450
	for tick in 12:
		table._step()
		if table.waiting: break
	check(table.waiting and table.balls==2,"drain under shooter lane costs a ball")
	table.reset(true)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	for i in 3:
		table.ball = Vector2(337,409)
		table.speed = Vector2.DOWN*190
		for tick in 120:
			table._step()
			if table.waiting: break
		check(table.balls==2-i,"drain")
		if i<2:
			key(KEY_SPACE,true)
			key(KEY_SPACE,false)
	check(table.phase==table.BELL,"end of credit")
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	check(table.points==0 and table.balls==3 and not table.waiting,"replay")
	table.reset(false)
	check(not table.is_processing(),"idle")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img := table.view.get_texture().get_image()
		check(img.save_png(folder.path_join("glass.png"))==OK,"capture")
	var f := FileAccess.open(folder.path_join("runtime_contract.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"kind":"runtime_contract","schema_version":2,"selector":"v2","suite":"PaperJam","production_runtime":true,"checks":checks,"status":"PASS" if failures==0 else "FAIL","sha256":FileAccess.get_sha256("res://showcase/paper_jam.gd")},"  "))
	f.close()
	print("PAPER JAM CHECKS failures=",failures)
	get_tree().quit(failures)
