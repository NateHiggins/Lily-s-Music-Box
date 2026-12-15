extends RefCounted
## The authored parcel is often larger than the house. Use the built roof
## for the search area, then require a matching wall and a reachable stoop.
const STYLES = {"rowhouse":0, "walkup":1, "factory":2, "commercial":2}


static func inventory(ward, skyline):
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(skyline.FINISHES))
	var roofs = {}
	var rails = {}
	for part in skyline.find_children("*__galvanized_roof", "MeshInstance3D", true, false):
		if not part.has_meta("v2_city_horizon_building"):
			continue
		var transform = ward.global_transform.affine_inverse() * part.global_transform
		roofs[part.get_meta("v2_city_horizon_building")] = transform * part.get_aabb()
	for rail in skyline.find_children("*__cast_iron", "MeshInstance3D", true, false):
		if rail.has_meta("v2_city_horizon_building"):
			var transform = ward.global_transform.affine_inverse() * rail.global_transform
			rails[rail.get_meta("v2_city_horizon_building")] = transform * rail.get_aabb()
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
		if venue == 0 and rails.has(row.id):
			var rail = rails[row.id]
			var gap = rail.get_center() - center
			var side = Vector3.RIGHT * signf(gap.x) if absf(gap.x)-half.x > absf(gap.z)-half.z else Vector3.BACK * signf(gap.z)
			var length = absf(side.dot(rail.size))
			var width = absf(side.cross(Vector3.UP).dot(rail.size))
			if length > .8 and length < 3. and width > .9 and width < 2.2:
				ward.stoops[index] = [rail.get_center() + side * length * .5, side, length]
		ward.register_lot(index, center, half, row.id, venue)
