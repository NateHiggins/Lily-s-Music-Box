extends "res://tests/orison_v2_vertical_route_test.gd"
## Paired renders for the storey shadow band (30 fps order w836d04dd9eb9).
## Each station renders with the band handed back (reference) and applied
## (candidate) from the same frozen frame. Writes PNG pairs, timings and draw
## counts to SHOT_DIR/shadow_band.json. Evidence class: INERT.

func _init() -> void: route_label="V2 STOREY SHADOW BAND REVIEW"

func _route() -> void:
	var directory:=OS.get_environment("SHOT_DIR")
	DirAccess.make_dir_recursive_absolute(directory)
	var band:=world.get_node_or_null("V2StoreyShadowBand")
	if band==null:
		failures.append("V2StoreyShadowBand is not mounted");return
	var view:=SubViewport.new();view.size=Vector2i(1280,720)
	view.world_3d=world.get_world_3d();view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.use_occlusion_culling=true;view.msaa_3d=get_viewport().msaa_3d
	view.positional_shadow_atlas_size=int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size",4096))
	add_child(view)
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
	var eye:=Camera3D.new();view.add_child(eye);eye.make_current()
	# The camera stands where the eye is: never render the avatar from inside its
	# head, nor the separately composited device (layer 2) or hose arm.
	eye.cull_mask=0xFFFFF&~(1<<1)&~preload("res://scripts/player/first_person_hose_arm.gd").LAYER
	if world.player_avatar!=null:world.player_avatar.visible=false
	# [name, eye (blockout local), look-at (blockout local)]
	var stations: Array=[
		["third_floor_crossing",Vector3(8.85,8.02,-2.65),Vector3(12.0,8.02,-2.65)],
		["f03_stair_down",Vector3(4.5,8.02,0.0),Vector3(1.4,5.0,-3.1)],
		["f03_stair_up",Vector3(4.5,8.02,0.0),Vector3(1.4,11.5,-3.1)],
		["f03_flat_3b",Vector3(13.5,8.02,-2.5),Vector3(15.0,7.4,-5.0)],
		["f03_gallery_window",Vector3(0.0,8.02,-10.0),Vector3(0.0,6.0,-16.0)],
		["f05_flat_5a",Vector3(-12.0,14.42,0.0),Vector3(-14.0,13.8,2.0)],
		["lobby",Vector3(1.925,1.43,-3.5),Vector3(1.925,1.43,-7.5)],
		["street",Vector3(0,1.43,-12.2),Vector3(0,1.43,-8.5)]]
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
		var row:={"station":station[0],"eye":str(eye.global_transform),"band":str(band.band_for(player.global_position))}
		for arm in ["reference","candidate"]:
			band.set_enabled(arm=="candidate")
			row[arm+"_cut"]=band.apply_now()
			for i in 20: await RenderingServer.frame_post_draw
			var cpu:=PackedFloat64Array();var gpu:=PackedFloat64Array();var shadow_calls:=PackedFloat64Array();var visible_calls:=PackedFloat64Array()
			for i in 40:
				await RenderingServer.frame_post_draw
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid()))
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
				shadow_calls.append(RenderingServer.viewport_get_render_info(view.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
				visible_calls.append(RenderingServer.viewport_get_render_info(view.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
			view.get_texture().get_image().save_png(directory.path_join(str(station[0])+"_"+arm+".png"))
			row[arm]={"cpu_ms":_median(cpu),"gpu_ms":_median(gpu),"shadow_calls":_median(shadow_calls),"visible_calls":_median(visible_calls)}
		print("[SHADOW BAND] %-22s band %s cut %d  shadow calls %d -> %d  cpu %.2f -> %.2f ms  gpu %.2f -> %.2f ms" % [station[0],row.band,int(row.candidate_cut),
			int(row.reference.shadow_calls),int(row.candidate.shadow_calls),row.reference.cpu_ms,row.candidate.cpu_ms,row.reference.gpu_ms,row.candidate.gpu_ms])
		records.append(row)
	band.set_enabled(true)
	if world.player_avatar!=null:world.player_avatar.visible=true
	world.process_mode=Node.PROCESS_MODE_INHERIT
	view.free()
	FileAccess.open(directory.path_join("shadow_band.json"),FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT","candidates":band.candidate_count(),"stations":records},"\t"))
	print("STOREY SHADOW BAND: ",band.candidate_count()," candidates; ",records.size()," paired views")

static func _median(values: PackedFloat64Array) -> float:
	if values.is_empty(): return 0.0
	var sorted:=values.duplicate();sorted.sort()
	return sorted[sorted.size()/2]
