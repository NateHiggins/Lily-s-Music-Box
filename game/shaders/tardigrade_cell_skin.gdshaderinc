// Included inside fragment() for TARDI_CELL_SKIN: the waking cell's film.
if(micro_pc_only && distance(CAMERA_POSITION_WORLD,micro_pc_eye)>.03) discard;
float cs_role=floor(v_region.r*10.0+.5);
if(cs_role>.5 && cs_role<7.5) discard;   // the skin only; organs keep their own pass
float cs_t=TIME;
vec3 cs_micro=texture(micro_membrane_normal,v_uv*3.0+vec2(cs_t*.006,-cs_t*.004)).rgb*2.0-1.0;
vec3 cs_n=normalize(NORMAL+vec3(cs_micro.xy,0.0)*.30);
float cs_cos=clamp(dot(cs_n,VIEW),0.0,1.0);
float cs_fres=pow(1.0-cs_cos,3.0);
vec3 cs_p=v_local*cell_scale;
// The crown is thin and stretched, the flanks thick: thickness from the local height.
float cs_thick=clamp(.5+v_local.y*.9,0.0,1.0);
float cs_swirl=sin(cs_p.x*31.0+cs_t*.31)*sin(cs_p.z*27.0-cs_t*.23)+.5*sin((cs_p.x+cs_p.z)*63.0+cs_t*.7);
float cs_d=cell_film_nm+cell_film_spread_nm*(cs_swirl*.5+(.5-cs_thick)*.8);
vec3 cs_phase=6.2831853*2.0*1.36*cs_d*mix(.25,1.0,cs_cos)/vec3(650.0,540.0,450.0);
vec3 cs_opal=mix(vec3(.85),.5+.5*cos(cs_phase),.55);
vec2 cs_bend=cs_n.xy*cell_lens*(.55+(1.0-cs_thick)*.9)*(.4+cs_fres*1.6);
float cs_lod=.2+cs_fres*1.5;
vec3 cs_behind;
cs_behind.r=textureLod(cell_screen_tex,SCREEN_UV+cs_bend*(1.0-cell_dispersion),cs_lod).r;
cs_behind.g=textureLod(cell_screen_tex,SCREEN_UV+cs_bend,cs_lod).g;
cs_behind.b=textureLod(cell_screen_tex,SCREEN_UV+cs_bend*(1.0+cell_dispersion),cs_lod).b;
float cs_sheen=pow(cs_fres,1.4);
// The milky web at three depths under the film, wrapped round the body.
vec3 cs_wn=normalize((INV_VIEW_MATRIX*vec4(cs_n,0.0)).xyz);
float cs_place=fract(atan(-v_local.z,v_local.x)/6.2831853);
float cs_s=fract(cs_t*.42-cs_place*2.0);
float cs_pull=cs_s<.2 ? smoothstep(0.0,.2,cs_s) : 1.0-smoothstep(.2,1.0,cs_s);
float cs_fibres=0.0;
float cs_cloud=0.0;
for(int k=0;k<3;k++){
	float fk=float(k);
	vec2 slide=vec2(sin(cs_t*.21+fk*1.7),cos(cs_t*.17+fk*2.3))*.035+vec2(.37,.61)*fk+cs_t*vec2(.004,-.003)*(1.0+fk);
	float squeeze=1.0+.05*cs_pull*(1.0-.3*fk);
	vec3 q=cs_p*(1.0+.12*fk);
	vec2 top=q.xz*5.5*squeeze+slide;
	vec2 side=vec2(atan(q.z,q.x)*.9549,q.y*8.8)*squeeze+slide;
	vec3 w=mix(texture(cytoplasm_web,side).rgb,texture(cytoplasm_web,top).rgb,smoothstep(.35,.75,abs(cs_wn.y)));
	float seen=1.0-.28*fk;
	cs_fibres=max(cs_fibres,(w.r*(.55+.45*cs_pull)+w.b*.30)*seen);
	cs_cloud+=w.g*seen;
}
float cs_through=mix(1.0,.55,cs_thick)/max(cs_cos,.3);
float cs_milky=clamp(cell_milk*(.22*cs_cloud*cs_through+.85*cs_fibres),0.0,.88);
vec3 cs_milk_now=mix(cell_milk_color,cell_work_color,clamp(cs_pull*.75*clamp(cs_fibres*1.6,0.0,1.0),0.0,1.0));
ALBEDO=mix(cs_opal*.03,cs_milk_now,cs_milky);
EMISSION=cs_behind*vec3(.92,.97,1.0)*(1.0-cs_sheen*.6)*(1.0-cs_milky)+cs_opal*cell_opal_gain*(.03+cs_sheen*.9);
ROUGHNESS=.04+.08*(1.0-cs_fres);
SPECULAR=.9;
METALLIC=0.0;
RIM=.4;
RIM_TINT=.6;
// The organs show through: the lensed copy covers only part of what is behind.
ALPHA=clamp(cell_cover+(1.0-cell_cover)*max(cs_milky,cs_sheen),0.0,1.0)*(1.0-.92*micro_meal.y);
