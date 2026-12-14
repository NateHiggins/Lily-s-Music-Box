shader_type spatial;
render_mode unshaded;
// The printer's cat is a gold impression on the velvet mat. No sprite
// animation or viewport copy. The face is drawn only on a solved plate.
uniform float phase;
float ink(float d) {
	float aa = max(.004,fwidth(d));
	return 1.-smoothstep(-aa,aa,d);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	p.x=abs(p.x);
	float blink = smoothstep(.035,.13,abs(mod(TIME+phase,7.3)-.16));
	float cheek = length((p-vec2(0.,.09))*vec2(.91,1.12))-.66;
	float ear = max(max(.23-p.x,p.x-.64),-p.y-.82+abs(p.x-.58)*1.44);
	float face = min(cheek,max(ear,p.y+.06));
	float eye = length((p-vec2(.305,.03))*vec2(1.,1./mix(.13,1.42,blink)))-.137;
	float pupil = length((p-vec2(.28,.015))*vec2(1.,.52))-.049;
	float nose = max(abs(p.y-.232)-.06,p.x-(.31-p.y));
	float whisker = max(max(.51-p.x,p.x-.95),abs(abs(p.y-.24)-.21*(p.x-.36))-.021);
	vec3 brass = mix(vec3(.68,.32,.065),vec3(1.,.84,.4),.5+.5*cos(6.*p.y+2.*p.x));
	float line = min(min(abs(face)-.042,whisker),min(max(eye,-pupil),nose));
	ALBEDO = mix(vec3(.017,.009,.018),brass,ink(line));
	ALPHA = ink(min(face-.046,whisker));
}
