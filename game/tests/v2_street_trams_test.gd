extends Node
## Headless contract for the trolley line (design/V2_STREET_TRAMS_2026-11-08.md): the cars are period traffic on
## a fixed path, the rails and wire lie on that path, the line runs to its headway, never by the street's
## lottery, and arcs come more often on aurora nights and in the wet, and gently under reduced flashing.
const DT := 1.0 / 30.0

var failures := 0
var checks := 0


class FakeSky:
	extends Node
	var current: Dictionary = {}
	func weather_conditions() -> Dictionary:
		return current


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("TRAM CHECK: ", label, " = ", ok)


func _nearest(points: Array, at: Vector3) -> float:
	var best := INF
	for p: Vector3 in points:
		best = minf(best, Vector2(p.x - at.x, p.z - at.z).length())
	return best


## Independently sample the loaded strips at the bottom of each displayed wheel.
func _loaded_crown(faces: PackedVector3Array, x: float, z: float) -> float:
	var result := -INF
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var u := faces[i + 1] - a
		var v := faces[i + 2] - a
		var det := u.x * v.z - u.z * v.x
		if absf(det) < 0.0000001:
			continue
		var b := ((x - a.x) * v.z - (z - a.z) * v.x) / det
		var c := (u.x * (z - a.z) - u.z * (x - a.x)) / det
		if minf(b, c) >= -0.00001 and b + c <= 1.00001:
			result = maxf(result, a.y + b * u.y + c * v.y)
	return result


func _run() -> void:
	var person := Node3D.new()
	add_child(person)
	person.position = Vector3(0, 0, -50)
	var sky := FakeSky.new()
	add_child(sky)
	var traffic := OrisonV2StreetTraffic.new()
	check(traffic.configure(person, 1929), "traffic configures from its table")
	traffic.clock_override = {"valid": true, "day": "fri", "month": 11, "day_of_month": 8, "year": 1929, "minute_of_day": 480.0}
	var line := OrisonV2StreetTrams.attach(traffic, sky)
	check(line != null, "the line attaches to the traffic from its generated table and stock")
	if line == null:
		get_tree().quit(1)
		return
	add_child(traffic)
	add_child(line)
	traffic.stage([])
	traffic._read_clock()
	check(not traffic.startup_failed and traffic._batches.has("tram_car"), "the car is drawn by the traffic's own batches")
	var kind: Dictionary = traffic._kinds[line.kind_index]
	check(bool(kind.get("rail", false)) and str(kind["class"]) == "tram", "the car is a rail kind of the tram class")
	# Its eight wheels are the traffic's to turn: none is baked into the trucks.
	var wheel_stocks := {}
	for wheel: Dictionary in kind.wheels:
		wheel_stocks[str(wheel.stock)] = true
	check((kind.wheels as Array).size() == 8 and wheel_stocks.keys() == ["tram_wheel"] and traffic._batches.has("tram_wheel"),
			"the car's eight wheels are a turning stock in the traffic's batches")

	# The lottery never sends a tram; the line does.
	var picked := false
	for i in 3000:
		if traffic._pick() == line.kind_index:
			picked = true
	check(not picked, "the street's lottery never picks a tram")

	# The path: in from a far-side cross street, along the avenue in its lane, out up the other.
	var junctions: Dictionary = traffic.data.junctions
	var far_kerb := float(line.data.far_kerb_z)
	for track in 2:
		var points: Array = line.paths[track]
		var lane_z := float(traffic.data.site.lane_west_z) if track == 0 else float(traffic.data.site.lane_east_z)
		var first: Vector3 = points[0]
		var last: Vector3 = points[points.size() - 1]
		check(first.z > far_kerb + 40.0 and last.z > far_kerb + 40.0, "track %d begins and ends up a far-side cross street" % track)
		var gap := 0.0
		var on_lane := true
		for i in points.size() - 1:
			gap = maxf(gap, (points[i] as Vector3).distance_to(points[i + 1]))
			var p: Vector3 = points[i]
			if absf(p.x) < 40.0 and absf(p.z - lane_z) > 0.02:
				on_lane = false
		check(gap < 1.3, "track %d is continuous (largest step %.2f m)" % [track, gap])
		check(on_lane, "track %d runs down the middle of its lane on the avenue" % track)
		var eastward: bool = first.x < last.x
		check(eastward == (track == 1), "track %d runs %s" % [track, "east" if track == 1 else "west"])
		check(absf(absf(first.x) - absf(float(junctions.west_x if track == 1 else junctions.east_x))) < 3.0,
				"track %d comes in at the %s junction" % [track, "west" if track == 1 else "east"])

	# Measure the loaded rail edges, including both graded cross-street turns.
	# Centre-only XZ distance cannot detect buried railheads or flat normals.
	var rails: MeshInstance3D = line.get_node("TramRails") as MeshInstance3D
	var rail_arrays: Array = rails.mesh.surface_get_arrays(0)
	var rail_vertices: PackedVector3Array = rail_arrays[Mesh.ARRAY_VERTEX]
	var rail_normals: PackedVector3Array = rail_arrays[Mesh.ARRAY_NORMAL]
	var rail_uvs: PackedVector2Array = rail_arrays[Mesh.ARRAY_TEX_UV]
	var worst_height: float = 0.0
	var worst_normal: float = 0.0
	var worst_uv: float = 0.0
	for i: int in range(0,rail_vertices.size(),3):
		var center: Vector3=(rail_vertices[i]+rail_vertices[i+1]+rail_vertices[i+2])/3.0
		var road: float=traffic.road_height(center.x,center.z)
		worst_height=maxf(worst_height,absf(center.y-road-float(line.data.line.rail_top_above_road_m)))
		var up: Vector3=traffic.road_up(center.x,center.z)
		for k: int in 3:
			worst_normal=maxf(worst_normal,rail_normals[i+k].distance_to(up))
			var j: int=(k+1)%3
			worst_uv=maxf(worst_uv,absf(rail_uvs[i+k].distance_to(rail_uvs[i+j])-rail_vertices[i+k].distance_to(rail_vertices[i+j])))
	check(rail_vertices.size()>0 and rail_vertices.size()%3==0 and worst_height<0.00005,
			"each rail triangle stays on its certified bearing (worst %.6f m)"%worst_height)
	check(worst_normal<0.00005,"rail shading normals follow each bearing facet")
	check(worst_uv<0.0002,"split rail triangles retain metricUVs")
	_bearing_controls()

	# The front truck is already on a different bearing when the body straddles a
	# join. On an entry curve the car's tangent would also put the trucks off-track.
	traffic.tracing = true
	var crown_faces := rails.mesh.get_faces()
	for west: bool in [false, true]:
		var witness := traffic.rail_journey(line.kind_index, west)
		witness.travel = 0.0
		for phase: String in ["street", "enter"]:
			witness.phase = phase
			witness.p = -20.3 * float(witness.dir)
			witness.run = 0.0
			witness.arc = PI / 4.0
			var pose := traffic._world_pose(witness)
			traffic.trace.clear()
			var counts := {}
			for stock in traffic._batches:
				counts[stock] = 0
			traffic._write_vehicle(kind, witness, counts, 0.0, pose[0], pose[1], pose[2])
			var transforms: Array = traffic.trace.tram_wheel
			var largest := 0.0
			for i in counts.tram_wheel:
				var xf: Transform3D = transforms[i]
				var tread := xf * Vector3(0, -0.5, 0)
				largest = maxf(largest, absf(tread.y - _loaded_crown(crown_faces, tread.x, tread.z)))
			check(counts.tram_wheel == 8 and largest <= 0.003,
					"all eight wheels meet loaded crowns, %s westbound=%s; error %.6f m" % [phase, west, largest])

	traffic.tracing = false

	# A car follows its rails the whole way, round both corners, and leaves.
	for track in 2:
		traffic._live.clear()
		traffic._live.append(traffic.rail_journey(line.kind_index, track == 0))
		var worst := 0.0
		var seconds := 0.0
		while not traffic._live.is_empty() and seconds < 240.0:
			traffic._advance(DT)
			seconds += DT
			if traffic._live.is_empty():
				break
			var pose := traffic._world_pose(traffic._live[0])
			worst = maxf(worst, _nearest(line.paths[track], Vector3(float(pose[0]), 0.0, float(pose[1]))))
		check(traffic._live.is_empty(), "a car on track %d completes its run (%.0f s)" % [track, seconds])
		check(worst < 0.6, "the car on track %d stays on its rails (worst %.2f m off)" % [track, worst])

	# Sharing the road: a slow wagon ahead in the lane, and the car never passes through it.
	traffic._live.clear()
	traffic.stage([{"id": "ice_wagon", "lane_west": false, "x": -20.0, "speed": 0.0}])
	var tram := traffic.rail_journey(line.kind_index, false)
	tram.phase = "street"
	tram.p = -45.0
	tram.speed = 5.0
	traffic._live.append(tram)
	var clear := true
	for i in 300:
		traffic._advance(DT)
		var wagon: Dictionary = {}
		for v: Dictionary in traffic._live:
			if int(v.kind) != line.kind_index:
				wagon = v
		if wagon.is_empty() or str(wagon.phase) != "street" or str(tram.phase) != "street":
			break
		var wagon_back := float(wagon.p) + float(traffic._kinds[int(wagon.kind)].extent[0])
		if float(tram.p) + float(kind.extent[1]) > wagon_back + 0.01:
			clear = false
	check(clear, "the car follows a slow wagon and never drives through it")

	# Headway: the morning rush, about one car every four minutes each way.
	traffic._live.clear()
	line._due = [0.0, 0.0]
	var spawned := 0
	for i in int(30.0 * 60.0 / 0.5):
		var before := line.live_cars().size()
		line.spawn_step(0.5)
		spawned += line.live_cars().size() - before
		traffic._live.clear()
	check(spawned >= 12 and spawned <= 19, "the rush-hour line sends %d cars in 30 minutes, both ways (want about 15)" % spawned)

	# Arcs: more under the aurora and in the wet.
	var base := line.arc_rate()
	sky.current = {"phenomena": [{"id": "aurora", "level": 1.0}]}
	var aurora := line.arc_rate()
	sky.current = {"phenomena": [{"id": "steve", "level": 1.0}], "wet": true}
	var steve_wet := line.arc_rate()
	sky.current = {}
	check(absf(aurora / base - float(line.data.arcs.aurora_multiplier)) < 0.01, "aurora nights multiply the arcs (%.1f to %.1f a minute)" % [base, aurora])
	check(absf(steve_wet / base - float(line.data.arcs.aurora_multiplier) * float(line.data.arcs.wet_multiplier)) < 0.01, "STEVE and wet rails multiply together")

	# A flash sits at the trolley wheel, on the wire.
	traffic._live.clear()
	var car := traffic.rail_journey(line.kind_index, true)
	car.phase = "street"
	car.p = 0.0
	car.speed = 5.0
	traffic._live.append(car)
	check(line.flash(car), "a car's trolley wheel can flash")
	var lit: Dictionary = {}
	for f: Dictionary in line._flashes:
		if float(f.left) > 0.0:
			lit = f
	var wire_y := float(traffic.data.site.road_y) + float(line.data.line.wire_height_m)
	var spark: MeshInstance3D = lit.get("spark")
	check(spark != null and absf(spark.position.y - wire_y) < 0.25, "the flash is at the wire (y %.2f, wire %.2f)" % [spark.position.y if spark else 0.0, wire_y])
	var reduce := bool(GameBoot.settings.get("reduce_flashing", false))
	GameBoot.settings["reduce_flashing"] = true
	for f: Dictionary in line._flashes:
		f.left = 0.0
	var first_soft := line.flash(car)
	var second_soft := line.flash(car)
	check(first_soft and not second_soft, "reduced flashing allows one soft glow, then a quiet spell")
	GameBoot.settings["reduce_flashing"] = reduce

	# The overhead: poles, a rosette on the Orison's brick, and every span above both wires.
	for i in 3:
		await get_tree().physics_frame
	await get_tree().process_frame
	check(line.built, "the overhead is raised")
	var poles := line.get_node_or_null("TrolleyPoles") as MultiMeshInstance3D
	var rosettes := line.get_node_or_null("TrolleyRosettes") as MultiMeshInstance3D
	check(poles != null and poles.multimesh.instance_count >= 9, "the span poles stand (%d)" % (poles.multimesh.instance_count if poles else 0))
	check(rosettes != null and rosettes.multimesh.instance_count == 1, "one rosette on the Orison's facade")
	check(line.get_node_or_null("TrolleyWire") != null and line.get_node_or_null("TramRails") != null, "wire and rails are laid")
	var supports: Array = line.data.supports
	for s: Dictionary in supports:
		check(absf(float(s.x)) > 6.0 or str(s.near) == "rosette", "support at x %.0f leaves the door clear" % float(s.x))
		check(absf(float(s.x) - 14.0) > 3.0 and absf(float(s.x) - 8.1) > 2.0 and absf(float(s.x) - 13.3) > 2.0 and absf(float(s.x) + 9.6) > 2.0,
				"support at x %.0f keeps clear of the lamps and the crossing" % float(s.x))

	print("STREET TRAMS: %s; %d checks; %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _bearing_controls() -> void:
	var provider := preload("res://scripts/building/orison_v2_street_bearing.gd").new()
	# Two separated native rectangles; never bridge the real uncovered gap.
	for x: float in [0.0,2.0]:
		provider.add_triangle([Vector3(x,.08,0),Vector3(x+1,.08,0),Vector3(x+1,.08,1)])
		provider.add_triangle([Vector3(x,.08,0),Vector3(x+1,.08,1),Vector3(x,.08,1)])
	provider._coalesce(); provider._index()
	check(provider.patches.size()==2,"coplanar triangles coalesce without filling a real gap")
	check(absf(provider.height(Vector2(.5,.5),0.0)-.08)<.000001,"certified covered road receives actual80mm bearing")
	check(provider.height(Vector2(1.5,.5),0.0)==0.0 and provider.height(Vector2(.5,1.5),0.0)==0.0,"uncovered2D gaps andside streets retain nominal bearing")
	var nominal := func(_point: Vector2) -> float: return 0.0
	var pieces: Array[Dictionary]=provider.partition(PackedVector2Array([Vector2(-.5,.25),Vector2(.5,.25),Vector2(.5,.75),Vector2(-.5,.75)]),nominal,[])
	var total: float=0.0
	var lifted: float=0.0
	for piece: Dictionary in pieces:
		var area: float=absf(provider.area(piece.poly))
		total+=area
		if int(piece.patch)>=0: lifted+=area
	check(absf(total-.5)<.000001 and absf(lifted-.25)<.000001,"boundary-crossing strip splits exactly without ramp or gap")
	provider.clear()
	provider.add_triangle([Vector3(0,-.02,0),Vector3(1,-.02,0),Vector3(0,-.02,1)])
	provider._index()
	check(provider.height(Vector2(.2,.2),0.0)==0.0,"lowered native grade automatically ceases lifting after rebind")
	provider.clear()
	check(provider.patches.is_empty() and provider.buckets.is_empty() and provider.provenance.is_empty(),"bearing cache has mounted-world lifetime and no stale owner refs")
