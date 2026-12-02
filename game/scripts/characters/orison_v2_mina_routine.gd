extends "res://scripts/characters/orison_v2_resident_route.gd"
## V2 route ownership for Mina: the shared resident route owner with Mina's
## own animation behaviour (door gestures, tired idle) and her late hurry to
## the bodega before it shuts its night window.
const SOURCE := MINA_ROUTE
const CaptionWork := preload("res://scripts/characters/mina_caption_work.gd")
var caption_work: RefCounted

func _init() -> void:
	source_path = SOURCE
	resident = "mina_vale"

## Mina's file is Mina's: another resident cannot reuse its route.
static func valid_source_header(source: Variant) -> bool:
	return valid_route_header(source, "mina_vale")

func setup(root: Node3D) -> bool:
	if not super.setup(root) or not preload("res://scripts/characters/mina_idle_animation.gd").install(actor):
		return false
	caption_work = CaptionWork.new()
	caption_work.configure(self)
	actor.before_interact = caption_work.intercept
	return true

func _select_destination() -> void:
	super._select_destination()
	if caption_work != null and caption_work.wants_desk():
		desired_id = int(identities.caption_chair_side)
	if actor and actor.mina_animation:
		var minute: float = world.campaign_clock.minute_of_day()
		actor.mina_animation.set_idle_context(minute < 360 or minute >= 1380)

func _speed() -> float:
	return 1.42 if destination == "bodega" and world.campaign_clock.minute_of_day() >= 1420 else 1.05

func _physics_process(delta: float) -> void:
	if caption_work == null or not caption_work.tick(delta):
		super._physics_process(delta)

func _exit_tree() -> void:
	if caption_work != null:
		caption_work.close(false)
	super._exit_tree()
