extends RefCounted
## Actual-density film raster only. The caller owns sensing and the <=8Hz
## publish cadence. No world queries, fake subjects, face state or reference pixels.
## clear() clears samples; publish() commits BOTH image and texture together.
const GRID := Vector2i(20,12)
const SIZE := Vector2i(160,96)
const MARGIN := Vector2i(10,6)
const ACTIVE := Vector2i(140,84) # Exactly7pixels per sensor sample in both axes.
const STOCK := Color(0.91,0.895,0.865,1.0)
const SHADOW := Color(0.145,0.140,0.132,1.0)
const RANGE_M := 8.0
var texture: ImageTexture
var image: Image
var last_publish_usec := 0
var publish_count := 0
var _field: Image
var _paper: Image
var _curve := PackedFloat32Array()

func _init() -> void:
	_field=Image.create(GRID.x,GRID.y,false,Image.FORMAT_RGBA8)
	image=Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	_curve.resize(256)
	for i: int in 256:
		# A gentle gelatin toe and shoulder, never a thresholded hard cut-out.
		var density: float=float(i)/255.0
		_curve[i]=pow(smoothstep(0.0,0.72,density),0.82)
	_make_paper()
	clear()
	publish()

func clear() -> void:
	# Publication is explicit so clearing between scan sweeps does not flash
	# a blank plate or cause a second GPU upload outside the caller's cap.
	_field.fill(Color(SHADOW, 0.0))

func set_sample(x: int, y: int, returns: Array[Dictionary]) -> void:
	if x<0 or y<0 or x>=GRID.x or y>=GRID.y: return
	var ordered: Array[Dictionary]=[]
	for hit: Dictionary in returns:
		if not hit.get("kind") is String or str(hit.kind).is_empty(): continue
		if typeof(hit.get("strength")) not in [TYPE_INT,TYPE_FLOAT] or typeof(hit.get("depth")) not in [TYPE_INT,TYPE_FLOAT]: continue
		var strength: float=float(hit.strength)
		var depth: float=float(hit.depth)
		if not is_finite(strength) or not is_finite(depth) or strength<0.0 or strength>1.0 or depth<0.0: continue
		ordered.append(hit) # Local list only: never reorder or mutate sensor data.
	ordered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.depth)<float(b.depth))
	var density: float=0.0
	var transmission: float=1.0
	for hit: Dictionary in ordered:
		var strength: float=float(hit.strength)
		var depth: float=float(hit.depth)
		# Range quietly attenuates actual returns; a second return is visible
		# through a weaker first one. Kind labels never draw invented anatomy.
		density+=transmission*strength/(1.0+depth/RANGE_M)
		transmission*=1.0-strength*0.72
	_field.set_pixel(x, y, Color(SHADOW, _curve[clampi(roundi(density * 255.0), 0, 255)]))

func _make_paper() -> void:
	_paper = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var grain := RandomNumberGenerator.new()
	grain.seed=19290218 # Fixed emulsion, not shimmer or gameplay RNG consumption.
	for y: int in SIZE.y:
		for x: int in SIZE.x:
			var u: float=(float(x)+0.5)/float(SIZE.x)*2.0-1.0
			var v: float=(float(y)+0.5)/float(SIZE.y)*2.0-1.0
			var vignette: float=1.0-0.027*clampf((u*u+v*v)*0.5,0.0,1.0)
			var noise: float=clampf(grain.randfn(0.0,0.0048),-0.013,0.013)
			var edge: int=mini(mini(x,SIZE.x-1-x),mini(y,SIZE.y-1-y))
			var margin: float=-0.018 if edge==0 else (-0.005 if edge==1 else 0.0)
			var level := noise + margin
			_paper.set_pixel(x, y, Color(STOCK.r*vignette+level, STOCK.g*vignette+level, STOCK.b*vignette+level))


func publish() -> void:
	var started: int=Time.get_ticks_usec()
	# Engine-side bilinear interpolation preserves sample aspect and softness;
	# no rendering viewport, shader pass or texture readback is needed.
	var exposed: Image=_field.duplicate() as Image
	exposed.resize(ACTIVE.x,ACTIVE.y,Image.INTERPOLATE_BILINEAR)
	# Native bulk operations keep the GDScript work proportional to the beam
	# count. Reuse the same published image and the same GPU texture.
	image.blit_rect(_paper, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	image.blend_rect(exposed, Rect2i(Vector2i.ZERO, ACTIVE), MARGIN)
	if texture==null: texture=ImageTexture.create_from_image(image)
	else: texture.update(image)
	last_publish_usec=Time.get_ticks_usec()-started
	publish_count+=1
