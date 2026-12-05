# Geometry for build_larder_food.py (exec'd there; uses its solid/box/vessel/
# prism/curved_wire/extrude helpers). Metres, Blender Z up. Every assembly sits
# on its own origin with its lowest bearing face at z=0.
import math

def loaf_outline(width,height,n=40,flare=1.1):
 """Tin-loaf section (u across, v up from 0): squared pan sides below the
 tin line, a domed crown that mushrooms slightly over them."""
 half=width*.5;tin=height*.52;pts=[]
 for i in range(n):
  t=i/n*math.tau;c=math.cos(t);s=math.sin(t)
  if s>=0:
   u=half*flare*math.copysign(abs(c)**(2/2.6),c);v=tin+(height-tin)*abs(s)**(2/2.6)
  else:
   u=half*math.copysign(abs(c)**(2/8.0),c);v=tin*(1-abs(s)**(2/8.0))
  pts.append((u,v))
 return pts

def wobble(outline,cx,cy,amount,seed):
 out=[]
 for i,(x,y) in enumerate(outline):
  a=math.atan2(y-cy,x-cx);k=1+amount*(math.sin(3*a+seed)*.6+math.sin(5*a+2*seed)*.4)
  out.append((cx+(x-cx)*k,cy+(y-cy)*k))
 return out

def circle(cx,cy,r,n=40):return [(cx+r*math.cos(i*math.tau/n),cy+r*math.sin(i*math.tau/n)) for i in range(n)]

def egg_profile(r,h,n=18):
 prof=[(0.,0.)]
 for i in range(1,n):
  t=i/n;prof.append((r*math.sqrt(max(0.,1-(2*t-1)**2))*(1+.1*(1-2*t)),h*t))
 prof.append((0.,h));return prof

def plate(identity,z=0.,scale=1.):
 p=[(0,.004),(.046,.004),(.048,0),(.054,0),(.056,.004),(.085,.011),(.113,.016),(.116,.0185),(.113,.0195),(.085,.0165),(.07,.008),(0,.0075)]
 vessel(identity+'_Plate',0,0,z,[(r*scale,h) for r,h in p],identity,'crockery');return z+.0075

def slice_flat(identity,name,cx,cy,z,toasted,yaw=0.,thick=.012):
 outline=[(u,v-.05) for u,v in loaf_outline(.105,.10)]
 c,s=math.cos(yaw),math.sin(yaw);place=lambda pts:[(cx+u*c-v*s,cy+u*s+v*c) for u,v in pts]
 prism(name+'_Crust',place(outline),z,z+thick,identity,'toast_crust' if toasted else 'crust',.0015)
 inner=[(u*.9,v*.9-.001) for u,v in outline]
 prism(name+'_Crumb',place(inner),z-.0004,z+thick+.0004,identity,'toast' if toasted else 'crumb')
 return z+thick+.0004

def fried_egg(identity,name,cx,cy,z,seed):
 white=wobble(circle(cx,cy,.034,48),cx,cy,.16,seed)
 prism(name+'_White',white,z,z+.0035,identity,'eggwhite',.0012)
 yx,yy=cx+.006*math.cos(seed),cy+.006*math.sin(seed)
 vessel(name+'_Yolk',yx,yy,z+.002,[(0,0),(.0145,0),(.0142,.003),(.0125,.0065),(.0085,.009),(0,.0102)],identity,'yolk')

# ---- ingredients -----------------------------------------------------------
I='LarderEggs'
box(I+'_Tray',(-.066,-.045,0),(.066,.045,.026),I,'pulp',.004)
for row in range(2):
 for col in range(3):
  vessel(f'{I}_Egg{row}{col}',-.043+.043*col,-.0215+.043*row,.012,egg_profile(.0205,.056),I,'eggshell')

I='LarderLoaf'
outline=loaf_outline(.11,.10)
extrude(I+'_Crust',outline,-.1,.1,I,'crust',.006)
extrude(I+'_CutFace',[(u*.92,v*.92+.003) for u,v in outline],.0975,.1005,I,'crumb')

I='LarderButter'
box(I+'_Wrapper',(-.06,-.034,0),(.06,.034,.0015),I,'wrap',0)
box(I+'_Block',(-.044,-.024,.0015),(.044,.024,.033),I,'butter',.004)

I='LarderCheese'
arc=[(.118*math.cos(math.radians(a)),.118*math.sin(math.radians(a))) for a in range(-20,21,2)]
prism(I+'_Wedge',[(0,0)]+arc,0,.058,I,'cheese',.0025)
band=[(.1175*math.cos(math.radians(a)),.1175*math.sin(math.radians(a))) for a in range(-20,21,2)]
band+= [(.1205*math.cos(math.radians(a)),.1205*math.sin(math.radians(a))) for a in range(20,-21,-2)]
prism(I+'_Rind',band,.0015,.0565,I,'rind')

I='LarderSoupTin'
vessel(I+'_Can',0,0,0,[(0,.002),(.031,.002),(.0335,0),(.0345,.0015),(.0335,.004),(.0335,.096),(.0345,.0985),(.0335,.1),(.031,.098),(0,.098)],I,'tinplate')
vessel(I+'_Label',0,0,0,[(.0332,.009),(.0339,.009),(.0339,.091),(.0332,.091),(.0332,.009)],I,'label_soup')

I='LarderCoffeeTin'
vessel(I+'_Body',0,0,0,[(0,.002),(.047,.002),(.049,0),(.0502,.002),(.049,.005),(.049,.112),(0,.112)],I,'tinplate')
vessel(I+'_Lid',0,0,0,[(0,.109),(.0505,.109),(.0512,.112),(.0512,.124),(.049,.126),(0,.126)],I,'tinplate')
vessel(I+'_Label',0,0,0,[(.0488,.014),(.0496,.014),(.0496,.100),(.0488,.100),(.0488,.014)],I,'label_coffee')

I='LarderMilk'
vessel(I+'_Bottle',0,0,0,[(0,.003),(.040,.003),(.042,0),(.0445,.006),(.045,.02),(.045,.12),(.043,.145),(.034,.17),(.025,.19),(.022,.205),(.023,.215),(.026,.222),(.024,.228),(.017,.229),(0,.229)],I,'milk')
vessel(I+'_Cap',0,0,0,[(0,.2265),(.0195,.2265),(.0198,.2305),(0,.231)],I,'cap')

# ---- dishes ----------------------------------------------------------------
I='DishEggsOnToast'
top=plate(I);top=slice_flat(I,I+'_Toast',0,0,top+.001,True)
fried_egg(I,I+'_EggA',-.02,.012,top,.4);fried_egg(I,I+'_EggB',.021,-.012,top+.0009,2.1)

I='DishCheeseToast'
top=plate(I);top=slice_flat(I,I+'_Toast',0,0,top+.001,True,.25)
melt=wobble([(u*.84,(v-.05)*.84) for u,v in loaf_outline(.105,.10,48)],0,0,.05,1.3)
c,s=math.cos(.25),math.sin(.25)
prism(I+'_Melt',[(u*c-v*s,u*s+v*c) for u,v in melt],top-.0006,top+.0045,I,'cheese_melt',.0018)

I='DishSoup'
plate(I,0,.95)
vessel(I+'_Bowl',0,0,.0075,[(0,0),(.035,0),(.037,.006),(.07,.035),(.082,.052),(.085,.055),(.082,.056),(.078,.052),(.066,.036),(.033,.011),(0,.009)],I,'crockery')
vessel(I+'_Soup',0,0,.0075,[(0,.0095),(.033,.0115),(.0628,.034),(0,.034)],I,'soup')

I='DishCoffee'
vessel(I+'_Saucer',0,0,0,[(0,.002),(.03,.002),(.032,0),(.036,0),(.038,.003),(.07,.010),(.072,.012),(.070,.0125),(.045,.0075),(.032,.0055),(0,.0055)],I,'crockery')
cup_z=.0055
vessel(I+'_Cup',0,0,cup_z,[(0,0),(.022,0),(.024,.004),(.03,.008),(.038,.03),(.041,.06),(.042,.064),(.040,.065),(.037,.06),(.034,.03),(.026,.01),(0,.009)],I,'crockery')
vessel(I+'_Coffee',0,0,cup_z,[(0,.0095),(.0255,.0105),(.0335,.03),(.0357,.052),(0,.052)],I,'coffee')
curved_wire(I+'_Handle',[(.036,0,cup_z+.052),(.05,0,cup_z+.054),(.059,0,cup_z+.045),(.058,0,cup_z+.028),(.049,0,cup_z+.019),(.033,0,cup_z+.02)],.0035,I,'crockery')

I='DishBreadAndButter'
top=plate(I);top=slice_flat(I,I+'_Slice',0,0,top+.001,False,-.2)
for k,(x,y,a) in enumerate([(-.018,.008,.3),(.02,-.014,-.5)]):
 c,s=math.cos(a),math.sin(a);hw,hd=.011,.0075
 prism(f'{I}_Pat{k}',[(x+u*c-v*s,y+u*s+v*c) for u,v in [(-hw,-hd),(hw,-hd),(hw,hd),(-hw,hd)]],top-.0004,top+.006,I,'butter',.0015)
