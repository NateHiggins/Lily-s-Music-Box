shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
// TARDI'S CELL SKIN (Lily, ruling tardi_cell_skin_20261128: "Yes, give tardi
// the cell skin in the game"). The companion tardigrade's outer membrane pass
// wears the waking cell's film (shaders/waking_colony_membrane.gdshader):
// lensing with dispersion, thin-film opal and the milky microtubule web, over
// its own organ, vacuole and fibre passes, which show through. Vertex, pose
// and meal deformation stay the shared critter body's.
#define MICRO_TARDIGRADE
#define DREAM_CRITTER_MEMBRANE
#define TARDI_CELL_SKIN
uniform sampler2D cell_screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D cytoplasm_web : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cell_lens = 0.10;
uniform float cell_dispersion = 0.35;
uniform float cell_film_nm = 760.0;
uniform float cell_film_spread_nm = 220.0;
uniform float cell_opal_gain = 0.55;
uniform float cell_milk = 0.55;
uniform float cell_cover = 0.62;     // how much of what lies behind the skin is the lensed copy
uniform float cell_scale = 0.22;     // metres per unit of the tardigrade's local frame
uniform vec3 cell_milk_color : source_color = vec3(0.90, 0.93, 1.0);
uniform vec3 cell_work_color : source_color = vec3(0.72, 0.36, 0.92);
#include "res://shaders/dream_critter_body.gdshaderinc"
