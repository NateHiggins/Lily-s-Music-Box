shader_type spatial;
// Depth is written like the waking cell's membrane, so the comic pass's native mask
// covers the bell head and keeps it real instead of flattening it into tone bands.
render_mode blend_mix,depth_draw_always,cull_back;
#include "res://shaders/lamp_optical_sample.gdshaderinc"
#include "res://shaders/guide_bell_deform.gdshaderinc"
#include "res://shaders/guide_bell_living.gdshaderinc"
uniform sampler2D albedo_map : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic;
uniform sampler2D scene_color : hint_screen_texture,filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest;
// The bell head and the vacuoles as the waking cell's lens (see guide_bell_living.gdshaderinc):
// the scene behind bent by the membrane with red, green and blue apart, the purple of the
// film's own absorption, a vein net, an opal halo in two bands, and an ink contour with
// a line round the mouth.
varying vec3 v_rest;
varying float v_ink;
void vertex(){
 v_rest=VERTEX;
 cell_height=VERTEX.y;NORMAL=bell_normal(NORMAL,VERTEX);TANGENT=bell_normal(TANGENT,VERTEX);BINORMAL=bell_normal(BINORMAL,VERTEX);VERTEX=bell_deform(VERTEX,MODEL_MATRIX);optical_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 LampOpticalSample s=sample_lamp_optics(optical_world);
 float life=1.0-wilt;
 float lip=exp(-pow((cell_height-.595)*100.0,2.0));
 vec3 pigment=texture(albedo_map,UV).rgb;
 float density=clamp((.45-dot(pigment,vec3(.2126,.7152,.0722)))*5.0+.75,.35,1.3);
 float thickness=.0035*density+.010*lip+.022*wilt;
 float grazing=1.0-abs(dot(NORMAL,VIEW));
 vec3 transport=exp(-vec3(14.0,19.0,13.0)*thickness/max(.2,1.0-grazing));
 vec3 micro=texture(normal_map,UV).rgb*2.0-1.0;
 vec3 n=normalize(NORMAL+(TANGENT*micro.x+BINORMAL*micro.y)*.3);
 float cos_v=clamp(dot(n,VIEW),0.0,1.0);
 float fres=pow(1.0-cos_v,3.0);
 float veins=living_veins(v_rest*34.0+seed_phase*2.3,.07);
 // Lensing with dispersion: a thicker, more curved membrane bends the view behind it more.
 vec2 bend=n.xy*(.03+thickness*2.5)*(.4+fres*1.6);
 float lod=.2+fres*1.5+thickness*20.0;
 vec2 uv=clamp(SCREEN_UV+bend,vec2(.001),vec2(.999));
 if(texture(scene_depth,uv).r>FRAGCOORD.z)bend=vec2(0.0);
 vec3 behind;
 behind.r=textureLod(scene_color,clamp(SCREEN_UV+bend*.7,vec2(.001),vec2(.999)),lod).r;
 behind.g=textureLod(scene_color,clamp(SCREEN_UV+bend,vec2(.001),vec2(.999)),lod).g;
 behind.b=textureLod(scene_color,clamp(SCREEN_UV+bend*1.3,vec2(.001),vec2(.999)),lod).b;
 vec3 stock=mix(pigment*(.96+.04*sin(seed_phase)),vec3(.25,.18,.28),wilt*.8);
 vec3 opal=living_opal(veins,cos_v,v_rest.y*27.0+organ_time*.25+seed_phase);
 float sheen=living_rim(fres,.02);
 // Ink: the contour, and a line round the bell's mouth.
 v_ink=max(living_ink(NORMAL,VIEW,living_ink_px,VIEWPORT_SIZE.y),smoothstep(.72,.9,lip)*.9*life);
 float paint=1.0-v_ink;
 // Violet where the film is thick, a rose vein net in it.
 vec3 tinted=transport*mix(vec3(1.0),vec3(.86,.62,1.0),.5);
 vec3 net=vec3(.95,.45,.9)*veins*(.015+thickness*2.0);
 ALBEDO=stock*(vec3(1.0)-transport)*.45*paint;
 ROUGHNESS=clamp(texture(roughness_map,UV).r*.5+wilt*.3,.08,.75);
 NORMAL_MAP=texture(normal_map,UV).rgb; NORMAL_MAP_DEPTH=.18;
 SPECULAR=(.5+grazing*.2*life)*paint;
 BACKLIGHT=transport*s.radiance*s.transmittance*.28*life;
 EMISSION=(behind*tinted*(1.0-sheen*.45)+(opal*(.03+sheen*.5)+net)*life)*paint;
 ALPHA=1.0;
}
void light(){
 vec3 diffuse=vec3(0.0); vec3 specular=vec3(0.0);
 living_light(NORMAL,LIGHT,VIEW,ATTENUATION,LIGHT_COLOR,BACKLIGHT,SPECULAR_AMOUNT,v_ink,diffuse,specular);
 DIFFUSE_LIGHT+=diffuse; SPECULAR_LIGHT+=specular;
}
