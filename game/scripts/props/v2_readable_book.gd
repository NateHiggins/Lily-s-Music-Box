extends "res://scripts/props/v2_library_movable.gd"
## A binding opens at its authored featured gathering, without a reading panel.
const SERIF := preload("res://assets/fonts/eb_garamond/EBGaramond[wght].ttf")
const ITALIC := preload("res://assets/fonts/eb_garamond/EBGaramond-Italic[wght].ttf")
const HAND := preload("res://assets/fonts/courier_prime/CourierPrime-Regular.ttf")
const PrintMesh := preload("res://scripts/props/book_print_mesh.gd")
## A spread the player has opened wide enough to read grants world knowledge
## (design/ORISON_DIALOGUE_DRAFTS_2026-10-22.md section 3). Pages print at
## .04 rad; a reader holds the book open well past that.
const SPREAD_KNOWLEDGE := {"minutes": "minutes_read"}
const READ_OPENING := 0.6
const MIN_READING_DEPTH := .36
const READING_HALF_SPAN := .88
var stock: RefCounted
var title_id := "" # Physical stock_id may identify a distinct copy of this title.
var entry: Dictionary
var spread: Dictionary
var construction: Dictionary
var left: Node3D
var opening := 0.0
var _before_opening := 0.0
var _cover_blocked := false
var _left_solids: Array[CollisionShape3D] = []
var _group_solids: Dictionary = {}
var _cover_area: Area3D
var _cover_target: CollisionShape3D
## The gathering points the current cover halo was built from.
var _cover_source:=PackedVector3Array()
var _closed_solid: CollisionShape3D
var _native_draws: Array[MeshInstance3D] = []
var _spine: Node3D
var _print_surfaces: Array[Dictionary] = []
var _print_angle := -1.0
var printed_labels: Array[Label3D] = []
var _sheets: Array[Node3D] = []
var _pages_ready := false
var _print_ready := false
var _heading_font: FontVariation
var shelf_slot := -1
var _floating_camera := Transform3D.IDENTITY
var _floating_frames := 0
var _reading_projection_tangent := 0.0
var _optical_fit_pending := false
var _reading_target := Vector3.INF
var _reading_pickup_pose := Transform3D.IDENTITY
var _reading_pickup_exit := Vector3.ZERO
var _reading_pickup_opening := 0.0
var _reading_pickup_slot := -1
var _has_reading_pickup := false
var _read_in_inspection := false
var _reading_light_opening := INF
var _reading_light_faces: Array[Dictionary] = []
var valise_packed := false
## Read from the glove (ruling held_books_reading_20261125): a packed copy comes out
## only for the reading view. Its saved record stays the packed one meanwhile.
var hand_reading := false
var _hand_record: Dictionary = {}
var _hand_pose := Transform3D.IDENTITY

func requires_shelf_withdrawal() -> bool: return shelf_slot>=0

func pickup_centre() -> Vector3:
	return Vector3(float(construction.width)*.5,float(construction.height)*.5,0)

## Optional presentation target for the carried or actively inspected copy.
## Points/normals follow the same native profiles used by the printed surfaces.
func reading_light_target(aperture: Vector3) -> Vector3:
	if not is_inside_tree() or not is_visible_in_tree() or not aperture.is_finite() or left==null:return Vector3.INF
	var inspecting: bool=shelf.supports_inspected_stock(self)
	if not _held and not inspecting: return Vector3.INF
	var opened: bool=opening>.04
	if opened and (not _print_ready or _sheets.size()!=2):return Vector3.INF
	if opened and not (_sheets[0].is_visible_in_tree() and _sheets[1].is_visible_in_tree()):return Vector3.INF
	if _reading_light_opening!=opening:
		_reading_light_opening=opening;_reading_light_faces.clear()
		for side: String in (["left","right"] if opened else ["cover"]):
			var profile: Array=stock.surface_profile(stock_id+"__left_board",float(construction.thickness)*.5,opening) if side=="cover" else stock.page_profile(stock_id,side,opening)
			if profile.size()<2:continue
			var sample: Vector4=stock.sample_page(profile,float(construction.width)*.5)
			if not sample.is_finite() or absf(sample.z)<.000001:continue
			var frame: Transform3D=Transform3D.IDENTITY if side=="right" else left.transform
			var point: Vector3=frame*Vector3(sample.x,float(construction.height)*.55,sample.y)
			var normal: Vector3=(frame.basis.inverse().transposed()*Vector3(-sample.w/sample.z,0,1)*(-1. if side=="left" else 1.)).normalized()
			_reading_light_faces.append({"point":point,"normal":normal})
	var best:=Vector3.INF
	var facing:=0.
	var visible_centre:=Vector3.ZERO
	var visible_count:=0
	for face: Dictionary in _reading_light_faces:
		var point: Vector3=to_global(face.point)
		var toward: Vector3=aperture-point
		if not point.is_finite() or toward.length_squared()<.000001:continue
		var normal: Vector3=(global_basis.inverse().transposed()*Vector3(face.normal)).normalized()
		var alignment: float=normal.dot(toward.normalized())
		if inspecting and alignment>0.:
			visible_centre+=point
			visible_count+=1
		if alignment>facing:facing=alignment;best=point
	if visible_count==2: return visible_centre*.5
	return best

func begin_floating_view(camera_pose: Transform3D) -> void:
	_floating_camera=camera_pose
	_read_in_inspection=opening>=READ_OPENING
	var camera:=get_viewport().get_camera_3d()
	_reading_projection_tangent=tan(deg_to_rad(camera.fov*.5))
	freeze=true
	shelf_slot=-1
	_contact_mode(true)
	get_viewport().size_changed.connect(_queue_reading_fit)
	_queue_reading_fit()
	# Prepare hidden glyph streams while the supported view settles. Their
	# bounded slices do not sit on the first cover-drag input event.
	if not _pages_ready:_print_pages()

func end_floating_view() -> void:
	var viewport:=get_viewport()
	if viewport!=null and viewport.size_changed.is_connected(_queue_reading_fit):
		viewport.size_changed.disconnect(_queue_reading_fit)
	_reading_target=Vector3.INF
	_optical_fit_pending=false
	set_physics_process(false)
	if _closed_solid!=null: _contact_mode(shelf_slot>=0)

func _hold_target(camera_pose: Transform3D, centered: bool) -> Vector3:
	if centered and _reading_target.is_finite():
		return camera_pose*_reading_target
	return super._hold_target(camera_pose,centered)

func _queue_reading_fit() -> void:
	_reading_target=Vector3.INF
	_optical_fit_pending=opening>=READ_OPENING
	if opening>=READ_OPENING:
		var bounds:=AABB()
		var first:=true
		for solid: CollisionShape3D in _solids:
			var hull:=solid.shape as ConvexPolygonShape3D
			for vertex: Vector3 in hull.points:
				var point:=solid.transform*vertex
				bounds=AABB(point,Vector3.ZERO) if first else bounds.expand(point)
				first=false
		if not first:
			var camera:=get_viewport().get_camera_3d()
			var view_size:=get_viewport().get_visible_rect().size
			var aspect:=maxf(view_size.x,1.)/maxf(view_size.y,1.)
			var tangent:=_reading_projection_tangent
			var vertical:=tangent if camera.keep_aspect==Camera3D.KEEP_HEIGHT else tangent/aspect
			var half_frustum:=Vector2(vertical*aspect,vertical)
			# The shoulder station leaves the centre clear. Keep a screen
			# margin and a little clearance beyond the standing capsule.
			var fit_depth:=Vector2(bounds.size.x,bounds.size.y)/(2.*READING_HALF_SPAN*half_frustum)
			var minimum:=maxf(camera.near+.02,MIN_READING_DEPTH)
			var lamp:=camera.get_parent().get("flashlight") as SpotLight3D
			if is_instance_valid(lamp):
				var aperture:=_floating_camera.affine_inverse()*lamp.global_position
				minimum=maxf(minimum,-aperture.z+.05)
			var depth:=maxf(minimum,maxf(fit_depth.x,fit_depth.y))
			var centre:=bounds.get_center()
			_reading_target=Vector3(-centre.x,-centre.y,-depth-bounds.end.z)
	_floating_frames=0
	set_physics_process(true)

func _physics_process(_delta: float) -> void:
	if _held: return
	var before:=global_transform
	hold_pose(_floating_camera,true)
	_floating_frames+=1
	# The sweep has already advanced to a clear pose. Repeating a blocked
	# approach keeps pushing into the same contact and can make the book slide.
	if _hold_blocked or global_transform.is_equal_approx(before) or _floating_frames>=180:
		set_physics_process(false)

## The physical sweep decides the supported pose. The inspection owner may
## then fit its projection from that same eye without another physical move.
func reading_optical_fit(camera: Camera3D) -> Dictionary:
	if not _optical_fit_pending or _held or is_physics_processing() or opening<READ_OPENING:
		return {}
	_optical_fit_pending=false
	var points:=PackedVector3Array()
	var minimum_slope:=Vector2(INF,INF)
	var maximum_slope:=Vector2(-INF,-INF)
	var camera_inverse:=_floating_camera.affine_inverse()
	for solid: CollisionShape3D in _solids:
		var hull:=solid.shape as ConvexPolygonShape3D
		for vertex: Vector3 in hull.points:
			var point: Vector3=camera_inverse*(solid.global_transform*vertex)
			if point.z>=-camera.near: return {}
			points.append(point)
			var slope:=Vector2(point.x,point.y)/-point.z
			minimum_slope=minimum_slope.min(slope)
			maximum_slope=maximum_slope.max(slope)
	if points.is_empty(): return {}
	var centre: Vector2=(minimum_slope+maximum_slope)*.5
	var view_axis:=Vector3(centre.x,centre.y,-1.).normalized()
	var framing_basis:=Basis(Quaternion(Vector3.FORWARD,view_axis))
	var frame_inverse:=framing_basis.transposed()
	var angular_radius:=Vector2.ZERO
	for point: Vector3 in points:
		var local_point: Vector3=frame_inverse*point
		if local_point.z>=-camera.near: return {}
		angular_radius=angular_radius.max(Vector2(local_point.x,local_point.y).abs()/-local_point.z)
	var view_size:=get_viewport().get_visible_rect().size
	var aspect:=maxf(view_size.x,1.)/maxf(view_size.y,1.)
	var half_angle_tangent:=maxf(angular_radius.x/aspect,angular_radius.y)/READING_HALF_SPAN
	if camera.keep_aspect==Camera3D.KEEP_WIDTH: half_angle_tangent*=aspect
	return {"basis":_floating_camera.basis*framing_basis,
		"fov":clampf(rad_to_deg(2.*atan(half_angle_tangent)),8.,100.)}


func park_in_slot(index: int, pose: Transform3D) -> void:
	shelf_slot=index
	transform=pose
	linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	_rest_until=-1
	freeze=true;sleeping=true
	_contact_mode(true)

func start_at_rest() -> void:
	if shelf_slot>=0:
		freeze=true;sleeping=true
		return
	super.start_at_rest()

func _ready() -> void:
	super._ready()
	set_physics_process(false)
	set_meta("library_stock_id",stock_id)
	if title_id.is_empty(): title_id=stock_id
	construction=stock.data.books[stock_id]
	spread=stock.spreads[title_id]
	mass=maxf(.025,float(construction.width)*float(construction.height)*float(construction.thickness)*650.)
	left=Node3D.new()
	left.name="OpeningGathering"
	left.set_meta("library_stock_id",stock_id)
	add_child(left)
	for identity: String in construction.parts:
		var part: Dictionary=stock.data.parts[identity]
		var moving: bool=str(part.role)=="left"
		if not part.has("render_surface") or bool(part.render_surface): _native_draws.append(stock.draw(left if moving else self,identity))
	for role: String in stock.gathering_hulls[stock_id]:
		var shape:=CollisionShape3D.new();shape.name=role+"GatheringSolid";shape.shape=stock.gathering_hulls[stock_id][role]
		shape.transform=stock.gathering_poses[stock_id][role]
		add_child(shape);_solids.append(shape);_group_solids[role]=shape
		if role=="left": _left_solids.append(shape)
	_closed_solid=CollisionShape3D.new();_closed_solid.name="ClosedBindingSolid"
	_closed_solid.shape=stock.closed_hulls[stock_id];_closed_solid.transform=stock.closed_poses[stock_id]
	add_child(_closed_solid)
	_contact_mode(freeze)
	_spine=Node3D.new();_spine.name="BindingImprint";add_child(_spine)
	_print()
	_cover_area=preload("res://scripts/props/manipulation_area.gd").install(left,cover_grip)
	for child: Node in _cover_area.get_children(): child.free()
	_cover_target=CollisionShape3D.new();_cover_target.name="AcceptedGatheringTarget";_cover_area.add_child(_cover_target)
	_sync_cover_target()
	_corner("ManipulateSpine",.82,Vector3.UP)
	_corner("RollForeedge",.16,Vector3.BACK)

func _sync_cover_target() -> void:
	# A 1 mm picking halo follows the accepted physical gathering. It wins
	# the ray-depth tie against the book body without selecting another part.
	var source: PackedVector3Array=_group_solids.left.shape.points
	# Arranging a shelf hands back the same closed gathering. Its halo is
	# already built from these points, so only the pose is refreshed; a new
	# hull for every book cost about 1.5 s of startup.
	if _cover_target.shape!=null and source==_cover_source:
		_cover_target.transform=left.transform.affine_inverse()*_group_solids.left.transform
		return
	_cover_source=source
	var points: PackedVector3Array=source.duplicate()
	var extent:=Vector3.ZERO
	for point: Vector3 in points: extent=extent.max(point.abs())
	var scale:=Vector3.ONE+Vector3.ONE*.001/extent.max(Vector3.ONE*.00001)
	# Keep the sewn/spine edge exact. Inflating this axis puts the cover's
	# picking halo ahead of a thin paperback spine and steals its pickup grip.
	scale.x=1.
	for index in points.size(): points[index]*=scale
	var target:=ConvexPolygonShape3D.new();target.points=points;target.margin=0.
	_cover_target.shape=target
	_cover_target.transform=left.transform.affine_inverse()*_group_solids.left.transform

func _corner(label: String, fraction: float, axis: Vector3) -> void:
	var target:=preload("res://scripts/props/manipulation_area.gd").new() as Area3D
	target.name=label
	target.provider=func():return turn_grip(axis) if label!="ManipulateSpine" and shelf.supports_inspected_stock(self) else grip()
	target.collision_layer=1;target.collision_mask=0;target.monitoring=false
	target.add_to_group("functional_interaction_areas")
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(.010,float(construction.height)*.13,.004)
	shape.shape=box
	shape.position=Vector3(-.0043,float(construction.height)*fraction,float(construction.thickness)*.5+.006)
	target.add_child(shape)
	add_child(target)

func _letter(parent: Node3D, label: String, text: String, at: Vector3, width: float, em: float, colour: Color) -> Label3D:
	var result:=Label3D.new()
	result.name=label;result.text=text
	if _heading_font==null:
		_heading_font=FontVariation.new();_heading_font.base_font=SERIF;_heading_font.variation_opentype={"wght":600.}
	result.font=HAND if str(construction.binding)=="lace pamphlet" or (str(stock.data.books[title_id].layout)=="ledger" and (label.begins_with("Body") or label=="Chapter")) else (ITALIC if label.begins_with("Annotation") else (_heading_font if label in ["Chapter","CoverTitle"] else SERIF))
	result.font_size=40;result.pixel_size=em/40.
	result.width=width/result.pixel_size
	result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	result.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	result.outline_size=0;result.modulate=colour
	result.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	result.shaded=true;result.double_sided=false;result.no_depth_test=false
	result.alpha_cut=Label3D.ALPHA_CUT_DISCARD;result.alpha_scissor_threshold=.4
	result.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE_AND_TO_ONE;result.alpha_antialiasing_edge=.15
	result.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	result.visibility_range_end=2.5
	result.position=at
	parent.add_child(result)
	_matte_letter.call_deferred(result)
	printed_labels.append(result)
	return result

func _matte_letter(label: Label3D) -> void:
	# Label3D creates privately owned glyph materials with specular=.5. That
	# dielectric highlight washes black ink out under the close carried lamp.
	# Keep diffuse lighting/depth and font-owned MSDF; make the ink matte.
	var mesh_rid:=label.get_base()
	for surface in RenderingServer.mesh_get_surface_count(mesh_rid):
		var glyph:=RenderingServer.mesh_surface_get_material(mesh_rid,surface)
		RenderingServer.material_set_param(glyph,"specular",0.)

func _print() -> void:
	var width:=float(construction.width)
	var height:=float(construction.height)
	var thickness:=float(construction.thickness)
	var foil:=Color.BLACK if str(construction.get("opening_style","hardback"))!="hardback" else (Color(.12,.085,.05) if str(construction.material)=="paper" else Color(.73,.64,.42))
	_letter(left,"CoverTitle",str(entry.title),Vector3(.013,height*.76,thickness*.5+.00006),width-.026,.006,foil)
	var edition: Dictionary=stock.data.books[title_id]
	if not str(edition.subtitle).is_empty():
		_letter(left,"CoverSubtitle",str(edition.subtitle),Vector3(.013,height*.51,thickness*.5+.00006),width-.026,.0032,foil)
	_letter(left,"CoverPublisher",str(stock.data.publishers[str(edition.publisher)].name),Vector3(.013,height*.105,thickness*.5+.00006),width-.026,.0024,foil)
	_letter(left,"CoverAuthor",str(entry.author),Vector3(.013,height*.37,thickness*.5+.00006),width-.026,.0042,foil)
	_letter(left,"Edition",str(entry.year),Vector3(.013,height*.20,thickness*.5+.00006),width-.026,.0038,foil)
	if thickness>.01:
		for row in [["SpineTitle",str(entry.title),thickness*.13,.0045],["SpineAuthor",str(entry.author),-thickness*.20,.0028]]:
			var measure:=SERIF.get_string_size(str(row[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,40).x
			var em:=minf(float(row[3]),(height-.025)*40./maxf(measure,1.))
			var label:=_letter(_spine,str(row[0]),str(row[1]),Vector3(-minf(.0012,float(stock.data.formats[str(stock.data.books[title_id].format)].cover_m)*.85)-.00006,.012,float(row[2])),height-.024,em,foil)
			label.rotation=Vector3(0,-PI*.5,PI*.5)
func _print_pages() -> void:
	_pages_ready=true
	var edition: Dictionary=stock.data.books[title_id]
	var layout: Dictionary=stock.data.publication_layouts[str(edition.layout)]
	var publisher: Dictionary=stock.data.publishers[str(edition.publisher)]
	var width:=float(construction.width);var height:=float(construction.height)
	var margin:=width*float(layout.margin_fraction);var measure:=width-2.*margin
	var ink:=Color.BLACK;var style:=str(edition.layout)
	var em:=float(layout.body_em_m)
	var design: Dictionary=stock.data.page_designs[title_id]
	var facing_plate: bool=spread.right.has("illustration")
	for side: String in ["left","right"]:
		var parent: Node3D=left if side=="left" else self
		var sheet:=Node3D.new();sheet.name=side.capitalize()+"PrintedSpread"
		sheet.visible=false
		parent.add_child(sheet);_sheets.append(sheet)
		if side=="left": sheet.transform=Transform3D(Basis(Vector3.UP,PI),Vector3(width,0,float(construction.left_page_z)))
		else: sheet.position.z=float(construction.right_page_z)
		var content: Dictionary=spread[side]
		_letter(sheet,"RunningTitle",str(entry.author) if side=="left" else str(entry.title),Vector3(margin,height*.955,.00003),measure,.0026,ink)
		var rule: MeshInstance3D=stock.draw(sheet,str(stock.data.typography.running_rule))
		rule.position=Vector3(width*.5,height*.917,.00003)
		# Print measure is a page-layout decision. The PBR metre coordinates
		# are rebuilt with the ink mesh, rather than stretching native paper.
		rule.set_meta("print_width",measure)
		var chapter:=_letter(sheet,"Chapter",str(content.heading).to_upper() if style in ["manual","reference","ledger"] else str(content.heading),Vector3(margin,height*.855,.00003),measure,.0048,ink)
		if style in ["fiction","verse","illustrated"]:
			chapter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;chapter.position.x=width*.5
		var folio:=_letter(sheet,"PageNumber",str(int(spread.page)+(1 if side=="right" else 0)),Vector3(width*.5,.015,.00003),.025,.0028,ink)
		folio.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if content.has("illustration"):
			var illustration: Dictionary=stock.data.illustrations[str(content.illustration)]
			var plate:=stock.draw(sheet,str(illustration.part)) as MeshInstance3D
			var maximum_height:=minf(height*float(layout.plate_fraction),height*.775-.045)
			var scale_width:=minf(measure,minf(float(illustration.width),maximum_height*float(illustration.width)/float(illustration.height)))
			var print_height:=float(illustration.height)*scale_width/float(illustration.width)
			plate.position=Vector3(width*.5,height*.775-print_height*.5,.00004)
			plate.set_meta("print_width",scale_width)
			plate.set_meta("printed_illustration",str(content.illustration))
			plate.set_meta("declared_print_width",scale_width)
			plate.set_meta("declared_print_height",print_height)
			var bottom:=plate.position.y-print_height*.5-.008
			var caption:=_letter(sheet,"PlateCaption",str(design.get("caption",content.heading)),Vector3(margin,bottom,.00003),measure,.0031,ink)
			caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;caption.position.x=width*.5

		else:
			var columns:=int(layout.columns);var gap:=.006
			var body_floor:=height*.735
			var words:=str(content.body).split(" ",false)
			for column in columns:
				var start:=floori(float(words.size())*column/columns);var end:=floori(float(words.size())*(column+1)/columns)
				var text:=str(content.body) if columns==1 else " ".join(words.slice(start,end))
				var column_width: float=(measure-gap*(columns-1))/columns
				var body:=_letter(sheet,"BodyText" if columns==1 else "BodyColumn%d"%column,text,Vector3(margin+column*(column_width+gap),height*.735,.00003),column_width,em,ink)
				if style=="verse": body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				body_floor=minf(body_floor,body.position.y-body.font.get_multiline_string_size(body.text,HORIZONTAL_ALIGNMENT_LEFT,body.width,body.font_size).y*body.pixel_size)
			if side=="left" and facing_plate:
				_letter(sheet,"AnnotationHeading",str(design.annotation_heading),Vector3(margin,body_floor-.009,.00003),measure,.0028,ink)
				_letter(sheet,"AnnotationText",str(spread.right.body),Vector3(margin,body_floor-.018,.00003),measure,em*.9,ink)
		if side=="left":
			_letter(sheet,"Publisher",str(publisher.name)+" - "+str(publisher.place),Vector3(margin,.028,.00003),measure,.0023,ink)
	_capture_print.call_deferred()

func _capture_print() -> void:
	preload("res://scripts/props/book_print_preparation.gd").prepare(weakref(self))

func _warp_print() -> void:
	if not _print_ready:return
	if _print_surfaces.is_empty(): return
	if is_equal_approx(_print_angle,opening): return
	_print_angle=opening
	var profiles: Dictionary={}
	var samples: Dictionary={"left":{},"right":{},"cover_left":{}}
	for side: String in ["left","right"]: profiles[side]=stock.page_profile(stock_id,side,opening)
	if str(construction.get("opening_style","hardback"))!="hardback": profiles.cover_left=stock.surface_profile(stock_id+"__left_board",float(construction.thickness)*.5,opening)
	for printed: Dictionary in _print_surfaces:
		var node: Node3D=printed.node
		var side: String=printed.side
		var face_z:=float(printed.face_z)
		var mesh: RID=printed.mesh
		RenderingServer.mesh_clear(mesh)
		for surface: Dictionary in printed.surfaces:
			var inverse: Transform3D=surface.inverse
			var reference_points: PackedVector3Array=surface.reference_points
			var reference_normals: PackedVector3Array=surface.reference_normals
			var reference_tangents: PackedVector3Array=surface.reference_tangents
			var sample_keys: PackedInt32Array=surface.sample_keys
			var sample_cache: Dictionary=samples[side]
			var arrays: Array=surface.arrays.duplicate()
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var tangents: PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			for index in vertices.size():
				var point: Vector3=reference_points[index]
				var key: int=sample_keys[index]
				if not sample_cache.has(key):sample_cache[key]=stock.sample_page(profiles[side],point.x)
				var sample: Vector4=sample_cache[key]
				point=Vector3(sample.x,point.y,sample.y+point.z-face_z)
				vertices[index]=inverse*point
				if normals.size()>index:
					var normal: Vector3=reference_normals[index];normal.x=(normal.x-sample.w*normal.z)/sample.z
					normals[index]=(inverse.basis*normal).normalized()
				if tangents.size()>index*4+2:
					var tangent: Vector3=reference_tangents[index];tangent.z+=sample.w*tangent.x;tangent.x*=sample.z
					tangent=(inverse.basis*tangent).normalized()
					for axis in 3: tangents[index*4+axis]=tangent[axis]
			arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
			if not tangents.is_empty(): arrays[Mesh.ARRAY_TANGENT]=tangents
			RenderingServer.mesh_add_surface_from_arrays(mesh,RenderingServer.PRIMITIVE_TRIANGLES,arrays)
			var material: RID=surface.material
			if node is Label3D:
				var surface_index:=RenderingServer.mesh_get_surface_count(mesh)-1
				material=RenderingServer.mesh_surface_get_material(node.get_base(),surface_index)
			RenderingServer.mesh_surface_set_material(mesh,RenderingServer.mesh_get_surface_count(mesh)-1,material)
		RenderingServer.instance_set_base(printed.instance,mesh)

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		for printed: Dictionary in _print_surfaces: RenderingServer.free_rid(printed.mesh)

func _claim(tag: String) -> bool:
	if valise_packed: return false
	var outside_inspection: bool=tag=="body" and not shelf.supports_inspected_stock(self)
	if not super._claim(tag): return false
	if outside_inspection and not hand_reading:
		_reading_pickup_pose=transform
		_reading_pickup_exit=get_parent_node_3d().to_local(_pickup_exit)
		_reading_pickup_opening=opening
		_reading_pickup_slot=shelf_slot
		_has_reading_pickup=true
	_contact_mode(true)
	if tag in ["body","turn"]: shelf_slot=-1
	if tag=="body" and shelf.supports_inspected_stock(self):set_physics_process(false)
	_before_opening=opening
	_cover_blocked=false
	return true

func _release() -> void:
	if valise_packed:
		_held=false;_hand_tag=""
		shelf.release_library_hand(self,false)
		return
	var changed:=not is_equal_approx(opening,_before_opening)
	var refit: bool=changed and _hand_tag=="cover" and shelf.supports_inspected_stock(self)
	super._release()
	if shelf_slot<0 and not hand_reading: shelf.try_place_book(self)
	if shelf_slot>=0: freeze=true;sleeping=true
	_contact_mode(freeze)
	if refit and shelf_slot<0: _queue_reading_fit()
	if changed: shelf.library_stock_changed(self)

## Off the reading view a click works the case and hand: a closed copy goes into
## them, or the book in the hand comes back to this shelf (held_books_reading_20261125).
## A closed copy stays in place if the case cannot take it.
func manipulation_target(_hit: Dictionary) -> Dictionary:
	if hand_reading or shelf.supports_inspected_stock(self) or not shelf.has_method("hand_target"): return grip()
	var hand: Dictionary=shelf.hand_target(self)
	return hand if not hand.is_empty() else grip()

func cover_grip() -> Dictionary:
	if not shelf.supports_inspected_stock(self):return manipulation_target({})
	return {"owner":shelf,"part":left,"frame":self,"kind":"hinge","axis":Vector3.DOWN,
		"minimum":0.,"maximum":PI,"minimum_lever":.025,
		"constraint_feedback":func(): return "blocked" if _cover_blocked else "",
		"change_origin":func(): return global_position,
		"read":func(): return opening,
		"write":func(value: float):
			if _held and _hand_tag=="cover": _open(value),
		"begin":func(): return _claim("cover"),
		"owns":func(): return _held and _hand_tag=="cover",
		"end":_release}

func _open(proposed: float) -> void:
	if not is_finite(proposed): return
	_cover_blocked=false
	var target:=clampf(proposed,0.,PI)
	var steps:=maxi(1,ceili(absf(target-opening)/.02))
	var before:=opening
	var accepted:=before
	var accepted_groups: Dictionary={}
	for index in range(1,steps+1):
		var angle:=lerpf(before,target,float(index)/steps)
		var groups: Dictionary=stock.posed_gatherings(stock_id,angle)
		var clear:=true
		for role: String in groups:
			var query:=PhysicsShapeQueryParameters3D.new()
			query.shape=groups[role].shape
			query.transform=global_transform*groups[role].pose
			query.exclude=[get_rid()];query.margin=.00001;query.collision_mask=collision_mask
			if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): clear=false;break
		if not clear:
			_cover_blocked=true;break
		accepted=angle;accepted_groups=groups
	# Queries use absolute proposed native hulls and exclude this body. Preserve
	# every sweep step, then update glyphs, render weights and contacts once.
	if not accepted_groups.is_empty(): _apply_opening(accepted,accepted_groups)
	if opening>=READ_OPENING and shelf.supports_inspected_stock(self):
		_read_in_inspection=true
	note_spread_read(title_id,opening)

static func note_spread_read(title: String, angle: float) -> bool:
	if angle<READ_OPENING or not SPREAD_KNOWLEDGE.has(title): return false
	return RealityState.grant_knowledge(str(SPREAD_KNOWLEDGE[title]))

func _apply_opening(value: float, groups: Dictionary={}) -> void:
	opening=value
	left.transform=stock.left_pose(stock_id,opening)
	var weights: PackedFloat32Array=stock.opening_weights(opening)
	for draw: MeshInstance3D in _native_draws:
		for key in draw.get_blend_shape_count(): draw.set_blend_shape_value(key,weights[key])
	if groups.is_empty(): groups=stock.posed_gatherings(stock_id,opening)
	for role: String in groups:
		var solid: CollisionShape3D=_group_solids[role]
		solid.shape=groups[role].shape;solid.transform=groups[role].pose
	_contact_mode(freeze)
	if _cover_target!=null:
		_sync_cover_target()
	if construction.has("spine_frames"):
		var step:=clampf(opening,0.,PI)*8./PI;var low:=floori(step);var high:=mini(low+1,8)
		var a: Array=construction.spine_frames[low];var b: Array=construction.spine_frames[high]
		var first:=Transform3D(Basis(Quaternion(a[3],a[4],a[5],a[6])),Vector3(a[0],a[1],a[2]))
		var second:=Transform3D(Basis(Quaternion(b[3],b[4],b[5],b[6])),Vector3(b[0],b[1],b[2]))
		_spine.transform=first.interpolate_with(second,step-low)
	if opening>.04 and not _pages_ready: _print_pages()
	for sheet: Node3D in _sheets: sheet.visible=opening>.04 and _print_ready
	_warp_print()

func _contact_mode(compact: bool) -> void:
	# The combined envelope is cheap for hand sweeps. Godot's dynamic solver
	# jitters on this densely sampled convex hull; released stock uses the
	# original three native physical groups, which settle without forced sleep.
	var closed:=compact and is_zero_approx(opening)
	_closed_solid.disabled=not closed
	_solids.clear()
	if closed: _solids.append(_closed_solid)
	for solid: CollisionShape3D in _group_solids.values():
		solid.disabled=closed
		if not closed: _solids.append(solid)

func should_return_after_reading() -> bool:
	return _has_reading_pickup and _read_in_inspection and shelf_slot<0

func return_after_reading() -> void:
	if not should_return_after_reading(): return
	_has_reading_pickup=false
	var slot:=_reading_pickup_slot
	if slot>=0 and not shelf.book_slot_is_free(slot,self): return
	var collection:=get_parent_node_3d()
	var source_pose: Transform3D=shelf.book_slots[slot] if slot>=0 else _reading_pickup_pose
	var pose:=collection.global_transform*source_pose
	var groups: Dictionary=stock.posed_gatherings(stock_id,_reading_pickup_opening)
	var contacts:=groups.values()
	if slot>=0 and is_zero_approx(_reading_pickup_opening):
		contacts=[{"shape":_closed_solid.shape,"pose":_closed_solid.transform}]
	var path: Array[Vector3]=[]
	if slot>=0: path.append(collection.to_global(_reading_pickup_exit))
	path.append(pose.origin+Vector3.UP*.004)
	path.append(pose.origin)
	# The folded spine can intersect the reader even when the spread clears
	# their capsule. Preflight a retreat to the ordinary viewing station before
	# folding in that case. A blocked return leaves the current body to settle.
	if not _reading_return_is_clear(global_position,pose.basis,contacts,path) \
			and not _reading_return_via_view_station(pose.basis,contacts,path):
		return
	global_transform=pose
	_apply_opening(_reading_pickup_opening,groups)
	linear_velocity=Vector3.ZERO
	angular_velocity=Vector3.ZERO
	if slot>=0: park_in_slot(slot,source_pose)
	else: freeze=true
	_contact_mode(freeze)
	shelf.library_stock_changed(self)

func _reading_return_via_view_station(orientation: Basis, contacts: Array, path: Array[Vector3]) -> bool:
	var retreat:=super._hold_target(_floating_camera,true)
	var open_contacts: Array=[]
	for solid: CollisionShape3D in _solids:
		open_contacts.append({"shape":solid.shape,"pose":solid.transform})
	var retreat_path: Array[Vector3]=[retreat]
	return _reading_return_is_clear(global_position,global_basis,open_contacts,retreat_path) \
		and _reading_return_is_clear(retreat,orientation,contacts,path)

func _reading_return_is_clear(origin: Vector3, orientation: Basis, contacts: Array, path: Array[Vector3]) -> bool:
	var space:=get_world_3d().direct_space_state
	for group: Dictionary in contacts:
		var query:=PhysicsShapeQueryParameters3D.new()
		query.shape=group.shape
		query.exclude=_query_exclusions()
		query.collision_mask=collision_mask
		var start:=origin
		for goal: Vector3 in path:
			query.motion=Vector3.ZERO
			query.transform=Transform3D(orientation,start)*group.pose
			if not space.intersect_shape(query,1).is_empty(): return false
			query.motion=goal-start
			if query.motion.length_squared()>1e-10:
				var fractions:=space.cast_motion(query)
				if fractions.size()!=2 or fractions[0]<.9999: return false
			start=goal
		query.motion=Vector3.ZERO
		query.transform=Transform3D(orientation,start)*group.pose
		if not space.intersect_shape(query,1).is_empty(): return false
	return true

func book_snapshot() -> Dictionary:
	if hand_reading: return _hand_record.duplicate(true)
	return {"body":stock_snapshot(),"opening":opening,"slot":shelf_slot}


## The packed copy comes out at the glove's hold for the reading view.
func begin_hand_reading(pose: Transform3D) -> void:
	_hand_record=book_snapshot()
	_hand_pose=transform
	set_valise_packed(false)
	hand_reading=true
	shelf_slot=-1
	global_transform=pose
	_contact_mode(true)


## Closed again and back in the case, at the pose its record keeps.
func finish_hand_reading() -> void:
	if not hand_reading: return
	_apply_opening(0.)
	transform=_hand_pose
	hand_reading=false
	_hand_record={}
	set_valise_packed(true)
	_contact_mode(true)


## A closed copy drawn for a hand: the binding's own draws, spine and cover print in
## the book's frame. The packed body stays the record; this is only what is seen.
func hand_visual() -> Node3D:
	var held := Node3D.new()
	held.name = "HeldBook_" + stock_id
	var frame := global_transform.affine_inverse()
	for original: MeshInstance3D in _native_draws:
		var draw := original.duplicate(0) as MeshInstance3D
		held.add_child(draw)
		draw.transform = frame * original.global_transform
	if _spine != null:
		var imprint := _spine.duplicate(0) as Node3D
		held.add_child(imprint)
		imprint.transform = frame * _spine.global_transform
	for original: Label3D in printed_labels:
		if original.get_parent() != left:
			continue
		var label := original.duplicate(0) as Label3D
		held.add_child(label)
		label.transform = frame * original.global_transform
		_matte_letter.call_deferred(label)
	return held

func set_valise_packed(packed: bool) -> void:
	valise_packed=packed
	visible=not packed
	process_mode=Node.PROCESS_MODE_DISABLED if packed else Node.PROCESS_MODE_INHERIT
	if packed:
		_has_reading_pickup=false
		_read_in_inspection=false
		_rest_until=-1
		freeze=true
		linear_velocity=Vector3.ZERO
		angular_velocity=Vector3.ZERO
		sleeping=true


func valise_snapshot(pose: Transform3D) -> Dictionary:
	var point := pose.origin
	var q := pose.basis.get_rotation_quaternion().normalized()
	return {"opening":0.0, "slot":-1, "body":{
		"position":[point.x,point.y,point.z], "rotation":[q.x,q.y,q.z,q.w],
		"velocity":[0.0,0.0,0.0], "spin":[0.0,0.0,0.0], "sleeping":true}}


func valise_exit_is_clear(pose: Transform3D) -> bool:
	var query := _shape_query(_closed_solid,pose)
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


func draw_in_valise(parent: Node3D) -> void:
	var flat := Node3D.new()
	parent.add_child(flat)
	flat.rotation.x = -PI * 0.5
	var underside := INF
	for point: Vector3 in _closed_solid.shape.points:
		underside = minf(underside, (_closed_solid.transform * point).z)
	flat.position = Vector3(-float(construction.width) * 0.5, 0.0015 - underside, float(construction.height) * 0.5)
	for original: MeshInstance3D in _native_draws:
		var draw := original.duplicate(0) as MeshInstance3D
		flat.add_child(draw)
		draw.transform = global_transform.affine_inverse() * original.global_transform
	var imprint := _spine.duplicate(0) as Node3D
	flat.add_child(imprint)
	for original: Label3D in printed_labels:
		if original.get_parent() != left:
			continue
		var label := original.duplicate(0) as Label3D
		flat.add_child(label)
		label.transform = global_transform.affine_inverse() * original.global_transform
		_matte_letter.call_deferred(label)


static func valid_book(value: Variant) -> bool:
	return value is Dictionary and value.size() in [2,3] and valid_stock(value.get("body")) \
		and (not value.has("slot") or (typeof(value.slot) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value.slot)) and value.slot>=-1 and float(value.slot)==floorf(float(value.slot)))) \
		and typeof(value.get("opening")) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value.opening)) \
		and float(value.opening)>=0. and float(value.opening)<=PI

func restore_book(value: Dictionary) -> void:
	hand_reading=false
	_hand_record={}
	_has_reading_pickup=false
	_read_in_inspection=false
	end_floating_view()
	shelf_slot=-1
	freeze=true
	_apply_opening(float(value.opening))
	restore_stock(value.body)
	shelf_slot=int(value.get("slot",-1))
	if shelf_slot>=0: park_in_slot(shelf_slot,shelf.book_slots[shelf_slot])
	elif not value.has("slot"): shelf.try_place_book(self)
	_contact_mode(freeze)
	if not freeze and bool(value.body.sleeping): start_at_rest()
