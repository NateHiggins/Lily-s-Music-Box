extends RefCounted
## The authored parcel is often larger than the house. Use the built roof
## for the search area, then require a matching wall and a reachable stoop.
const STYLES = {"rowhouse":0, "walkup":1, "factory":2, "commercial":2}


static func inventory(ward, skyline):
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(skyline.FINISHES))
	var roofs = {}
	for part in skyline.find_children("*__galvanized_roof", "MeshInstance3D", true, false):
		if not part.has_meta("v2_city_horizon_building"):
			continue
		var transform = ward.global_transform.affine_inverse() * part.global_transform
		roofs[part.get_meta("v2_city_horizon_building")] = transform * part.get_aabb()
	for i in manifest.buildings.size():
		var row = manifest.buildings[i]
		if not roofs.has(row.id):
			continue
		var bounds = roofs[row.id]
		var center = bounds.get_center()
		var half = bounds.size * .5
		half.y = 0.
		if Vector2(maxf(absf(center.x)-half.x,0.), maxf(absf(center.z)-half.z,0.)).length() > 250.:
			continue
		var index = 1000 + i
		var venue = STYLES[row.window_typology]
		ward.horizon_ids[row.id] = [index, venue]
		ward.register_lot(index, center, half, row.id, venue)
