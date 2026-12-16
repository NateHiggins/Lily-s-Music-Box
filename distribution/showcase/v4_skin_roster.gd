extends SceneTree
## Exercise the real packaged cast without a building or a camera.
## Scene readiness must follow the game's autoloads.
const TRIO = ["stacy", "lily", "adela_voss"]
const WORK = ["work_top", "work_bottom", "work_feet"]
const STAGE = ["p_top", "p_feet", "p_head"]
const AREAS = ["arms", "chest", "feet", "hands", "head", "hips", "legs", "trunk"]
const ROSTER = [
	"cam_ortiz", "juno_kells", "lena_ortiz", "evelyn_marsh", "peter_wren",
	"mina_vale", "cal_dwyer", "iris_bell", "jonah_price", "mae_kessler", "malcolm_reed",
	"nadia_quell", "noel_price", "omar_bell", "rhea_sato", "sacha_reed", "teresa_vale",
	"transient_guests_a", "transient_guests_b"
]
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var tested = 0
var loaded_mips = {}
var visitor
var staff
var tailor
var finish


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func check(ok, claim):
	print("SHOWCASE CHECK ", claim, " ", ok)
	checks.append({"passed": bool(ok), "claim": claim})
	if not ok:
		failures += 1
	return ok


func run():
	visitor = load("res://scripts/characters/cast_model_presentation.gd")
	staff = load("res://scripts/characters/harukiya_staff_body.gd")
	tailor = load("res://showcase/supper_club.gd")
	finish = load("res://showcase/human_skin.gd")
	if check(visitor and staff and tailor and finish, "loaded cast presenters and skin finish"):
		check(tailor.OUTFITS.size() == ROSTER.size(), "nineteen evening outfits")
		for person in ROSTER + TRIO:
			await examine(person)
			loaded_mips.clear()
			await process_frame
	check(tested == 176, "all 176 original skin regions inspected")
	save_checks()
	quit(failures)


func examine(person):
	var stage = person in TRIO
	if not stage and not check(tailor.OUTFITS.has(person), person + " on the passenger list"):
		return
	var body = staff.new() if stage else visitor.new()
	var path = "" if person in ["lily", "stacy"] else "cast/"
	var model = "res://assets/characters/%s%s/%s.gltf" % [path, person, person]
	var stance = "weight_on_one_leg" if person in ["lily", "adela_voss"] else "at_ease"
	var clothes = (STAGE if person == "adela_voss" else WORK) if stage else tailor.OUTFITS[person]
	body.configure(person, model, clothes, stance)
	root.add_child(body)
	if check(body.ready_ok and body.errors.is_empty(), person + " ready"):
		if stage:
			check(body.load_standing_profiles(), person + " standing profile")
			if person != "adela_voss":
				check(dress_stage(body), person + " stage outfit and makeup")
		await audit(body, stage)
	body.queue_free()


func dress_stage(body):
	return body.wear(STAGE) and body.set_makeup("stage")


func unchanged_material(mat):
	var details = [mat]
	if mat is StandardMaterial3D:
		details.append_array([
			mat.resource_name, mat.albedo_texture, mat.albedo_color, mat.normal_texture,
			mat.normal_enabled, mat.normal_scale, mat.metallic_texture, mat.roughness_texture,
			mat.roughness, mat.metallic, mat.metallic_specular, mat.transparency,
			mat.subsurf_scatter_enabled, mat.subsurf_scatter_skin_mode, mat.subsurf_scatter_strength
		])
	return details


func surfaces(body, include_costume):
	var result = {}
	for draw in body.model.find_children("*", "MeshInstance3D", true, false):
		if draw.is_queued_for_deletion() or not draw.mesh:
			continue
		var label = str(draw.name)
		if label.begins_with("Skin_"):
			continue
		# Supper Club intentionally replaces the geometry and shader of worn garments.
		if not include_costume and label.left(2) in ["a_", "b_", "c_"]:
			continue
		var stamp = [draw.mesh, draw.skin, draw.material_override, draw.material_overlay]
		for s in draw.mesh.get_surface_count():
			var active = draw.get_active_material(s)
			stamp.append(unchanged_material(draw.mesh.surface_get_material(s)))
			stamp.append(unchanged_material(active))
			if active is StandardMaterial3D and active.subsurf_scatter_enabled:
				check(false, body.person_id + " unexpected scattering on " + label)
		result[draw] = stamp
	return result


func captures(body):
	var marks = {}
	for draw in body.model.find_children("Skin_*", "MeshInstance3D", true, false):
		var key = str(draw.name).trim_prefix("Skin_")
		if not draw.mesh or draw.mesh.get_surface_count() != 1 or marks.has(key):
			check(false, body.person_id + " unexpected skin surface " + key)
			continue
		marks[key] = {
			"draw": draw, "mesh": draw.mesh, "skin": draw.skin, "visible": draw.visible,
			"source": unchanged_material(draw.mesh.surface_get_material(0))
		}
	return marks


func mipmapped(texture):
	if not texture:
		return false
	if not loaded_mips.has(texture):
		var image = texture.get_image()
		loaded_mips[texture] = image != null and image.has_mipmaps()
	return loaded_mips[texture]


func region_ok(body, mark):
	var draw = mark.draw
	var mix = draw.get_surface_override_material(0)
	var original = draw.mesh.surface_get_material(0)
	if not (mix is StandardMaterial3D and original is StandardMaterial3D):
		return false
	return (
		draw.get_node_or_null(draw.skeleton) == body.skeleton
		and draw.mesh == mark.mesh and draw.skin and draw.skin == mark.skin
		and draw.visible == mark.visible and draw.get_active_material(0) == mix
		and mix != original and mark.source == unchanged_material(original)
		and mix.resource_name == original.resource_name
		and mix.albedo_texture and mix.albedo_texture == original.albedo_texture
		and mix.albedo_color == original.albedo_color and mix.metallic == original.metallic
		and mix.roughness == original.roughness and mix.metallic_specular < .4
		and mix.subsurf_scatter_enabled and mix.subsurf_scatter_skin_mode
		and mix.subsurf_scatter_strength > 0. and mix.normal_enabled
		and mipmapped(mix.normal_texture) and mipmapped(mix.roughness_texture)
	)


func paint_ok(head, expected):
	var paint = head.material_overlay
	return (
		paint is StandardMaterial3D and not paint.subsurf_scatter_enabled
		and paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and paint.albedo_texture and paint.albedo_texture == expected
	)


func audit(body, stage):
	var prefix = body.person_id + " "
	var rig = body.skeleton
	var outfit = body.worn_parts()
	var marks = captures(body)
	var labels = marks.keys()
	labels.sort()
	if not check(labels == AREAS, prefix + "eight partitions"):
		return
	var head = marks.head.draw
	var paint = head.material_overlay.albedo_texture if head.material_overlay else null
	var before = surfaces(body, stage)
	if stage:
		finish.apply(body)
	else:
		tailor.dress(body)
	var after = surfaces(body, true)
	check(before.size() > 0 and before.keys().all(func(d): return after.get(d) == before[d]),
		prefix + "unrelated surfaces retained")
	check(rig == body.skeleton and rig.get_bone_count() == 76 and outfit == body.worn_parts()
		and body.face.can_speak_shapes(), prefix + "rig, wardrobe and speech intact")
	var local = []
	for area in AREAS:
		var mark = marks[area]
		tested += 1
		check(region_ok(body, mark), prefix + area + " local scattering and loaded maps")
		local.append(mark.draw.get_active_material(0))
	finish.apply(body)
	check(surfaces(body, true) == after and not local.has(null)
		and local == AREAS.map(func(area): return marks[area].draw.get_active_material(0)),
		prefix + "repeat finish reuses skin and leaves clothes alone")
	if stage:
		if body.person_id != "adela_voss":
			check(paint_ok(head, paint), prefix + "transparent stage paint")
		else:
			check(not head.material_overlay, prefix + "no added makeup")
		await redress(body, rig, marks, paint)


func redress(body, rig, marks, paint):
	var prefix = body.person_id + " "
	var head = marks.head.draw
	# Let queued outfits retire before the same garment names are reused.
	await process_frame
	if body.person_id != "adela_voss":
		check(body.wear(WORK) and body.set_makeup("") and not head.material_overlay,
			prefix + "work clothes and bare face")
	else:
		check(body.set_makeup("") and not head.material_overlay, prefix + "bare face")
	await process_frame
	var path = "res://assets/characters/cast/adela_voss/adela_voss_makeup_stage.png"
	if body.person_id == "adela_voss" and not ResourceLoader.exists(path):
		check(body.wear(STAGE), prefix + "rebooked without makeup")
		finish.apply(body)
	else:
		check(dress_stage(body), prefix + "rebooked for the stage")
		var expected = load(path) if body.person_id == "adela_voss" else paint
		finish.apply(body)
		check(paint_ok(head, expected), prefix + "scattering stays off renewed makeup")
	check(body.ready_ok and rig == body.skeleton and body.errors.is_empty()
		and AREAS.all(func(k): return region_ok(body, marks[k])),
		prefix + "original skins remain qualified after changing costume")


func save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_skin_roster",
		"scope": "22 packaged bodies, evening clothes and stage changes. No visual acceptance.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	file.close()
