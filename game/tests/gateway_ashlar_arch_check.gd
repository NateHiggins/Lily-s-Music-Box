extends SceneTree
## Headless contract check for the gateway ashlar arch owner.
const Arch := preload("res://scripts/building/orison_v2_gateway_ashlar_arch.gd")
const Gateway := preload("res://assets/building/orison_v2/exterior/passage_gateway.gltf")

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	var gateway := Gateway.instantiate() as Node3D
	root.add_child(gateway)
	var proxy_count := gateway.find_children("*proxy_limestone", "MeshInstance3D", false, false).size()
	check(proxy_count == 1, "cube proxy present before mount")
	check(Arch.mount(gateway), "arch mounted")
	check(gateway.get_node_or_null("F01_OWN_STREET_retail_passage_proxy_limestone") == null, "cube proxy retired")
	check(gateway.get_node_or_null("F01_OWN_STREET_retail_passage_proxy_gateway_limestone") != null, "belt courses kept")
	var draw := gateway.get_node_or_null("GatewayAshlarArch/GatewayAshlarArch") as MeshInstance3D
	check(draw != null and draw.mesh.get_faces().size() == 960 * 3, "960 stone triangles")
	check(draw != null and draw.find_children("*", "StaticBody3D", true, false).size() == 1, "stone collision built")
	var aabb := draw.get_aabb() if draw else AABB()
	check(aabb.position.is_equal_approx(Vector3(9.87, 0.0, 27.236)) and aabb.end.is_equal_approx(Vector3(18.13, 10.74, 28.636)), "stones within the proxy envelope " + str(aabb))
	var finish := draw.material_override as StandardMaterial3D if draw else null
	check(finish != null and not finish.uv1_triplanar and finish.uv1_scale == Vector3.ONE, "per-stone UV finish")
	for tex: Texture2D in [finish.albedo_texture, finish.roughness_texture, finish.normal_texture] if finish else []:
		check(tex != null and tex.get_image().has_mipmaps(), "loaded mipmaps " + (tex.resource_path if tex else "null"))
	print("GATEWAY ASHLAR CHECK failures ", failures)
	quit(1 if failures else 0)
