extends RefCounted
## Relief signwork for the passage. Keep the shop's actual Label3D nodes,
## inspection bounds, clock and light circuit. Paint in local sign coordinates
## and merge the static fittings into a single mesh in gallery space.
const FONTS := {
	"deco":preload("res://assets/fonts/limelight/Limelight-Regular.ttf"),
	"slab":preload("res://assets/fonts/abrilfatface/AbrilFatface-Regular.ttf"),
	"roman":preload("res://assets/fonts/oldstandardtt/OldStandard-Bold.ttf"),
	"gothic":preload("res://assets/fonts/jost/Jost[wght].ttf"),
	"book":preload("res://assets/fonts/goudybookletter1911/GoudyBookletter1911.ttf"),
}
# Ground, lettering, accent and face.
const SHOPS := {
	"SHOE REBUILDING":["8e2920","ffe2a5","e7ad55","slab"],
	"OTIS & SON":["093d31","ffd678","d0e7ca","roman"],
	"RADIO SERVICE":["132344","ffd388","db6c39","deco"],
	"FUNERAL PARLOUR":["291e2d","f6e8c8","aa9375","book"],
	"PHOTO SUPPLIES":["10315c","e3eef4","9fb5c9","deco"],
	"NEWS CIGARS":["302730","ffe7bd","dc6749","slab"],
	"KEYS CUT":["074552","ffdd86","63b4a8","deco"],
	"PAWNBROKER":["531928","ffe2a1","d9a459","roman"],
	"MODEL LAUNDRY":["c1d5d9","1e334d","365c70","slab"],
	"HARDWARE PAINT":["123f35","ffe8bd","df9452","slab"],
	"LUNCHEONETTE":["a72421","fff0c8","92d4cf","gothic"]
}
var brush := SurfaceTool.new()
var frame := Transform3D.IDENTITY
var ground: Color
var leaf: Color
var accent: Color

func _triangle(a: Vector3,b: Vector3,c: Vector3,colour: Color) -> void:
	var normal := frame.basis * (b-a).cross(c-a).normalized()
	brush.set_color(colour.srgb_to_linear())
	brush.set_normal(normal)
	brush.add_vertex(frame*a)
	brush.add_vertex(frame*b)
	brush.add_vertex(frame*c)

func _panel(x: float,y: float,w: float,h: float,z: float,colour: Color) -> void:
	var a := Vector3(x-w*.5,y-h*.5,z)
	var b := a+Vector3.RIGHT*w
	var c := b+Vector3.UP*h
	var d := a+Vector3.UP*h
	_triangle(a,b,c,colour)
	_triangle(a,c,d,colour)

func _stroke(a: Vector2,b: Vector2,w: float,z: float,colour: Color) -> void:
	var edge := (a-b).orthogonal().normalized()*w*.5
	var p := Vector3(a.x,a.y,z)
	var q := Vector3(b.x,b.y,z)
	var t := Vector3(edge.x,edge.y,0)
	_triangle(p-t,q-t,q+t,colour)
	_triangle(p-t,q+t,p+t,colour)

func _oval(x: float,y: float,rx: float,ry: float,z: float,colour: Color,steps:=24) -> void:
	var p := Vector3(x,y,z)
	for i in steps:
		var a := TAU*i/steps
		var b := TAU*(i+1)/steps
		_triangle(p,p+Vector3(rx*cos(a),ry*sin(a),0),p+Vector3(rx*cos(b),ry*sin(b),0),colour)

func _cut(points: PackedVector2Array,z: float,colour: Color) -> void:
	var ids := Geometry2D.triangulate_polygon(points)
	for i in range(0,ids.size(),3):
		var a := points[ids[i]]
		var b := points[ids[i+1]]
		var c := points[ids[i+2]]
		_triangle(Vector3(a.x,a.y,z),Vector3(b.x,b.y,z),Vector3(c.x,c.y,z),colour)

func install(hall: Node3D, passage: Node3D) -> void:
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var owners := {}
	var n := 0
	for shop in passage.get_node("PassageActors").get_children():
		if not shop is ShopSignProp or not SHOPS.has(shop.sign_text): continue
		var style: Array = SHOPS[shop.sign_text]
		ground = Color(style[0])
		leaf = Color(style[1])
		accent = Color(style[2])
		frame = hall.global_transform.affine_inverse()*shop.global_transform
		owners[shop.sign_text] = shop
		_paint(hall,shop,style[3])
		n += 1
	if n==0: return
	_windows()
	_marquee()
	_cross_street(hall,owners)
	var work := MeshInstance3D.new()
	work.name = "Signpainters"
	work.mesh = brush.commit()
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://showcase/shop_enamel.gdshader")
	work.material_override = enamel
	work.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(work)
	print("VANTRY painted ",n," fronts")

func _paint(hall: Node3D,shop: ShopSignProp,face: String) -> void:
	var title := shop.sign_text
	var compact := shop.compact
	var w := shop.half_width*2.-.24
	var h := .262 if compact else .439
	var far := title in ["LUNCHEONETTE","MODEL LAUNDRY","HARDWARE PAINT"]
	var inset := minf(.59,w*.117)
	_panel(0,0,w,h,.013,ground)
	for side in [-1.,1.]:
		_panel(0,side*(h*.5-.018),w-.046,.009,.015,accent)
		_panel(side*(w*.5-.025),0,.008,h-.029,.015,accent)
		if title not in ["FUNERAL PARLOUR","NEWS CIGARS"]:
			_panel(0,side*(h*.5-.033),w-.123,.004,.016,leaf)
		var base := frame
		frame = base.translated_local(Vector3(side*(w*.5-inset*.56),0,.018))
		var size := .108 if compact else .174
		frame = frame.scaled_local(Vector3(size,size,1.))
		_device(title,side)
		frame = base
	if not shop.blade_text.is_empty(): _blade(shop)
	for label in shop.get_children():
		if not label is Label3D: continue
		var main: bool = label.text==title
		var blade: bool = not shop.blade_text.is_empty() and label.text==shop.blade_text
		var font: Font = FONTS[face] if main else FONTS.gothic
		var height := (.175 if compact else .277) if main else (.068 if compact else .106)
		if main and far: height *= 1.12
		var room := w-inset*2.
		if blade:
			room = .86
			height = .238
			font = FONTS.slab
		var span := font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
		hall._borrow(label,&"font",font)
		hall._borrow(label,&"pixel_size",minf(height/label.font_size,room/maxf(1.,span)))
		hall._borrow(label,&"modulate",leaf if main or blade else accent)
		hall._borrow(label,&"outline_size",3 if main else 1)
		if main:hall.register_face(label,shop,Vector2(w,h+.15))
		elif blade:hall.register_face(label,shop,Vector2(.99,.75))
		if not blade:
			var y := h*(.111 if main else -.258)
			hall._borrow(label,&"position",Vector3(0,y,.032))

# Small trade devices, deliberately different in silhouette from the aisle.
func _device(title: String,side: float) -> void:
	match title:
		"SHOE REBUILDING":
			_cut([Vector2(-.75,.73),Vector2(.06,.73),Vector2(.07,.07),Vector2(.84,-.22),Vector2(.98,-.53),Vector2(-.76,-.53)],.003,leaf)
			_panel(-.49,-.67,.53,.19,.004,accent)
			for j in 3: _stroke(Vector2(-.32,.13+j*.19),Vector2(.07,.22+j*.19),.071,.005,ground)
			_panel(.44,-.66,1.02,.065,.005,accent)
		"OTIS & SON":
			_oval(0,-.03,.72,.53,.002,leaf)
			_panel(0,.34,1.56,.7,.003,ground)
			_panel(0,.02,1.53,.12,.004,accent)
			_panel(0,-.58,.18,.36,.004,leaf)
			_panel(0,-.73,1.05,.12,.005,leaf)
			_stroke(Vector2(.04,.11),Vector2(.61,.72),.18,.005,leaf)
			_oval(.61,.72,.16,.16,.006,leaf)
		"RADIO SERVICE":
			for j in 15:
				var axis := Vector2.from_angle(PI*j/14.)
				var root := Vector2(0,-.43)
				_stroke(root+axis*(.68 if j%2==0 else .83),root+axis*1.03,.07,.003,leaf)
			_stroke(Vector2(0,-.43),Vector2(.36,.53),.095,.004,accent)
			_oval(0,-.43,.18,.18,.005,leaf)
		"FUNERAL PARLOUR":
			_stroke(Vector2(-.57,-.65),Vector2(.12,.17),.045,.003,accent)
			_oval(-.27,-.22,.42,.09,.004,accent)
			_cut([Vector2(-.26,.7),Vector2(.12,.41),Vector2(.6,.68),Vector2(.33,.04),Vector2(-.04,.11)],.005,leaf)
		"PHOTO SUPPLIES":
			_oval(0,0,.86,.86,.002,leaf)
			_oval(0,0,.76,.76,.003,ground)
			for i in 6:
				_stroke(Vector2.from_angle(i*PI/3.)*.76,Vector2.from_angle((i+1)*PI/3.)*.32,.092,.004,accent)
			_oval(0,0,.32,.32,.005,leaf,6)
		"KEYS CUT":
			_oval(-.44,0,.47,.47,.003,leaf)
			_oval(-.44,0,.31,.31,.004,ground)
			_panel(.49,0,1.,.14,.003,leaf)
			for i in 2: _panel(.53+i*.29,-.22,.14,.32,.003,leaf)
		"NEWS CIGARS":
			_panel(0,0,1.21,1.35,.003,leaf)
			_panel(0,.41,1.04,.24,.004,accent)
			for i in 4: _panel(0,.12-i*.2,1.,.086,.004,ground)
		"PAWNBROKER":
			for point in [Vector2(-.43,.32),Vector2(.43,.32),Vector2(0,-.44)]:
				_oval(point.x,point.y,.371,.371,.002,accent)
				_oval(point.x-.071,point.y+.085,.21,.21,.004,leaf)
		"HARDWARE PAINT":
			for i in 6: _panel(-.86+i*.34,0,.31,1.16,.003,Color(["923735","c58249","e6c994","487573","334d6c","26332f"][i]))
		"MODEL LAUNDRY":
			for s in [-1.,1.]:
				_cut([Vector2(0,.28),Vector2(s*.57,.74),Vector2(s*.98,.22),Vector2(s*.35,-.59)],.003,leaf)
			_oval(0,-.54,.13,.13,.003,leaf)
		"LUNCHEONETTE":
			_oval(.38*side,.37,.36,.48,.003,leaf)
			_stroke(Vector2(.3*side,.22),Vector2(-.38*side,-.77),.15,.004,leaf)


func _marquee() -> void:
	# Keep the moving seventeen-bulb chase free along the lower edge.
	frame = Transform3D(Basis(Vector3.UP,PI),Vector3(14,3.53,27.874))
	var blue := Color("0b2636")
	var brass := Color("c78a45")
	var teal := Color("66d9c6")
	_panel(0,0,4.98,.81,0,blue)
	for side in [-1.,1.]:
		_panel(0,.376*side,4.92,.026,.004,brass)
		_panel(0,.333*side,4.66,.011,.004,teal)
		var hub := Vector2(side*2.13,-.21)
		for i in 9:
			var v := Vector2.from_angle(.19+i*.345)
			_stroke(hub+v*.11,hub+v*Vector2(.294,.493),.031,.013,brass)
		_oval(hub.x,hub.y,.111,.111,.016,teal)
		for j in 3:
			_panel(side*(2.47+.063*j),.024,.047,.79-.15*j,.015,brass if j!=1 else teal)

func _blade(shop: ShopSignProp) -> void:
	var home := frame
	for side in [-1.,1.]:
		var hinge := Vector3(shop.blade_dx+side*.043,.3,.52)
		frame = home.translated_local(hinge).rotated_local(Vector3.UP,side*PI*.5)
		_panel(0,0,.97,.688,0,ground)
		for s in [-1.,1.]:
			_panel(0,s*.301,.846,.013,.001,accent)
			_panel(s*.433,0,.012,.588,.001,accent)
			for j in [-1.,1.]:
				_oval(.419*s,.286*j,.023,.023,.002,leaf,8)
		if shop.sign_text=="SHOE REBUILDING":
			frame = frame.translated_local(Vector3(0,.195,.001)).scaled_local(Vector3(.11,.109,1.))
			_device(shop.sign_text,side)
		elif shop.sign_text=="PAWNBROKER":
			for i in range(-1,2):
				_oval(i*.117,.194,.049,.049,.003,leaf)
		elif shop.sign_text=="NEWS CIGARS":
			for i in range(-1,2): _panel(0,.182+i*.036,.56,.011,.002,leaf)
	frame = home

func _windows() -> void:
	# The source shell has four-millimetre panes at 17.228 and 10.772.
	# Put gold inside the outer face and Japan black just behind it.
	var black := Color("19111d")
	var pale := Color("e9bc60")
	frame = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(17.2297,1.62,46.52))
	_oval(0,0,.29,.302,-.001,black,8)
	_oval(0,0,.278,.289,0,pale,8)
	_oval(0,0,.262,.27,.0003,Color("123e36"),8)
	leaf = pale
	accent = Color("f8df9e")
	frame = frame.scaled_local(Vector3(.22,.22,.10))
	_device("OTIS & SON",1.)
	for s in [-1.,1.]:
		frame = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(17.2296,2.72,47.35+s*1.046))
		for y in [-.118,.118]:
			_panel(0,y,.89,.022,-.0006,black)
			_panel(0,y,.882,.011,0,pale)
		for j in range(-1,2):
			_oval(.141*j,0,.052,.081,-.0006,black,4)
			_oval(.141*j,0,.044,.07,0,pale,4)
	# Contact-strip border at the photographer's window. Leave the
	# display and the cabinet face uncluttered below the top edge.
	frame = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(17.2297,1.948,40.44))
	_panel(0,0,3.21,.094,-.0005,black)
	for j in range(-18,19):
		_panel(j*.086,0,.044,.042,0,Color("d4c4ac"))
	# The cobbler's stitched rule sits below the sole display.
	frame = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(10.7705,.694,46.15))
	for i in 35:
		_panel((i-17)*.096,0,.057,.012,0,pale)
	# A watch dial on the pawn window. Keep it still beside the arcade clock.
	frame = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(17.2296,1.64,56.05))
	_oval(0,0,.242,.242,-.0006,black)
	_oval(0,0,.23,.23,0,pale)
	_oval(0,0,.216,.216,.0002,Color("381925"))
	for i in 12:
		var dir := Vector2.from_angle(TAU*i/12.)
		_stroke(dir*.161,dir*.198,.014,.0005,pale)
	_stroke(Vector2.ZERO,Vector2(.126,.086),.015,.0006,pale)
	_stroke(Vector2.ZERO,Vector2(-.079,.072),.022,.0006,pale)

func _cross_street(hall: Node3D,owners: Dictionary) -> void:
	# The transverse passage beyond the rope is only partly visible.
	# Keep both names coplanar with the return sign to prevent parallax overlap.
	frame = Transform3D(Basis(Vector3.UP,PI),Vector3(14,3.676,58.83))
	_panel(0,0,1.46,.282,.003,Color("a47739"))
	_panel(0,0,1.43,.255,.006,Color("382321"))
	for s in [-1.,1.]:
		var title := "MODEL LAUNDRY" if s<0 else "LUNCHEONETTE"
		var style: Array = SHOPS[title]
		var mount := Node3D.new()
		hall.add_child(mount)
		mount.position = Vector3(14.+s*1.446,3.676,58.83)
		mount.rotation.y = PI
		frame = mount.transform
		for edge in [-1.,1.]:
			_panel(edge*.49,.174,.028,.116,0,Color("ae7c3d"))
		_panel(0,0,1.386,.282,.003,Color("a47739"))
		_panel(0,0,1.354,.255,.006,Color(style[0]))
		var nameplate := Label3D.new()
		mount.add_child(nameplate)
		nameplate.text = title
		nameplate.font = FONTS[style[3]]
		nameplate.font_size = 72
		nameplate.modulate = Color(style[1])
		nameplate.outline_size = 0
		nameplate.pixel_size = 1.22/nameplate.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,72).x
		nameplate.position.z = .011
		nameplate.double_sided = false
		if owners.has(title):hall.register_face(nameplate,owners[title],Vector2(1.38,.36))
