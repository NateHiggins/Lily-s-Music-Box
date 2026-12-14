shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
instance uniform float curl : instance_index(0);
instance uniform float droop : instance_index(1);
// A single ringed sleeve. The palm and shoulder remain fixed at both ends.
instance uniform vec2 arc : instance_index(2);
void vertex(){
    float u = VERTEX.y + .5;
    VERTEX.xz += arc * (4. * u * (1. - u));
    NORMAL.y -= dot(NORMAL.xz, arc) * (4. - 8. * u);
    VERTEX.y -= droop * dot(VERTEX.xz,VERTEX.xz);
    NORMAL.xz += 2.0*droop*VERTEX.xz*NORMAL.y;
    VERTEX.x += curl * VERTEX.y * VERTEX.y;
    NORMAL.y -= NORMAL.x * 2.0 * curl * VERTEX.y;
    vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
    vec3 n = MODELVIEW_NORMAL_MATRIX * NORMAL;
    vec2 dir = n.xy / max(length(n.xy),.2);
    // A fine distant pen and a broader near pen. Avoid filling finger gaps.
    float width = mix(1.45, .68, smoothstep(1., 9., p.w));
    p.xy += dir * (2. * width * max(0.,p.w)) / VIEWPORT_SIZE;
    POSITION = p;
}
void fragment(){ ALBEDO = vec3(.005,.004,.009); }
