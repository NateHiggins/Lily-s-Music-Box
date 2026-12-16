extends Node3D
## On the short return wall inside 4B, opposite the trophy cabinet.
const Art = preload("res://showcase/v4/midway_card_art.gd")
var _print: SubViewport
var _paper: Control
var _number := 0


func _ready():
	transform = Transform3D(Basis(Vector3.UP, PI), Vector3(1.12, 11.91, -1.846))
	hide()
	_layer(.91, 1.27, .018, "432235")
	_layer(.879, 1.239, .028, "c4873c")
	_layer(.85, 1.21, .038, "332332")
	_layer(.78, 1.14, .044, "d6a655")
	_layer(.75, 1.11, .049, "221c30")
	# Draw only on selection changes. There is no camera or live 3D scene in the print.
	_print = SubViewport.new()
	_print.disable_3d = true
	_print.size = Vector2i(512, 768)
	_print.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_print)
	_paper = Control.new()
	_paper.size = _print.size
	_paper.draw.connect(_paint)
	_print.add_child(_paper)
	var front = MeshInstance3D.new()
	var image = QuadMesh.new()
	image.size = Vector2(.72, 1.08)
	var ink = StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_texture = _print.get_texture()
	ink.albedo_color = Color("ebd8bf")
	image.material = ink
	front.mesh = image
	front.position.z = .056
	add_child(front)


func _layer(width, height, depth, paint):
	var rim = MeshInstance3D.new()
	var block = BoxMesh.new()
	block.size = Vector3(width, height, .017)
	var finish = StandardMaterial3D.new()
	finish.albedo_color = Color(paint)
	finish.roughness = .46
	block.material = finish
	rim.mesh = block
	rim.position.z = depth - .0085
	add_child(rim)


func _paint():
	Art.paint(_paper, Rect2(Vector2.ZERO, _paper.size), _number - 1)


func hang(number: int):
	if _number == number:
		return
	_number = number
	visible = number > 0
	if visible:
		_paper.queue_redraw()
		_print.render_target_update_mode = SubViewport.UPDATE_ONCE
