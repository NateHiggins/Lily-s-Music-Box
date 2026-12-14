shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tooth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float repeat_scale;
uniform vec3 paint : source_color;
instance uniform float curl : instance_index(0);
instance uniform float droop : instance_index(1);

void vertex() {
    VERTEX.y -= droop * dot(VERTEX.xz,VERTEX.xz);
    NORMAL.xz += 2.0*droop*VERTEX.xz*NORMAL.y;
    VERTEX.x += curl * VERTEX.y * VERTEX.y;
    NORMAL.y -= NORMAL.x * 2.0 * curl * VERTEX.y;
}

void fragment() {
    vec2 paper = UV * repeat_scale;
    float shade = dot(texture(grain,paper).rgb,vec3(.3,.59,.11));
    NORMAL_MAP = texture(relief,paper).rgb;
    NORMAL_MAP_DEPTH = .065;
    ROUGHNESS = texture(tooth,paper).r;
    float dots = smoothstep(.8,1.6,sin(FRAGCOORD.x*1.28)*sin(FRAGCOORD.y*1.28)*1.8);
    float facing = abs(dot(NORMAL,VIEW));
    ALBEDO = paint * (.89+.15*shade) * (1.-.17*dots*(1.-facing));
    float fill = smoothstep(.37,.42,dot(NORMAL,normalize(vec3(-.46,.62,.74))));
    float rim = 1.-smoothstep(.10,.28,facing);
    EMISSION = ALBEDO * (.32+.37*fill) + vec3(.09,.082,.072)*rim;
}

void light() {
    float lum = dot(LIGHT_COLOR,vec3(.3,.59,.11));
    float cel = smoothstep(.21,.26,dot(NORMAL,LIGHT));
    vec3 silver = mix(vec3(lum),LIGHT_COLOR,.16);
    DIFFUSE_LIGHT += silver * ATTENUATION * (.022+.29*cel);
}
