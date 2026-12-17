extends SceneTree
## Exercise the directions without starting a city or writing to a player profile.
func _initialize():
	var folder = OS.get_environment("ORISON_SHOWCASE_QA")
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	var overlay = folder + "/media.zip"
	if FileAccess.file_exists(overlay) and not ProjectSettings.load_resource_pack(overlay):
		quit(8)
		return
	var guide = load("res://showcase/v4/station_guide.gd")
	var checks = []
	for home in [false, true]:
		var path = guide.PATH.duplicate()
		if home:
			path.reverse()
		for i in range(path.size()-1):
			var point = path[i]
			var target = path[i+1]
			var route = guide.lead(point, home)
			checks.append([str(point)+" toward "+str(target), not route.is_empty() and route[0].is_equal_approx(target)])
			var middle = point.lerp(target,.5)
			route = guide.lead(middle, home)
			checks.append([str(middle)+" midway to "+str(target), not route.is_empty() and route[0].is_equal_approx(target)])
	var corner = guide.lead(Vector3(14.,0.,27.),false)
	var entry = guide.lead(corner[0],false)
	checks.append(["shop before stairs", corner[0]==Vector3(26.5,0.,15.) and entry[0]==guide.PATH[0]])
	checks.append(["street sign and destination", "Eastern Plaza" in entry[1] and "Overlook" in entry[1]])
	checks.append(["exit stair guide on return",guide.lead(guide.PATH[0],true).is_empty()])
	for pair in [[Vector3(-21.,0.,0.),"Left   •   21 m"],[Vector3(4.,0.,0.),"Right   •   4 m"],
			[Vector3(0.,0.,-3.),"Ahead   •   3 m"],[Vector3(0.,0.,2.),"Behind you   •   2 m"],
			[Vector3(-3.,0.,-3.),"Ahead left   •   4 m"],[Vector3(3.,0.,3.),"Back right   •   4 m"],
			[Vector3(0.,0.,0.),""],[Vector3(.1,1.2,.1),""],[Vector3(0.,5.,0.),"Above you   •   5 m"]]:
		var suffix = "" if pair[1]=="" else "   •   "+pair[1]
		checks.append(["bearing "+str(pair[0]),guide.bearing(pair[0])==suffix])
	var errors = checks.filter(func(c): return not c[1])
	print("WAYFINDING ",checks.size()," errors ",errors)
	var out = FileAccess.open(folder+"/directions.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(checks,"  "))
	out.close()
	quit(0 if errors.is_empty() else 1)
