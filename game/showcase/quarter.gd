extends "res://showcase/ink_stage.gd"
## Shot-free resident stage. Each casting is shared across shifts and has one touch socket.
const FAINT = 250.
const TURN = FAINT - 3.
const TYPES = [
	"mouse",
	"poodle",
	"dog",
	"rabbit",
	"cat",
	"frog",
	"dinosaur",
	"strip_cat",
	"brick_mouse",
	"clown",
	"clown_dog",
	"bear",
	"tiger",
	"sailor",
	"dresser",
	"silver_shoes",
	"straw",
	"tin",
	"mime",
	"sleuth",
	"doctor",
	"bird",
	"goat",
	"bath",
	"tram",
	"captain",
	"constable",
	"dancer",
	"bones",
	"clock",
	"plate",
	"piano"
]
const NAMES = [
	"Kip Washer",
	"Delia Plume",
	"Rufus Fold",
	"Skip Punch",
	"Sol Pendle",
	"Pip Tread",
	"Nell Highline",
	"Sylvie Loop",
	"Nibs Kiln",
	"Arlo Blot",
	"Scuff",
	"Bram Clover",
	"Kit Coil",
	"Rafe Splice",
	"Della Pleat",
	"Mabel Glint",
	"Orlo Ream",
	"Ivor Rivet",
	"Percy Pocket",
	"Quill Trace",
	"Doc Latch",
	"Lark",
	"Moss",
	"Pearl Basin",
	"Bell Car",
	"Cap Stan",
	"Gil Bristle",
	"Otto Tuft",
	"Vera Step",
	"Jo Twist",
	"Dot Buckle",
	"Knell",
	"Rattle",
	"Tick",
	"Tock",
	"Chip",
	"Saucer",
	"Dimple",
	"Trill",
	"Reed",
	"Una Keys",
	"Floss",
	"June",
	"Click",
	"Clack"
]
const PEOPLE = [
	[0, -3.8, -10.57, 5, 9],
	[4, -3.9, 33.45, 19, 23],
	[4, 0.98, 33.95, 16, 22],
	[1, 17, 8, 7, 15],
	[1, -37.25, -46, 11, 17],
	[3, 12.62, 43.1, 14, 20],
	[1, 62, -132, 6, 10],
	[1, 116.3, 65.6, 4, 9],
	[1, 117.7, 65.6, 5, 8],
	[2, -0.60, -6.22, 12, 18], # Stand beside the ladder, clear of the duster reach.
	[2, 1.02, -3.82, 9, 16],
	[2, 0.77, -2.41, 6, 10],
	[1, -27.6, 71.6, 8, 12],
	[4, -1.3, 33.35, 20, 23],
	[3, 16.32, 43.65, 15, 19],
	[3, 11.62, 46.07, 9, 11],
	[3, 11.6, 55.54, 5, 8],
	[3, 13.64, 61.46, 10, 16],
	[1, 5, 8, 16, 20],
	[3, 11.58, 52.96, 7, 10],
	[3, 16.48, 47.35, 10, 13],
	[0, -10.55, -6.35],
	[0, -11.34, -7.98],
	[0, 3.8, -8.15],
	[1, 19, 8],
	[1, -55.9, 66],
	[1, 50, 95],
	[1, 52, 95],
	[3, 12.7, 41.4],
	[3, 16.7, 49],
	[3, 11.33, 54],
	[3, 15.38, 57],
	[3, 16.24, 56],
	[3, 8.78, 43],
	[3, 19.04, 54.9],
	[3, 19.8, 62.5],
	[3, 21, 62.5],
	[3, 21.83, 62.5],
	[3, 18.8, 51],
	[3, 18.8, 52.2],
	[4, -5.95, 34.16],
	[4, -2.35, 35.22],
	[4, -.27, 35.21],
	[4, -5.18, 32.98],
	[4, -4.62, 31.42]
]
const EXTRAS = [
	21, 22, 23, 24, 25, 26, 26, 27, 27, 27, 28, 28, 29, 29, 30, 30, 30, 21, 22, 31, 27, 27, 28, 28
]
const INK = """shader_type spatial;
render_mode unshaded;
instance uniform float curl : instance_index(0);
instance uniform float droop : instance_index(1);
instance uniform vec2 arc : instance_index(2);
instance uniform float response : instance_index(3);
instance uniform float manner : instance_index(4);
instance uniform float variation : instance_index(6);
instance uniform float speech : instance_index(8);
instance uniform float stride : instance_index(7);
instance uniform float cadence : instance_index(5);
instance uniform float street_time : instance_index(9);

"""
const MOTION = """
    float g = COLOR.g;
    if (stride!=0. && manner!=25. && manner!=6.) {
        float leg_side=g<.36 ? -1. : 1.;
        float step_weight=1.-smoothstep(.09,.54,VERTEX.y);
        VERTEX.z+=step_weight*leg_side*.15*stride;
        VERTEX.y+=step_weight*.118*max(0.,leg_side*stride);
        VERTEX.x+=.023*stride*smoothstep(.18,1.,VERTEX.y);
    }
    // Ear discs use the camera axes around two labelled centres.
    if(manner==0. && ((g>.60 && g<.66)||(g>.84 && g<.88))) {
        vec3 centre=vec3(g<.66 ? -.268 : .268,1.584,0.);
        mat3 basis=mat3(normalize(MODELVIEW_MATRIX[0].xyz),normalize(MODELVIEW_MATRIX[1].xyz),normalize(MODELVIEW_MATRIX[2].xyz));
        VERTEX=vec3(0.,centre.y,0.)+transpose(basis)*(VERTEX-vec3(0.,centre.y,0.));
        NORMAL=transpose(basis)*NORMAL;
    }
    float step_time = street_time > 0. ? street_time : floor(TIME*12.)/12.;
    float swing = sin(step_time*3.1 + manner*2.7);
    float t = response;
    float nod = sin(t*3.14159);
    float flick = sin(t*6.28318);
    float b = COLOR.b;
    // A two-drawing wind-up, quick accent, readable hold and smaller rebound.
    float take = -.23*smoothstep(0.,.12,t)+1.38*smoothstep(.12,.29,t)
        -.15*smoothstep(.29,.39,t)-1.09*smoothstep(.62,.86,t)+.09*smoothstep(.86,1.,t);
    float clocking = step_time + manner*.71;
    float blink = 1.-smoothstep(.012,.135,abs(mod(clocking,3.83)-1.9));
    if (manner == 6.) {
        if(b>.30) VERTEX.y=mix(VERTEX.y,2.42,blink*.95);
        float weight_shift=smoothstep(.0,.25,t)-smoothstep(.64,.96,t);
        VERTEX.x-=.122*weight_shift*smoothstep(.09,.67,VERTEX.y);
        if(b>.09 && b<.16) {
            float paw=(1.-smoothstep(.12,.65,VERTEX.y))*max(0.,take);
            VERTEX.xy+=vec2(.119,.126)*paw;
        }
        VERTEX.y+=.043*sin(clocking*1.72)*smoothstep(.15,1.16,VERTEX.y);
        float neck=smoothstep(.94,2.32,VERTEX.y);
        VERTEX.y += smoothstep(.4,1.3,VERTEX.y)*.018*swing-neck*(.48*take+.032*speech);
        VERTEX.x += neck*.22*take;
        VERTEX.y += smoothstep(1.,2.4,-VERTEX.x)*(.072*sin(clocking*2.+VERTEX.x)+.28*nod);
    } else if(manner<11.) {
        bool head=g>.60 && g<.89;
        bool limb=g>.18 && g<.57;
        float side=g<.36 ? -1. : 1.;
        float beat=sin(cadence*3.14159 + manner);
        float sway=.013*beat+.011*swing;
        if(manner==0.) sway+=.043*swing;
        if(manner==1.) sway+=.041*sin(clocking*1.75);
        if(manner==7.) sway-=.06;
        float y=VERTEX.y;
        if (head) {
            float rise=manner==1. ? .169 : (manner<4. || manner==5. ? .12 : 0.);
            if(b>.06 && b<.49) {
                bool pupil=b>.29;
                float centre=(b-(pupil ? .30 : .08))*10.+rise;
                if(pupil) VERTEX.x+=.012*sign(sin(clocking*1.45))+.017*take;
                VERTEX.y=mix(y,centre,.95*blink);
            } else if(b>.5 && b<.9) {
                float hinge=(b-.52)/.18+rise;
                float open= manner==1. ? .84+.33*beat+.55*take : 1.+.32*take;
                VERTEX.y=hinge+(y-hinge)*(open+.85*speech);
                VERTEX.x*=manner==0. ? 1.-.69*take : 1.+.09*take;
                if(manner==0.) VERTEX.z+=.027*take;
            } else if(b>.92) {
                float flap=manner==3. ? smoothstep(1.53,2.11,y) : 1.-smoothstep(.88+rise,1.24+rise,y);
                if(manner==3.) VERTEX.z-=flap*(.19*take+.19*flick);
                if(manner==1.) VERTEX.z-=flap*.12*flick;
                VERTEX.x+=flap*(.028*swing+.14*flick);
                VERTEX.y+=flap*abs(flick)*.073;
            }
            // Delayed head tilt around the neck, including all facial marks.
            float tilt=.03*swing+take*(manner==2. ? .28 : manner==7. ? -.38 : -.105);
            float pivot=manner==9. ? 1.52 : .99;
            VERTEX.xy=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*(VERTEX.xy-vec2(0.,pivot))+vec2(0.,pivot);
        } else if(limb && b<.12) {
            float sole=1.-smoothstep(.16,.49,y);
            float step_cycle=sin(25.13274*t)*side;
            if(manner==4. || manner==10.) {
                VERTEX.z+=sole*.183*step_cycle;
                VERTEX.y+=sole*.128*max(0.,-side*cos(25.13274*t))*smoothstep(0.,.15,nod);
            } else if(manner==3. || manner==1.) {
                VERTEX.y+=sole*.071*max(0.,beat*side)*abs(nod);
            }
        } else if(limb || g>.9) {
            float hand=limb ? clamp((b-.2)*1.25,0.,1.) : 1.;
            float bend_weight=hand*(1.-hand)*4.;
            VERTEX.x+=side*bend_weight*(.023*swing+.085*take);
            if(side>0.) {
                if(manner==5.) {
                    VERTEX.x+=hand*hand*(.115*swing+.21*sin(t*18.85)*nod);
                    VERTEX.y+=hand*.114*take;
                } else if(manner==8.) {
                    float wind=smoothstep(0.,.17,t)-smoothstep(.17,.31,t);
                    vec3 reach=vec3(-.12*wind+.136*take,.465*wind+.22*take,-.319*wind+.171*take);
                    VERTEX+=hand*reach;
                    if(g>.9) {
                        // Launch from the palm. The pair are facing -Z, 1.4 m apart.
                        float fly=clamp((t-.27)/.44,0.,1.);
                        float roll=smoothstep(.82,1.,t);
                        vec3 grip=vec3(.312,.936,.144);
                        vec3 seat=vec3(4.98,4.64,.0);
                        vec3 offset=VERTEX-grip-reach;
                        VERTEX=mix(VERTEX,seat+offset,fly);
                        VERTEX.y+=5.2*fly*(1.-fly);
                        VERTEX+=roll*vec3(.53,-.47,0.)-roll*offset;
                    }
                } else if(manner!=0. && manner!=4. && manner!=9.) {
                    VERTEX.y+=hand*(.019*swing+(manner==1. ? -.048 : .17)*take);
                    VERTEX.x+=hand*.071*flick;
                }
            } else if(manner==1. || manner==10.) {
                VERTEX.x-=hand*.188*take;
                VERTEX.y+=hand*.209*take;
            }
        } else if(b>.9) {
            VERTEX.y+=smoothstep(.18,.68,-VERTEX.x)*(.079*swing+.19*flick);
        }
        VERTEX.x+=y*(sway+.045*flick);
        VERTEX.y+=smoothstep(.16,.81,y)*(.019*beat+.013*swing);
        if(manner==2.) VERTEX.y*=1.+.135*take;
        if(manner==10.) VERTEX.x+=.067*sin(t*25.13)*nod*y;
        if(manner==0. && limb && b<.12 && side<0.) VERTEX.y+=max(0.,swing)*.094*(1.-smoothstep(.16,.54,y));
        if(manner==0.) VERTEX.y+=smoothstep(.17,.95,y)*.078*take;
        if(manner==1.) VERTEX.z+=.203*take*y;
        if(manner==3.) VERTEX.z+=.185*take*y;
        if(manner==7.) VERTEX.y-=smoothstep(.65,1.35,y)*.11*sin(3.14159*clamp((t-.69)/.31,0.,1.));
        if(manner==3. || manner==5.) VERTEX.y+=max(0.,take-.98)*1.52;
        if(manner==9.) {
            float shrug=smoothstep(.05,.22,t)-smoothstep(.28,.49,t);
            float knee=max(0.,1.-abs(y-.41)*2.72);
            VERTEX.x+=sign(VERTEX.x)*knee*.086*shrug;
            VERTEX.z+=.162*knee*shrug;
            VERTEX.y-=smoothstep(.1,.72,y)*.149*shrug;
            if(limb && b>.12){
                float reach=clamp((b-.2)*1.25,0.,1.);
                VERTEX.x+=side*.369*reach*shrug;
                VERTEX.y+=.542*reach*shrug;
            }
            float bow=smoothstep(.64,1.7,y);
            VERTEX.z+=bow*.71*take;
            VERTEX.y-=bow*.369*take;
        }
    } else {
        // Green selects the moving part, blue measures reach or a facial pivot.
        float y=VERTEX.y;
        float x=VERTEX.x;
        float rim=manner==30. ? .486 : 0.;
        float side=g<.36 ? -1. : 1.;
        bool arm=g>.18 && g<.58 && b>.13;
        bool leg=g>.18 && g<.58 && b<.13;
        bool item=g>.92;
        bool mechanism=g>.09 && g<.17;
        float hand=arm ? clamp((b-.2)*1.25,0.,1.) : (item ? 1. : 0.);
        float foot=leg ? 1.-smoothstep(.14,.54,y) : 0.;
        float phase=variation*1.713;
        float beat=sin(cadence*3.14159+phase+manner);
        float dance=sin(clocking*3.2+phase);
        float accent=sin(18.85*t)*nod;
        float upper=smoothstep(.19,.94,y);
        // Silhouette, centre of mass and phase vary across repeated castings.
        float balance=sin(variation*2.21);
        VERTEX.x+=balance*upper*.097;
        if(manner==26.) VERTEX.x*=1.+(.19-.32*variation)*(1.-smoothstep(.65,1.19,y));
        if(manner==27.) {
            VERTEX.x*=1.-.17*balance;
            if(g>.56 && g<.64){
                VERTEX.y=1.54+(y-1.54)*(variation==1. || variation==3. ? .08 : 1.);
                VERTEX.x*=variation==2. || variation==3. ? -1. : 1.;
            }
            if(mechanism) VERTEX.x+=.068*dance*(1.-smoothstep(.8,1.19,y));
        }
        if(manner==28.) VERTEX.x+=.062*balance*sin(y*5.);
        if(manner==29. && mechanism && y<.6) VERTEX.x+=.129*dance*(1.-smoothstep(.24,.55,y));
        if(manner==30.) VERTEX.z+=.24*(y-.459)*(balance+.47);
        if(manner==31. && g>.56 && g<.64) VERTEX.y+=(x+.6)*(.043+.124*max(0.,beat)+.19*nod);
        if(manner==16.) VERTEX.x-=.128*upper;
        if(manner==19.) VERTEX.z+=.163*upper*y;
        vec3 gesture=vec3(.017*dance,.022*beat,0.);
        if(g>.69 && g<.83) {
            if(b>.11 && b<.41){
                float lid=1.-smoothstep(.02,.14,abs(mod(clocking+phase,3.89)-1.9));
                VERTEX.y=mix(y,(b-.08)*10.-rim,.95*lid);
                VERTEX.x+=.011*sign(sin(clocking+phase))+.012*nod;
            } else if(b>.46){
                float lip=(b-.52)/.18-rim;
                VERTEX.y=lip+(y-lip)*(1.+.61*take+.16*beat+.85*speech);
                VERTEX.x*=1.+.18*take;
            }
        }
        // A planted base lets gestures read against the musical idle.
        VERTEX.x+=upper*(.019*dance+.017*beat);
        VERTEX.y+=upper*(.014*beat+.009*dance);
        if(manner==11.) {
            float rise=smoothstep(.12,.59,t)-smoothstep(.71,.98,t);
            VERTEX.y+=smoothstep(.032,.31,y)*.134*rise;
            gesture+=vec3(-.122,.159,0.)*rise;
            if(mechanism){hand=1.;VERTEX.y+=.101*rise;}
        } else if(manner==12.) {
            float jump=max(0.,sin(6.28*(t-.18)))*smoothstep(.12,.23,t)*(1.-smoothstep(.67,.75,t));
            VERTEX.y+=.414*jump-.165*upper*(smoothstep(0.,.15,t)-smoothstep(.15,.29,t));
            if(mechanism) VERTEX.xy+=smoothstep(.12,.47,-x)*vec2(.164*flick,.212*accent);
            gesture.y+=.162*accent;
        } else if(manner==13.) {
            VERTEX.z+=.204*take*y*y;
            VERTEX.x+=.119*take*upper;
            if(side>0.) VERTEX.z+=foot*.29*nod;
            gesture.y-=.201*take;
        } else if(manner==14.) {
            VERTEX.x+=.094*sin(y*5.3-t*6.28)*nod*upper;
            gesture.y+=.25*accent;
            if(item) VERTEX.x+=.193*accent*(1.-smoothstep(.53,.99,y));
        } else if(manner==15.) {
            VERTEX.y+=.183*foot*max(0.,side*accent);
            gesture+=vec3(-.126*take,.135*nod,.165*take);
            if(item && y>1.04) VERTEX.z+=.19*(y-1.04)*flick;
        } else if(manner==16.) {
            if(arm && side<0.) VERTEX.y-=.35*hand*nod;
            if(item) VERTEX.xy+=vec2(-.495,.83)*nod+vec2(.127*accent,0.);
            VERTEX.x+=.124*flick*upper;
        } else if(manner==17.) {
            float delay=.22*(1.-hand);
            gesture.y+=.149*floor(2.99*smoothstep(delay,.42+delay,t))*(1.-smoothstep(.66,.96,t));
            VERTEX.x-=.071*take*upper;
        } else if(manner==18.) {
            VERTEX.y-=.29*upper*take;
            gesture=vec3(0.,.592*take+.023*accent,.168*nod);
        } else if(manner==19.) {
            VERTEX.z+=.156*take*upper;
            gesture+=vec3(-.332*take,.447*take,.251*nod);
        } else if(manner==20.) {
            gesture+=vec3(-.252,.212,.11)*take;
            if(item) hand*=smoothstep(.206,.556,x);
            VERTEX.x+=upper*(.074*take+.028*accent);
        } else if(manner==21. || manner==22.) {
            float answer=manner==21. ? max(0.,accent) : max(0.,-accent);
            VERTEX.y+=upper*.156*answer;
            gesture.xy+=vec2(.117*side,.191)*answer;
            VERTEX.z+=.172*answer*smoothstep(.85,1.49,y);
        } else if(manner==23.) {
            VERTEX.y+=foot*max(0.,side*accent)*.173;
            if(mechanism) VERTEX.x+=smoothstep(.77,1.47,y)*(.27*accent+.07*dance);
            gesture.x+=.104*side*take;
        } else if(manner==24.) {
            if(!leg) VERTEX.y-=.124*take;
            if(mechanism) VERTEX.z+=.302*take;
        } else if(manner==25. || manner==26.) {
            gesture.xy+=vec2(-.178*take,.159*nod+.068*accent);
            if(item) VERTEX.y+=.177*abs( accent );
            if(manner==25.) {
                VERTEX.z+=foot*side*.18*stride;
                VERTEX.y+=foot*.12*max(0.,side*stride);
            }
        } else if(manner==27. || manner==28.) {
            float kick=.34*beat+accent;
            VERTEX.y+=foot*.217*max(0.,side*kick);
            VERTEX.z+=foot*.34*side*kick;
            VERTEX.x+=upper*.071*kick;
            gesture.y+=side*(.086*beat+.238*accent);
            if(manner==28.) VERTEX.y+=.045*sin(34.*t+4.*y)*upper*nod;
        } else if(manner==29.) {
            if(mechanism && y>1.) VERTEX.y+=.086*sign(x)*accent;
            gesture.x-=side*.177*take;
        } else if(manner==30.) {
            float roll=.36*accent+.098*dance;
            vec2 pivot=vec2(0.,.459);
            VERTEX.xy=mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*(VERTEX.xy-pivot)+pivot;
            VERTEX.x-=.449*roll;
            gesture.y+=.183*side*flick;
        } else if(manner==31.) {
            if(mechanism) VERTEX.y-=.061*max(0.,sin(24.*x+clocking*6.))*(.45+.55*nod);
            gesture.y+=.142*side*accent;
        }
        if(arm && side<0. && manner<21. && manner!=18.) gesture=vec3(-.065*take,.067*flick,0.);
        VERTEX+=hand*gesture;
        if(arm) VERTEX.x+=side*hand*(1.-hand)*.242*take;
    }
"""
const Commute = preload("res://showcase/ink_commute.gd")
var trips = Commute.new()
var actors = {}
var pose_timer = 0.
var demo
var clock_time = 0.
var route_time = 0.
var local_route_time = 0.
var shared_drawing = -1
var outer
var sound = preload("res://showcase/quarter_sound.gd").new()


func setup(music):
	add_child(sound)
	conductor = music
	demo = music.demo
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	if (
		doc.append_from_buffer(
			FileAccess.get_file_as_bytes("res://showcase/quarter.glb"), "", state
		)
		!= OK
	):
		push_error("Missing quarter library")
		return
	var lib = doc.generate_scene(state)
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = (
		INK
		+ "void vertex(){"
		+ MOTION
		+ """
    }
    void fragment(){
        float tone=COLOR.r;
        float value=tone<.08 ? .003 : tone<.46 ? .26 : tone<.80 ? .57 : 1.;
        if(value<.01 && COLOR.g>.15 && COLOR.g<.58 && abs(NORMAL.z)<.27) value=1.;
        // The flat carriage panels and piano case have shared corner normals.
        // Use the outline pass alone there so a grazing edge never cuts across a pane.
        bool panel=(manner==24. || manner==31.) && (COLOR.g<.18 || abs(COLOR.g-.59)<.015);
        if(!panel && value>.01 && abs(NORMAL.z)<.19)value=.003;
        ALBEDO=vec3(value);
    }"""
	)
	var line = ShaderMaterial.new()
	line.shader = Shader.new()
	var source = preload("res://showcase/ink_line.gdshader").code.replace("1.45, .68", "2.95, 1.15")
	line.shader.code = (
		INK.replace("unshaded;", "unshaded,cull_front,shadows_disabled;")
		+ "void vertex(){"
		+ MOTION
		+ source.substr(source.find("vec4 p =")).replace(
			"p.xy +=", "if(manner==8. || manner==28.) width*=1.32; p.xy +="
		)
	)
	mat.next_pass = line
	for draw in lib.find_children("*", "MeshInstance3D", true, false):
		draw.mesh.surface_set_material(0, mat)
		conductor.parts[str(draw.name)] = [draw.mesh]
	lib.free()
	populate(0, conductor.deck)


func resident_scale(k: int) -> float:
	match k:
		6:
			return 3.55
		8:
			return .26
		10:
			return .39
		21, 30:
			return .51
		0, 4, 5, 7, 11, 12, 22:
			return .67
		1, 2, 3:
			return .78
	return 1.


func style_extra(node, i):
	if i < 21:
		return
	var index = EXTRAS.slice(0, i - 21).count(EXTRAS[i - 21])
	var draw = node.get_child(0)
	draw.set_instance_shader_parameter("variation", float(index))
	var shapes = {
		26: Vector3(1.26, .9, 1.14),
		27: Vector3(.89, 1.09, .91),
		29: Vector3(.87, 1.1, .9),
		30: Vector3(1.14, .91, 1.04),
		32: Vector3(.89, 1.09, .91),
		34: Vector3(.85, .85, .85),
		35: Vector3(.78, .78, .78),
		37: Vector3(1.18, 1.18, 1.18),
		38: Vector3(1.11, .93, 1.),
		39: Vector3(.91, 1.13, 1.),
		41: Vector3(.96, 1.05, 1.),
		42: Vector3(1.12, .96, 1.),
		43: Vector3(1.06, .92, 1.),
		44: Vector3(.95, 1.04, 1.)
	}
	node.scale *= shapes.get(i, Vector3.ONE)


func populate(zone, parent):
	for i in PEOPLE.size():
		var row = PEOPLE[i]
		if row[0] != zone or (actors.has(i) and is_instance_valid(actors[i].node)):
			continue
		var k = i if i < 21 else EXTRAS[i - 21]
		var at = Vector3(row[1], [19.355, 0., .015, .02, -2.8][zone], row[2])
		if zone == 1:
			var hit = parent.trace(at + Vector3.UP * 2., at - Vector3.UP * 7.)
			if hit.is_empty():
				continue
			at = hit.position
		var size = resident_scale(k)
		var node = cast(parent, "toon_" + TYPES[k], at, size)
		style_extra(node, i)
		node.set_meta("neighbour", NAMES[i])
		var draw = node.get_child(0)
		draw.visibility_range_end = 233. if k == 6 else 32. if zone == 1 else 18.
		draw.visibility_range_end_margin = 1.
		draw.extra_cull_margin = 2. if k == 8 else 1.
		draw.set_instance_shader_parameter("manner", float(k))
		var mark = Node3D.new()
		node.add_child(mark)
		mark.set_meta("quarter_socket", true)
		mark.set_meta("seat", i)
		var hand = (
			.601 if k in [11, 13, 20, 25, 26] else .395 if k in [2, 7, 9, 14, 18, 19, 27] else .476
		)
		mark.position = (
			Vector3(.83, .31, .35)
			if k == 6
			else Vector3(hand, .9 if k < 21 else .8, .205 if k < 21 else .052)
		)
		if k in [0, 4, 5, 7, 9, 14] or i >= 21:
			mark.position = Vector3(0., 1. if k == 9 else .73, .24)
		if k == 18:
			mark.position = Vector3(.389, 1.06, .121)
		if k == 23:
			mark.position = Vector3(.344, .552, .281)
		if k == 30:
			mark.position = Vector3(0., .46, .174)
		if k == 31:
			mark.position = Vector3(0., .609, .373)
		if k in [1, 2, 3]:
			mark.position.y += .169 if k == 1 else .12
		var yaw = PI if zone == 1 else 0.
		if zone == 4:
			yaw = PI * .5 if i != 2 else -PI * .5
		if zone == 3:
			yaw = PI if at.z > 60 else PI * .5 * sign(14. - at.x)
		if k in [4, 6, 26]:
			yaw = 0.
		if i == 12:
			yaw = -PI * .5
		node.rotation.y = yaw
		actors[i] = {
			"node": node,
			"home": parent, "size": node.scale, "travelling": false, "waiting": false,
			"draw": draw,
			"mark": mark,
			"base": at,
			"yaw": yaw,
			"time": -1.,
			"curb": 0.,
			"type": k,
			"zone": zone
		}
		if i == 25:
			outer = parent.trace(Vector3(245, 2, 8), Vector3(245, -7, 8))
		node.hide()
	print("QUARTER zone ", zone, " total ", actors.size())


func shift(i, hour):
	var row = PEOPLE[i]
	return row.size() > 3 and hour >= row[3] and hour < row[4]


func call_on(i):
	var actor = actors[i]
	actor.time = 0.
	if i == 8 and actors.has(7):
		actors[7].time = 0.


func greet(mark):
	var i = mark.get_meta("seat")
	call_on(i)
	sound.answer(i, actors[i], demo.errands)


func delivery(t):
	# Six metres braking, planted pause, two seconds to look and reverse.
	var u = fposmod(t, 34.)
	var d = minf(u, 34. - u)
	var x = TURN - 18. + d * 2. if d < 6. else TURN - 6. * pow(maxf(0., 1. - (d - 6.) / 6.), 2.)
	return Vector2(sqrt(x * x - 64.), PI * .5 + PI * smoothstep(16., 18., u))


# Keep the floor clear. Neighbours already within speaking distance can
# turn, trade a pair of silent gestures and return to their own business.
# Conversation and touch take priority over every ambient action.
const PARTNERS = [
	[0,23], [21,22], [3,24], [7,8], [26,27], [9,10], [10,11],
	[5,28], [15,17], [19,20], [31,32], [33,34], [35,36], [36,37],
	[38,39], [1,41], [2,42], [13,41], [43,44]
]

func exchange(i, a, now, shared):
	for pair in PARTNERS:
		if i not in pair:continue
		var phase = fposmod(now+pair[0]*7.31,24.+pair[1]%7)
		if phase>5.1:continue
		var other = pair[1] if i==pair[0] else pair[0]
		if not actors.has(other):continue
		var friend = actors[other]
		if not is_instance_valid(friend.node):
			continue
		if shared:
			# Camera culling and seat iteration order are local to each player.
			if a.home != friend.home or trips.ticket(other, now).x != Commute.HOME:
				continue
		elif friend.travelling or not friend.node.is_visible_in_tree():
			continue
		var gap = friend.base - a.base if shared else friend.node.position - a.node.position
		if gap.length_squared()>26.:continue
		var beat = phase-(.64 if i==pair[0] else 2.65)
		if beat>=0. and beat<1.45:
			a.draw.set_instance_shader_parameter("response",beat/1.45)
		return atan2(gap.x,gap.z)
	# Solitary residents go through their own authored bits on the beat.
	var task = fposmod(now+i*11.7,19.+i%13)
	if task<1.45:a.draw.set_instance_shader_parameter("response",task/1.45)
	return a.yaw


func _process(delta):
	if not is_instance_valid(demo.player):
		return
	clock_time += delta
	var shared = Commute.shared_seconds(demo)
	var linked = shared >= 0.
	if linked:
		# Lock the drawing to the service clock even when a second city
		# finishes loading mid-stride. Personal greetings still age on holds.
		var drawing = floori(shared * 12.)
		if drawing == shared_drawing and clock_time < 1. / 12.:
			return
		shared_drawing = drawing
		shared = drawing / 12.
		pose_timer = 0.
	else:
		shared_drawing = -1
		pose_timer -= delta
		if pose_timer > 0.:
			return
		pose_timer = maxf(0., pose_timer + .083333)
	var elapsed = clock_time
	clock_time = 0.
	var road = demo.street_scene
	var venue = demo.bar_scene if is_instance_valid(demo.bar_scene) else demo.parked_bar
	if is_instance_valid(road) and road.house.exterior.is_inside_tree() and not actors.has(3):
		populate(1, road.house.exterior)
		populate(2, road.grocery)
		# The hall is normally built only on the first arcade visit.
		# Reserve those same actors for trains before the hall opens.
		if not actors.has(5):populate(3,self)
	if (
		is_instance_valid(conductor.hall)
		and (not actors.has(5) or not is_instance_valid(actors[5].node) or actors[5].home!=conductor.hall.get_parent())
	):
		var hall = conductor.hall.get_parent()
		populate(3, hall)
		for actor in actors.values():
			if actor.zone!=3:continue
			actor.home = hall
			if not actor.travelling and actor.node.get_parent()!=hall:
				actor.node.reparent(hall,false)
	if (
		is_instance_valid(venue)
		and is_instance_valid(venue.room)
		and (not actors.has(1) or not is_instance_valid(actors[1].node))
	):
		populate(4, venue.room)
	var eye = get_viewport().get_camera_3d()
	if not eye:
		return
	var scheduled = is_instance_valid(road) and is_instance_valid(demo.errands)
	var now = shared if linked else (Commute.local_seconds(demo) if scheduled else 0.)
	var hour = posmod(floori(now / 120.), 24) if scheduled or linked else int(demo.preview_clock.local_datetime().hour)
	local_route_time += elapsed
	route_time = shared if linked else local_route_time
	for i in actors:
		var a = actors[i]
		var n = a.node
		if not is_instance_valid(n):
			continue
		var duty = shift(i, hour)
		var trip = trips.update(self, i, a, road, now, linked) if scheduled else Commute.HOME
		if trip==Commute.AWAY:continue
		if trip==Commute.HOME and a.home==self:
			n.hide()
			continue
		if trip==Commute.HOME and i == 25 and not outer.is_empty():
			var u = fposmod(route_time, 34.)
			var speed = 1. - smoothstep(6., 12., minf(u, 34. - u))
			a.draw.set_instance_shader_parameter(
				"stride", sin(route_time * 10.) * speed if hour >= 17 else 0.
			)
			if hour >= 17:
				var place = delivery(route_time)
				n.position = Vector3(place.x, outer.position.y, 8.)
				n.rotation.y = place.y
			else:
				n.position = a.base
				n.rotation.y = a.yaw
		var distance = n.global_position.distance_to(eye.global_position)
		n.visible = (
			distance < a.draw.visibility_range_end and (a.travelling or a.zone != 0 or conductor.deck.visible)
		)
		# The machine camera sits in the promenade. Keep a passing ink
		# resident out of the narrow gap between the lens and the glass.
		if n.visible and a.zone == 3 and is_instance_valid(conductor.hall):
			var desk = conductor.hall.counter
			if desk and desk.mode >= 0 and desk.mode != desk.PHOTO:
				var offset = eye.to_local(n.global_position)
				n.visible = not (absf(offset.x) < 1.05 and offset.z > -1.68 and offset.z < .52)
		if not n.visible or not n.is_visible_in_tree():
			continue
		if sound.index == i:
			var frame = int(sound.voice.get_playback_position() * 12.)
			var jaw = 0.
			if sound.voice.playing and frame >= 0 and frame < sound.envelope.length():
				jaw = sound.envelope.substr(frame, 1).hex_to_int() / 15.
			a.draw.set_instance_shader_parameter("speech", jaw)
		if a.time >= 0.:
			a.time += elapsed
			if a.time > 1.45:
				a.time = -1.
		var t = maxf(0., a.time / 1.45)
		if linked and a.travelling and a.time < 0. and sound.index != i:
			t = a.curb
		a.draw.set_instance_shader_parameter("street_time", shared if linked else 0.)
		a.draw.set_instance_shader_parameter("response", t)
		a.draw.set_instance_shader_parameter(
			"cadence", floor(conductor.beat * 12.) / 12. if duty or i >= 21 else 0.
		)
		if a.travelling:continue
		if i == 25 and hour >= 17:
			continue
		var look = n.get_parent().to_local(eye.global_position) - n.position
		var yaw = a.yaw
		if scheduled and distance>2.8 and a.time<0. and sound.index!=i and i!=6:
			yaw = exchange(i, a, now, linked)
		elif distance < 3.8 and i not in [6, 7, 8]:
			yaw = atan2(look.x, look.z)
		n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1., elapsed * 7.))
		if i == 4:
			n.position = a.base + Vector3(.44 * sin(t * TAU), 0., .44 * (1. - cos(t * TAU)))
		if i == 10:
			n.position = a.base + n.basis.z * .28 * sin(t * PI)
