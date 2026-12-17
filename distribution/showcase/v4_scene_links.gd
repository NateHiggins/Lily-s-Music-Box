extends SceneTree
func _initialize():
	var folder = OS.get_environment("ORISON_SHOWCASE_QA")
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(folder+"/"):
		quit(9)
		return
	if FileAccess.file_exists(folder+"/media.zip") and not ProjectSettings.load_resource_pack(folder+"/media.zip"):
		quit(8)
		return
	var issues = []
	var checked = 0
	var scenes = 0
	var sample = []
	var loaded = 0
	for resource in FileAccess.get_file_as_string(folder+"/paths.txt").split("\n",false):
		var path = resource.strip_edges()
		if "teresa_vale__b_over.gltf-" in path or "mae_kessler__c_over.gltf-" in path:
			if ResourceLoader.load(path) is PackedScene:
				loaded += 1
		var deps = ResourceLoader.get_dependencies(path)
		if not deps.is_empty():
			scenes += 1
		if "teresa_vale__b_over" in path:
			sample.assign(deps)
		for dep in deps:
			var fields = dep.split("::")
			if not fields[0].begins_with("uid://"):
				continue
			checked += 1
			var id = ResourceUID.text_to_id(fields[0])
			var mapped = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
			if mapped.is_empty() or (fields.size()>=3 and fields[2] != "" and mapped != fields[2]):
				issues.append([path,dep,mapped])
	var file = FileAccess.open(folder+"/dependencies.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"probe":FileAccess.get_sha256(folder+"/play.gd"),"paths":FileAccess.get_sha256(folder+"/paths.txt"),"loaded":loaded,"scenes":scenes,"checked":checked,"issues":issues,"sample":sample},"  "))
	file.close()
	print("TEXTURE LINKS ",scenes," scenes ",checked," links ",issues.size()," mismatches ",sample)
	quit(0 if loaded==2 and checked>0 and sample and not issues else 1)
