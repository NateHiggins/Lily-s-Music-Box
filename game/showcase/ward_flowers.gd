extends RefCounted
## One reusable spray per variety. In winter the petals fold down to red hips.
const TONES = [
	["cf3762","f0eee3","eba7bf","905dda"],
	["f63452","ffeb96","eaa24c","eb698b"],
	["fd9037","cc4131","dca649","d483ac"]
]
var sprays = []
var month = -1
var wind = -1.


func tend(green):
	if not green or sprays.is_empty():return
	if green.month==month and is_equal_approx(wind,green.wind_strength):return
	month = green.month
	wind = green.wind_strength
	var group = 0 if month<=5 else (1 if month<=8 else 2)
	for i in sprays.size():
		var dye = sprays[i].surface_get_material(0)
		dye.set_shader_parameter("petal",Color(TONES[group][i]))
		dye.set_shader_parameter("open_amount",.10 if month in [12,1,2] else (.53 if month in [3,11] else 1.))
		dye.set_shader_parameter("breeze",wind)


func triangle(st, centre, a, b, c, paint, fold=false):
	st.set_color(paint)
	st.set_normal((c-a).cross(b-a).normalized())
	for v in [a,b,c]:
		st.set_uv(Vector2(v.x,v.y) if fold else Vector2.ZERO)
		st.add_vertex(centre+v)


func scatter(b,base,n):
	if sprays.is_empty():
		for i in 4:sprays.append(make(i))
		tend(b.green)
	var style=posmod(int(base.origin.x*.37+base.origin.z*.23)+n,4)
	var cluster=b.stock(sprays[style],base)
	cluster.visibility_range_end=29.
	cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func make(style):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dye=ShaderMaterial.new()
	dye.shader=preload("res://showcase/ward_blossom.gdshader")
	st.set_material(dye)
	var rng=RandomNumberGenerator.new()
	rng.seed=1929+style
	for i in 15:
		var pos=Vector3((i-7)*.092, rng.randf_range(.93,1.34),rng.randf_range(-.17,.17))
		var bottom=Vector3(0,.42-pos.y,0)
		var stalk=Vector3.RIGHT*.008
		triangle(st,pos,bottom-stalk,bottom+stalk,Vector3.ZERO,Color.GREEN)
		for side in [-1,1]:
			triangle(st,pos,Vector3(0,-.15,0),Vector3(.084*side,-.076,.01),Vector3(.049*side,-.154,.04),Color.GREEN)
		var petals=5+style
		var r=rng.randf_range(.051,.085)
		for j in petals:
			var a = TAU*j/petals+i
			var tip=Vector3(cos(a),sin(a),.16)*r
			var side=Vector3(-sin(a),cos(a),0)*r*.29
			triangle(st,pos,Vector3.ZERO,tip+side,tip-side,Color.RED,true)
		var bead=Vector3(0,0,.019)
		for j in 6:
			var edge=Vector3.RIGHT.rotated(Vector3.BACK,j*TAU/6.)*.026
			var next=edge.rotated(Vector3.BACK,TAU/6.)
			for s in [-1,1]:
				triangle(st,pos,edge,bead*s,next,Color.BLUE)
	return st.commit()
