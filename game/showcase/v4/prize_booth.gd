extends Node3D
## Tucked into the short brass rail on the way in from the photograph hall.
const Cabinet = preload("res://showcase/v4/prize_display.gd")
const FACE = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
const LACQUER = Color("8b202a")
const GOLD = Color("fbb441")
const AQUA = Color("13615f")
const IVORY = Color("ffeac0")
const INK = Color("211729")
const MARK = Vector3(11.78, 0., 38.33)
var materials = {}
var lamp_banks = []
var dial
var kiosk
var clock = 0.
var last = -1


func block(x, y, z, w, h, d, color):
	var piece = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(w,h,d)
	piece.mesh = box
	if not materials.has(color):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .32
		mat.metallic = .55 if color == GOLD else .08
		materials[color] = mat
	piece.material_override = materials[color]
	piece.position = Vector3(x,y,z)
	add_child(piece)
	return piece


func label(words, at, px, color):
	var sign = Label3D.new()
	sign.font = FACE
	sign.font_size = 52
	sign.pixel_size = px
	sign.position = at
	sign.text = words
	sign.modulate = color
	sign.outline_size = 3
	sign.outline_modulate = INK
	sign.double_sided = false
	add_child(sign)
	return sign


func setup(hall, prizes):
	kiosk = prizes
	name = "MidwayPrizes"
	hall.add_child(self)
	position = MARK
	rotation.y = PI
	var base = StaticBody3D.new()
	add_child(base)
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.42,2.27,.66)
	shape.position = Vector3(0.,1.135,.05)
	base.add_child(shape)
	block(0,.54,.03,1.38,1.08,.61,AQUA)
	block(0,.55,.343,1.21,.72,.024,GOLD)
	block(0,.55,.36,1.17,.68,.024,LACQUER)
	block(0,.09,.04,1.41,.12,.65,INK)
	block(0,1.05,.06,1.49,.085,.72,GOLD)
	block(0,1.1,.06,1.48,.032,.71,INK)
	block(0,1.66,-.237,1.37,1.23,.066,INK)
	for s in [-1,1]:
		block(.65*s,1.58,-.01,.072,1.06,.43,LACQUER)
		block(.652*s,1.6,.21,.034,1.03,.04,GOLD)
	block(0,1.55,0,1.26,.035,.43,GOLD)
	for i in 6:
		var toy = Cabinet.miniature(["duck","train","cat","bear","carousel","rocket"][i],self)
		toy.position = Vector3((i%3-1)*.405,1.12+.453*floori(i/3.),.038)
	block(0,2.155,0,1.46,.322,.55,LACQUER)
	for y in [2.005,2.31]:
		block(0,y,.28,1.48,.029,.043,GOLD)
	for i in 13:
		block((i-6)*.112,2.386,.024,.112,.12,.66,IVORY if i%2 else LACQUER)
	label("PRIZES",Vector3(0,2.157,.284),.0044,IVORY)
	label("TICKETS",Vector3(0,.716,.383),.0028,IVORY)
	dial = label("0",Vector3(0,.49,.384),.0034,GOLD)
	for i in 2:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = IVORY
		mat.emission_enabled = true
		mat.emission = GOLD
		lamp_banks.append(mat)
	for i in 11:
		var bulb = MeshInstance3D.new()
		bulb.mesh = SphereMesh.new()
		bulb.mesh.radius = .027
		bulb.mesh.height = .054
		bulb.mesh.radial_segments = 10
		bulb.mesh.rings = 6
		bulb.material_override = lamp_banks[i%2]
		bulb.position = Vector3((i-5)*.128,2.379,.366)
		add_child(bulb)
	hall._light(self,Vector3(0,1.73,.78),IVORY,1.35,2.3)


func focused(player):
	var cam = player.camera
	var v = cam.to_local(to_global(Vector3(0,1.36,.16)))
	return (to_local(player.global_position).z > .34 and v.z < -.05 and v.length() < 3.1
		and absf(v.x) < .74 and absf(v.y) < 1.)


func _process(dt):
	if not is_visible_in_tree():
		return
	if last != kiosk.bank.balance:
		last = kiosk.bank.balance
		dial.text = str(last)
	clock += dt
	if clock < .315:
		return
	clock = 0.
	lamp_banks.reverse()
	lamp_banks[0].emission_energy_multiplier = 1.85
	lamp_banks[1].emission_energy_multiplier = .22
