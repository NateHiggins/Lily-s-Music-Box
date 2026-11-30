extends "res://tests/orison_v2_vertical_route_test.gd"
## Paired renders for the light rig's local shadow budget (30 fps order
## w836d04dd9eb9). Each station renders the same frozen frame with the
## reference budget and with each candidate budget. Writes PNGs, timings and
## draw counts to SHOT_DIR/shadow_budget.json. Evidence class: INERT.
## SHADOW_REVIEW_BUDGETS="8,3,2": the first is the reference.

func _init() -> void: route_label="V2 LIGHT SHADOW BUDGET REVIEW"

func _route() -> void:
	var directory:=OS.get_environment("SHOT_DIR")
	DirAccess.make_dir_recursive_absolute(directory)
	var budgets: Array[int]=[]
	for part in OS.get_environment("SHADOW_REVIEW_BUDGETS").split(",",false): budgets.append(int(part))
	if budgets.size()<2: budgets=[8,3,2]
	var rig: LightRig=world.light_rig
	var active: int=rig._active_budget
	var original: int=rig._shadow_budget
	var view:=SubViewport.new();view.size=Vector2i(1280,720)
	view.world_3d=world.get_world_3d();view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.use_occlusion_culling=true;view.msaa_3d=get_viewport().msaa_3d
	view.positional_shadow_atlas_size=int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size",4096))
	add_child(view)
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
	var eye:=Camera3D.new();view.add_child(eye);eye.make_current()
	eye.cull_mask=0xFFFFF&~(1<<1)&~preload("res://scripts/player/first_person_hose_arm.gd").LAYER
	if world.player_avatar!=null:world.player_avatar.visible=false
	# [name, eye (blockout local), look-at (blockout local)]
	var stations: Array=[
		["third_floor_crossing",Vector3(8.85,8.02,-2.65),Vector3(12.0,8.02,-2.65)],
		["f03_flat_3b_main",Vector3(13.5,8.02,-2.5),Vector3(15.0,7.4,-5.0)],
		["f03_flat_3b_kitchen",Vector3(11.0,8.02,-6.5),Vector3(12.8,7.2,-7.8)],
		["f03_east_hall",Vector3(6.0,8.02,-3.2),Vector3(-1.0,7.6,-3.2)],
		["f03_stair_up",Vector3(4.5,8.02,0.0),Vector3(1.4,11.5,-3.1)],
		["f05_flat_5a",Vector3(-12.0,14.42,0.0),Vector3(-14.0,13.8,2.0)],
		["f04_flat_4b",Vector3(13.0,11.22,-2.5),Vector3(15.0,10.6,-4.5)],
		["lobby",Vector3(1.925,1.43,-3.5),Vector3(1.925,1.43,-7.5)]]
	var records: Array=[]
	player.set_physics_process(false)
	for station: Array in stations:
		world.process_mode=Node.PROCESS_MODE_INHERIT
		var at: Vector3=world.adapter.root.to_global(station[1])
		player.global_position=at-Vector3.UP*player.STANDING_EYE
		player.camera.global_position=at
		player.camera.look_at(world.adapter.root.to_global(station[2]))
		eye.global_transform=player.camera.global_transform;eye.fov=player.camera.fov
		for i in 30: await RenderingServer.frame_post_draw
		world.process_mode=Node.PROCESS_MODE_DISABLED
		var row:={"station":station[0],"eye":str(eye.global_transform)}
		for budget in budgets:
			rig.set_budgets(active,budget)
			rig._accum=LightRig.INTERVAL
			rig._process(0.0)
			var shadowed:=0
			for node: Node in world.find_children("*","Light3D",true,false):
				if (node as Light3D).shadow_enabled and (node as Light3D).is_visible_in_tree():shadowed+=1
			for i in 20: await RenderingServer.frame_post_draw
			var cpu:=PackedFloat64Array();var gpu:=PackedFloat64Array();var shadow_calls:=PackedFloat64Array()
			for i in 40:
				await RenderingServer.frame_post_draw
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid()))
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
				shadow_calls.append(RenderingServer.viewport_get_render_info(view.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
			view.get_texture().get_image().save_png(directory.path_join("%s_budget%d.png"%[station[0],budget]))
			row["budget_%d"%budget]={"shadowed_lights":shadowed,"cpu_ms":_median(cpu),"gpu_ms":_median(gpu),"shadow_calls":_median(shadow_calls)}
			print("[SHADOW BUDGET] %-22s budget %d shadowed %2d shadow calls %6d cpu %.2f gpu %.2f" % [station[0],budget,shadowed,int(_median(shadow_calls)),_median(cpu),_median(gpu)])
		records.append(row)
	rig.set_budgets(active,original)
	if world.player_avatar!=null:world.player_avatar.visible=true
	world.process_mode=Node.PROCESS_MODE_INHERIT
	view.free()
	FileAccess.open(directory.path_join("shadow_budget.json"),FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT","budgets":budgets,"stations":records},"\t"))
	print("LIGHT SHADOW BUDGET: ",budgets," at ",records.size()," stations")

static func _median(values: PackedFloat64Array) -> float:
	if values.is_empty(): return 0.0
	var sorted:=values.duplicate();sorted.sort()
	return sorted[sorted.size()/2]
