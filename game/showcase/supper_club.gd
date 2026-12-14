extends RefCounted
## Showcase tailoring. Cloth coordinates are cut on the unworn pattern and
## skinned with each garment. They stay fixed when a coat twists or folds.
const CLOTH=preload("res://showcase/supper_club.gdshader")
# Shell, contrast, trim, weave, lapel origin on the imported rest body.
const LOOKS={
	"cam_ortiz":["104846","dd9146","fff1bf",1,Vector3(.102,1.276,.144)],
	"juno_kells":["8d1b43","202450","f6c581",2,Vector3(.114,1.219,.164)],
	"lena_ortiz":["bd5628","49253b","ffd590",3,Vector3(.11,1.247,.135)],
	"evelyn_marsh":["402653","126969","e2bb77",4,Vector3(.123,1.26,.18)],
	"peter_wren":["253466","792139","f7d69a",5,Vector3(.103,1.36,.143)]
}

static func dress(cast):
	var id=cast.person_id
	var look=LOOKS[id]
	var body=cast.skeleton
	for part in body.get_children():
		if not part is MeshInstance3D or part.is_queued_for_deletion():continue
		var label=str(part.name)
		if label.substr(1,1)!="_" or label.left(1) not in ["a","b","c"]:continue
		var hat="_head_" in label
		var upper="_over_" in label
		var shell="_top_" in label or "_bottom_" in label
		var trim="Trim" in label or "Collar" in label or "Belt" in label
		if "Decal" in label:continue
		var design=0
		if shell and not trim:design=look[3]
		if id=="evelyn_marsh":design=4 if "Coat" in label else 0
		if id=="juno_kells":design=2 if upper else 0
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
				if id=="juno_kells" and shell:
					var ease=smoothstep(1.06,1.14,p.y)*smoothstep(.055,.12,p.z)
					points[j].z+=ease*.012
			pattern[Mesh.ARRAY_VERTEX]=points
			pattern[Mesh.ARRAY_COLOR]=panel
			pattern[Mesh.ARRAY_TEX_UV2]=cut
			tailored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,pattern)
			var mat=ShaderMaterial.new()
			mat.shader=CLOTH
			if old is StandardMaterial3D:
				if old.albedo_texture:mat.set_shader_parameter("cloth",old.albedo_texture)
				if old.normal_texture:
					mat.set_shader_parameter("weave",old.normal_texture)
					mat.set_shader_parameter("relief",.25)
			var dye=look[0]
			if trim or (hat and i>0):dye=look[2]
			elif hat or "Scarf" in label or (id=="juno_kells" and shell):dye=look[1]
			elif "_feet_" in label:dye="261524"
			mat.set_shader_parameter("dye",Color(dye))
			mat.set_shader_parameter("thread",Color(look[2]))
			mat.set_shader_parameter("style",design)
			mat.set_shader_parameter("finish",.34 if trim or "_feet_" in label else .69 if hat else .56)
			tailored.surface_set_material(i,mat)
		part.mesh=tailored
	# The pins stay rigid while the fabric moves under them.
	if id=="peter_wren":
		var bow=_mount(body,"Spine2",Vector3(0,1.432,.121))
		if bow:
			var silk=_finish("9b253b",.19)
			for side in [-1.,1.]:
				_gem(bow,Vector3(side*.029,0,0),Vector3(.059,.04,.023),silk,.26*side)
			_gem(bow,Vector3(0,0,.008),Vector3(.026,.026,.021),silk,0.)
	var pin=_mount(body,"Spine2",look[4])
	if pin:
		var brass=_finish(look[2],.62)
		var stone=_finish("ff6349" if id in ["cam_ortiz","peter_wren"] else "55dbbd",.19)
		if id in ["peter_wren","juno_kells"]:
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
	var bead=MeshInstance3D.new()
	var sphere=SphereMesh.new()
	sphere.radial_segments=10
	sphere.rings=5
	bead.mesh=sphere
	bead.material_override=mat
	bead.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bead)
	bead.position=at
	bead.scale=size
	bead.rotation.z=angle
