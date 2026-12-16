extends RefCounted
## Blank party walls on midground blocks. World x, y, z and outward normal.
## Reserve 8.6 m above the shops, clear of windows. Confirm collision at
## installation too, in case another city layer has claimed the space.
const WALLS = [
	[-193.716, 3.977, -103.644, 1.0, 0.0],
	[-100.568, 5.466, -103.644, -1.0, 0.0],
	[-9.248, 6.58, -103.644, 1.0, 0.0],
	[-56.568, 6.074, -61.3, -1.0, 0.0],
	[84.3, 6.58, -103.644, -1.0, 0.0],
	[142.18, 6.58, -103.644, 1.0, 0.0],
	[84.3, 6.58, -61.3, -1.0, 0.0],
	[141.16, 6.58, -61.3, 1.0, 0.0],
	[-124.468, 5.016, -11.645, 1.0, 0.0],
	[-130.568, 5.016, 30.7, -1.0, 0.0],
	[-201.436, 3.954, 80.356, -1.0, 0.0],
	[-136.568, 4.866, 80.356, -1.0, 0.0],
	[-30.048, 6.41, 80.356, 1.0, 0.0],
	[-13.148, 6.578, 122.7, 1.0, 0.0],
	[26.3, 6.58, 80.356, -1.0, 0.0],
	[131.7, 6.58, 80.356, 1.0, 0.0],
	[110.3, 6.58, 122.7, 1.0, 0.0],
	[197.984, 6.58, 80.356, 1.0, 0.0],
	[195.61, 6.58, 122.7, 1.0, 0.0],
	[29.672, 6.58, -96.772, 0.0, 1.0],
	[-21.172, 6.461, 159.828, 0.0, -1.0],
	[121.696, 6.58, -156.172, 0.0, -1.0],
	[121.696, 6.58, 161.827, 0.0, -1.0],
]

# West face of the print works opposite N21. The east return has its own sign.
const BINDERY = [133.54, 6.58, -63., -1., 0.]
var panels = []
var bindery: MeshInstance3D


func mount(ward, city):
	var art = Image.new()
	if art.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://showcase/ward_type.webp")) != OK:
		return
	art.generate_mipmaps()
	var sheet = ImageTexture.create_from_image(art)
	var paints = {}
	var walls = WALLS + [BINDERY] if ward.v4_streets else WALLS
	for i in walls.size():
		var spot = walls[i]
		var p = ward.to_local(city.to_global(Vector3(spot[0],spot[1],spot[2])))
		var normal = Vector3(spot[3],0,spot[4])
		var pose = Transform3D(Basis(Vector3.UP,atan2(normal.x,normal.z)),p)
		if not clear(ward,pose):continue
		var design = 2 if spot == BINDERY else posmod(i*7,16)
		if not paints.has(design):
			var paint = StandardMaterial3D.new()
			paint.albedo_texture = sheet
			paint.uv1_scale = Vector3(.248,.246,1.)
			paint.uv1_offset = Vector3((design%4)*.25+.001,floori(design/4.)*.25+.002,0)
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			paint.roughness = .96
			paint.emission_enabled = true
			paint.emission_texture = sheet
			paint.emission_energy_multiplier = .105
			paints[design] = paint
		var panel = MeshInstance3D.new()
		panel.mesh = QuadMesh.new()
		panel.mesh.size = Vector2(8.16,3.4)
		panel.material_override = paints[design]
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.transform = pose.translated(normal*.031)
		panel.visibility_range_end = 79.
		ward.add_child(panel)
		panels.append(panel)
		if spot == BINDERY:
			bindery = panel
			picture_lights(ward, pose)


func picture_lights(w, f):
	# Two enamel shades on braced iron outriggers above the painted brick.
	# Borrow one socket from the ward's fixed pool for the whole sign.
	for s in [-1, 1]:
		var x = s * 2.12
		w.mark(f, x, 2.01, .084, .234, .433, .145, 0)
		w.mark(f, x, 2.124, .669, .059, .067, 1.162, 0)
		var brace = f * Transform3D(Basis(Vector3.RIGHT, -.433), Vector3(x, 1.967, .451))
		w.mark(brace, 0, 0, 0, .051, .052, .77, 1)
		w.mark(f, x, 2.055, 1.192, .182, .119, .143, 1)
		w.mark(f, x, 1.968, 1.192, .65, .114, .312, 6)
		w.mark(f, x, 1.894, 1.192, .791, .041, .39, 1)
		w.mark(f, x, 1.848, 1.192, .614, .063, .218, 4)
	w.sockets.append(f * Vector3(0, 1.31, 1.19))
	w.flush(79.)


func clear(ward,pose):
	var n = pose.basis.z
	for x in [-4.,0.,4.]:
		for y in [-1.68,1.68]:
			var at = pose*Vector3(x,y,0)
			var hit = ward.trace(at+n*1.1,at-n*.1)
			if not hit or hit.normal.dot(n)<.995 or at.distance_to(hit.position)>.018:return false
	return true
