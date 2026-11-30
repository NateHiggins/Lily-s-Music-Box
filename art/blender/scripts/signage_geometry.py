"""Source-sized Harukiya apparatus. No new audio, take or game authority."""
def orient(p,axis):
 x,y,z=p
 return (y,x,z) if axis=='x' else (x,z,y) if axis=='z' else (x,y,z)

def shell(name,r0,r1,depth,thickness,key,axis='y',n=64):
 verts=[]
 for y,r in [(-depth/2,r0),(depth/2,r1),(depth/2,r1-thickness),(-depth/2,r0-thickness)]:
  verts.extend(orient((r*math.cos(i*math.tau/n),y,r*math.sin(i*math.tau/n)),axis) for i in range(n))
 return solid(name,verts,[(j*n+i,j*n+(i+1)%n,((j+1)%4)*n+(i+1)%n,((j+1)%4)*n+i) for j in range(4) for i in range(n)],key)

def bore(obj,radius,at,depth=.05):
 bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=radius,depth=depth,location=C.to_3x3()@Vector(at),rotation=(math.pi/2,0,0))
 cutter=bpy.context.object;bpy.context.view_layer.objects.active=obj
 mod=obj.modifiers.new('Actual aperture','BOOLEAN');mod.operation='DIFFERENCE';mod.object=cutter
 bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True)

def profile_y(name,profile,key,n=48):
 verts=[(r*math.cos(i*math.tau/n),y,r*math.sin(i*math.tau/n)) for y,r in profile for i in range(n)]
 faces=[tuple(reversed(range(n)))]+[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for k in range(len(profile)-1) for i in range(n)]+[tuple(range((len(profile)-1)*n,len(profile)*n))]
 return solid(name,verts,faces,key)

def link(name,a,b,r,key):
 a=Vector(a);b=Vector(b);axis=(b-a).normalized();seed=Vector((0,1,0)) if abs(axis.y)<.9 else Vector((1,0,0));u=axis.cross(seed).normalized();v=axis.cross(u);n=16
 vertices=[p+r*(u*math.cos(i*math.tau/n)+v*math.sin(i*math.tau/n)) for p in [a,b] for i in range(n)]
 return solid(name,vertices,[tuple(reversed(range(n)))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))],key)

def cable(name,points,r,key):
 curve=bpy.data.curves.new(name,'CURVE');curve.dimensions='3D';curve.resolution_u=8;curve.bevel_depth=r;curve.bevel_resolution=2;curve.use_fill_caps=True
 spline=curve.splines.new('BEZIER');spline.bezier_points.add(len(points)-1)
 for p,at in zip(spline.bezier_points,points):p.co=C.to_3x3()@Vector(at);p.handle_left_type='AUTO';p.handle_right_type='AUTO'
 obj=bpy.data.objects.new(name,curve);bpy.context.scene.collection.objects.link(obj);bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj;bpy.ops.object.convert(target='MESH')
 vertices=[C.inverted().to_3x3()@v.co for v in obj.data.vertices];faces=[tuple(p.vertices) for p in obj.data.polygons];bpy.data.objects.remove(obj,do_unlink=True)
 return solid(name,vertices,faces,key)

def pan(name,size,key,wall=.002):
 w,h,d=size
 box(name+' back',(w,h,wall),(0,0,-d/2+wall/2),key,.0005)
 for x in [-1,1]:box(name+' return',(wall,h-wall,d-wall),(x*(w-wall)/2,0,wall/2),key,.00045)
 for y in [-1,1]:box(name+' end',(w-2*wall,wall,d-wall),(0,y*(h-wall)/2,wall/2),key,.00045)

def move_stock(start,offset):
 for obj,_ in pieces[start:]:
  for vertex in obj.data.vertices:vertex.co+=C.to_3x3()@Vector(offset)

# Chochin paper envelope (Lily's lantern redesign, 2026-11-30). A tall barrel
# with rounded shoulders, pasted over 31 bamboo hoops: each hoop raises a
# ridge in the paper and the paper sags slightly between hoops. The end necks
# meet the underside of the lacquered rims.
LANTERN_HALF=.305;LANTERN_RADIUS=.19;LANTERN_NECK=.090;LANTERN_RIBS=30
LANTERN_PAPER=.0012;LANTERN_SEGMENTS=64

def lantern_base(y):
 t=min(1.,abs(y)/LANTERN_HALF)
 return LANTERN_NECK+(LANTERN_RADIUS-LANTERN_NECK)*(1-t**3)**(1/3)

def lantern_profile():
 pitch=2*LANTERN_HALF/LANTERN_RIBS;rows=[]
 for k in range(LANTERN_RIBS):
  y0=-LANTERN_HALF+k*pitch
  rows.extend(y0+d for d in (0,.0011,.0024,pitch*.5,pitch-.0024,pitch-.0011))
 rows.append(LANTERN_HALF)
 return [(y,lantern_radius(y)) for y in rows]

def lantern_radius(y):
 # The paper's outer radius: the barrel, raised over each hoop and sagging between.
 pitch=2*LANTERN_HALF/LANTERN_RIBS
 f=((y+LANTERN_HALF)/pitch)%1.;d=min(f,1-f)*pitch
 return lantern_base(y)+.0038*math.exp(-(d/.0016)**2)-.0024*math.sin(math.pi*f)**2

def profiled_lantern(key):
 profile=lantern_profile()
 n=LANTERN_SEGMENTS;closed=profile+[(y,r-LANTERN_PAPER) for y,r in reversed(profile)]
 vertices=[(r*math.cos(i*math.tau/n),y,r*math.sin(i*math.tau/n)) for y,r in closed for i in range(n)]
 faces=[(j*n+i,j*n+(i+1)%n,((j+1)%len(closed))*n+(i+1)%n,((j+1)%len(closed))*n+i) for j in range(len(closed)) for i in range(n)]
 solid('Ribbed chochin paper envelope',vertices,faces,key)

def ring(name,major,minor,at,key,plane='xy',n=48,m=12):
 # A closed torus standing in the named plane, for bails and hook links.
 verts=[]
 for i in range(n):
  a=i*math.tau/n
  for j in range(m):
   b=j*math.tau/m;rr=major+minor*math.cos(b);w=minor*math.sin(b)
   p=(rr*math.cos(a),rr*math.sin(a),w) if plane=='xy' else (w,rr*math.sin(a),rr*math.cos(a))
   verts.append((p[0]+at[0],p[1]+at[1],p[2]+at[2]))
 return solid(name,verts,[(i*m+j,((i+1)%n)*m+j,((i+1)%n)*m+(j+1)%m,i*m+(j+1)%m) for i in range(n) for j in range(m)],key)

def lantern_painting_uv(obj):
 # Second UV layer for the painted pigment: one wrap of the panel around the
 # lantern. u=0.5 faces the street (+Z), u rises toward +X; v=0 is the top
 # neck along the meridian. UV1 keeps its metric paper charts.
 profile=[(y,lantern_base(y)) for y in [-LANTERN_HALF+i*2*LANTERN_HALF/400 for i in range(401)]]
 arc=[0.]
 for (y0,r0),(y1,r1) in zip(profile,profile[1:]):arc.append(arc[-1]+math.hypot(y1-y0,r1-r0))
 total=arc[-1]
 def from_top(y):
  i=max(0,min(399,int((y+LANTERN_HALF)/(2*LANTERN_HALF)*400)));f=(y-profile[i][0])/(profile[i+1][0]-profile[i][0])
  return total-(arc[i]+(arc[i+1]-arc[i])*max(0.,min(1.,f)))
 mesh=obj.data;layer=mesh.uv_layers.new(name='Painting')
 points=[C.inverted().to_3x3()@v.co for v in mesh.vertices]
 for poly in mesh.polygons:
  loops=list(poly.loop_indices);raw=[]
  for li in loops:
   p=points[mesh.loops[li].vertex_index]
   raw.append((.5+math.atan2(p.x,p.z)/math.tau,p.y,math.hypot(p.x,p.z)))
  us=[u for u,_,_ in raw]
  if max(us)-min(us)>.5:us=[u+1 if u<.5 else u for u in us]
  for li,u,(_,y,rho) in zip(loops,us,raw):
   inner=rho<lantern_radius(y)-LANTERN_PAPER*.5
   v=1-from_top(y)/total
   # Seen from inside the panel is mirrored; this keeps the inner shell's
   # chart orientation consistent with its inward normal.
   layer.data[li].uv=(1-u,.5+(v-.5)*.996) if inner else (u,v)

# The Orison blade as a 1929 deco case (Lily's redesign, 2026-11-30): a
# formed sheet-metal case with a stepped crown and stepped outer corners,
# enamelled midnight faces, gilt pinstripe panels for the crest, the name
# and the foot, and rolled brass rims that follow the outline. The wall
# edge, the 5.665 m body, the 0.85 m reach and every bracket stay put.
BLADE_H=2.8325;BLADE_LO=.34;BLADE_HI=1.19;BLADE_T=.11

def blade_outline():
 H=BLADE_H;lo=BLADE_LO;hi=BLADE_HI
 return [(lo,-H),(hi-.16,-H),(hi-.16,-H+.08),(hi-.08,-H+.08),(hi-.08,-H+.16),(hi,-H+.16),
         (hi,H-.16),(hi-.08,H-.16),(hi-.08,H-.08),(hi-.16,H-.08),(hi-.16,H),
         (.95,H),(.95,H+.07),(.88,H+.07),(.88,H+.14),(.65,H+.14),(.65,H+.07),(.58,H+.07),(.58,H),(lo,H)]

def prism(name,outline,x0,x1,key):
 # A closed slab whose side profile is the (z,y) outline, between x0 and x1.
 n=len(outline);verts=[(x,y,z) for x in (x0,x1) for z,y in outline]
 faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
 return solid(name,verts,faces,key)

def pinstripe(name,z0,z1,y0,y1,x,key,w=.008):
 for z in (z0,z1):box(name,(.0015,y1-y0+w,w),(x,(y0+y1)*.5,z),key,.0002)
 for y in (y0,y1):box(name,(.0015,w,z1-z0-w),(x,y,(z0+z1)*.5),key,.0002)

def folded_blade():
 outline=blade_outline()
 prism('Formed blade case',outline,-BLADE_T+.002,BLADE_T-.002,'iron_neutral')
 for side in [-1,1]:
  x0,x1=(BLADE_T-.002,BLADE_T+.001) if side>0 else (-BLADE_T-.001,-BLADE_T+.002)
  prism('Enamelled blade face',outline,x0,x1,'enamel')
  for (z0,y0),(z1,y1) in zip(outline,outline[1:]+outline[:1]):
   link('Rolled rim',(side*(BLADE_T+.002),y0,z0),(side*(BLADE_T+.002),y1,z1),.009,'brass_dull')
  x=side*(BLADE_T+.0018)
  # Gilt panels: the crest, the name and the foot.
  pinstripe('Gilt pinstripe',.45,1.08,1.97,2.70,x,'brass')
  pinstripe('Gilt pinstripe',.45,1.08,-1.80,1.93,x,'brass')
  pinstripe('Gilt pinstripe',.45,1.08,-2.70,-1.84,x,'brass')
 box('Transformer folded enclosure',(.16,.20,.30),(0,-BLADE_H-.30,.58),'iron_neutral',.003)

for actor in plan['actors']:
 aid=actor['id'];replacements=[]
 chosen={'M14':[0,24,25,26,28,29,30,32,33,34,35,36,37],
         'M17':[0,1,2,3,4], 'M26':[36,37,41,42]}[aid]
 # The Orison blade's hardware partitions follow its tube holders. The 2026-11
 # redesign added a crest and a foot picture on each face (12 more holder
 # draws), so its hardware indices are the original ones shifted by that.
 shift=len(actor['meshes'])-46 if aid=='M26' else 0
 for part in actor['meshes']:
  index=part['index']-shift
  if index not in chosen:continue
  current=f'{aid}_{index:03d}';start=len(pieces);key=current+'_source';static=True
  appearance=dict(part['materials'][0])
  finish=next((f for f in plan['source_finishes'] if f['actor']==actor['actor'] and (f['index']==index or aid=='M17' and index in [1,2])),None)
  if finish:appearance.update(color=finish['color'],roughness=finish['roughness'])
  material(key,appearance)
  if aid=='M14':
   if index==0:
    key='wood_dark'
    # Three fitted boards, with closed end grain and a narrow recessed seam.
    for i in range(3):box('Timber fascia board',(2.35,.1815,.05),(0,(i-1)*.184,0),key,.001)
    for x in [-1.075,1.075]:
     box('Rear cross batten',(.060,.51,.015),(x,0,-.0325),key)
     for y in [-.205,.205]:screw('Board fixing',(x,y,.0255),'brass',.003)
   elif index in [24,25,28,29]:
    key='iron_neutral';source_blank(part,key)
    # Hollow threaded socket collars at the existing pipe ends.
    for y in [-part['height']/2,part['height']/2]:tube('Threaded pipe socket',part['bottom_radius']+.004,part['bottom_radius']-.001,.018,(0,y,0),key,'y')
   elif index in [26,30]:
    shell('Open spun lamp shade',.095,.022,.10,.0015,'iron_neutral')
    tube('Rolled shade lip',.096,.092,.004,(0,-.049,0),'iron_neutral','y')
    tube('Porcelain lampholder',.023,.011,.034,(0,.028,0),'porcelain','y')
   elif index==32:
    rod('Fitted lantern bracket arm',.013,.40,(0,.01,0),'iron_neutral','y')
    tube('Lantern arm union',.019,.012,.030,(0,0,0),'iron_neutral','y')
   elif index==33:
    # The flex ends in a collar and an S-link hooked through the lantern's bail.
    cable('Braided suspension flex',[(0,-.018,0),(.003,.035,0),(0,.09,0)],.006,'rubber_aged')
    for y in [-.018,.08]:tube('Strain relief collar',.010,.006,.012,(0,y,0),'iron_neutral','y')
    ring('Suspension hook link',.0095,.0025,(0,-.033,0),'iron_neutral','yz')
   elif index in [34,36]:
    # Lacquered bentwood rim, 7 cm tall (Lily, 2026-11-30: frame the lantern
    # clearly): a band seated on the paper neck, a rolled lip and a dished cap. The bottom rim is the same turning, inverted.
    rim=[(-.0255,.0985),(-.0247,.1050),(-.0225,.1080),(.0300,.1080),(.0320,.1105),(.0365,.1105),(.0385,.1060),(.0400,.0960),(.0425,.0780),(.0450,.0620)]
    profile_y('Lacquered lantern rim',rim if index==34 else [(-y,r) for y,r in reversed(rim)],'beacon_lacquer',64)
    if index==34:
     rod('Bail eye',.006,.006,(0,.047,0),'iron_neutral','y')
     ring('Hanging bail ring',.013,.0035,(0,.0615,0),'iron_neutral','xy')
     # The lamp socket hangs inside the paper from the rim's underside.
     tube('Seated lantern socket',.021,.010,.045,(0,-.048,0),'porcelain','y')
   elif index==35:
    static=False;profiled_lantern(key)
   elif index==37:
    pan('Arrow service pan',part['size'],'iron_neutral')
    box('Removable arrow face',(.288,.838,.002),(0,0,.014),'iron_neutral')
    for x in [-.135,.135]:
     for y in [-.40,.40]:screw('Arrow cover screw',(x,y,.016),'brass',.0025)
  elif aid=='M17':
   if index in [0,1,2]:
    # Preserve the shared emission material and exact panel spans.
    static=False
    if index==0:box('Soft edge sign face',part['size'],(0,0,0),key,.0015)
    else:box('Rear-seated side return',(.05,.55,.975),(0,0,.0225),key,.0015)
   elif index==3:
    box('Bracket arm',(.05,.10,.522),(0,0,.039),'iron_neutral')
    box('Bracket wall plate',(.16,.25,.008),(0,0,-.226),'iron_neutral')
    link('Bracket triangular stay',(0,-.105,-.222),(0,-.048,.21),.009,'iron_neutral')
    for x in [-.053,.053]:
     for y in [-.08,.08]:screw('Bracket lag',(x,y,-.216),'brass',.004)
   elif index==4:
    # Open centre behind original independently controlled light faces.
    for x in [-.070,.070]:
     for z in [-.285,.285]:box('Face folded retaining lip',(.010,1.47,.030),(x,0,z),'iron_neutral')
     for y in [-.735,.735]:box('Face cap retaining lip',(.010,.030,.54),(x,y,0),'iron_neutral')
    for z in [-.296,.296]:box('Cabinet return',(.13,1.50,.008),(0,0,z),'iron_neutral')
    for y in [-.746,.746]:box('Cabinet end cap',(.13,.008,.584),(0,y,0),'iron_neutral')
    for y in [-.69,.69]:
     for x in [-.04,.04]:screw('End service screw',(x,y,.301),'brass',.003)
  else:
   half=2.8325;z0=.34
   if index==36:folded_blade()
   elif index==37:
    # The rolled edges now follow the deco outline as brass rims (index 36).
    for sy in [-1,1]:
     y=sy*(half-.35)
     box('Cantilever arm',(.060,.090,.42),(0,y,.17),'iron_neutral')
     box('Seated wall plate',(.20,.30,.035),(0,y,.018),'iron_neutral',.003)
     link('Triangular bracket stay',(0,y-sy*.55,0),(0,y,.39),.016,'iron_neutral')
     box('Brace foot plate',(.08,.12,.010),(0,y-sy*.55,.005),'iron_neutral')
     for dy in [-.043,.043]:screw('Brace foot fixing',(0,y-sy*.55+dy,.013),'brass',.004)
    for x in [-.053,.053]:
     box('Transformer suspension strap',(.024,.27,.004),(x,-half-.105,.705),'iron_neutral')
     for y in [-half+.015,-half-.205]:screw('Transformer strap fixing',(x,y,.709),'brass',.003)
    for i in range(5):box('Transformer cooling fin',(.185,.016,.28),(0,-half-.375+i*.037,.58),'metal')
    box('Existing wall condulet',(.075,.075,.11),(0,-half-.65,.055),'iron_neutral',.008)
    box('Condulet cover',(.064,.064,.004),(0,-half-.65,.112),'iron_neutral')
    for y in [-half-.674,-half-.626]:screw('Condulet screw',(0,y,.115),'brass',.003)
   elif index==41:
    for sy in [-1,1]:
     for x in [-.062,.062]:
      for y in [-.10,.10]:
       rod('Lag seated washer',.016,.003,(x,sy*(half-.35)+y,.038),'metal')
       screw('Slotted bracket lag',(x,sy*(half-.35)+y,.042),'brass',.007)
   elif index==42:
    static=False
    # Retire broad rectangular rust decals; short tapered joint trails.
    for sy in [-1,1]:
     y=sy*(half-.35)
     for x in [-.062,.062]:
      solid('Tapered anchor rain trace',[(x-.006,y-.10,.036),(x+.006,y-.10,.036),(x+.001,y-.145,.036),(x-.001,y-.145,.036),(x-.006,y-.10,.0364),(x+.006,y-.10,.0364),(x+.001,y-.145,.0364),(x-.001,y-.145,.0364)],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],key)
  name=f'{aid}_P{index:03d}';obj,used=mesh_partition(name,pieces[start:])
  if aid=='M14' and index==35:lantern_painting_uv(obj)
  replacements.append({'index':part['index'],'mesh':name,'source_type':part['type'],'size':part.get('size',[]),'preserve_material':not static,'materials':used if static else []})
  display=obj.copy();display.name=name+'_review';review.objects.link(display);display.matrix_world=pose_of(part);display['actor']=aid;display.hide_render=not part['visible']
 current=aid+'_attachments';start=len(pieces)
 if aid=='M14':
  # A common rear box explains the existing switched sign circuits. The
  # concealed incoming supply is not extended into undocumented masonry.
  box('Rear sign junction',(.10,.075,.014),(0,.20,-.032),'iron_neutral')
  for x in [-1.02,1.02]:
   cable('Board lamp branch',[(0,.20,-.032),(x,.20,-.032),(x,.282,-.032),(x,.32,.015)],.004,'rubber_aged')
   box('Board lamp flange',(.050,.06,.006),(x,.303,.014),'iron_neutral')
  cable('Lantern branch',[(0,.20,-.032),(1.20,.20,-.032),(1.42,.32,-.04),(1.42,.32,.13)],.004,'rubber_aged')
  box('Lantern arm fixing plate',(.10,.13,.012),(1.42,.32,-.054),'iron_neutral')
  for y in [.277,.363]:screw('Lantern bracket fixing',(1.42,y,-.045),'brass',.004)
 elif aid=='M17':
  # Narrow edge folds explain the existing valance thickness without covering
  # any face text. The original opaque panels keep their emission identity.
  for y in [-.59,-.05]:
   box('Valance front folded edge',(4.35,.010,.055),(0,y,1.05),'iron_neutral')
   for x in [-2.175,2.175]:box('Valance side fold',(.055,.010,1.01),(x,y,.53),'iron_neutral')
  for x in [-2.175,2.175]:
   box('Rear valance flange',(.06,.55,.008),(x,-.32,.064),'iron_neutral')
   for y in [-.52,-.13]:screw('Valance end fixing',(x,y,.070),'brass',.003)
  # Fitted sign frame = original bodega frame translated (0,2.62,.08).
  # Start at the existing independent lighting-spine front junction.
  service=plan['bodega_service'];supply_point=Vector(service['existing_front_junction'])-Vector(service['sign_offset']);sx,sy,sz=supply_point
  # A 22 mm sleeved service port in the fitted timber header, below masonry.
  port_y=plan['bodega_service_port']['center'][1]-service['sign_offset'][1]
  route=[tuple(supply_point),(sx,sy,-.30),(sx,port_y,-.30),(sx,port_y,.12),(sx,sy,.12),(-2.05,sy,.12),(-2.05,sy,.33)]
  for i,(a,b) in enumerate(zip(route,route[1:])):link('Existing-service branch '+str(i),a,b,.008,'iron_neutral')
  for at in route:
   box('Screwed conduit elbow',(.029,.029,.029),at,'iron_neutral',.004)
  for z in [-1.5,-.7]:
   box('Ceiling-seated conduit strap',(.050,.007,.025),(sx,.5265,z),'iron_neutral')
   link('Ceiling conduit hanger',(sx,.523,z),(sx,sy+.008,z),.003,'iron_neutral')
  for y in [.14,.36]:
   box('Vertical branch saddle',(.045,.018,.055),(sx,y,.0975),'iron_neutral')
  tube('Timber header insulating sleeve',.0105,.0085,.10,(sx,port_y,-.045),'rubber_aged','z')
  for z in [-.097,.007]:tube('Seated service-port escutcheon',.018,.0085,.004,(sx,port_y,z),'iron_neutral','z')
  for x in [-1.7,-.5,.65,1.55]:
   box('Conduit bearing saddle',(.045,.018,.05),(x,.48,.097),'iron_neutral')
   for dx in [-.017,.017]:screw('Conduit saddle fixing',(x+dx,.48,.082),'brass',.0025)
  link('Valance branch drop',(sx,sy,.12),(sx,-.035,.12),.006,'iron_neutral')
  link('Valance top-edge branch',(sx,-.035,.12),(sx,-.035,1.012),.006,'iron_neutral')
  box('Valance existing-light termination',(.055,.035,.04),(sx,-.035,1.01),'iron_neutral')
 if len(pieces)>start:
  obj,used=mesh_partition(aid+'_Fixed',pieces[start:]);display=obj.copy();review.objects.link(display);display['actor']=aid;display.name=aid+'_Fixed_review';additions=[{'mesh':obj.name,'materials':used}]
 else:additions=[]
 records.append({'id':actor['actor'],'script':actor['script'],'source_mesh_count':actor.get('source_mesh_count',len(actor['meshes'])),'replacements':replacements,'additions':additions})
