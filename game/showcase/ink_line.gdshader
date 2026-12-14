shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
instance uniform float curl : instance_index(0);
instance uniform float droop : instance_index(1);
void vertex(){
    VERTEX.y -= droop * dot(VERTEX.xz,VERTEX.xz);
    NORMAL.xz += 2.0*droop*VERTEX.xz*NORMAL.y;
    VERTEX.x += curl * VERTEX.y * VERTEX.y;
    NORMAL.y -= NORMAL.x * 2.0 * curl * VERTEX.y;
    vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
    vec3 n = MODELVIEW_NORMAL_MATRIX * NORMAL;
    vec2 dir = n.xy / max(length(n.xy),.2);
    p.xy += dir * min(3.5 * p.w, 5.) / VIEWPORT_SIZE;
    POSITION = p;
}
void fragment(){ ALBEDO = vec3(.005,.004,.009); }
