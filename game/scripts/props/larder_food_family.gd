extends "res://scripts/building/orison_v2_native_domestic_furniture.gd"
## The 4B larder's food and crockery (art/blender/scripts/build_larder_food.py):
## the native family loader, visual-only, reading the food's own runtime data.

const DATA := "res://data/orison_v2/larder_food.json"


func prepare() -> bool:
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _prepare_family(source, true)


func has_variant(id: String) -> bool:
	return _variants.has(id)
