extends Node3D
## A small pool of damp impressions. The controller emits only resolved floor
## strides, excluding camera moves, jumps, blocked motion and door teleports.
const COUNT = 12
const DRY_STEPS = 5
const SHELTER_STEPS = 3
var prints := []
var next := 0
var damp := 0
var city
var left := false
var elapsed := 0.
var wet_until := 0.

func setup(owner_city):
	city=owner_city
	city.demo.player.mechanical_stimulus.connect(step)

static func sole_texture() -> Texture2D:
	# One illustrated leather sole, a narrow waist, separate heel and tread.
	var image=Image.create(64,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			var u=(x-31.5)/32.
			var v=(y-63.5)/64.
			var toe=Vector2((u+.09*v)/.84,(v+.38)/.56).length()
			var heel=Vector2(u/.62,(v-.65)/.3).length()
			var mask=1.-smoothstep(.92,1.,minf(toe,heel))
			if toe<.84 and fposmod(y+absf(u)*9.,11.)<3.: mask*=.32
			image.set_pixel(x,y,Color(.055,.081,.118,mask))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _pool():
	var sole=sole_texture()
	var wash=GradientTexture2D.new()
	var ramp=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.76,.84,.89,.98])
	ramp.colors=PackedColorArray([Color.TRANSPARENT,Color.TRANSPARENT,Color.WHITE,Color.WHITE,Color.TRANSPARENT])
	wash.gradient=ramp
	wash.fill=GradientTexture2D.FILL_RADIAL
	wash.fill_from=Vector2(.5,.5)
	wash.fill_to=Vector2(1.,.5)
	for i in COUNT:
		var shoe=Decal.new()
		shoe.texture_albedo=sole
		shoe.size=Vector3(.155,.28,.31)
		shoe.normal_fade=.85
		shoe.visible=false
		add_child(shoe)
		var ripple=Decal.new()
		ripple.texture_albedo=wash
		ripple.normal_fade=.85
		ripple.visible=false
		shoe.add_child(ripple)
		prints.append([shoe,ripple,0.,0.,false])

func step(at,carrier,_strength,_direction,_radius,surface):
	var body=city.demo.player
	if carrier!=&"impulse" or surface!=&"floor" or not preload("res://showcase/input_device.gd").player_view(body.camera) or city.demo._scoping:return
	left=not left
	var side=-1. if left else 1.
	var sole=at+body.global_basis.x*.105*side
	var on_street=city.road.visible and not is_instance_valid(city.demo.bar_scene)
	var outdoors=on_street or city.deck.visible
	# The ivory key faces are raised above the street collision plane.
	var wet=outdoors and city.raining and not _sheltered(body,sole)
	if on_street:
		city.road.tread(sole)
		if city.road.strike(sole,wet,body.velocity):sole.y+=.17
	if wet:
		damp=DRY_STEPS
		wet_until=elapsed+12.
	elif damp<=0 or elapsed>wet_until:
		damp=0
		return
	elif city.raining:
		# Roof cover cuts the water supply even while the street is wet.
		damp=mini(damp,SHELTER_STEPS)
	if prints.is_empty():_pool()
	var item=prints[next]
	next=(next+1)%COUNT
	item[0].global_position=sole
	item[0].global_rotation=Vector3(0,body.global_rotation.y-side*.103,0)
	item[0].visible=true
	item[1].visible=wet
	item[2]=elapsed
	item[3]=float(damp)/DRY_STEPS
	item[4]=wet
	if not wet:damp-=1
	_draw_step(item)

# Rain stops at the arch. Under a roof the soles only carry what they
# brought in, so the trail dries out over the next few strides.
func _sheltered(body,sole) -> bool:
	var query=PhysicsRayQueryParameters3D.create(sole+Vector3.UP*2.1,sole+Vector3.UP*9.,1,[body.get_rid()])
	return not body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _draw_step(item):
	var age=elapsed-item[2]
	if age>=4.:
		item[0].visible=false
		return
	item[0].modulate=Color(1.,1.,1.,.78*item[3]*(1.-smoothstep(.8,4.,age)))
	if item[4] and item[1].visible:
		var t=clampf(age/.41,0.,1.)
		var width=.16+.54*t*(2.-t)
		item[1].size=Vector3(width,.26,width)
		item[1].modulate=Color(.68,.84,1.,.43*(1.-t))
		item[1].visible=t<1.

func _process(delta):
	elapsed+=delta
	for item in prints:
		if item[0].visible:_draw_step(item)
