extends Node3D
## Text scale Stage 1 (design/ACCESSIBILITY_TEXT_SCALE_PLAN_2026-12-02.md; Lily,
## text_scale_stretch_20261202): under the canvas_items stretch the 2D canvas
## stays 720 logical pixels high at any 16:9 window, RenderScale reports the
## rendered-to-logical ratio, and 3D projection agrees with the canvas so that
## screen-centre picks, the close-look cursor and pointer warps still meet.

var failures := 0


func check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	check(str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items"
			and str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand",
			"the project stretches canvas items with the expand aspect")
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	# Any off-axis pose will do: turn and tilt so the check isn't axis-aligned.
	camera.rotate_y(deg_to_rad(23.0))
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(-8.0))
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		get_window().size = size
		for frame in 4: await get_tree().process_frame
		var view := get_viewport()
		var logical := view.get_visible_rect().size
		var tag := "%dp" % size.y
		var actual := get_window().size
		check(is_equal_approx(logical.y, 720.0), "%s: the canvas is 720 logical pixels high (%s, window %s)" % [tag, logical, actual])
		check(absf(RenderScale.of(view) - float(actual.y) / 720.0) < 0.01,
				"%s: RenderScale is rendered/logical (%.3f)" % [tag, RenderScale.of(view)])
		check(RenderScale.render_size(view) == actual,
				"%s: native-resolution checks see the window, not the canvas (%s)" % [tag, RenderScale.render_size(view)])
		var centre := logical * 0.5
		var ahead := camera.global_position - camera.global_transform.basis.z * 5.0
		var on_canvas := camera.unproject_position(ahead)
		check(on_canvas.distance_to(centre) < 1.0,
				"%s: a point dead ahead projects to the canvas centre (%s vs %s)" % [tag, on_canvas, centre])
		var ray := camera.project_ray_normal(centre)
		check(ray.distance_to(-camera.global_transform.basis.z) < 0.001,
				"%s: the canvas centre's ray is the camera's forward" % tag)
		var corner := camera.unproject_position(camera.project_position(Vector2(logical.x * 0.9, logical.y * 0.2), 4.0))
		check(corner.distance_to(Vector2(logical.x * 0.9, logical.y * 0.2)) < 1.0,
				"%s: canvas points round-trip through the camera" % tag)
		check(RenderScale.pixels(view, logical) == Vector2i(actual),
				"%s: a full-canvas pass renders at the window's size (%s)" % [tag, RenderScale.pixels(view, logical)])
	get_window().size = Vector2i(1280, 720)
	print("STRETCH STAGE 1: ", "PASS" if failures == 0 else "FAIL", "; failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
