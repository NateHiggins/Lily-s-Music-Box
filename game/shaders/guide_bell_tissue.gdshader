shader_type spatial;
render_mode cull_back;
#include "res://shaders/lamp_optical_sample.gdshaderinc"
#include "res://shaders/guide_bell_deform.gdshaderinc"
#include "res://shaders/guide_bell_living.gdshaderinc"
uniform sampler2D albedo_map : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic;
// The foot, stalk, nucleus and cilia as living tissue (see guide_bell_living.gdshaderinc):
// deep violet where the eye looks through the most of it, orchid where it thins to the rim,
// veins at two depths, an opal halo in two bands, and an ink contour.
varying vec3 v_rest;
varying vec3 v_eye;
varying float v_ink;
void vertex(){
 v_rest=VERTEX;
 v_eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz-VERTEX;
 cell_height=VERTEX.y;NORMAL=bell_normal(NORMAL,VERTEX);TANGENT=bell_normal(TANGENT,VERTEX);BINORMAL=bell_normal(BINORMAL,VERTEX);VERTEX=bell_deform(VERTEX,MODEL_MATRIX);optical_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 LampOpticalSample s=sample_lamp_optics(optical_world);
 float life=1.0-wilt;
 vec3 pigment=texture(albedo_map,UV).rgb;
 // The stock's own grain, as a variation about its mean, so the maps still carry the fibrils.
 float grain=clamp(dot(pigment,vec3(.2126,.7152,.0722))/.1105,.55,1.5);
 float cos_v=clamp(dot(NORMAL,VIEW),0.0,1.0);
 float fres=pow(1.0-cos_v,3.0);
 // Veins at two depths under the skin, offset along the eye so they slide as it moves.
 vec3 e=normalize(v_eye);
 float fine=max(cilia,particulate);
 float shallow=living_veins((v_rest-e*.003)*mix(44.0,90.0,fine)+seed_phase*3.1,.08);
 float deep=living_veins((v_rest-e*.014)*24.0+seed_phase*1.7,.12);
 vec3 core=vec3(.10,.035,.22);
 vec3 flesh=vec3(.48,.17,.42);
 vec3 body=mix(flesh,core,smoothstep(.25,.95,cos_v))*grain;
 body=mix(body,body*.45+vec3(.02,.005,.06),deep*.5);
 body=mix(body,vec3(.9,.42,.78),shallow*.2);
 v_ink=living_ink(NORMAL,VIEW,living_ink_px*mix(1.0,.45,fine),VIEWPORT_SIZE.y);
 float paint=1.0-v_ink;
 ALBEDO=mix(body,vec3(.20,.16,.22),wilt*.75)*paint;
 ROUGHNESS=clamp(texture(roughness_map,UV).r*.8+wilt*.30,.2,.85);
 NORMAL_MAP=texture(normal_map,UV).rgb; NORMAL_MAP_DEPTH=.35;
 SPECULAR=.5*paint;
 SSS_STRENGTH=.3*life;
 BACKLIGHT=(vec3(.55,.2,.6)+s.radiance*s.transmittance*.12)*life;
 vec3 opal=living_opal(shallow,cos_v,v_rest.y*31.0+organ_time*.3+seed_phase);
 vec3 glow=vec3(.9,.42,.85)*shallow*.05+s.radiance*s.transmittance*vec3(.5,.2,.55)*.06;
 EMISSION=(opal*living_rim(fres,.02)*.42+glow)*life*paint;
}
void light(){
 vec3 diffuse=vec3(0.0); vec3 specular=vec3(0.0);
 living_light(NORMAL,LIGHT,VIEW,ATTENUATION,LIGHT_COLOR,BACKLIGHT,SPECULAR_AMOUNT,v_ink,diffuse,specular);
 DIFFUSE_LIGHT+=diffuse; SPECULAR_LIGHT+=specular;
}
