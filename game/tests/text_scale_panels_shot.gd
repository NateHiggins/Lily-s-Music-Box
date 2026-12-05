extends Node
## Review capture, not a pass/fail test: nine 2D panels opened at 200% text
## and subtitle size, each photographed (windowed, SHOT_DIR set) and checked
## for visible Controls whose global rect leaves the logical viewport. Uses
## the real panel scripts with the smallest stand-in props; no world is built.
## The player's settings are copied first and restored at the end; nothing is
## saved, and the remap screen reads a throwaway user:// file.

const RemapPanel := preload("res://scripts/ui/controls_remap_panel.gd")
const OVERFLOW_CAP := 8
const SETTLE_FRAMES := 6

## Answers the close callback every panel makes on the way out.
class CloseProp extends Node:
	var closed_calls := 0
	func panel_closed() -> void:
		closed_calls += 1

## BookshelfPanel reads prop.sorter (ShelfSort) and may call rebuild_books().
class ShelfProp extends CloseProp:
	var sorter := ShelfSort.new()
	func rebuild_books() -> void:
		pass

## ArcadePanel reads prop.machine (ArcadeMachine) and prop.cabinet (title,
## marquee_color). The machine is left unbooted: every play call guards on it,
## so the picture is blank but the text around it is the real layout.
class ArcadeProp extends CloseProp:
	var machine: ArcadeMachine
	var cabinet: Dictionary = {}

var _opened := 0
var _skipped := 0
var _shot_dir := ""


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(_on_wall_clock)
	RealityState.persistence_enabled = false
	_shot_dir = OS.get_environment("SHOT_DIR")
	if not _shot_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_shot_dir)
	var saved: Dictionary = GameBoot.settings.duplicate(true)
	await _run_all()
	GameBoot.settings = saved
	GameBoot.apply_text_scale()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("TEXT SCALE PANELS: %d opened, %d skipped" % [_opened, _skipped])
	get_tree().quit(0)


func _on_wall_clock() -> void:
	push_error("TextScalePanelsShot: wall-clock guard (150 s) reached")
	get_tree().quit(1)


## TEXT_SCALE_SHOT picks the size (default 2.0, the largest); the photos are
## named by its percentage, so a 1.0 run gives a baseline beside the 200% one.
func _shot_scale() -> float:
	var asked := OS.get_environment("TEXT_SCALE_SHOT")
	return clampf(float(asked), 1.0, 2.0) if asked.is_valid_float() else 2.0


func _scale_200() -> void:
	GameBoot.settings.text_scale = _shot_scale()
	GameBoot.settings.subtitle_scale = _shot_scale()
	GameBoot.apply_text_scale()


func _run_all() -> void:
	# Songbook: player and terminal may be null (both guarded in open/close).
	_scale_200()
	var song: SongResource = SongResource.load_song("last_train_home")
	if song == null:
		_skip("SongbookPanel", "SongResource.load_song(last_train_home) returned null")
	else:
		var book: SongbookPanel = SongbookPanel.new()
		add_child(book)
		book.open(song, null, null)
		await _report("SongbookPanel", "songbook_panel", book, true)

	_scale_200()
	var darts_prop := CloseProp.new()
	add_child(darts_prop)
	var darts: DartsPanel = DartsPanel.new()
	add_child(darts)
	darts.open(null, darts_prop)
	await _report("DartsPanel", "darts_panel", darts, true)
	darts_prop.queue_free()

	_scale_200()
	var pool_prop := CloseProp.new()
	add_child(pool_prop)
	var pool: PointBallPanel = PointBallPanel.new()
	add_child(pool)
	pool.open(null, pool_prop)
	await _report("PointBallPanel", "point_ball_panel", pool, true)
	pool_prop.queue_free()

	_scale_200()
	var letters_prop := CloseProp.new()
	add_child(letters_prop)
	var letters: DeadLettersPanel = DeadLettersPanel.new()
	add_child(letters)
	letters.open(null, letters_prop)
	await _report("DeadLettersPanel", "dead_letters_panel", letters, true)
	letters_prop.queue_free()

	_scale_200()
	var shelf_prop := ShelfProp.new()
	add_child(shelf_prop)
	if not shelf_prop.sorter.load_library():
		_skip("BookshelfPanel", "ShelfSort.load_library() failed")
	else:
		shelf_prop.sorter.begin("shot", 0.45, hash("shelf:shot"))
		var shelf: BookshelfPanel = BookshelfPanel.new()
		add_child(shelf)
		shelf.open(null, shelf_prop)
		await _report("BookshelfPanel", "bookshelf_panel", shelf, true)
	shelf_prop.queue_free()

	# Controls screen: builds in _ready, shows on open(); throwaway file.
	_scale_200()
	var remap_path := "user://tests/text_scale_panels_%d.json" % Time.get_ticks_usec()
	var remap: CanvasLayer = RemapPanel.new(remap_path)
	add_child(remap)
	remap.call(&"open")
	await _report("ControlsRemapPanel", "controls_remap_panel", remap, bool(remap.get(&"is_open")))

	# Fourth wall: shown by play(effect); consent_form is the longest banner.
	_scale_200()
	var wall: FourthWallLayer = FourthWallLayer.new()
	add_child(wall)
	var played: bool = wall.play("consent_form")
	await _report("FourthWallLayer", "fourth_wall", wall, played)

	_scale_200()
	var otis_prop := CloseProp.new()
	add_child(otis_prop)
	var otis: OtisPanel = OtisPanel.new()
	add_child(otis)
	otis.open(null, otis_prop)
	await _report("OtisPanel", "otis_panel", otis, true)
	otis_prop.queue_free()

	_scale_200()
	var arcade_prop := ArcadeProp.new()
	var entry: Dictionary = {}
	var catalog: ArcadeCatalog = ArcadeCatalog.load_catalog()
	if catalog != null and catalog.size() > 0:
		entry = catalog.at(0)
	arcade_prop.cabinet = entry if not entry.is_empty() else {"title": "UNTITLED CABINET"}
	arcade_prop.machine = ArcadeMachine.new()
	arcade_prop.add_child(arcade_prop.machine)
	add_child(arcade_prop)
	var arcade: ArcadePanel = ArcadePanel.new()
	add_child(arcade)
	arcade.open(null, arcade_prop)
	await _report("ArcadePanel", "arcade_panel", arcade, true)
	arcade_prop.queue_free()
	await _frames(2)


func _skip(label: String, reason: String) -> void:
	_skipped += 1
	print("SKIPPED %s: %s" % [label, reason])


func _report(label: String, snake: String, panel: Node, opened: bool) -> void:
	await _frames(SETTLE_FRAMES)
	opened = opened and is_instance_valid(panel) and panel.is_inside_tree()
	if opened:
		_opened += 1
	if not _shot_dir.is_empty() and DisplayServer.get_name() != "headless":
		var image: Image = get_viewport().get_texture().get_image()
		var path := _shot_dir.path_join("%s_%d.png" % [snake, roundi(_shot_scale() * 100.0)])
		if image == null or image.save_png(path) != OK:
			push_warning("TextScalePanelsShot: could not save %s" % path)
	var overflow: Array[String] = []
	if is_instance_valid(panel):
		_collect_overflow(panel, get_viewport().get_visible_rect().grow(1.0), overflow)
	print("PANEL %s: opened=%s overflow=%s" % [label, opened, overflow])
	if is_instance_valid(panel):
		if panel.has_method(&"close"):
			panel.call(&"close")
		if is_instance_valid(panel) and not panel.is_queued_for_deletion():
			panel.queue_free()
	await _frames(2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Every visible Control whose global rect leaves the viewport by more than
## 1 px. Descendants of a clipping Control (ScrollContainer and the like) are
## not reported: their overflow is scrolled or clipped, not off screen; the
## clipping Control itself still is.
func _collect_overflow(node: Node, bounds: Rect2, out: Array[String]) -> void:
	for child: Node in node.get_children():
		if out.size() >= OVERFLOW_CAP:
			return
		var control := child as Control
		if control != null:
			if not control.is_visible_in_tree():
				continue
			var rect: Rect2 = control.get_global_rect()
			if rect.has_area() and not bounds.encloses(rect):
				out.append("%s %s" % [control.get_path(), rect])
			if control.clip_contents:
				continue
		_collect_overflow(child, bounds, out)


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame
