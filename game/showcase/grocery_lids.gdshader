shader_type canvas_item;
uniform float weight;
void fragment(){
	float x=UV.x-.5;
	float curve=x*x*.74;
	float upper=weight*(.57+curve+x*.085);
	float lower=1.-weight*(.455+curve-x*.061);
	float edge=min(UV.y-upper,lower-UV.y);
	COLOR=vec4(.014,.01,.02,1.-smoothstep(-.006,.022,edge));
}
