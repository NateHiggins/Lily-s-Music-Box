shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D weave : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 dye : source_color;
uniform vec3 thread : source_color;
uniform int style;
uniform float finish;
uniform float relief;
float stripe(float p,float width){
	float aa=max(.001,fwidth(p));
	return (1.-smoothstep(width,width+aa,abs(fract(p+.5)-.5)))*(1.-smoothstep(.16,.46,aa));
}
void fragment(){
	vec3 base=texture(cloth,UV).rgb;
	float v=dot(base,vec3(.25,.62,.13));
	vec2 p=UV2;
	float line=0.;
	float tone=.48+.73*sqrt(v);
	if(style==1){
		float x=p.x*26.;
		line=stripe(x,.018)+.45*stripe(x-.16,.01);
	}else if(style==2){
		vec2 tile=p*vec2(14.,18.);
		float edge=abs(fract(tile.x)-.5);
		line=stripe(tile.y+edge,.033)*.7+stripe(tile.y+edge-.18,.016)*.34;
	}else if(style==3){
		vec2 grid=p*vec2(14.,16.);
		line=max(stripe(grid.x,.023),stripe(grid.y,.023))*.7;
		line+=.31*stripe(grid.x+.13,.017);
	}else if(style==4){
		vec2 q=vec2(p.x+p.y,p.y-p.x)*12.;
		line=max(stripe(q.x,.019),stripe(q.y,.019))*.63;
	}else if(style==5){
		line=stripe(p.x*36.,.022)*.62;
	}
	vec3 dyed=dye*tone;
	// Preserve the shirt front and woven details of the original suit atlas.
	if(style==1 || style==3 || style==5){
		dyed=mix(dyed,vec3(.93,.77,.56)*sqrt(v),smoothstep(.23,.57,v));
		line*=1.-smoothstep(.12,.47,v);
	}
	// Satin revers and a contrasting shirt inset on the dinner coat.
	if(style==5 && COLOR.g>.415 && p.y>1.14){
		float x=abs(COLOR.r-.5);
		float opening=(p.y-1.14)*.196;
		if(x<opening+.043){
			float bib=1.-smoothstep(opening-.002,opening+.002,x);
			dyed=mix(dye*.24,vec3(.81,.68,.51)*tone,bib);
			line=.48*(1.-smoothstep(.001,.003,abs(x-opening-.04)));
		}
	}
	ALBEDO=mix(dyed,thread,clamp(line*.62,0.,1.));
	ROUGHNESS=finish-.22*line;
	METALLIC=.28*line;
	NORMAL_MAP=texture(weave,UV).rgb;
	NORMAL_MAP_DEPTH=relief;
	RIM=.21;
	RIM_TINT=.66;
}
