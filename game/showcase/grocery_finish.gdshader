shader_type spatial;
render_mode cull_disabled;
uniform float train = 0.;
uniform float dream = 0.;
uniform float clock = 0.;
uniform int finish = 0;
varying vec3 local;
void vertex(){
	local=VERTEX;
	if(finish==0 && local.x>-.9 && local.x<-.42 && local.y>1.07 && local.z>-2.55 && local.z<-1.42){
		VERTEX.x-=train*.034*sin(clock*40.+floor((-local.z-1.475)/.29))*(local.y-1.17);
	}
	float shelf=smoothstep(1.1,1.45,abs(local.x))*smoothstep(1.,1.85,local.y);
	VERTEX.x += dream*shelf*.11*sin(local.z*3.+clock*3.5+local.y*2.);
	VERTEX.y += dream*shelf*.075*sin(local.z*4.+clock*2.);
}
float noise(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec3 base=COLOR.rgb;
	vec2 p=local.xz;
	float gr=0.;
	if(finish==1){
		vec2 grid=vec2(1.,1.73205);
		vec2 a=mod(p*7.,grid)-grid*.5;
		vec2 b=mod(p*7.+grid*.5,grid)-grid*.5;
		vec2 h=dot(a,a)<dot(b,b)?a:b;
		vec2 tile=floor((p*7.-h)*2.+.5);
		float edge=max(abs(h.x),dot(abs(h),vec2(.5,.866025)));
		float joint=smoothstep(.465-fwidth(edge),.491,edge);
		float dot_tile=step(4.9,mod(tile.x,6.))*step(4.9,mod(tile.y,6.));
		float border=1.-smoothstep(.06,.08,abs(abs(p.x)-1.235));
		float shade=mix(.53,.023,max(border,dot_tile));
		base=vec3(1.,.958,.86)*mix(shade*(.86+.14*noise(tile)),.087,joint);
		gr=joint;
	}else if(finish==2){
		vec2 uv=abs(fract(p/.46)-.5);
		float edge=max(uv.x,uv.y);
		float emboss=sin(length(uv)*42.)*.5+.5;
		float vein=abs(uv.x-uv.y);
		float metal=.19+.1*emboss+.12*step(vein,.027)-.14*step(.45,edge);
		base=vec3(metal*.94,metal,metal*1.02);
		METALLIC=.29;
	}else if(finish==3){
		float seam=smoothstep(.46,.5,abs(fract(local.z*8.)-.5));
		base*=1.-.44*seam+.07*sin(local.y*64.+local.z*43.);
	}
	float shadow=1.-.77*train*smoothstep(.41,.51,fract(local.z*.83+local.x*.43+clock*3.5));
	ALBEDO=base*shadow;
	ROUGHNESS=finish==2?.83:.4+.3*gr;
}
