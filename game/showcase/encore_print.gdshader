shader_type canvas_item;
render_mode unshaded;
uniform sampler2D view : hint_screen_texture, repeat_disable, filter_linear;
uniform int style = 0;

float value(vec3 c) {
	return dot(c, vec3(0.25,0.63,0.12));
}

void fragment() {
	vec2 p = SCREEN_UV;
	vec2 dx = vec2(SCREEN_PIXEL_SIZE.x,0.0);
	vec2 dy = vec2(0.0,SCREEN_PIXEL_SIZE.y);
	vec3 rgb = texture(view,p).rgb;
	float l = value(rgb);
	float edge = length(vec2(value(texture(view,p+dx).rgb)-value(texture(view,p-dx).rgb),
		value(texture(view,p+dy).rgb)-value(texture(view,p-dy).rgb)));
	vec3 ink = vec3(.048,.029,.098);
	vec3 paint = floor(rgb * 5.0 + .5) / 5.0;
	if (style == 1) {
		vec2 dotgrid = mat2(vec2(.866,.5),vec2(-.5,.866)) * p / SCREEN_PIXEL_SIZE / 6.0;
		float dots = smoothstep(.25,.38,length(fract(dotgrid)-.5));
		paint = mix(vec3(.98,.38,.24),vec3(1.,.93,.74),smoothstep(.28,.68,l));
		paint = mix(ink,paint,smoothstep(.07,.34,l) * mix(dots,1.,smoothstep(.26,.76,l)));
	} else if (style == 2) {
		paint = mix(ink,vec3(.16,.58,.76),smoothstep(.1,.54,l));
		paint = mix(paint,vec3(1.,.88,.77),smoothstep(.57,.9,l));
		paint = mix(paint,vec3(1.,.13,.44),smoothstep(.12,.46,rgb.r-rgb.g));
	}
	paint = mix(paint,ink,smoothstep(.14,.32,edge)*.86);
	paint *= 1.-.42*dot(p-.5,p-.5);
	vec2 rim = min(p,1.-p)/SCREEN_PIXEL_SIZE;
	COLOR = vec4(min(rim.x,rim.y)<9. ? vec3(1.,.92,.78) : paint,1.);
}
