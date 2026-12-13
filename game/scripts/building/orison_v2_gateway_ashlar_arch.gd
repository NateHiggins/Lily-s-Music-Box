extends RefCounted
## The Vantry Arcade gateway's limestone dressings as jointed cast-stone ashlar.
## The admitted cell drew its relieving arch as axis-aligned cubes on a circle,
## which read as a stepped gable. The Blender owner
## (art/blender/scripts/build_v2_gateway_ashlar_arch.py) rebuilds the same
## dressings at the same envelopes as closed stones; this mounts them in the
## gateway cell frame and retires the cube proxy. Collision is rebuilt from the
## stones, which carry the proxy's pier and plinth envelopes unchanged.
const DATA := "res://data/orison_v2/passage_gateway_ashlar_arch.json"
const ASSET := "res://assets/props/passage_gateway_ashlar_arch.glb"
const DRAW := "GatewayAshlarArch"
const KEY := "cast_stone_ashlar"

static func mount(gateway: Node3D) -> bool:
	var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if spec is not Dictionary or spec.get("schema") != "orison.v2.passage-gateway-ashlar-arch.v1" \
		or spec.get("catalog_key") != KEY:
		return false
	if FileAccess.get_sha256(ASSET) != spec.get("asset_sha256", ""):
		return false
	var retired := gateway.get_node_or_null(str(spec.retires)) as Node3D
	var scene := load(ASSET) as PackedScene
	if retired == null or scene == null:
		return false
	var root := scene.instantiate() as Node3D
	var draw := root.get_node_or_null(DRAW) as MeshInstance3D
	if draw == null or root.get_child_count() != 1 or not root.transform.is_equal_approx(Transform3D.IDENTITY) \
		or not draw.transform.is_equal_approx(Transform3D.IDENTITY) or draw.mesh == null \
		or draw.mesh.get_surface_count() != 1 or draw.mesh.get_faces().size() != int(spec.triangles) * 3:
		root.free()
		return false
	# One dressed block per 0..1 tile: per-stone UVs, never triplanar.
	var finish := MatLib.get_mat(KEY).duplicate() as StandardMaterial3D
	finish.uv1_triplanar = false
	finish.uv1_scale = Vector3.ONE
	finish.roughness = 1.
	draw.material_override = finish
	draw.set_meta("material_key", KEY)
	draw.create_trimesh_collision()
	gateway.remove_child(retired)
	retired.free()
	root.name = DRAW
	gateway.add_child(root)
	return true
