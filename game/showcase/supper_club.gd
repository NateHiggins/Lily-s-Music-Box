extends RefCounted
## Showcase tailoring. Cloth coordinates are cut on the unworn pattern and
## skinned with each garment. They stay fixed when a coat twists or folds.
const CLOTH=preload("res://showcase/supper_club.gdshader")
# One hat-free silhouette follows each guest between the street, shops and club.
const OUTFITS := {
	"cam_ortiz": ["c_top", "c_bottom", "c_over", "c_feet"],
	"juno_kells": ["c_top", "c_feet", "c_over"],
	"lena_ortiz": ["b_top", "b_bottom", "b_over", "b_feet"],
	"evelyn_marsh": ["b_top", "b_bottom", "b_feet", "b_over"],
	"peter_wren": ["a_top", "a_bottom", "a_over", "a_feet"],
	"mina_vale": ["b_top", "b_over", "b_feet"],
	"cal_dwyer": ["a_top", "a_bottom", "a_over", "a_feet"],
	"iris_bell": ["c_top", "c_over", "c_feet"],
	"jonah_price": ["c_top", "c_bottom", "c_over", "c_feet"],
	"mae_kessler": ["b_top", "b_over", "b_feet"],
	"malcolm_reed": ["a_top", "a_bottom", "a_over", "a_feet"],
	"nadia_quell": ["a_top", "a_bottom", "a_over", "a_feet"],
	"noel_price": ["c_top", "c_bottom", "c_over", "c_feet"],
	"omar_bell": ["b_top", "b_feet"],
	"rhea_sato": ["b_top", "b_over", "b_feet"],
	"sacha_reed": ["c_top", "c_bottom", "c_over", "c_feet"],
	"teresa_vale": ["b_top", "b_bottom", "b_over", "b_feet"],
	"transient_guests_a": ["c_top", "c_bottom", "c_over", "c_feet"],
	"transient_guests_b": ["b_top", "b_over", "b_feet"],
}
# Shell, contrast, trim, weave, lapel origin on the imported rest body.
const LOOKS={
	"mina_vale":["342040","a4294e","f6ccae",6,Vector3(.09,1.28,.15)],
	"cam_ortiz":["104846","dd9146","fff1bf",1,Vector3(.102,1.276,.144)],
	"juno_kells":["8d1b43","202450","f6c581",2,Vector3(.114,1.219,.164)],
	"lena_ortiz":["bd5628","49253b","ffd590",3,Vector3(.11,1.247,.135)],
	"evelyn_marsh":["402653","126969","e2bb77",4,Vector3(.123,1.26,.18)],
	"peter_wren":["253466","792139","f7d69a",5,Vector3(.103,1.36,.143)],
	"cal_dwyer":["3b3749","9a573a","e3bc79",1,Vector3(.085,1.27,.12)],
	"iris_bell":["1b5362","902a46","f8cb9c",6,Vector3(.085,1.27,.12)],
	"jonah_price":["484052","703746","c4c8b6",3,Vector3(.085,1.27,.12)],
	"mae_kessler":["742a41","573258","edbb7f",4,Vector3(.085,1.27,.12)],
	"malcolm_reed":["304761","623628","cc9a51",5,Vector3(.085,1.27,.12)],
	"nadia_quell":["17323e","375868","e2b691",2,Vector3(.085,1.27,.12)],
	"noel_price":["504132","3d655b","d9a553",4,Vector3(.085,1.27,.12)],
	"omar_bell":["273851","5a293c","c2b290",1,Vector3(.085,1.27,.12)],
	"rhea_sato":["344654","913441","d2b07a",5,Vector3(.085,1.27,.12)],
	"sacha_reed":["63302b","4a373c","e4af7a",3,Vector3(.085,1.27,.12)],
	"teresa_vale":["42294b","2e5654","f4c588",6,Vector3(.085,1.27,.12)],
	"transient_guests_a":["313b57","262137","d4bb8f",5,Vector3(.085,1.27,.12)],
	"transient_guests_b":["783647","20483b","f2cf8a",2,Vector3(.085,1.27,.12)],
}

static func dress(cast):
	preload("res://showcase/human_skin.gd").apply(cast)
	var id=cast.person_id
	if not LOOKS.has(id) or cast.has_meta("club_dressed"):return
	cast.set_meta("club_dressed",true)
	var look=LOOKS[id]
	var body=cast.skeleton
	var brooch=look[4]
	var depth=-INF
	for part in body.get_children():
		if not part is MeshInstance3D or part.is_queued_for_deletion():continue
		var label=str(part.name)
		if label.substr(1,1)!="_" or label.left(1) not in ["a","b","c"]:continue
		if "_head_" in label:continue
		var upper="_over_" in label
		var shell="_top_" in label or "_bottom_" in label
		var trim="Trim" in label or "Collar" in label or "Belt" in label
		if "Decal" in label:continue
		var design=0
		if (upper or (shell and not "over" in cast.wardrobe.worn)) and not trim:design=look[3]
		if id=="evelyn_marsh":design=4 if "Coat" in label else 0
		if id=="juno_kells":design=2 if upper else 0
		if id=="lena_ortiz":design=3 if upper else 0
		if id=="peter_wren":design=5 if upper and not trim else 0
		if id=="mina_vale":design=6 if upper and not trim else 0
		if part.mesh.get_blend_shape_count()>0:continue
		var tailored=ArrayMesh.new()
		for i in part.mesh.get_surface_count():
			var old=part.get_active_material(i)
			var pattern=part.mesh.surface_get_arrays(i)
			var points=pattern[Mesh.ARRAY_VERTEX]
			var cut=PackedVector2Array()
			var panel=PackedColorArray()
			panel.resize(points.size())
			cut.resize(points.size())
			for j in points.size():
				var p=points[j]
				cut[j]=Vector2(p.x+.37*p.z,p.y)
				panel[j]=Color(.5+p.x,p.z+.4,0.)
				# Find a front panel at the pin, accounting for the actual layered outfit.
				if (upper or shell) and absf(p.x-brooch.x)<.022 and absf(p.y-brooch.y)<.025:
					depth=maxf(depth,p.z)
				if id=="juno_kells" and shell:
					var ease=smoothstep(1.06,1.14,p.y)*smoothstep(.055,.12,p.z)
					points[j].z+=ease*.021
			pattern[Mesh.ARRAY_VERTEX]=points
			pattern[Mesh.ARRAY_COLOR]=panel
			pattern[Mesh.ARRAY_TEX_UV2]=cut
			var flags=part.mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			tailored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,pattern,[],{},flags)
			var mat=ShaderMaterial.new()
			mat.shader=CLOTH
			if old is StandardMaterial3D:
				if old.albedo_texture:mat.set_shader_parameter("cloth",old.albedo_texture)
				if old.normal_texture:
					mat.set_shader_parameter("weave",old.normal_texture)
					mat.set_shader_parameter("relief",.25)
			var dye=look[0]
			if trim:dye=look[2]
			elif "Scarf" in label or "Shawl" in label or (id in ["juno_kells","mina_vale"] and shell) or "Tie" in label:dye=look[1]
			elif "Shirt" in label or "Blouse" in label:dye="e0c5a4"
			elif "Jumper" in label or "Sweater" in label or "Waistcoat" in label or "Apron" in label:dye=look[1]
			elif "_feet_" in label:dye="261524"
			mat.set_shader_parameter("dye",Color(dye))
			mat.set_shader_parameter("thread",Color(look[2]))
			mat.set_shader_parameter("style",design)
			mat.set_shader_parameter("finish",.34 if trim or "_feet_" in label else .56)
			tailored.surface_set_material(i,mat)
		part.mesh=tailored
	# The pins stay rigid while the fabric moves under them.
	if not is_finite(depth):return
	brooch.z=depth+.006
	var pin=_mount(body,"Spine2",brooch)
	if pin:
		var brass=_finish(look[2],.62)
		var stone=_finish("ff6349" if id in ["cam_ortiz","peter_wren"] else "55dbbd",.19)
		if id=="mina_vale":
			# A paired quaver, picked out against her garnet jacket.
			for side in [-1.,1.]:
				_gem(pin,Vector3(side*.012,-.01+side*.004,.008),Vector3(.018,.012,.009),brass,-.4)
				_gem(pin,Vector3(side*.012+.007,.005+side*.004,.008),Vector3(.003,.034,.005),brass,0.)
			_gem(pin,Vector3(.007,.02,.008),Vector3(.031,.007,.006),brass,.29)
		elif id not in ["peter_wren","juno_kells","cam_ortiz","evelyn_marsh","lena_ortiz"]:
			_gem(pin,Vector3.ZERO,Vector3(.024,.035,.009),brass,.55)
			_gem(pin,Vector3(0,0,.004),Vector3(.017,.025,.008),_finish(look[1],.36),.55)
		elif id in ["peter_wren","juno_kells"]:
			for i in 9:
				var a=i*TAU/9.
				_gem(pin,Vector3(sin(a)*.016,cos(a)*.016,.011),Vector3(.022,.043,.022),stone,-a)
			_gem(pin,Vector3(0,0,.024),Vector3.ONE*.023,brass,0.)
		else:
			for i in 5:
				var a=(i-2)*.34
				_gem(pin,Vector3(sin(a)*.023,cos(a)*.023,.006),Vector3(.012,.05,.012),brass,-a)
			_gem(pin,Vector3(0,0,.017),Vector3(.034,.024,.017),stone,0.)
		if id in ["cam_ortiz","lena_ortiz"]:
			for i in 13:
				var t=i/12.
				_gem(pin,Vector3(-.095*t,-.071*sin(PI*t)-.038*t,.012+.024*sin(PI*t)+.013*t),Vector3(.009,.012,.009),brass,0.)

static func _mount(body,bone,place):
	var index=body.find_bone(bone)
	if index<0:return null
	var attachment=BoneAttachment3D.new()
	body.add_child(attachment)
	attachment.bone_idx=index
	var anchor=Node3D.new()
	attachment.add_child(anchor)
	anchor.transform=body.get_bone_global_rest(index).affine_inverse()*Transform3D(Basis.IDENTITY,place)
	return anchor

static func _finish(color,metal):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.metallic=metal
	mat.roughness=.26
	mat.emission_enabled=true
	mat.emission=Color(color)*.085
	return mat

static func _gem(parent,at,size,mat,angle):
	var key="Enamel"+str(mat.get_instance_id())
	var batch=parent.get_node_or_null(key)
	if not batch:
		batch=MultiMeshInstance3D.new()
		batch.name=key
		batch.multimesh=MultiMesh.new()
		batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		var sphere=SphereMesh.new()
		sphere.radial_segments=10
		sphere.rings=5
		sphere.material=mat
		batch.multimesh.mesh=sphere
		batch.multimesh.instance_count=20
		batch.multimesh.visible_instance_count=0
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(batch)
	var idx=batch.multimesh.visible_instance_count
	batch.multimesh.set_instance_transform(idx,Transform3D(Basis(Vector3.BACK,angle).scaled_local(size),at))
	batch.multimesh.visible_instance_count=idx+1
