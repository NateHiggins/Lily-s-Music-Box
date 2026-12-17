extends "v4_press_photo.gd"
## One exposure per print. No UI, cutouts or post-composited cast.
func run():
	create_timer(460.).timeout.connect(_timeout)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input and demo.bill.visible, 220.), "welcome")
	await create_timer(.55).timeout
	await press(KEY_ENTER)
	if demo.negative.visible:
		await press(KEY_ESCAPE)
	verify(demo.table.mode == Table.SOLO and not demo.table.net, "local photographer")
	demo._finish_roof(false)
	await create_timer(8.).timeout
	var road = demo.street_scene
	road.house.next_practice = 99999.
	castings = demo.orchestra.neighbours
	eye = SubViewport.new()
	eye.size = Vector2i(1600,1200)
	eye.render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.world_3d = demo.player.get_world_3d()
	root.add_child(eye)
	lens = Camera3D.new()
	eye.add_child(lens)
	lens.near = .035
	lens.far = 260.
	lens.current = true
	lens.cull_mask = demo.player.camera.cull_mask
	lens.set_cull_mask_value(19,false)
	lens.environment = demo.player.camera.environment
	# Schedule a posed sitting in this isolated photo session. Preserve live routes in play.
	var slot = floori(demo.local_train_seconds()/30.)-6
	for seat in [1,5,7,8,15]:
		castings.trips.slots[seat] = posmod(slot,48)
	await date_at("1929-03-25",12,0)
	await place(road.bar,Vector3(12,.1,20),Vector3(14,1.8,28))
	for i in 4:
		await expose("empty"+str(i),road.bar.to_global(Vector3(9.+i*3,1.55,21.+i)),road.bar.to_global(Vector3(14,2.,28.)),52.,-1)
	await sitting(4,"1929-01-07",13,15)
	await sitting(12,"1929-03-14",9,45)
	await sitting(8,"1929-08-02",6,30)
	await date_at("1929-11-08",5,15)
	var stoop = castings.actors[7]
	var between = stoop.base.lerp(castings.actors[8].base,.5)
	for j in 6:
		var axis = Vector3(sin(stoop.yaw),0,cos(stoop.yaw))
		var side = Vector3(axis.z,0,-axis.x)
		var at = between + axis*(2.3+j*.12) + side*(j-2.5)*.38 + Vector3.UP*(.45+.25*j)
		await expose("pair"+str(j),stoop.home.to_global(at),stoop.home.to_global(between+Vector3.UP*.63),43.,7)
	await sitting(10,"1929-09-18",11,0)
	await date_at("1929-06-12",16,30)
	await place(road.bar, Vector3(4.875,.11,27.), Vector3(4.875,1.55,29.))
	if not demo.bar_scene:
		road._enter()
	if await until(_bar_open,12.):
		await sitting(1,"1929-08-23",21,0)
		demo.bar_scene.post.visit_arcade(true)
		if await until(func():return demo.district()=="arcade",12.):
			await sitting(5,"1929-06-12",16,30)
			await sitting(15,"1929-04-06",10,0)
	_receipt()
	eye.queue_free()
	quit(failures)


func date_at(day,h,m):
	var first = Time.get_unix_time_from_datetime_string("1928-11-10")
	var minute = (Time.get_unix_time_from_datetime_string(day)-first)/60. + h*60 + m
	demo.preview_clock.seek(minute)
	demo.refresh_weather()
	await create_timer(.4).timeout
	var stamp = demo.preview_clock.local_datetime()
	verify("%04d-%02d-%02d" % [stamp.year,stamp.month,stamp.day] == day and stamp.hour == h, day)


func sitting(i,day,h,m):
	await date_at(day,h,m)
	if not castings.actors.has(i):
		print("UNAVAILABLE ",i)
		return
	var a = castings.actors[i]
	var mark = a.base
	var home = a.home
	var face = Vector3(sin(a.yaw),0,cos(a.yaw))
	var side = Vector3(face.z,0,-face.x)
	var height = .52 if i == 8 else (.75 if i == 10 else .97)
	await place(home,mark + face*2.1 + Vector3.UP*.08,mark+Vector3.UP*height)
	if not await until(func():return _present(i),4.):
		print("OFF SHIFT ",i)
		return
	lens.environment = demo.player.camera.environment
	for j in 6:
		var pos = mark + side*[-.64,.72,0.,1.14,-1.25,.42][j] + face*[2.15,1.9,2.7,1.55,1.85,1.24][j]
		pos.y += height + [.31,.12,.58,.47,-.16,.08][j]
		if j == 3:
			castings.call_on(i)
			await create_timer(.5).timeout
		await expose("p%d-%d"%[i,j],home.to_global(pos),home.to_global(mark+Vector3.UP*height),[48.,45.,51.,52.,46.,55.][j],i)


func expose(label,at,target,fov,i):
	lens.global_position = at
	lens.look_at(target)
	lens.fov = fov
	lens.reset_physics_interpolation()
	eye.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for frame in 4:
		await RenderingServer.frame_post_draw
	eye.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var image = eye.get_texture().get_image()
	var path = folder+"/"+label
	verify(image.save_png(path+".png")==OK,label)
	image.convert(Image.FORMAT_RGB8)
	image.adjust_bcs(1.,1.08,0.)
	image.resize(960,720,Image.INTERPOLATE_LANCZOS)
	image.save_webp(path+".webp",false,.92)
	image.resize(400,300,Image.INTERPOLATE_LANCZOS)
	image.save_jpg(path+".jpg",.9)
	plates.append({"name":label,"date":demo.preview_clock.local_datetime(),"index":i,
		"posed":i in [1,5,7,8,15],"present":i<0 or _present(i),"eye":str(at),"target":str(target),"fov":fov,
		"source_sha256":FileAccess.get_sha256(path+".png"),"print_sha256":FileAccess.get_sha256(path+".webp")})
