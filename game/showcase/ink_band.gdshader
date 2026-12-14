shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tooth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float repeat_scale;
uniform vec3 paint : source_color;
instance uniform float curl : instance_index(0);
instance uniform float droop : instance_index(1);

// A single ringed sleeve. The palm and shoulder remain fixed at both ends.
instance uniform vec2 arc : instance_index(2);
void vertex() {
    float u = VERTEX.y + .5;
    VERTEX.xz += arc * (4. * u * (1. - u));
    NORMAL.y -= dot(NORMAL.xz, arc) * (4. - 8. * u);
    VERTEX.y -= droop * dot(VERTEX.xz,VERTEX.xz);
    NORMAL.xz += 2.0*droop*VERTEX.xz*NORMAL.y;
    VERTEX.x += curl * VERTEX.y * VERTEX.y;
    NORMAL.y -= NORMAL.x * 2.0 * curl * VERTEX.y;
}

void fragment() {
    vec2 paper = UV * repeat_scale;
    float shade = dot(texture(grain,paper).rgb,vec3(.3,.59,.11));
    NORMAL_MAP = texture(relief,paper).rgb;
    NORMAL_MAP_DEPTH = .013;
    ROUGHNESS = texture(tooth,paper).r;
    ALBEDO = paint * (.97+.045*shade);
    float key = dot(NORMAL,normalize(vec3(-.46,.62,.74)));
    float edge = max(.022, fwidth(key)*.78);
    float fill = smoothstep(.39-edge,.39+edge,key);
    float rim = 1.-smoothstep(.06,.34,abs(dot(NORMAL,VIEW)));
    EMISSION = ALBEDO * (.42+.32*fill) + vec3(.042,.039,.037)*rim;
}

void light() {
    float lum = dot(LIGHT_COLOR,vec3(.3,.59,.11));
    float cel = smoothstep(.21,.26,dot(NORMAL,LIGHT));
    vec3 silver = mix(vec3(lum),LIGHT_COLOR,.16);
    DIFFUSE_LIGHT += silver * ATTENUATION * (.015+.21*cel);
}
