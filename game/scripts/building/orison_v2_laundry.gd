extends RefCounted
## Existing period laundry mechanisms at explicit basement service anchors.
const AIRER := preload("res://scripts/building/orison_v2_laundry_airer.gd")

func mount(adapter: OrisonV2AnchorAdapter) -> bool:
	var ids: Array[String] = ["B1_WASHER_01","B1_WASHER_02","B1_LAUNDRY_AIRER_01"]
	for identity in ids:
		if adapter.resolve(identity) == null: return false
	if not adapter.install_acoustic_overrides(ids): return false
	for identity in ids:
		var machine: FunctionalProp = AIRER.new() if "AIRER" in identity else WasherProp.new()
		machine.graph_node_id = identity
		machine.prop_type = "laundry_airer" if "AIRER" in identity else "washer"
		if not adapter.mount_consumer(identity,machine):
			machine.free()
			return false
	var airer := adapter.resolve("B1_LAUNDRY_AIRER_01") as AIRER
	var ceiling := adapter.root.get_node_or_null("B1_LAUNDRY/Ceiling") as MeshInstance3D
	if airer == null or not airer.mount_ceiling_contact(ceiling):
		return false
	return adapter.install_acoustic_overrides(["B1_LAUNDRY_JOIST"])
