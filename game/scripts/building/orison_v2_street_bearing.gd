extends RefCounted
## Per-mounted-world static bearing, extracted from actual imported asphalt.
## Holds value geometry only; no Node/resource refs, physics polls or global cache.
const CELL := 8.0
const EPS := 0.000001
var patches: Array[Dictionary] = []
var buckets: Dictionary = {}
var provenance: Array[Dictionary] = []
var max_bucket := 0
var bind_usec := 0
var partition_usec := 0
var partition_calls := 0

func clear() -> void:
	patches.clear(); buckets.clear(); provenance.clear(); max_bucket=0; bind_usec=0; partition_usec=0; partition_calls=0

func bind(ground: Node3D, street: Node3D, corridors: Array[Rect2]) -> void:
	clear()
	var started: int=Time.get_ticks_usec()
	if not is_instance_valid(ground) or not is_instance_valid(street): return
	var inverse: Transform3D=street.global_transform.affine_inverse()
	var all_patches: Array[Dictionary]=[]
	for node: Node in ground.find_children("*","MeshInstance3D",true,false):
		var draw: MeshInstance3D=node as MeshInstance3D
		if not draw.is_visible_in_tree() or not draw.has_meta("v2_ground_source") or draw.mesh==null: continue
		var pose: Transform3D=inverse*draw.global_transform
		var box: AABB=pose*draw.mesh.get_aabb()
		var xz: Rect2=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
		var nearby := false
		for corridor: Rect2 in corridors:
			if corridor.intersects(xz,true): nearby=true; break
		if not nearby: continue # Do not fetch arrays from unrelated city stock.
		patches=[] # Coalesce this native chunk only; never quadratic across the city.
		for surface: int in draw.mesh.get_surface_count():
			var arrays: Array=draw.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var count: int=indices.size() if not indices.is_empty() else vertices.size()
			for start: int in range(0,count,3):
				var points: Array[Vector3]=[]
				var up: Vector3=Vector3.ZERO
				for k: int in 3:
					var i: int=indices[start+k] if not indices.is_empty() else start+k
					points.append(pose*vertices[i]); up+=pose.basis*normals[i]
				if up.y<1.5: continue
				add_triangle(points)
		if not patches.is_empty():
			_coalesce()
			all_patches.append_array(patches)
			provenance.append({"owner":str(draw.get_path()),"mesh":str(draw.mesh.resource_path),"source":"actual imported upward asphalt triangles"})
	patches=all_patches
	_index()
	bind_usec=Time.get_ticks_usec()-started

static func area(poly: PackedVector2Array) -> float:
	var total: float=0.0
	var origin: Vector2=poly[0]
	for i: int in poly.size():
		var a: Vector2=poly[i]
		var b: Vector2=poly[(i+1)%poly.size()]
		var ax: float=float(a.x)-float(origin.x)
		var az: float=float(a.y)-float(origin.y)
		var bx: float=float(b.x)-float(origin.x)
		var bz: float=float(b.y)-float(origin.y)
		total+=ax*bz-bx*az
	return total*.5


static func bounds(poly: PackedVector2Array) -> Rect2:
	var result: Rect2=Rect2(poly[0],Vector2.ZERO)
	for point: Vector2 in poly: result=result.expand(point)
	return result

func add_triangle(points: Array[Vector3]) -> void:
	var a: Vector3=points[0]
	var ab: Vector3=points[1]-a
	var ac: Vector3=points[2]-a
	var determinant: float=ab.x*ac.z-ab.z*ac.x
	if absf(determinant)<1e-10: return
	var sx: float=(ab.y*ac.z-ab.z*ac.y)/determinant
	var sz: float=(ab.x*ac.y-ab.y*ac.x)/determinant
	var plane: Vector3=Vector3(sx,sz,a.y-sx*a.x-sz*a.z)
	var poly: PackedVector2Array=PackedVector2Array([Vector2(a.x,a.z),Vector2(points[1].x,points[1].z),Vector2(points[2].x,points[2].z)])
	if area(poly)<0.0: poly.reverse()
	patches.append({"poly":poly,"plane":plane,"bounds":bounds(poly)})

func _coalesce() -> void:
	# Merge only a common affine plane with a genuinely convex, gap-free union.
	# Candidate rounding never changes stored planes or vertices.
	var groups: Dictionary={}
	for patch: Dictionary in patches:
		var p: Vector3=patch.plane
		var key: Vector3i=Vector3i(roundi(p.x/EPS),roundi(p.y/EPS),roundi(p.z/EPS))
		groups.get_or_add(key,[]).append(patch)
	patches=[]
	for group: Array in groups.values():
		var changed := true
		while changed:
			changed=false
			for i: int in group.size():
				if changed: break
				for j: int in range(i+1,group.size()):
					var a: Dictionary=group[i]
					var b: Dictionary=group[j]
					if not (a.bounds as Rect2).grow(EPS).intersects(b.bounds,true): continue
					var joined: PackedVector2Array=a.poly.duplicate()
					joined.append_array(b.poly)
					var hull: PackedVector2Array=Geometry2D.convex_hull(joined)
					if hull.size()>1 and hull[0].is_equal_approx(hull[-1]): hull.remove_at(hull.size()-1)
					if hull.size()<3: continue
					var wanted: float=area(a.poly)+area(b.poly)
					if absf(absf(area(hull))-wanted)>1e-8: continue
					var same := true
					for point: Vector2 in joined:
						if absf(plane_height(a.plane,point)-plane_height(b.plane,point))>EPS: same=false; break
					if not same: continue
					if area(hull)<0.0: hull.reverse()
					group[i]={"poly":hull,"plane":a.plane,"bounds":bounds(hull)}
					group.remove_at(j); changed=true; break
		patches.append_array(group)

func _index() -> void:
	buckets.clear(); max_bucket=0
	for i: int in patches.size():
		var r: Rect2=patches[i].bounds
		for x: int in range(floori(r.position.x/CELL),floori(r.end.x/CELL)+1):
			for z: int in range(floori(r.position.y/CELL),floori(r.end.y/CELL)+1):
				var ids: Array=buckets.get_or_add(Vector2i(x,z),[])
				ids.append(i); max_bucket=maxi(max_bucket,ids.size())

static func plane_height(plane: Vector3, point: Vector2) -> float:
	return plane.x*point.x+plane.y*point.y+plane.z

static func contains(poly: PackedVector2Array, point: Vector2) -> bool:
	for i: int in poly.size():
		if (poly[(i+1)%poly.size()]-poly[i]).cross(point-poly[i]) < -EPS: return false
	return true

func winner(point: Vector2, nominal: float) -> int:
	var best: int=-1
	var height: float=nominal
	var ids: Array=buckets.get(Vector2i(floori(point.x/CELL),floori(point.y/CELL)),[])
	for i: int in ids:
		var patch: Dictionary=patches[i]
		if not (patch.bounds as Rect2).grow(EPS).has_point(point) or not contains(patch.poly,point): continue
		var y: float=plane_height(patch.plane,point)
		if y>height+EPS: height=y; best=i
	return best

func height(point: Vector2, nominal: float) -> float:
	var index: int=winner(point,nominal)
	return plane_height(patches[index].plane,point) if index>=0 else nominal

func up(point: Vector2, nominal: float, fallback: Vector3) -> Vector3:
	var index: int=winner(point,nominal)
	if index<0: return fallback
	var plane: Vector3=patches[index].plane
	return Vector3(-plane.x,1.0,-plane.y).normalized()

static func _clip(poly: PackedVector2Array, a: Vector2, b: Vector2, sign_: float) -> PackedVector2Array:
	var result: PackedVector2Array=PackedVector2Array()
	for i: int in poly.size():
		var p: Vector2=poly[i]
		var q: Vector2=poly[(i+1)%poly.size()]
		var dp: float=sign_*(b-a).cross(p-a)
		var dq: float=sign_*(b-a).cross(q-a)
		if dp>=0.0: result.append(p)
		if (dp<0.0 and dq>0.0) or (dq<0.0 and dp>0.0): result.append(p.lerp(q,dp/(dp-dq)))
	return result

func partition(poly: PackedVector2Array, nominal: Callable, profile: Array) -> Array[Dictionary]:
	var started: int=Time.get_ticks_usec()
	partition_calls+=1
	var pieces: Array[PackedVector2Array]=[poly]
	var ids: Dictionary={}
	var r: Rect2=bounds(poly)
	for x: int in range(floori(r.position.x/CELL),floori(r.end.x/CELL)+1):
		for z: int in range(floori(r.position.y/CELL),floori(r.end.y/CELL)+1):
			for i: int in buckets.get(Vector2i(x,z),[]): ids[i]=true
	var lines: Array[Array]=[]
	for i: int in ids:
		var patch: Dictionary=patches[i]
		if not (patch.bounds as Rect2).intersects(r,true): continue
		var active := false
		for p: Vector2 in patch.poly:
			if plane_height(patch.plane,p)>float(nominal.call(p))+EPS: active=true; break
		if not active: continue
		for j: int in patch.poly.size(): lines.append([patch.poly[j],patch.poly[(j+1)%patch.poly.size()]])
	for row: Array in profile:
		var x: float=float(row[0])
		if x>r.position.x+EPS and x<r.end.x-EPS: lines.append([Vector2(x,r.position.y),Vector2(x,r.end.y)])
	for line: Array in lines:
		var next: Array[PackedVector2Array]=[]
		for part: PackedVector2Array in pieces:
			var left: PackedVector2Array=_clip(part,line[0],line[1],1.0)
			var right: PackedVector2Array=_clip(part,line[0],line[1],-1.0)
			if left.size()>=3 and right.size()>=3 and absf(area(left))>1e-9 and absf(area(right))>1e-9:
				next.append(left); next.append(right)
			else: next.append(part)
		pieces=next
	var result: Array[Dictionary]=[]
	for part: PackedVector2Array in pieces:
		var center: Vector2=Vector2.ZERO
		for p: Vector2 in part: center+=p
		center/=float(part.size())
		result.append({"poly":part,"patch":winner(center,float(nominal.call(center)))})
	# Remove harmless within-chunk/neighbor seams when both sides have the
	# same affine bearing. Do not globally merge or bridge actual holes/steps.
	var merged := true
	while merged:
		merged=false
		for i: int in result.size():
			if merged: break
			for j: int in range(i+1,result.size()):
				var a: Dictionary=result[i]
				var b: Dictionary=result[j]
				if int(a.patch)<0 or int(b.patch)<0: continue
				var joined: PackedVector2Array=a.poly.duplicate()
				joined.append_array(b.poly)
				var same := true
				for point: Vector2 in joined:
					if absf(plane_height(patches[int(a.patch)].plane,point)-plane_height(patches[int(b.patch)].plane,point))>EPS: same=false; break
				if not same: continue
				var hull: PackedVector2Array=Geometry2D.convex_hull(joined)
				if hull.size()>1 and hull[0].is_equal_approx(hull[-1]): hull.remove_at(hull.size()-1)
				if absf(absf(area(hull))-absf(area(a.poly))-absf(area(b.poly)))>1e-8: continue
				if area(hull)<0: hull.reverse()
				result[i]={"poly":hull,"patch":a.patch}; result.remove_at(j); merged=true; break
	partition_usec+=Time.get_ticks_usec()-started
	return result
