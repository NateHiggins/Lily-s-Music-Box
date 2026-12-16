extends CanvasLayer
const ViewInput = preload("res://showcase/input_device.gd")

## The same two cel rigs through every camera cut. Screen-space blocking keeps
## the telescope's variable lens and the director's cameras out of the IK.
const Hose := preload("res://scripts/player/first_person_hose_arm.gd")
const Street := preload("res://showcase/street.gd")
const Bar := preload("res://showcase/bar.gd")
var demo: Node
var jam_part: Node
var camera := Camera3D.new()
var view := SubViewport.new()
var arms: Array[Hose] = []
var time := 0.0
var stride := 0.0
var counter_lower := 0.0
var last_step := Vector3.INF
var walking := 0.
var idle := 0.0
var gesture := ""
var age := 0.0
var takes := {}
var alternate := false
var lens_fov := 0.
var focus_turn := 0.
var prop_action := ""
var prop_age := 0.
var prop_out := 0.
var prop_anchor := Vector2.ZERO
var prop_transform := Transform2D.IDENTITY
var prop_smear := 0.
# The wrist axis points down the hose. Upright props sit in the palm,
# a half turn from the unoccupied hand's dorsal presentation.
const PALM_IN := 1.4 - PI
const PROPS := ["wind","umbrella","inspect"]
var roll := [0., 0.]
var point := [0., 0.]
var greeted := false
var wave_after := 0.
var noticed_guest := false
var speaker := ""
var previous := Vector3.ZERO
var sway := Vector2.ZERO
var spring_velocity := Vector2.ZERO
const DART_PINCH := [0., .77, 1.50, .78, 1.65, .88]
const DART_RELEASE := [.18, .14, .65, .38, .95, .44]
const DART_FAN := [.07, 0., .08, 0., .17, 0.]
const TAP_OFFSETS := [0., 3., 5.]
const SHOCK := [1.32, 1.12, 1.12, .90, 1.04, 1.]
const IMPACT := [.68, .68, .80, 1.19, 1.08, .94, 1.]
var prop := Node2D.new()
var overlay := TextureRect.new()
var pin := Vector3.INF
var coping_contact := false
var contact := Vector2.ZERO
var push_hand := 1


func setup(route: Node) -> void:
	demo = route
	layer = 179 # The reader draws its own split grip around the paper.
	process_priority = 60
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	_resize()
	get_viewport().size_changed.connect(_resize)
	camera.fov = 76.
	view.add_child(camera)
	overlay.texture = view.get_texture()
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prop)
	prop.draw.connect(_draw_prop)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The base export is frozen. Load the new skin once, sharing its mesh
	# between the mirrored skeletons without changing the campaign's rig.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes("res://showcase/ink_glove.glb")
	var model: Node3D
	if document.append_from_buffer(bytes, "", state) == OK:
		model = document.generate_scene(state) as Node3D
	if not model:
		push_error("Cannot decode showcase ink glove")
	for side in [-1., 1.]:
		var mount := Node3D.new()
		camera.add_child(mount)
		mount.scale.x = -side
		var arm := Hose.new()
		mount.add_child(arm)
		var skin := model.duplicate() as Node3D if model else null
		if arm.bind(self, skin):
			if skin: _paint(skin)
			arm.set_process(false)
			arm.visible = true
			arm.reach = 1.
			arms.append(arm)
	if model: model.free()
	_process(0.)


func _paint(skin: Node3D) -> void:
	for part: MeshInstance3D in skin.find_children("*", "MeshInstance3D", true, false):
		var fill := ShaderMaterial.new()
		fill.shader = preload("res://showcase/glove_fill.gdshader")
		fill.set_shader_parameter("glove", part.name.begins_with("HoseGlove"))
		var outline := ShaderMaterial.new()
		outline.shader = preload("res://showcase/glove_outline.gdshader")
		fill.next_pass = outline
		part.set_surface_override_material(0, fill)


func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	view.size = Vector2i(size * minf(1., 900. / maxf(size.y, 1.)))


func _action() -> String:
	if demo.get("errands")!=null:
		if demo.errands.bag.visible:return "carpetbag"
		if demo.errands.change.reach<.78:return "penny"
	if demo.roof_active:
		if demo._scoping: return "lens"
		if demo._roof_panel.visible: return "menu"
		if demo._travel_waiting or demo._travel_age >= 0.: return "wind"
		if demo._stop_holds():
			var title: String = demo._stops[demo._sky_index].title
			if title in ["Blood rain", "Frog fall"] or demo._stops[demo._sky_index].get("id","") in ["spider_lightning","volcanic_lightning"]:
				return "dread"
			if title in ["Rain", "Thunderstorm", "Hail", "Coastal cyclone"]:
				return "umbrella"
			if title == "Snow": return "catch"
			var stop: Dictionary = demo._stops[demo._sky_index]
			match stop.get("id",stop.get("subject","")):
				"star_god", "emergence": return "double_take"
				"moon", "lunar", "nacreous", "crepuscular_rays": return "marvel"
				"tornado", "red_sprite": return "shield"
				"aurora", "rainbow", "halo_22": return "marvel"
		var target: Node3D = demo._aimed_instrument()
		if target != null and target == demo._bot:
			return "idle" if greeted else "wave"
		greeted = false
		if target != null: return "point"
	elif is_instance_valid(demo.bar_scene):
		var bar: Node = demo.bar_scene
		if bar.act == Bar.Act.LIVE and not bar.director.walking: return "frame"
		if bar.act == Bar.Act.CREDITS: return "bravo"
		if bar.post and bar.post.encore != null: return bar.post.encore.gesture()
		if not bar.post or not bar.post.active: return "frame"
		var item: Node = bar.post._open_exhibit()
		if item:
			if item == bar.post.games: return "listen"
			if item == bar.post.pool:
				if item.pair and item.pair.watching(): return "listen"
				if item.finished: return "victory" if item.points[0]>=3 else "wilt"
				return "cue"
			if item == bar.post.darts:
				if item.finished: return "victory" if item.match_won else "wilt"
				return "darts"
			if item == bar.post.readables: return "read"
			if item == bar.post.jukebox: return "record"
			return "inspect"
		if not bar.guest.in_sight:
			noticed_guest = false
		elif not noticed_guest and time >= wave_after:
			noticed_guest = true
			wave_after = time + 12.
		if noticed_guest and wave_after - time > 10.9: return "greet"
		if bar.act == Bar.Act.LIVE: return "beat"
		if bar.post.aimed_exhibit: return "point"
		if not bar.post.banter.quiet(): speaker = bar.post.banter.speaking
		if (bar.post.escort and bar.post.escort.speaking()) or not bar.post.banter.quiet():
			return "listen"
	elif is_instance_valid(demo.street_scene):
		var street: Node = demo.street_scene
		if street.phase in [Street.Phase.FALL, Street.Phase.REBOUND]: return "fall"
		if street.subway.inside:
			if street.subway.refused>1.35:return "push"
			if street.subway.refused>.35:return "wilt"
			return "inspect" if street.zoom else "idle"
		var tower = street.songpost.tower if street.songpost else null
		var baths = street.songpost.baths if street.songpost else null
		if is_instance_valid(baths) and baths.moving():return "shop_tap"
		var garden = street.songpost.gardens if street.songpost else null
		if is_instance_valid(garden) and garden.moving():return "shop_tap"
		if is_instance_valid(tower) and tower.moving():return "shop_tap"
		if street.songpost and (street.songpost.moving() or demo.turntable.reaching() or demo.arranger.reaching()):return "shop_tap"
		if street.house.reel.visible:return "listen"
		if street.house.travel>=0.:return "push"
		if street.house.exterior.calls.room:
			var calls=street.house.exterior.calls
			return "push" if calls.gesture>0. else ("point" if calls.focus>=0 else "idle")
		if street.house.active:return "idle"
		var shop=street.grocery
		if shop.inside:
			if shop.awake>0.: return "self_wake"
			if shop.mode!=shop.Mode.ROAM: return "receipt"
			if shop.reach_time>0.: return "errand"
			if shop.carrying: return "quart"
			if shop.pressed>0.: return "push"
			if shop.sleep>.75: return "wilt"
		if street.zoom: return "inspect"
		if street._near_leaf() and street.passage_age>=0.:
			var leaf := street.door.get_node_or_null("HingedLeaf") as Node3D
			var eye: Camera3D = demo.player.camera
			if leaf and ViewInput.player_view(eye) and absf(leaf.rotation.y)<1.1 and not street.door.is_ready_for_passage():
				# Follow the lock stile above the knob while approaching the door.
				var shell: AABB=street.door.closed_leaf_bounds()
				var face := signf(leaf.to_local(eye.global_position).z-street.door._hinge_offset)
				var depth: float=street.door._hinge_offset+face*shell.size.z*.5
				var mark := leaf.to_global(Vector3(street.door.lock_x()-.10,1.19,depth))
				if eye.global_position.distance_to(mark)<1.93 and not eye.is_position_behind(mark):
					contact = eye.unproject_position(mark)/eye.get_viewport().get_visible_rect().size
					if Rect2(.1,.18,.8,.74).has_point(contact):
						# Pick the nearer glove once, never swap in mid-push.
						if gesture!="door": push_hand=int(contact.x>.55)
						return "door"
		elif street._near_arcade(): return "push"
		var road=demo.orchestra.road
		if not shop.inside and is_instance_valid(road) and road.visible and road.struck>=0 and (road.age-road.struck_at<.5 or road.age-road.last_answer<.36):
			return "duet"
		if street.escort and street.escort.speaking(): return "listen"
	return "idle"


func _process(delta: float) -> void:
	if not is_instance_valid(demo.player): return
	var eye: Camera3D = demo.player.camera
	var basis := eye.global_basis
	# Project the previous gaze into this frame. No yaw wrap at north.
	var offset := basis.inverse() * previous
	previous = basis.z
	# Exact underdamped spring over this frame. Use the angle as an impulse,
	# not a velocity sample, so a long frame cannot blow up the integration.
	spring_velocity += Vector2(-offset.x, offset.y) * 2.2
	var decay := exp(-8. * delta)
	var c := cos(12. * delta)
	var sn := sin(12. * delta) / 12.
	var before := sway
	sway = ((before * (c + 8. * sn) + spring_velocity * sn) * decay).limit_length(.048)
	spring_velocity = (spring_velocity * (c - 8. * sn) - before * 208. * sn) * decay
	var next := _action()
	if demo.get("errands")!=null:
		if demo.errands.selected>=0 and demo.errands.location>=0 and next in ["idle","listen","point"]: next="keepsake"
		demo.errands.hold(next, camera)
	# The stage director cuts away from the player during the live song.
	visible = not (next=="frame" and is_instance_valid(demo.bar_scene) and demo.bar_scene.act in [Bar.Act.HOUSE,Bar.Act.APPROACH,Bar.Act.DOWNBEAT,Bar.Act.LIVE])
	if is_instance_valid(demo.bar_scene) and is_instance_valid(demo.bar_scene.post):
		var shift = demo.bar_scene.post.stacy_bar
		if is_instance_valid(shift):
			if shift.rap_age < shift.KNOCK_TIME and (shift.is_open() or demo.bar_scene.post.active):
				next = "rap"
			elif shift.is_open():
				visible = false
	# The hands are on a separate canvas above the director's veil.
	# Carry the same dissolve across the returning first-person view.
	var opacity := 1.
	if is_instance_valid(demo.bar_scene) and demo.bar_scene.act==Bar.Act.LIVE:
		var veil: ColorRect=demo.bar_scene.director.veil
		if veil.visible: opacity=1.-veil.modulate.a
	overlay.self_modulate.a=opacity
	prop.self_modulate.a=opacity
	if next == "idle" and (gesture == "listen" or (gesture == "reply" and age < .65)):
		next = "reply"
	if tap_age>=0.:
		var neighbour:=is_instance_valid(tap_actor) and tap_actor.has_meta("quarter_socket")
		if (next in ["idle","reply"] or (neighbour and next in ["point","listen","wave","greet","push","keepsake"])) and _advance_tap(delta,eye):
			next="tap"
		else:
			tap_age=-1.
	if next == "idle" and pin.is_finite() and ViewInput.player_view(eye) and not eye.is_position_behind(pin):
		contact = eye.unproject_position(pin) / eye.get_viewport().get_visible_rect().size
		if Rect2(.53, .30, .36, .55).has_point(contact):
			next = "brace"
		else:
			pin = Vector3.INF
	else:
		pin = Vector3.INF
	if gesture != next:
		if gesture == "reply": speaker = ""
		gesture = next
		age = 0.
		alternate = int(takes.get(next,0)) % 2 == 1
		takes[next] = int(takes.get(next,0)) + 1
		lens_fov = eye.fov
		focus_turn = 0.
	if gesture == "lens":
		focus_turn = clampf(focus_turn * exp(-6.*delta) + log(lens_fov / eye.fov) * 3.2,-1.,1.)
		lens_fov = eye.fov
	if gesture in PROPS:
		prop_action = gesture
		prop_age = age + delta
		prop_out = 0.
	elif prop_action != "":
		prop_out += delta
		if prop_out >= .18 or gesture not in ["idle","listen","reply","point","wave","catch","marvel","shield","dread"]:
			prop_action = ""
	if gesture == "wave" and age >= 2.: greeted = true
	time += delta
	age += delta
	var speed := Vector2(demo.player.velocity.x, demo.player.velocity.z).length()
	# Use actual floor travel so collision stops the swing and cuts never count as steps.
	var at: Vector3 = demo.player.global_position
	var travel := Vector2(at.x-last_step.x,at.z-last_step.z).length()
	last_step = at
	if travel>.65 or delta<=0.: travel = 0.
	stride = fmod(stride + travel * 4.7, TAU)
	walking = lerpf(walking, smoothstep(.08,2.,travel/maxf(.001,delta)), 1.-exp(-10.*delta))
	var controls = demo.bar_scene.post.encore.counter.controls if gesture=="cabinet" else null
	idle = idle + delta if gesture == "idle" and speed < .15 else 0.
	var pool: Node = demo.bar_scene.post.pool if gesture == "cue" else null
	var darts: Node = demo.bar_scene.post.darts if gesture == "darts" else null
	# Self-waking and choosing a receipt use the free hand. Keep the
	# right hand on the prop until the shop actually releases it.
	var held: Node = null
	if is_instance_valid(demo.street_scene):
		var shop=demo.street_scene.grocery
		if shop.carrying and is_instance_valid(shop.carried):
			shop.carried.visible=gesture in ["quart","receipt","self_wake","errand"]
			if shop.carried.visible: held=shop
	counter_lower=move_toward(counter_lower,1. if held and held.mode!=held.Mode.ROAM else 0.,delta*4.)
	if jam_part:
		jam_part.prepare(self, delta)
	for i in arms.size():
		var arm := arms[i]
		var mount := arm.get_parent_node_3d()
		var gripping: bool = controls != null or (pool != null and (not pool.rolling or pool.stroke > 0.)) or (darts != null and i==1)
		var parent := eye if gripping else camera
		if mount.get_parent() != parent:
			mount.reparent(parent, false)
			arm.player = demo.player if gripping else self
			if not gripping: arm.position = Hose.SHOULDER
			arm._fresh = true
			for part: MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
				part.layers = 1 if gripping else Hose.DRAW_LAYERS
			if not gripping:
				arm.skeleton.reset_bone_pose(arm._thumbs[0])
				arm.skeleton.reset_bone_pose(arm._thumbs[1])
				arm._target = Vector3(-.12 if i == 0 else .12, -.34, -.66)
		# Switching between two grips can retain the same camera parent.
		if gripping:
			arm.position = Vector3(-.55, -.36, .12) if darts else Vector3(-.48, -.20, .12)
		arm.visible = not (controls and controls.counter.printing) and not (gesture=="rap" and i==0)
		if controls:
			_cabinet_pose(arm, controls, i, delta)
		elif held and i==1:
			_carry(arm,held,delta)
		elif gesture=="bravo":
			_applaud(arm,i,delta)
		elif gripping:
			_grip_pose(arm, darts if darts else pool, i, delta, darts != null)
		elif jam_part and jam_part.uses(i):
			jam_part.hold(self, arm, i, delta)
		else:
			_animate(i, delta, walking)
	if not prop_action.is_empty() and arms.size()==2:
		_place_prop()
	if demo.roof_active and is_instance_valid(demo.orchestra) and is_instance_valid(demo.orchestra.deck):
		demo.orchestra.deck.runoff(eye,prop_transform,gesture=="umbrella" and prop_smear<.01)
	prop.queue_redraw()


# A vertical handle uses the same closed grip as the cue. The wide
# bottle gets a more open wrap. Rotate the whole assembly about the grip.
func _carry(arm: Hose, shop: Node, delta: float) -> void:
	var brush: bool=shop.loose==shop.brush
	var sweep: float=shop.sweeping*sin(shop.cel*11.) if brush else 0.
	var angle := .04*sin(stride)+.43*sweep
	var grip := Vector2(.746,.69+.014*sin(stride))
	var margin := clampf(.21*float(view.size.y)/view.size.x,.074,.17)
	grip += Vector2(margin*(1. if brush else .76),.165)*smoothstep(0.,1.,counter_lower)
	var centre := camera.project_position(Vector2(view.size)*grip,.66)
	var prop: Node3D=shop.carried
	prop.rotation.z=angle
	prop.global_position=centre-prop.global_basis.y*(.123 if brush else .113)
	var frame := prop.global_basis*Basis(Vector3.UP,Vector3.LEFT,Vector3.FORWARD).rotated(Vector3.UP,-1.14 if brush else -1.94)
	var unit := .8325 if brush else .88
	arm.get_parent_node_3d().scale=Vector3(-1.,1.,1.)*unit
	var wrist := centre+frame*Vector3(0.,-.06433,.02732)*(unit/.54)
	if not brush:wrist=centre+frame*Vector3(0.,-.10895,.09762)
	arm._target=centre
	arm._drawing_seconds=maxf(delta,.001)
	arm._pose(wrist)
	var pose := Transform3D(frame.scaled(Vector3.ONE*unit*Hose.GLOVE_SCALE),wrist)
	arm.skeleton.set_bone_global_pose(arm._hand,arm.skeleton.global_transform.affine_inverse()*pose)
	_wrap_digits(arm,1,false,null,not brush)


# During the stroke both gloves share the real cue's depth buffer. The
# existing mirrored mounts turn the two opposite wrist frames into proper
# rotations in bone space. Local +Y follows the fingers, +Z is the dorsum.
func _grip_pose(arm: Hose, item: Node, i: int, delta: float, dart: bool) -> void:
	var shaft: Vector3 = item.shaft_direction
	var right := shaft.cross(Vector3.UP).normalized()
	var ahead := Vector3.UP.cross(right)
	var up := right.cross(shaft)
	var unit := .32 if dart else (.60 if i == 0 else .54)
	arm.get_parent_node_3d().scale = Vector3(1. if i == 0 else -1., 1., 1.) * unit
	var frame: Basis
	var wrist: Vector3
	if i == 0:
		frame = Basis(right, ahead, Vector3.UP).rotated(Vector3.UP, .12).rotated(ahead, .13)
		wrist = item.bridge_point - right * .05772 - ahead * .052 + Vector3.UP * .0435 - up * .00634
	elif dart:
		# Pinch the barrel at the fingertips with the palm facing in.
		frame = Basis(-shaft, up, right)
		wrist = item.back_grip - frame * Vector3(.027, .1051, -.03173) * unit * Hose.GLOVE_SCALE
	else:
		frame = Basis(shaft, -right, -up)
		# The shaft widens to a 24 mm grip here. Leave the
		# centreline clear between the thumb pad and curled fingers.
		wrist = item.back_grip + right * .06433 - up * .02732
	arm._target = wrist + frame.y * (Hose.PALM_FROM_WRIST * Hose.GLOVE_SCALE * unit)
	arm._drawing_seconds = maxf(delta, .001)
	arm.curl = .16 if i == 0 else .86
	arm._pose(wrist)
	var rig := arm.skeleton
	var local := rig.global_transform.affine_inverse()
	var pose := Transform3D(frame.scaled(Vector3.ONE * unit * Hose.GLOVE_SCALE), wrist)
	rig.set_bone_global_pose(arm._hand, local * pose)
	_wrap_digits(arm,i,dart,item)


func _wrap_digits(arm: Hose, i: int, dart: bool, item: Node, bottle := false) -> void:
	var rig := arm.skeleton
	if i == 0:
		var thumb := arm._thumbs[0]
		# Seat the 9 mm radius shaft on the web. Open the thumb from
		# its base, then curl only the tip up alongside the wood.
		var tip := arm._thumbs[1]
		var open := Quaternion(Vector3.UP, .03) * Quaternion(Vector3.BACK, -.46)
		rig.set_bone_pose_rotation(thumb, open * rig.get_bone_rest(thumb).basis.get_rotation_quaternion())
		rig.set_bone_pose_rotation(tip, rig.get_bone_rest(tip).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, .99))
	else:
		# Oppose the thumb over the shaft, rather than leaving the
		# first phalanx buried in the wood on a closed fist.
		var root := arm._thumbs[0]
		var tip := arm._thumbs[1]
		rig.set_bone_pose_position(root,rig.get_bone_rest(root).origin)
		var first := Vector3(-.13434, .08791, -.84).normalized()
		var second := Vector3(-.52838, .53435, -.6917).normalized()
		if bottle:
			first=Vector3(.11,-.595,-.69).normalized()
			second=Vector3(-.27,.198,-.96).normalized()
		if dart:
			# Oppose the thumb pad across the index, then let it peel away.
			var opening := 0. if item.phase == item.Phase.AIM else 1.
			rig.set_bone_pose_position(root, Vector3(.037, .054, -.03153))
			first = Vector3(-.18, .55, -.81).normalized()
			second = Vector3(-.29 + .86*opening, .85, -.32).normalized()
		var rest := rig.get_bone_rest(root).basis
		var orient := Basis(Quaternion(rest.y.normalized(), first)) * rest
		rig.set_bone_pose_rotation(root, orient.get_rotation_quaternion())
		var distal := rig.get_bone_rest(tip).basis
		var end := Quaternion(distal.y.normalized(), orient.inverse() * second)
		rig.set_bone_pose_rotation(tip, end * distal.get_rotation_quaternion())
	for joint in 6:
		var digit := arm._fingers[joint]
		var bend := (.21 if joint % 2 == 0 else .08) if i == 0 else (.70536 if joint % 2 == 0 else .73614)
		var fan := (float(joint / 2) - 1.) * .13 if i == 0 and joint % 2 == 0 else 0.
		if bottle:bend=.34 if joint%2==0 else .45
		if dart:
			bend = DART_PINCH[joint] if item.phase == item.Phase.AIM else DART_RELEASE[joint]
			fan = DART_FAN[joint]
		var rest := rig.get_bone_rest(digit).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(digit, rest * Quaternion(Vector3.BACK, fan) * Quaternion(Vector3.RIGHT, -bend))


# Fit the index pad to the cap face in the same depth buffer as the machine.
func _cabinet_pose(arm: Hose, controls: Node3D, i: int, delta: float) -> void:
	var side := 1. if i==0 else -1.
	var pull := smoothstep(0.,1.,controls.grip) if i==1 else 0.
	var unit := lerpf(.50,.53,pull)
	arm.get_parent_node_3d().scale = Vector3(side,1.,1.) * unit
	arm.position = Vector3(-1.16,-.84,.06)
	var forward := Vector3(.34*side,.64,-.70).normalized()
	forward = forward.rotated(Vector3.RIGHT,.19*controls.pressure[i])
	var across := forward.cross(Vector3.BACK).normalized()*side
	if pull>0.:
		# Lay the palm under the red cylinder, with the index and middle
		# finger around its lip. Keep a rigid basis throughout the reach.
		forward=forward.lerp(Vector3(-.95874,-.02746,-.28295),pull).normalized()
		across=across.lerp(Vector3(-.15612,-.78093,.60479),pull).slide(forward).normalized()
	var frame := controls.global_basis * Basis(across,forward,across.cross(forward)*side)
	var offset := Vector3(.041,.141,-.004).lerp(Vector3(.00795,.07981,-.04989),pull)
	var wrist: Vector3 = controls.points[i] - frame * offset * unit * Hose.GLOVE_SCALE
	arm._target = wrist + frame.y * Hose.PALM_FROM_WRIST * unit * Hose.GLOVE_SCALE
	arm._drawing_seconds = maxf(delta,.001)
	# Curl the free digits on the off beat. Index contact and plunger
	# alignment stay in cabinet space, even while changing keys.
	var accent: float = .065*sin(floorf(time*12.)*.5+i*PI)*(1.-controls.pressure[i])
	arm.curl = lerpf(.48 + accent + .23*controls.pressure[i],.9,pull)
	arm._pose(wrist)
	var rig := arm.skeleton
	var pose := Transform3D(frame.scaled(Vector3.ONE*unit*Hose.GLOVE_SCALE),wrist)
	rig.set_bone_global_pose(arm._hand,rig.global_transform.affine_inverse()*pose)
	for j in arm._fingers.size():
		var digit := arm._fingers[j]
		var rest := rig.get_bone_rest(digit).basis.get_rotation_quaternion()
		var start := rest if j<2 else rig.get_bone_pose_rotation(digit)
		var bend := -.5224 if j%2==0 else -.5936
		rig.set_bone_pose_rotation(digit,start.slerp(rest*Quaternion(Vector3.RIGHT,bend),pull))
	if i==1:
		var thumb := arm._thumbs[0]
		var tip := arm._thumbs[1]
		var opposed := rig.get_bone_rest(thumb).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,-.785)*Quaternion(Vector3.BACK,.399)
		rig.set_bone_pose_rotation(thumb,rig.get_bone_pose_rotation(thumb).slerp(opposed,pull))
		rig.set_bone_pose_rotation(tip,rig.get_bone_rest(tip).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,-.634*pull))


# Five claps on the curtain call. Keep the arc beneath the actual button row
# and settle the arms apart so returning to the room is a short reach.
func _applaud(arm: Hose, i: int, delta: float) -> void:
	var side := -1. if i==0 else 1.
	var button: Button = demo.bar_scene.explore_button
	var base := .91
	if is_instance_valid(button):
		var bottom := button.get_global_rect().end.y/get_viewport().get_visible_rect().size.y
		base=maxf(base,bottom+.12)
	var draw := smoothstep(.0,.32,age)*(1.-smoothstep(1.97,2.56,age))
	var phase := fposmod(clampf(age-.32,0.,1.8),.36)/.36
	var hit := smoothstep(.0,.35,phase)*(1.-smoothstep(.54,1.,phase))
	var open := 1.-hit
	var unit := .58
	var mount := arm.get_parent_node_3d()
	mount.scale=Vector3(-side,1.,1.)*unit
	var center := camera.project_position(Vector2(view.size)*Vector2(.5,base),.66)
	var wide := float(view.size.x)/view.size.y*.223
	var reach := lerpf(wide,.026+.105*open,draw)
	var turn := .54*draw
	var palm := center+Vector3(side*reach,.013*hit*draw+.006*side,-.007*side).rotated(Vector3.UP,turn)
	var up := Vector3.UP.rotated(Vector3.RIGHT,-.31)
	var frame := Basis(Vector3.BACK.rotated(Vector3.RIGHT,-.31),up,Vector3.RIGHT*side)
	frame=frame.rotated(Vector3.BACK,-side*lerpf(.75,.39*open,draw)).rotated(Vector3.UP,turn)
	var wrist := palm-frame.y*Hose.PALM_FROM_WRIST*unit*Hose.GLOVE_SCALE
	arm._target=palm
	arm._drawing_seconds=maxf(delta,.001)
	arm.clock+=delta
	arm.curl=.32*(1.-draw)+.13*draw
	arm._pose(wrist)
	var rig := arm.skeleton
	var pose := Transform3D(frame.scaled(Vector3.ONE*unit*Hose.GLOVE_SCALE),wrist)
	rig.set_bone_global_pose(arm._hand,rig.global_transform.affine_inverse()*pose)
	rig.reset_bone_pose(arm._thumbs[1])

func _animate(i: int, delta: float, walk: float) -> void:
	var side := -1. if i == 0 else 1.
	var swing := side * sin(stride) * walk
	var trail := side * sin(stride-.6) * walk
	var pos := Vector2(.15 + .035 * swing, .845 - .055 * swing + .012 * sin(time * 2.6 + i))
	var grip := .35 + .12 * sin(time * 3. + i)
	var tilt := .39 * trail
	var index := 0.
	var spread := 0.
	var drum := 0.
	var valve_roll := 0.
	var petal_pinch := 0.
	var key_finger := -1
	var accent := 0.
	var drawing := 1.
	var droop := 0.
	var shelter := 0.
	var touch := 0.
	var lead := i == (0 if alternate else 1)
	var cel := floorf(age * 12.) / 12.
	var scale := .76
	var blend := 1. - exp(-delta * 12.) if time > 0. else 1.
	match gesture:
		"penny":
			if i==1:
				var penny=demo.errands.change
				var reach:float=penny.reach
				var target:Vector2=penny.point+Vector2(.012,.027)
				pos=pos.lerp(Vector2(1.-target.x,target.y),smoothstep(0.,.33,reach))
				tilt=-.46
				grip=.12+.76*smoothstep(.28,.44,reach)
				scale=.68
				blend=1.
		"keepsake":
			if i==1:
				pos=Vector2(.24,.79+.014*sin(time*2.7))
				tilt=-.77
				grip=.59
				scale=.81
		"carpetbag":
			var mark: Vector3 = demo.errands.bag.palm(i)
			pos = Vector2(mark.x if i==0 else 1.-mark.x,mark.y)
			grip = .18 + mark.z*.68
			tilt = side*(.42-.58*mark.z)
			scale = .69 + .11*mark.z
			blend = 1.
		"duet":
			# Left taps the walked key, right echoes the organ's actual reply.
			# Keep the stride at the wrists so the pavement stays legible.
			var road=demo.orchestra.road
			var elapsed: float=road.age-(road.struck_at if i==0 else road.last_answer)
			var note: int=road.struck if i==0 else road.reply_key
			if note>=0 and elapsed<.32:
				key_finger=note%3
				accent=1.-smoothstep(.06,.28,elapsed)
				pos+=Vector2(.048,-.11)*accent
				tilt=lerpf(tilt,-.36,accent)
				spread=.58*accent
				grip=lerpf(grip,.14,accent)
		"buckled":
			var arcade = demo.bar_scene.post.encore if demo.bar_scene and demo.bar_scene.post else null
			var flop: float=arcade.shops.fallen if arcade else demo.street_scene.grocery.fallen
			pos=Vector2(.214,.802+.015*flop)
			droop=.98*flop
			tilt=side*.64*flop
			grip=.04
			scale=.84-.17*flop
			spread=.32
		"errand":
			var shop=demo.street_scene.grocery
			var t: float=.61-shop.reach_time
			var weight:=smoothstep(0.,.18,t)*(1.-smoothstep(.34,.61,t))
			if i==0:
				match shop.reach:
					"phone":
						pos=pos.lerp(Vector2(.075,.52+.024*sin(cel*18.)),weight)
						tilt=1.1*weight
						grip=.44
						spread=.4
					"gus":
						pos=pos.lerp(Vector2(.347,.72+.046*sin(t*13.)),weight)
						grip=.1
						tilt=1.68*weight
						spread=.61
					_:
						var eye: Camera3D=demo.player.camera
						var mark: Vector3=shop.reach_mark()
						if not eye.is_position_behind(mark):
							var at:=eye.unproject_position(mark)/eye.get_viewport().get_visible_rect().size
							if Rect2(.08,.08,.83,.79).has_point(at):
								pos=pos.lerp(at+Vector2(-.08,.105),weight)
								scale=lerpf(.76,.52,weight)
								grip=.9
								index=1.
								blend=1.
								contact=at
								touch=weight
		"shop_tap":
			if i==1:
				var postal = demo.street_scene.songpost if is_instance_valid(demo.street_scene) else null
				var mark := Vector3.INF
				var tapping := 0.
				if postal and demo.arranger.reaching():
					mark = demo.arranger.contact
					tapping = demo.arranger.arm_age
					petal_pinch = smoothstep(.11, .23, tapping) * (1. - smoothstep(.31, .39, tapping))
				elif postal and demo.turntable.reaching():
					mark = demo.turntable.contact
					tapping = demo.turntable.arm_age
				elif postal and is_instance_valid(postal.baths) and postal.baths.moving():
					mark = postal.baths.contact
					tapping = postal.baths.age
					valve_roll = postal.baths.panel.turn
				elif postal and is_instance_valid(postal.gardens) and postal.gardens.moving():
					mark = postal.gardens.contact
					tapping = postal.gardens.age
					if postal.gardens.pressed < 3:
						petal_pinch = smoothstep(.12, .245, tapping) * (1. - smoothstep(.32, .4, tapping))
				elif postal and is_instance_valid(postal.tower) and postal.tower.moving():
					mark = postal.tower.contact
					tapping = postal.tower.age
				elif postal and postal.moving():
					mark = postal.contact
					tapping = postal.age
				elif is_instance_valid(demo.bar_scene) and demo.bar_scene.post.encore:
					var row = demo.bar_scene.post.encore.shops
					mark = row.button()
					tapping = row.press.age if row.press and row.press.moving() else row.elapsed
					if row.studio and row.studio.moving():
						tapping = row.studio.age
				var eye: Camera3D=demo.player.camera
				if mark.is_finite() and not eye.is_position_behind(mark):
					var at:=eye.unproject_position(mark)/eye.get_viewport().get_visible_rect().size
					if Rect2(.08,.06,.84,.87).has_point(at):
						touch=smoothstep(.02,.22,tapping)*(1.-smoothstep(.34,.4,tapping))
						contact=at
						pos=pos.lerp(Vector2(1.-at.x-.08,at.y+.105),touch)
						scale=lerpf(.76,.48,touch)
						grip = .91 - .24 * petal_pinch
						index = 1. - .52 * petal_pinch
						tilt += valve_roll * touch - .33 * petal_pinch
						blend=1.
		"self_wake":
			var slap := sin(PI*clampf(age/.49,0.,1.))
			pos=Vector2(.14+.135*slap,.834-.303*slap)
			grip=.025
			tilt=1.17*slap
			spread=.57
			scale=.74+.74*slap
		"receipt":
			var press: float=demo.street_scene.grocery.pressed
			pos=Vector2(.106+.47*press,.892-.61*press)
			index=.94
			grip=.78
			scale=.65
			tilt=-.3
		"idle":
			# Tap an invisible pane, then offer a palms-up shrug.
			var t := fmod(idle, 13.)
			if t > 2. and t < 4.5 and lead:
				pos += Vector2(.10, -.15 + .027 * cos(t * 14.))
				grip = .92
				index = 1.
				tilt = -.65
			elif t > 5. and t < 7.5:
				drum = smoothstep(5., 5.3, t) * (1. - smoothstep(7.2, 7.5, t))
				pos += Vector2(.084 + .024 * sin(t*3.+i), -.09 + .024 * sin(t * 6. + i)) * drum
				grip = .1
			elif t > 8. and t < 10.:
				pos.y -= (.14 if lead else .07) + .022 * sin(t * 8. + i)
				spread = .6
				tilt = 2.6
				grip = .06
			elif t > 10.8 and t < 12.6 and not lead:
				# Flat palm, then a late dismissive flick.
				var lift := smoothstep(10.8,11.12,t)*(1.-smoothstep(12.,12.6,t))
				pos.y -= .17*lift
				tilt = -.4*lift + 1.05*smoothstep(11.5,11.78,t)*lift
				spread = .65*lift
				grip *= 1.-lift
		"tap":
			if i==1:
				touch=smoothstep(.045,.23,tap_age)*(1.-smoothstep(.0,.17,tap_release))
				index=1.
				grip=.83
				pos=pos.lerp(Vector2(1.-contact.x-.08,contact.y+.105),touch)
				scale=lerpf(.76,.48,touch)
		"wave", "point", "push":
			if lead:
				pos = Vector2(.23, .70)
				if gesture == "wave":
					var wave := sin(cel * (8. if alternate else 10.)) * (1. - smoothstep(1., 2., age))
					pos.x += .05 * wave
					tilt = wave
				if gesture == "point":
					pos += Vector2(.025,-.03)*sin(cel*19.)*exp(-age*4.)
				elif gesture == "push":
					spread = .58
					tilt = -.34
				index = 1. if gesture == "point" else 0.
				grip = .92 if index > 0. else .02
		"door":
			if i == push_hand:
				pos = Vector2(contact.x if i==0 else 1.-contact.x,contact.y+.032)
				grip = .08
				spread = .54
				tilt = -.29
				blend = 1. if age>.18 else blend
			else:
				pos = Vector2(.095,.88)
		"rap":
			if i == 1:
				var tap = demo.bar_scene.post.stacy_bar
				var eye: Camera3D = demo.player.camera
				if not eye.is_position_behind(tap.rap_point()):
					var at := eye.unproject_position(tap.rap_point())/eye.get_viewport().get_visible_rect().size
					var t: float = tap.rap_age
					var reach := 1.-smoothstep(.21,.36,t)
					var rise := .07*sin(PI*clampf(t/.19,0.,1.))
					pos = pos.lerp(Vector2(1.-at.x-.018,at.y+.012-rise),reach)
					grip = .98
					tilt = -.52
					blend = .88
					scale = .67
		"brace":
			if i == 1:
				pos = Vector2(1. - contact.x, contact.y)
				spread = .7
				grip = 0.
				blend = 1. if age > .22 else blend
		"greet":
			if i == 1:
				var lift := sin(PI * minf(1., age / 1.1))
				pos += Vector2(.04 * sin(age * 14.), -.21) * lift
				tilt = lift * (.5 + .45 * sin(age * 14.))
				spread = lift
				grip = .02
		"wilt", "victory":
			var t := maxf(0.,cel-(0. if lead else .16))
			var up := smoothstep(0.,.19,t)
			if gesture == "wilt":
				droop = smoothstep(.2,.64,t)
				pos.y += -.16*up + .23*droop
				spread = .62*(1.-droop)
				grip = .13 + .18*droop
				tilt = -.7*up
			else:
				var pump := up*(1.-smoothstep(.34,1.18,t))
				pos.y -= (.25 if lead else .13)*pump
				grip = .72+.26*pump
				index = pump if lead else 0.
				tilt = -.6*pump
		"dread":
			var flinch := 1.-smoothstep(.09,.44,cel)
			pos += Vector2(.04+.008*sin(cel*29.+i),-(.08 if lead else .035)-.15*flinch+.009*cos(cel*27.+i))
			tilt = -.82 if lead else -.48
			spread = .55+.4*flinch
			grip = .6-.54*flinch
			drawing = 1.+.31*flinch
		"double_take":
			# Rub one eye at the edge of the lens, then open the frame.
			var rub := smoothstep(.0,.3,cel)*(1.-smoothstep(.83,1.12,cel)) if lead else 0.
			var surprise := smoothstep(.9,1.16,cel)*(1.-smoothstep(1.5,2.2,cel))
			pos += Vector2(.035*sin(cel*21.),-.59+.025*cos(cel*22.))*rub
			pos.y -= surprise*(.28 if lead else .17)
			scale -= .14*rub
			grip = .27+.71*rub-.23*surprise
			tilt = -.96*rub+1.2*surprise
			spread = surprise
		"shield":
			var shock := exp(-cel * 2.5) if lead else exp(-cel * 6.)
			pos += Vector2(.025 * sin(age * 21.) * shock, -.14 - .1 * shock)
			grip = .55 - .5 * shock
			tilt = -.9
			spread = .7
		"marvel":
			var rise := smoothstep(.0, .55, age) * (1. - smoothstep(1.6, 3., age))
			pos += Vector2(.06, -.18 if lead else -.10) * rise
			tilt = 2.75 * rise
			spread = .65 * rise
			grip = .04
		"listen":
			grip = .16 if lead else .48
			pos.y += .02 if lead else -.025
			tilt += -.4 if lead else .18
		"reply":
			if i == 1:
				var nod := sin(minf(age * 2., 1.) * PI)
				pos.y -= .14 * nod
				match speaker:
					"cam_ortiz", "evelyn_marsh":
						tilt = 2.7
						spread = nod
						grip = .05
					"lena_ortiz", "juno_kells":
						index = nod
						tilt = -.5
						grip = .88
					_:
						tilt = 1.4
						grip = .94
		"chair":
			if i==1:
				var hall=demo.bar_scene.post.encore.ink_hall
				var eye: Camera3D=demo.player.camera
				var hold: Vector2=eye.unproject_position(hall.chair_back.global_position)/eye.get_viewport().get_visible_rect().size
				# The chair already eases its own reach. A second spring
				# made the palm chase the handle as it unfolded.
				pos=pos.lerp(Vector2(1.-hold.x-.006,hold.y),hall.pull)
				blend=lerpf(blend,1.,smoothstep(.28,.94,hall.pull))
				grip=hall.pull
				tilt=1.18*hall.pull
				scale=.56
		"catch":
			tilt = 2.9
			pos.y -= (.15 if lead else .08) + .04 * sin(age * 3. + i)
			grip = .12
		"umbrella", "inspect":
			if i == 1:
				var whip := 1. - smoothstep(.04, .25, age)
				pos = Vector2(.15 - .05 * whip, .79 + .012 * sin(age * 5.) + .14 * whip)
				if gesture=="umbrella" and is_instance_valid(demo.orchestra) and is_instance_valid(demo.orchestra.deck):
					var deck=demo.orchestra.deck
					shelter=deck.cover
					pos=pos.lerp(Vector2(1.-deck.canopy.x,deck.canopy.y+.050),shelter)
					blend=lerpf(blend,1.,smoothstep(.0,1.,shelter))
				grip = 1.
				tilt = PALM_IN
		"wind":
			# Tug the watch fob in short ratchet strokes. Leave the dial clear.
			var pull := .5-.5*cos(maxf(0.,age-.23)*(10. if alternate else 8.))
			if i == 0:
				var span := (.265+.223*pull)*float(view.size.y)/view.size.x
				pos = Vector2(.77-span,.704+.055*pull)
				tilt = PALM_IN+.19-.32*pull
			else:
				pos = Vector2(.23+.016*pull, .80-.025*pull)
				tilt = PALM_IN + .05
			grip = .96
		"lens":
			# Brace the lower rim in screen space, independent of optical FOV.
			var turn := focus_turn if i == 1 else 0.
			var angle := (.41 if i==0 else .34) + .16*turn
			var radius := .49
			pos = Vector2(.5-radius*cos(angle)*float(view.size.y)/view.size.x,.5+radius*sin(angle))
			grip = (.58 if i==0 else .49) + .22*absf(turn)
			tilt = PALM_IN - .2 + .52*turn
			scale = .72
			blend = 1.-exp(-delta*24.)
		"fall":
			var street: Node = demo.street_scene
			var fall := minf(street.elapsed / Street.FALL_SECONDS, 1.) if street.phase == Street.Phase.FALL else 1.
			var beat: float = fall * 9. + street.elapsed * 3.2 + i * 2.2
			pos = Vector2(.295 - .065 * cos(beat), .61 - .12 * sin(beat) - street.spring * .27)
			grip = .45 - street.spring * .3
			scale = 1.
			# Only the shock drawings tick on twos. Camera, body, IK and
			# rebound always use their own continuous clocks.
			var pose: Array = SHOCK if street.phase == Street.Phase.FALL else IMPACT
			var frame := floori(street.elapsed * 12.)
			if frame < pose.size():
				drawing = pose[frame]
				spread = 1. - smoothstep(2., float(pose.size()), float(frame))
				grip *= 1. - spread
				pos.y -= .065 * spread
				blend = 1. - exp(-delta * 24.)
			if street.phase==street.Phase.REBOUND and street.escort and street.escort.rescuing:
				var offer=smoothstep(1.38,2.04,street.elapsed)*(1.-smoothstep(2.92,3.54,street.elapsed))
				if i==1:
					var end:Vector2=street.escort.claw_screen
					var slip=.032*smoothstep(2.67,2.79,street.elapsed)+.14*smoothstep(2.96,3.23,street.elapsed)
					var miss=Vector2(clampf(1.-end.x-.037,.22,.59),clampf(end.y+.11+slip,.37,.87))
					contact=end+Vector2(.006,slip-.017)
					touch=smoothstep(1.67,2.01,street.elapsed)*(1.-smoothstep(2.9,3.22,street.elapsed))
					index=touch*(1.-smoothstep(1.89,2.17,street.elapsed))
					pos=pos.lerp(miss,offer)
					grip=lerpf(grip,.62+.22*sin(street.elapsed*13.),offer)
					tilt=lerpf(tilt,PALM_IN,offer)
					blend=1.-exp(-delta*22.)
				else:
					pos=pos.lerp(Vector2(.27,.93),offer)
					grip*=1.-offer
		"beat", "frame":
			var bar: Node = demo.bar_scene
			var pulse := 0.
			if bar.act == Bar.Act.LIVE:
				pulse = bar.session._feel.pulse(bar.session._transport._seconds)
			if gesture == "frame":
				scale = .63
				pos = Vector2(.10, .85 - .025 * pulse)
				index = 1.
				grip = 1.
				tilt = -.75
			else:
				pos.y -= (.115 if lead else .055) * pulse
				grip = .3 + .6 * pulse
				index = 1. if lead else 0.
		"record":
			scale = .53
			var selector = demo.bar_scene.post.jukebox
			var button: Button = selector.finger_target()
			if button:
				var rect := button.get_global_rect()
				var screen := get_viewport().get_visible_rect().size
				var hand := int(rect.get_center().x>screen.x*.5)
				if i==hand:
					var edge := rect.position.x if i==0 else screen.x-rect.end.x
					var tap_time: float = selector.tap_age()
					var press := smoothstep(.045,.155,tap_time)*(1.-smoothstep(.19,.31,tap_time))
					pos = Vector2(edge/screen.x-(.072-.022*press)*screen.y/screen.x,rect.get_center().y/screen.y+.055)
					grip = .9
					index = 1.
					tilt = -.78
					blend = 1.-exp(-delta*24.)
		"menu", "read":
			pos = Vector2(.075, .84)
			scale = .58
		"darts":
			pos = Vector2(.16, .785 + .01*sin(time*3.))
			tilt = -.54
			grip = .63
			index = 1.
			scale = .64
			var game = demo.bar_scene.post.darts
			if game.phase != game.Phase.AIM:
				index = 0.
				grip = .22
				tilt = 1.9
				spread = .45
		"cue":
			scale = .60
			if lead:
				grip = .79
				tilt = -.62
				pos.y -= .055 * sin(minf(1.,age)*PI)
	if gesture in ["idle", "point", "wave", "reply", "push"]:
		pos += Vector2(-side * sway.x, sway.y)
	if gesture in ["idle","listen","beat","point","push","wave","greet","reply"] and (not lead or gesture in ["idle","listen","beat"]):
		pos += Vector2(.024*trail, -.034*swing-.024*walk*cos(stride*2.))
		scale += .115*swing
		grip += .17*trail
	var arm := arms[i]
	var mount := arm.get_parent_node_3d()
	var size := lerpf(absf(mount.scale.y), scale, blend)
	mount.scale = Vector3(-side, 1., 1.) * size
	if i == 1: pos.x = 1. - pos.x
	arm._target = arm._target.lerp(camera.project_position(Vector2(view.size) * pos, .66), blend)
	arm.curl = lerpf(arm.curl, clampf(grip, 0., 1.), blend)
	if gesture not in ["cue","lens","brace"]: arm.clock += delta
	if (gesture in ["brace","rap","chair"] and i==1) or (gesture=="door" and i==push_hand) or gesture in ["cue","lens"]:
		# Cancel the rig's rhythmic bob while maintaining the contact mark.
		arm._target.y -= Hose.GLOVE_BOB * arm.beat() * size * blend
	elif shelter>0.:
		arm._target.y -= Hose.GLOVE_BOB * arm.beat() * size * blend * shelter
	arm._drawing_seconds = maxf(delta, .001)
	arm._pose()
	roll[i] = lerp_angle(roll[i], tilt, blend)
	point[i] = lerpf(point[i], index, blend)
	var rig := arm.skeleton
	var palm := rig.get_bone_global_pose(arm._hand)
	palm.basis *= Basis(Vector3.UP, roll[i]) * Basis(Vector3.RIGHT, -1.28*droop)
	# Quick rubbery squash at contact, a stretch and a damped return.
	if gesture in ["wave", "brace", "push", "fall", "reply", "wind", "victory", "dread"]:
		var stretch := drawing if gesture in ["fall","dread"] else 1. - .21 * sin(age * 26.) * exp(-age * 5.)
		palm.basis = palm.basis.scaled_local(Vector3(1. / sqrt(stretch), stretch, 1.))
	rig.set_bone_global_pose(arm._hand, palm)
	for joint in 2:
		var bone := arm._fingers[joint]
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(rest, point[i]))
	var pinch_prop := gesture=="wind" or (i==1 and gesture in ["inspect","umbrella"])
	if not pinch_prop:
		rig.set_bone_pose_rotation(arm._thumbs[1],rig.get_bone_rest(arm._thumbs[1]).basis.get_rotation_quaternion())
	if petal_pinch > 0.:
		var thumb := arm._thumbs[1]
		var bind := rig.get_bone_rest(thumb).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(thumb, bind * Quaternion(Vector3.RIGHT, -.56 * petal_pinch))
	if pinch_prop:
		# Keep the three tips closed over the shaft, with the thumb
		# opposed to the index. Ease out with the normal palm roll.
		var pinch := smoothstep(.05,.23,age)
		for j in 6:
			var digit := arm._fingers[j]
			var base := rig.get_bone_rest(digit).basis.get_rotation_quaternion()
			var angle := 1.42 if j%2==0 else 1.24
			rig.set_bone_pose_rotation(digit,rig.get_bone_pose_rotation(digit).slerp(base*Quaternion(Vector3.RIGHT,-angle),pinch))
		var tip := arm._thumbs[1]
		var rest := rig.get_bone_rest(tip).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(tip,rest*Quaternion(Vector3.RIGHT,-.65*pinch))
	if spread > 0. or drum > 0.:
		# Three beats, two, three. The other hand answers a quaver later.
		for finger in 3:
			var digit := arm._fingers[finger * 2]
			var phase := fposmod(floorf(idle*12.)/12. * 8. - TAP_OFFSETS[finger] - i, 8.)
			var tap := drum * sin(PI * minf(1., phase / 2.))
			if finger==key_finger: tap=accent
			var fan := Quaternion(Vector3.BACK, (finger - 1.) * .34 * spread)
			# Spread in the palm plane. A positive local X bend used to pull
			# open fingers back through the dorsal side, especially while walking.
			var rest := rig.get_bone_rest(digit).basis.get_rotation_quaternion()
			var local := rest.inverse() * rig.get_bone_pose_rotation(digit)
			var flex := clampf(-local.get_euler().x * (1. - .65 * spread) + .83 * tap, 0., 1.52)
			rig.set_bone_pose_rotation(digit, rest * fan * Quaternion(Vector3.RIGHT, -flex))

	if touch>0.:
		# Match the moving mark in the world camera to the fingertip in
		# the separate glove viewport. Preserve the wrist depth.
		var tip: Vector3=rig.global_transform*rig.get_bone_global_pose(arm._fingers[1])*Vector3(0,.041,0)
		var target:=camera.project_position(contact*Vector2(view.size),-camera.to_local(tip).z)
		palm.origin+=rig.global_basis.inverse()*(target-tip)*touch
		# Solve the hose to the adjusted wrist as well. Preserve the
		# complete finger pose and only advance momentum once per drawing.
		var rotations: Array[Quaternion] = []
		for digit in arm._fingers:
			rotations.append(rig.get_bone_pose_rotation(digit))
		var momentum:=arm._momentum
		arm._pose(rig.global_transform*palm.origin)
		arm._momentum=momentum
		rig.set_bone_global_pose(arm._hand,palm)
		for j in arm._fingers.size():
			rig.set_bone_pose_rotation(arm._fingers[j],rotations[j])


# Lock to a real surface only in ordinary first-person exploration. Drop
# contact as soon as the player backs away or turns past the reach limit.
func _physics_process(_delta: float) -> void:
	if gesture not in ["idle", "brace"] or not is_instance_valid(demo.player):
		return
	var eye: Camera3D = demo.player.camera
	if not ViewInput.player_view(eye): return
	if pin.is_finite():
		if eye.global_position.distance_to(pin) > (1.96 if coping_contact else 1.2):
			pin = Vector3.INF
		return
	coping_contact=false
	var screen := eye.get_viewport().get_visible_rect().size
	var ray := eye.project_ray_normal(screen * Vector2(.64, .61))
	var origin := eye.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ray * .92, 1, [demo.player.get_rid()])
	var surface := eye.get_world_3d().direct_space_state.intersect_ray(query)
	if surface.is_empty() or absf(surface.normal.y)>=.65:
		# When looking over the lowered rail, let the elastic arm reach
		# down to its cap. Never extend wall reach or catch the roof floor.
		if not demo.roof_active or -eye.global_basis.z.y>-.65: return
		var reach := eye.project_ray_normal(screen*Vector2(.64,.49))
		query.to=origin+reach*1.86
		var top := eye.get_world_3d().direct_space_state.intersect_ray(query)
		if top.is_empty() or top.normal.y<.95: return
		var cap: Node=top.collider.get_parent()
		if cap and String(cap.name).begins_with("ROOF_COPING_"):
			pin=top.position
			coping_contact=true
		return
	# A character can own a static collision capsule (Akane). The first
	# hit occludes the wall behind her but is never a brace surface.
	var owner_node := surface.collider as Node
	if not owner_node is StaticBody3D: return
	while owner_node:
		if owner_node is AnimatedResident or owner_node is DoorProp: return
		if is_instance_valid(demo.bar_scene) and owner_node==demo.bar_scene.guest: return
		owner_node=owner_node.get_parent()
	pin=surface.position


# Silent sight gags. Draw behind the knuckles using the actual animated palm.
func _place_prop() -> void:
	var screen := get_viewport().get_visible_rect().size
	if prop_out == 0.:
		prop_anchor = camera.unproject_position(arms[1].palm_position()) * screen / Vector2(view.size)
	var enter := 1.-smoothstep(.0,.22,prop_age)
	var dismiss := smoothstep(0.,.18,prop_out)
	var smear := maxf(enter,dismiss)
	var palm := prop_anchor + Vector2(.08*dismiss,.68*smear)*screen.y
	var pop := 1. + .14 * sin(18.*prop_age)*exp(-prop_age*4.)
	var shape := Vector2(1. - .38 * smear, 1. + .55 * smear)
	var angle := .12 * sin(time * 3.) + .42 * smear
	var zoom := shape * screen.y / 720. * pop
	prop_transform=Transform2D(angle,zoom,0.,palm)
	prop_smear=smear


func _draw_prop() -> void:
	if prop_action.is_empty() or arms.size()!=2: return
	prop.draw_set_transform_matrix(prop_transform)
	var ink := Color.BLACK
	var gold := Color("#f4c663")
	if prop_action == "wind":
		var dial := Vector2(0, -84)
		# Convert the moving fist into the dial's local drawing space.
		var screen := get_viewport().get_visible_rect().size
		var fist := camera.unproject_position(arms[0].palm_position()) * screen / Vector2(view.size)
		var end := (prop_transform.affine_inverse()*fist).lerp(Vector2(-36,32),prop_smear)
		var bow := Vector2(0,-138)
		var slack := 1.-smoothstep(175.,342.,bow.distance_to(end))
		var curve := Vector2(end.x*.52,-145.+145.*slack)
		var chain := PackedVector2Array()
		for link in 19:
			var u := link / 18.
			chain.append(bow.bezier_interpolate(Vector2(-93,-159),curve,end,u))
		prop.draw_circle(end,15.,ink)
		prop.draw_circle(end,11.,gold)
		prop.draw_polyline(chain,ink,5.,true)
		prop.draw_polyline(chain,gold,2.,true)
		for link in range(1,18,2):
			prop.draw_circle(chain[link],3.2,ink)
			prop.draw_circle(chain[link],2.,gold)
		prop.draw_line(dial, Vector2.ZERO, ink, 14., true)
		prop.draw_line(dial, Vector2.ZERO, gold, 8., true)
		prop.draw_circle(dial + Vector2.UP * 54., 8., ink, true, -1., true)
		prop.draw_circle(dial + Vector2.UP * 54., 5., gold, true, -1., true)
		for radius: int in [53, 49, 43, 41]:
			var color := ink
			if radius == 49: color = gold
			if radius == 41: color = Color("#f4efe6")
			prop.draw_circle(dial, radius, color, true, -1., true)
		for hour in 12:
			var mark := Vector2.from_angle(hour * TAU / 12.)
			prop.draw_line(dial + mark * 32., dial + mark * 38., ink, 3., true)
		var sign_time := -1. if demo._travel_target < demo._travel_start else 1.
		prop.draw_line(dial, dial + Vector2.UP.rotated(prop_age * 2. * sign_time) * 21., ink, 5., true)
		prop.draw_line(dial, dial + Vector2.UP.rotated(prop_age * 24. * sign_time) * 31., Color("#c92c54"), 3., true)
		prop.draw_circle(dial, 4., ink, true, -1., true)
	elif prop_action == "inspect":
		# Keep a length of handle visible above the curled index even
		# at the top of the inspection motion. Anchor at the palm.
		var centre := Vector2(0, -139)
		var socket := centre+Vector2.DOWN*46.
		prop.draw_line(Vector2(0,16),socket,ink,19.,true)
		prop.draw_line(Vector2(0,16),socket,Color("#a34429"),12.,true)
		prop.draw_line(Vector2(-3,-19),socket+Vector2(-3,7),gold,2.,true)
		for y in [-83.,-75.,-44.]:
			prop.draw_line(Vector2(-10,y),Vector2(10,y),ink,8.,true)
			prop.draw_line(Vector2(-9,y),Vector2(9,y),gold,4.,true)
		prop.draw_arc(centre, 46., 0., TAU, 64, ink, 11., true)
		prop.draw_arc(centre, 46., 0., TAU, 64, gold, 5., true)
		prop.draw_circle(centre, 41., Color("#77cfcf68"), true, -1., true)
		prop.draw_arc(centre, 32., 3.32, 4.48, 24, Color.WHITE, 6., true)
		prop.draw_circle(centre + Vector2(7,-32), 3., Color.WHITE)
	else:
		prop.draw_line(Vector2.ZERO, Vector2(0, -162), ink, 10., true)
		prop.draw_line(Vector2.ZERO, Vector2(0, -162), gold, 4., true)
		var top := Vector2(0,-151)
		for i in 4:
			var left := Vector2(-81 + 40.5 * i, -94)
			var right := left + Vector2(40.5, 0)
			var path := PackedVector2Array()
			for k in 17:
				var t := k / 16.
				path.append(top.bezier_interpolate(top + Vector2(left.x * .7, 0), left + Vector2(0,-38), left, t))
			for k in range(1,17):
				var t := k / 16.
				path.append(left.lerp(right,t) + Vector2.UP * sin(t * PI) * 9.)
			for k in range(1,17):
				var t := k / 16.
				path.append(right.bezier_interpolate(right + Vector2(0,-38), top + Vector2(right.x * .7,0), top, t))
			prop.draw_colored_polygon(path, Color("#e93762") if i % 2 == 0 else Color("#ffdfab"))
			prop.draw_polyline(path, ink, 4., true)

# Unclaimed use only. Never steal a door, conversation, article or control.
var tap_age := -1.
var tap_release := 0.
var tap_actor:Node3D
var tap_spot:=Vector3.ZERO
var tap_surface:Node3D
var tap_local:=Vector3.ZERO
var tap_sound: AudioStreamPlayer

func _unhandled_input(event:InputEvent):
	try_touch(event)

# Aimed resident sockets get priority over proximity-only shop actions.
func touch_neighbour() -> bool:
	if tap_age >= 0. or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return false
	if _action() not in ["idle","reply","point","greet","listen","wave","brace","push","keepsake"]: return false
	var picked = aimed_neighbour()
	if picked==null:return false
	tap_actor=picked
	tap_surface=null
	tap_age=0.
	tap_release=0.
	return true


func aimed_neighbour() -> Node3D:
	var eye:Camera3D=demo.player.camera
	if not ViewInput.player_view(eye):return null
	var best:=.97
	var picked:Node3D
	for actor in demo.orchestra.neighbours.actors.values():
		var mark:=actor.mark as Node3D
		if not is_instance_valid(mark) or not mark.is_visible_in_tree():continue
		var delta:=mark.global_position-eye.global_position
		if delta.length_squared()>5.06 or delta.length_squared()<.0625:continue
		var score:float=-delta.normalized().dot(eye.global_basis.z)
		if score<=best or delta.cross(eye.global_basis.z).length()>.225:continue
		var q:=PhysicsRayQueryParameters3D.create(eye.global_position,mark.global_position,1,[demo.player.get_rid()])
		var hit:=eye.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.position.distance_to(mark.global_position)>.08:continue
		best=score
		picked=mark
	return picked

func try_touch(event:InputEvent):
	if not event.is_pressed() or event.is_echo():return
	if not (event.is_action_pressed("interact") or (event is InputEventKey and event.physical_keycode==KEY_E) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A)):return
	if gesture not in ["idle","brace","reply"] or tap_age>=0. or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return
	if not is_instance_valid(demo.player):return
	var eye:Camera3D=demo.player.camera
	if not ViewInput.player_view(eye):return
	var origin:=eye.global_position
	var ray:=-eye.global_basis.z
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+ray*2.25,1,[demo.player.get_rid()])
	var hit:=eye.get_world_3d().direct_space_state.intersect_ray(query)
	var limit:=2.25
	if not hit.is_empty():
		var body:=hit.collider as Node
		if not body is StaticBody3D:return
		while body:
			if body is AnimatedResident or body is DoorProp:return
			if is_instance_valid(demo.bar_scene) and body==demo.bar_scene.guest:return
			body=body.get_parent()
		limit=origin.distance_to(hit.position)+.08
	tap_actor=null
	for face:Node3D in get_tree().get_nodes_in_group("orison_ink_faces"):
		if face.get_viewport() != get_viewport(): continue
		if not face.is_visible_in_tree():continue
		var v:=face.global_position-origin
		var depth:=v.dot(ray)
		if depth<.25 or depth>limit or (v-ray*depth).length()>.17:continue
		if face.global_basis.z.dot(ray)>-.12:continue
		tap_actor=face
		limit=depth
	if not tap_actor:
		# Only the night desk and its halls have unoccupied, solid wall sets.
		if hit.is_empty() or limit>1.55 or not is_instance_valid(demo.street_scene):return
		var house=demo.street_scene.house
		if not house.active or house.address!=-1:return
		tap_surface=hit.collider
		tap_local=tap_surface.to_local(hit.position)
	else:
		tap_surface=null
	tap_age=0.
	tap_release=0.
	get_viewport().set_input_as_handled()

func _advance_tap(dt:float,eye:Camera3D)->bool:
	if not ViewInput.player_view(eye) or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return false
	if is_instance_valid(tap_actor):
		if not tap_actor.is_visible_in_tree():return false
		tap_spot=tap_actor.global_position
	elif is_instance_valid(tap_surface):
		tap_spot=tap_surface.to_global(tap_local)
	else:return false
	if eye.is_position_behind(tap_spot) or eye.global_position.distance_to(tap_spot)>2.52:return false
	contact=eye.unproject_position(tap_spot)/eye.get_viewport().get_visible_rect().size
	if not Rect2(.19,.18,.65,.61).has_point(contact):return false
	var before:=tap_age
	tap_age+=dt
	if before<.23 and tap_age>=.23:
		# Allocate and parent together. A city can close without a single tap.
		if not is_instance_valid(tap_sound):
			tap_sound = AudioStreamPlayer.new()
			add_child(tap_sound)
		if is_instance_valid(tap_actor) and tap_actor.has_meta("quarter_socket"):
			demo.orchestra.neighbours.greet(tap_actor)
			return true
		if is_instance_valid(tap_actor):
			tap_actor.set_meta("visit_tap",Time.get_ticks_msec())
			tap_sound.stream=preload("res://assets/audio/freesound/processed/objects/toaster_pop.ogg")
		else:
			tap_sound.stream=preload("res://assets/audio/freesound/processed/objects/book_tap.ogg")
		tap_sound.volume_db=-14
		tap_sound.play()
	if tap_age>.34 and (tap_release>0. or not Input.is_physical_key_pressed(KEY_E) or tap_age>1.7):
		tap_release+=dt
	return tap_release<.17
