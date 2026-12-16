extends SceneTree
## Sample the real club puppet synchronously. Separate visual identity from
## node order so an unchanged shape still matches after regrouping castings.
const Player = preload("res://showcase/v4/musician.gd")
const FORMS = preload("res://showcase/v4/closet.gd").FORMS
const DT = 1. / 60.
const UNITS = 1000000.
# Name, music clock, voice (-1 silent), dancing, waving, sitting
const STEPS = [
	["idle", 0., -1, false, false, false],
	["walk", .12, -1, false, false, false],
	["sit", .25, -1, false, false, true],
	["dance", 2.378, -1, true, false, false],
	["bell", 5.418, 0, true, false, false],
	["pluck", 6.018, 1, true, false, false],
	["damp", 6.25, 1, true, false, false],
	["wave", 6.28, 1, true, true, false],
	["resume", 6.322, 1, true, false, false],
	["reed", 14.39, 2, true, false, false],
	["brush", 15.99, 3, true, false, false],
	["rest", 16., -1, false, false, false],
	["return", 16.03, 0, false, false, false]
]


class City:
	extends Node
	var parts = {}
	var sleeve = CylinderMesh.new()
	var beat = 0.
	var kick = 0.
	var snare = .24
	var voice = 0.
	var track = ""
	var weather = ""
	var raining = false
	var wind = 0.
	var busy = false
	var lindy_live = false


var folder = OS.get_environment("ORISON_SHOWCASE_QA").replace("\\", "/").trim_suffix("/")
var names = {}
var snapshots = {}
var checks = []
var failures = 0
var interruptions = []
var samples: FileAccess
var pieces = 0
var sleeves = 0
var invalid = false


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func verify(ok: bool, label: String):
	checks.append({"claim": label, "passed": ok})
	if not ok:
		failures += 1
		print("SHOWCASE CHECK ", label, " false")


func piece(mesh: Mesh, world: Transform3D, arcs: Vector2, items: PackedStringArray):
	if not names.has(mesh) or not world.is_finite() or not arcs.is_finite():
		invalid = true
		return
	var fields = PackedStringArray([names[mesh]])
	for v in [world.basis.x, world.basis.y, world.basis.z, world.origin]:
		for axis in 3:
			fields.append(str(roundi(v[axis] * UNITS)))
	fields.append(str(roundi(arcs.x * UNITS)))
	fields.append(str(roundi(arcs.y * UNITS)))
	items.append(" ".join(fields))


func collect(node: Node, items: PackedStringArray):
	if node is Node3D and not node.visible:
		return
	# Instrument swaps hide their old rig before deferred destruction.
	if node.is_queued_for_deletion():
		invalid = true
		return
	if node is MeshInstance3D:
		var arc = Vector2.ZERO
		if names.get(node.mesh) == "sleeve":
			sleeves += 1
			arc = node.get_instance_shader_parameter("arc")
			if not arc is Vector2:
				invalid = true
				return
		piece(node.mesh, node.global_transform, arc, items)
	elif node is MultiMeshInstance3D:
		var batch = node.multimesh
		var count = batch.visible_instance_count
		if count == -1:
			count = batch.instance_count
		for i in count:
			var pose = node.global_transform * batch.get_instance_transform(i)
			piece(batch.mesh, pose, Vector2.ZERO, items)
	for child in node.get_children():
		collect(child, items)


func capture(musician, label, step):
	var key = label + "/" + step[0]
	var seconds = step[1]
	var voice = step[2]
	var pos = Vector3(.3, 0, -.21) if step[0] != "idle" else Vector3.ZERO
	var row = [
		"roof",
		pos,
		PI + .52,
		step[4],
		musician.appearance,
		255 if voice >= 0 else 0,
		step[3],
		false,
		maxi(voice, 0)
	]
	if step[0] == "return":
		musician.hide()
	musician.play(row, seconds)
	musician.follow(DT, row, false, fmod(seconds, 16.) if step[3] else -1., step[5])
	var active = voice >= 0 and not step[4]
	var correct = musician.playing == active
	if active:
		correct = correct and musician.voice == voice and musician.rig.is_visible_in_tree()
	elif musician.rig:
		correct = correct and not musician.rig.visible
	for i in musician.grips.size():
		var glove = musician.grips[i]
		correct = correct and glove.visible == (active and (i == 1 or voice != 0))
		if glove.visible:
			var wrist = musician.actor.hands[i].global_position
			correct = correct and glove.global_position.distance_to(wrist) < .001
	var items = PackedStringArray()
	invalid = false
	sleeves = 0
	collect(musician, items)
	verify(correct and not invalid and sleeves == 2 and items.size() > 12, key)
	items.sort()
	var body = "\n".join(items)
	snapshots[key] = {"pieces": items.size(), "sha256": body.sha256_text()}
	# Keep the underlying integers for component-level comparison of near ties.
	samples.store_line(key + "\t" + "\t".join(items))
	pieces += items.size()


func run():
	var camera = Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 1, 3)
	camera.make_current()
	var city = City.new()
	root.add_child(city)
	samples = FileAccess.open(folder + "/poses.tsv", FileAccess.WRITE)
	if (
		not samples
		or not preload("res://showcase/ink_band.gd").load_castings(
			"res://showcase/ink_city.glb", city.parts
		)
	):
		quit(2)
		return
	for tag in city.parts:
		for j in city.parts[tag].size():
			names[city.parts[tag][j]] = "%s.%d" % [tag, j]
	city.sleeve.height = 1.
	city.sleeve.radial_segments = 16
	city.sleeve.rings = 31
	city.sleeve.material = city.parts.StemBlack[0].surface_get_material(0)
	names[city.sleeve] = "sleeve"
	for index in range(-2, FORMS.size()):
		var role = posmod(index, 2)
		var look = [] if index < 0 else [index, index % 8, index % 7, index % 6, (index + 2) % 6]
		var label = "plain%d" % role if index < 0 else FORMS[index][0]
		var musician = Player.new()
		root.add_child(musician)
		musician.fit(city, role, look)
		for step in STEPS:
			capture(musician, label, step)
		city.lindy_live = true
		musician.free()
		if not city.lindy_live:
			interruptions.append(label)
		city.lindy_live = false
	samples.close()
	verify(snapshots.size() == (FORMS.size() + 2) * STEPS.size(), "all looks and poses")
	verify(interruptions.is_empty(), "removing a musician leaves the Lindy show live")
	var result = {
		"kind": "runtime_contract",
		"schema_version": 2,
		"suite": "v4_pose_match",
		"selector": "v4",
		"production_runtime": false,
		"scope": "Fixed-step local club rigs, every form plus two plain roles, simulated live show",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"snapshots": snapshots,
		"units": UNITS,
		"pieces": pieces,
		"poses_sha256": FileAccess.get_sha256(folder + "/poses.tsv"),
		"lindy_interruptions": interruptions,
		"status": "FAIL" if failures else "PASS"
	}
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	if not file:
		quit(3)
		return
	file.store_string(JSON.stringify(result, "  "))
	file.close()
	print("POSE MATCH ", snapshots.size(), " poses ", pieces, " parts ", failures, " failures")
	quit(1 if failures else 0)
