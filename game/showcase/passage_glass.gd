extends RefCounted
## NEIGHBOUR THRESHOLD: the glazed screen across the Vantry passage mouth
## (gateway draw ..._retail_passage_proxy_glassish) used the glTF M_glassish:
## a near-white glass-film albedo at alpha .16 and roughness 1, so it shaded as
## a matte white sheet and caught the caged lantern as a milky hotspot. Give
## that one draw clean dark shop glazing: a faint smoke tint, low roughness,
## the arcade still visible through it. Override on this draw only.

const PANE := "VantryArcade/gateway/F01_OWN_STREET_retail_passage_proxy_glassish"

func install(world: Node, _bar: Node3D) -> void:
	var pane := world.get_node_or_null(PANE) as GeometryInstance3D
	if pane == null:
		print("OVERLAY threshold glass missing")
		return
	var glass := StandardMaterial3D.new()
	glass.resource_name = "M_passage_screen_glass"
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.06, 0.075, 0.085, 0.30)
	glass.roughness = 0.12
	glass.metallic_specular = 0.6
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.material_override = glass
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("OVERLAY threshold glass smoked")
