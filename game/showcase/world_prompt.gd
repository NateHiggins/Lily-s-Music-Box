extends RefCounted


static func mount(label: Label):
	var panel = StyleBoxFlat.new()
	panel.bg_color = Color("100f19e3")
	panel.set_corner_radius_all(7)
	panel.content_margin_left = 14
	panel.content_margin_right = 14
	panel.content_margin_top = 3
	panel.content_margin_bottom = 3
	label.add_theme_stylebox_override("normal", panel)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_color", Color("fff1cf"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var resize = func():
		var height = label.get_viewport().get_visible_rect().size.y
		label.add_theme_font_size_override(
			"font_size", clampi(roundi(height * 26. / 1080.), 17, 40)
		)
	label.get_viewport().size_changed.connect(resize)
	label.tree_exiting.connect(
		func():
			if label.get_viewport().size_changed.is_connected(resize):
				label.get_viewport().size_changed.disconnect(resize),
		CONNECT_ONE_SHOT
	)
	resize.call()
