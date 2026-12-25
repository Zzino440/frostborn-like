// Terreno leggero (pensato per il telefono): derivato da addons/terrain_3d/extras/shaders/lightweight.gdshader
// (Terrain3D, licenza MIT, © Cory Petkovsek, Roope Palmroos e contributori). Vertex uguale all'originale;
// fragment riscritto per le nostre 5 texture: una lettura di colore (+1 di normal map se accese) per ogni texture presente sui 4 vertici, invece di 4-16.
// Messo da game_map.gd nel gioco (PC e telefono); nell'editor resta lo shader completo di Terrain3D, per dipingere.

shader_type spatial;
render_mode blend_mix,depth_draw_opaque,cull_back,diffuse_burley,specular_schlick_ggx,skip_vertex_transform;

/* This is an example stripped down shader with maximum performance in mind.
 * Only Autoshader/Base/Over/Blend/Holes/Colormap are supported.
 * Displacement is not enabled. Mesh Tesselation level must be set to 0.
 * All terrain normal calculations take place in vertex().
 *
 * Control map indices are processed such that each ID only requires reading ONCE.
 * The following features: projection, detiling, and paintable rotation / scale
 * cannot work with this method, without the additional samples required for blending
 * between same ID textures with different values across indices.
 */

// Defined Constants
#define MAX_REGIONS 1024 // deve restare uguale a Terrain3D.max_regions
#define COLOR_MAP vec4(1.0, 1.0, 1.0, 0.5)
#define DIV_255 0.003921568627450 // 1. / 255.

// Inline Functions
#define DECODE_BLEND(control) float(control >>14u & 0xFFu) * DIV_255
#define DECODE_AUTO(control) bool(control & 0x1u)
#define DECODE_BASE(control) int(control >>27u & 0x1Fu)
#define DECODE_OVER(control) int(control >>22u & 0x1Fu)
#define DECODE_HOLE(control) bool(control >>2u & 0x1u)

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    #define fma(a, b, c) ((a) * (b) + (c))
    #define dFdxCoarse(a) dFdx(a)
    #define dFdyCoarse(a) dFdy(a)
#endif

// Private uniforms
group_uniforms private;
uniform vec3 _target_pos = vec3(0.f);
uniform float _mesh_size = 48.f;
uniform uint _background_mode = 1u; // NONE = 0, FLAT = 1, NOISE = 2
uniform uint _mouse_layer = 0x80000000u; // Layer 32
uniform float _vertex_spacing = 1.0;
uniform float _vertex_density = 1.0; // = 1./_vertex_spacing
uniform float _subdiv = 1.0;
uniform float _region_size = 1024.0;
uniform float _region_texel_size = 0.0009765625; // = 1./region_size
uniform int _region_map_size = 32;
uniform int _region_map[1024];
uniform vec2 _region_locations[MAX_REGIONS];
uniform float _texture_normal_depth_array[32];
uniform float _texture_ao_strength_array[32];
uniform float _texture_ao_affect_array[32];
uniform float _texture_roughness_mod_array[32];
uniform float _texture_uv_scale_array[32];
uniform vec4 _texture_color_array[32];
uniform highp sampler2DArray _height_maps : repeat_disable;
uniform highp sampler2DArray _control_maps : repeat_disable;
uniform highp sampler2DArray _color_maps : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform highp sampler2DArray _texture_array_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform highp sampler2DArray _texture_array_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms;

// Public uniforms
group_uniforms general_uniforms;
uniform float ground_level : hint_range(-1000., 1000.) = 0.0;
uniform float region_blend : hint_range(.001, 1., 0.001) = 0.25;
uniform bool flat_terrain_normals = false;
uniform bool textures_enabled = true;
uniform float blend_sharpness : hint_range(0, 1) = 0.0;
group_uniforms;

group_uniforms auto_shader;
uniform float auto_slope : hint_range(0, 10) = 1.0;
uniform float auto_height_reduction : hint_range(0, 1) = 0.1;
uniform int auto_base_texture : hint_range(0, 31) = 0;
uniform int auto_overlay_texture : hint_range(0, 31) = 1;
group_uniforms;



// Varyings & Types
varying vec3 v_vertex;
varying float v_vertex_xz_dist;
varying vec3 v_normal;
varying vec3 v_camera_pos;
varying mat3 TBN;
varying float v_trod;   // quanto è calpestato, 0..1 (GroundMarks): letto qui e non per pixel
global uniform sampler2D trod_map : filter_linear, repeat_disable;
const float TROD_SPAN = 96.0;

////////////////////////
// Vertex
////////////////////////

// Takes in world space XZ (UV) coordinates
// Returns ivec3 with:
// XY: (0 to _region_size - 1) coordinates within a region
// Z: layer index used for texturearrays, -1 if not in a region
ivec3 get_index_coord(const vec2 uv) {
	vec2 r_uv = round(uv);
	ivec2 pos = ivec2(floor(r_uv * _region_texel_size)) + (_region_map_size / 2);
	int bounds = int(uint(pos.x | pos.y) < uint(_region_map_size));
	int map_val = _region_map[pos.y * _region_map_size + pos.x];
	int raw_index = map_val - 1;
	// Real regions limited by max_regions
	int is_region = bounds * int(raw_index >= 0) * int(raw_index < MAX_REGIONS);
	// Editor dummies are negative; keep them != -1 so the shader still sees a region
	int is_dummy = bounds * int(map_val < 0);
	int layer_index = is_region * raw_index
	               + is_dummy * (map_val - 1)
	               - (1 - is_region - is_dummy);
	return ivec3(ivec2(mod(r_uv, _region_size)), layer_index);
}

// Takes in descaled (world_space / region_size) world to region space XZ (UV2) coordinates, returns vec3 with:
// XY: (0. to 1.) coordinates within a region
// Z: layer index used for texturearrays, -1 if not in a region
vec3 get_index_uv(const vec2 uv2) {
	ivec2 pos = ivec2(floor(uv2)) + (_region_map_size / 2);
	int bounds = int(uint(pos.x | pos.y) < uint(_region_map_size));
	int map_val = _region_map[pos.y * _region_map_size + pos.x];
	int raw_index = map_val - 1;
	int is_region = bounds * int(raw_index >= 0) * int(raw_index < MAX_REGIONS);
	int is_dummy = bounds * int(map_val < 0);
	int layer_index = is_region * raw_index
	               + is_dummy * (map_val - 1)
	               - (1 - is_region - is_dummy);
	return vec3(uv2 - _region_locations[layer_index], float(layer_index));
}

// Takes in world space XZ (UV) and returns if the coordinate should be part of the NONE background.
bool is_none_bg(const vec2 uv) {
	ivec4 regions = ivec4(
		get_index_coord(uv - vec2(0.5, 0.0)).z,
		get_index_coord(uv - vec2(0.0, 0.5)).z,
		get_index_coord(uv + vec2(1.0, 0.0)).z,
		get_index_coord(uv + vec2(0.0, 1.0)).z);
	return any(equal(regions, ivec4(-1)));
}

// Takes in UV2 region space coordinates, returns 1.0 or 0.0 if a region is present or not.
float check_region(const vec2 uv2) {
	ivec2 pos = ivec2(floor(uv2)) + (_region_map_size / 2);
    int bounds = int(uint(pos.x | pos.y) < uint(_region_map_size));
    int raw_index = _region_map[pos.y * _region_map_size + pos.x] - 1;
    int is_valid = bounds * int(raw_index >= 0) * int(raw_index < MAX_REGIONS);
	return float(is_valid);
}

// Takes in UV2 region space coordinates, returns a blend value (0 - 1 range) between empty, and valid regions
float get_region_blend(vec2 uv2) {
	uv2 -= 0.5011; // correct for floating point error
	const vec2 offset = vec2(0.0, 1.0);
	float a = check_region(uv2 + offset.xy);
	float b = check_region(uv2 + offset.yy);
	float c = check_region(uv2 + offset.yx);
	float d = check_region(uv2 + offset.xx);
	vec2 blend_factor = vec2(2.0 + 126.0 * (1.0 - region_blend));
	vec2 f = clamp(fract(uv2), 1e-6, 1.0 - 1e-6);
	vec2 w = 1.0 / (1.0 + exp(blend_factor * log((1.0 - f) / f)));
	float blend = mix(mix(d, c, w.x), mix(a, b, w.x), w.y);
	return (1.0 - blend) * 2.0;
}

float interpolated_height(vec2 pos) {
	const vec2 offsets = vec2(0, 1);
	vec2 index_id = floor(pos);
	ivec3 index[4];
	index[0] = get_index_coord(index_id + offsets.xy);
	index[1] = get_index_coord(index_id + offsets.yy);
	index[2] = get_index_coord(index_id + offsets.yx);
	index[3] = get_index_coord(index_id + offsets.xx);
	float h0 = texelFetch(_height_maps, index[0], 0).r;
	float h1 = texelFetch(_height_maps, index[1], 0).r;
	float h2 = texelFetch(_height_maps, index[2], 0).r;
	float h3 = texelFetch(_height_maps, index[3], 0).r;
	vec2 f = fract(pos);
	vec2 i = 1.0 - f;
	vec4 w = vec4(i.x * f.y, f.x * f.y, f.x * i.y, i.x * i.y);
	float h = h0 * w[0] + h1 * w[1] + h2 * w[2] + h3 * w[3];
	return h;
}

void vertex() {
	// Save Camera Position to varying for access in later functions
	v_camera_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;

	// Get vertex of flat plane in world coordinates and set world UV
	v_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Distance from target node to vertex on a flat plane
	v_vertex_xz_dist = length(v_vertex.xz - _target_pos.xz);

	// Geomorph vertex across clipmap LODs, set end and start for linear height interpolate
	float scale = MODEL_MATRIX[0][0];
	float inv_scale = 1.0 / scale;
	float max_xz = max(abs(v_vertex.x - _target_pos.x), abs(v_vertex.z - _target_pos.z));
	float vertex_lerp = smoothstep(0.0, 1.0, (max_xz * inv_scale - _mesh_size - 4.0) / (_mesh_size - 4.0));
	vec2 vertex_fract = fract(VERTEX.xz * 0.5) * 2.0;
	// For LOD0 morph from a regular grid to an alternating grid to align with LOD1+
	vec2 shift = (scale < _vertex_spacing / _subdiv + 1e-6) ? // LOD0 or not
		// Shift from regular to symmetric
		mix(vertex_fract, vec2(vertex_fract.x, -vertex_fract.y),
			round(fract(round(mod(v_vertex.z * inv_scale, 4.0)) *
			round(mod(v_vertex.x * inv_scale, 4.0)) * 0.25))) :
		// Symmetric shift
		vertex_fract * round((fract(v_vertex.xz * 0.25 * inv_scale) - 0.5) * 4.0);
	vec2 start_pos = v_vertex.xz * _vertex_density;
	vec2 end_pos = (v_vertex.xz - shift * scale) * _vertex_density;
	v_vertex.xz -= shift * scale * vertex_lerp;

	// UV coordinates in region space. 0-1 covers 1 region, 1-2 is the next region, etc.
	UV = v_vertex.xz * _vertex_density;

	// UV coordinates in region space + texel offset. Values are 0 to 1 within regions
	UV2 = fma(UV, vec2(_region_texel_size), vec2(0.5 * _region_texel_size));

	// Discard vertices for Holes. 1 lookup
	ivec3 v_region = get_index_coord(start_pos);
	uint control = floatBitsToUint(texelFetch(_control_maps, v_region, 0)).r;
	bool hole = DECODE_HOLE(control);

	// Show holes to all cameras except mouse camera (on exactly 1 layer)
	if ( !(CAMERA_VISIBLE_LAYERS == _mouse_layer) &&
			(hole || (_background_mode == 0u && is_none_bg(UV)))) {
		v_vertex.x = 0. / 0.;
	} else {
		// Set final vertex height, and vertex normal.
		float h, u, v;
		// This branch is static for each of the clipmap segments
		// Interpolated reads only occur where sub-texel values are required.
		if (scale < _vertex_spacing) {
			h = interpolated_height(UV);
			u = interpolated_height(UV + vec2(1, 0));
			v = interpolated_height(UV + vec2(0, 1));
		} else {
			ivec3 coord_a = get_index_coord(start_pos);
			ivec3 coord_b = get_index_coord(end_pos);
			ivec3 coord_ua = get_index_coord(start_pos + vec2(1, 0));
			ivec3 coord_ub = get_index_coord(end_pos + vec2(1, 0));
			ivec3 coord_va = get_index_coord(start_pos + vec2(0, 1));
			ivec3 coord_vb = get_index_coord(end_pos + vec2(0, 1));
			h = mix(texelFetch(_height_maps, coord_a, 0).r, texelFetch(_height_maps, coord_b, 0).r, vertex_lerp);
			u = mix(texelFetch(_height_maps, coord_ua, 0).r, texelFetch(_height_maps, coord_ub, 0).r, vertex_lerp);
			v = mix(texelFetch(_height_maps, coord_va, 0).r, texelFetch(_height_maps, coord_vb, 0).r, vertex_lerp);
		}

		// Apply background ground level and region blend
		vec2 ruv = UV * _region_texel_size;
		h = mix(h, ground_level, smoothstep(0.0, 1.0, get_region_blend(ruv)));
		u = mix(u, ground_level, smoothstep(0.0, 1.0, get_region_blend(ruv + vec2(_region_texel_size, 0.0))));
		v = mix(v, ground_level, smoothstep(0.0, 1.0, get_region_blend(ruv + vec2(0.0, _region_texel_size))));

		v_vertex.y = h;
		v_normal = normalize(vec3(h - u, _vertex_spacing, h - v));
	}
	v_trod = 1.0 - textureLod(trod_map, v_vertex.xz / TROD_SPAN + 0.5, 0.0).r;

	// Convert model space to view space w/ skip_vertex_transform render mode
	VERTEX = (VIEW_MATRIX * vec4(v_vertex, 1.0)).xyz;

	// Apply terrain normals
	vec3 w_tangent = normalize(cross(v_normal, vec3(0.0, 0.0, 1.0)));
	vec3 w_binormal = normalize(cross(v_normal, w_tangent));
	TBN = mat3(w_tangent, w_binormal, v_normal);

	NORMAL = normalize((VIEW_MATRIX * vec4(v_normal, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(w_binormal, 0.0)).xyz);
	TANGENT = normalize((VIEW_MATRIX * vec4(w_tangent, 0.0)).xyz);
}

////////////////////////
// Fragment: 5 texture fisse (erba 0, terra 1, sottobosco 2, ghiaia 3, roccia 4), una lettura per ognuna presente
////////////////////////

#include "res://game/world/ambience/snow.gdshaderinc"
group_uniforms mobile;
uniform bool auto_shader = false; // come Terrain3DMaterial.auto_shader_enabled: spento, il bit "auto" del control map si ignora
uniform bool normal_maps = false;   // −1,6 ms sul telefono, a vista uguale (docs/optimization.md)
// Ombre di nuvole (game/world/ambience/cloud_shadows.gd): rumore ripetuto ogni cloud_period metri che scorre col vento
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec2 cloud_offset = vec2(0.0);
uniform float cloud_period = 64.0;
uniform float cloud_strength = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.16, 0.19, 0.25); // spente: 3 letture invece di 6, luce solo dalle normali del terreno
uniform float flat_roughness : hint_range(0., 1.) = 1.0; // ruvidità quando le normal map sono spente
group_uniforms;

// Macchie larghe e neve (docs/world.md → «Neve»): una mappa piccola ripetuta ogni drift_period metri, letta una volta sola.
// R = altezza delle dune, G e B = pendenza lungo x e z (comfy/tools/snow_maps.py). La mette GameMap.
group_uniforms ground;
uniform sampler2D drift_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D snow_detail : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;   // grana della neve, media 0,5
uniform float drift_period = 27.0;
uniform float snow_tile = 6.5;                                  // metri per ripetizione della grana
uniform float detail : hint_range(0., 1.) = 0.6;                // contrasto delle texture del suolo: 1 = com'è il file
uniform float ground_sat : hint_range(0., 1.) = 0.7;
uniform float patches : hint_range(0., 1.) = 0.3;               // quanto le macchie larghe schiariscono e scuriscono
uniform float edge_wobble = 4.0;                                // metri di spostamento dei bordi fra le texture, a pendenza piena
uniform float snow_relief : hint_range(0., 1.) = 0.3;           // pendenza delle dune nella luce
group_uniforms;

// Pioggia (docs/world.md → «Pioggia»): il suolo si scurisce e nelle conche si ferma l'acqua, che riflette il cielo e trema a ogni goccia.
group_uniforms rain;
global uniform vec3 air_tint;
uniform float puddle_period = 8.0;                              // metri di ripetizione delle buche piccole, dentro le conche larghe
uniform float puddles : hint_range(0., 1.) = 0.3;               // quanta terra piana finisce sott'acqua a pioggia piena
const float SKY_HEIGHT = 16.0;                                  // metri a cui stanno le nuvole riflesse: più in alto, più scorrono con la camera
const float CROWN_HEIGHT = 4.0;                                 // …e le chiome, che nell'acqua si vedono scure

// Cerchi delle gocce sull'acqua: la pendenza in `at`. Una goccia per cella, ogni volta in un punto un po' diverso.
vec2 drop_rings(vec2 at) {
	vec2 cell = floor(at);
	vec3 dice = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	dice += dot(dice, dice.yzx + 33.33);
	dice = fract((dice.xxy + dice.yzz) * dice.zyx);
	float t = TIME * (1.1 + 0.6 * dice.z) + dice.z * 9.0;
	float lap = floor(t);
	t -= lap;
	vec2 from = at - cell - 0.5 - (fract(dice.xy + lap * vec2(0.618, 0.414)) - 0.5) * 0.45;
	float d = length(from);
	float front = t * 0.55;
	float wave = sin((d - front) * 42.0) * smoothstep(front + 0.03, front - 0.02, d) * smoothstep(front - 0.24, front - 0.04, d);
	return from / max(d, 0.01) * wave * (1.0 - t) * (1.0 - t);
}
group_uniforms;

// Segni nella neve (game/world/marks/ground_marks.gd): riquadri di 4 m attorno al PG, uno strato ciascuno. R altezza (0,5 = intatta,
// 0 = schiacciata al suolo, 1 = sollevata), G e B pendenza lungo x e z, A neve caduta fino ad allora (la nuova li riempie).
group_uniforms marks;
global uniform vec3 player_pos;
global uniform vec2 wind_dir;                                   // il vento (game/world/ambience/wind.gd)
global uniform float wind_strength;
global uniform float wind_gust;
uniform sampler2DArray marks_map : filter_linear, repeat_disable;
uniform float marks_clock = 0.0;
uniform float marks_deep : hint_range(0., 2.) = 0.75;           // quanta neve toglie un'orma piena
uniform float marks_relief : hint_range(0., 4.) = 1.6;          // pendenza dei bordi nella luce
const float MARK_TILE = 4.0;
const float MARK_GRID = 9.0;
const float MARK_FILL = 32.0;
group_uniforms;
// Colore medio lineare delle 5 texture: ricalcolarlo se una cambia
const vec3 GROUND_MEAN[5] = vec3[5](vec3(0.077, 0.079, 0.033), vec3(0.121, 0.085, 0.052), vec3(0.056, 0.043, 0.033), vec3(0.132, 0.127, 0.109), vec3(0.161, 0.160, 0.143));

void fragment() {
	vec3 base_ddx = dFdxCoarse(v_vertex);
	vec3 base_ddy = dFdyCoarse(v_vertex);
	vec4 base_dd = vec4(base_ddx.xz, base_ddy.xz);
	vec3 drift = textureGrad(drift_map, v_vertex.xz / drift_period, base_dd.xy / drift_period, base_dd.zw / drift_period).rgb;
	// le chiazze sono dipinte a un punto per metro: spostandone la lettura con le dune i bordi ondeggiano invece di andare dritti
	vec2 uv = UV + (drift.gb - 0.5) * edge_wobble * _vertex_density;
	vec2 uv2 = UV2;   // UV2 non si può passare direttamente a una funzione con parametro const
	vec3 region_uv = get_index_uv(uv2);
	vec2 index_id = floor(uv);
	vec2 f = min(fract(uv), 1.0 - 1e-7);
	vec2 inv = 1.0 - f;
	vec4 weights = vec4(inv.x * f.y, f.x * f.y, f.x * inv.y, inv.x * inv.y);
	const vec3 offsets = vec3(0, 1, 2);
	ivec3 index[4];
	index[0] = get_index_coord(index_id + offsets.xy);
	index[1] = get_index_coord(index_id + offsets.yy);
	index[2] = get_index_coord(index_id + offsets.yx);
	index[3] = get_index_coord(index_id + offsets.xx);

	float region_mip = log2(max(length(base_ddx.xz), length(base_ddy.xz)) * _vertex_density);
	vec4 color_map = region_uv.z > -1.0 ? textureLod(_color_maps, region_uv, region_mip) : COLOR_MAP;

	// Control map dei 4 vertici attorno al pixel (letture piccole, texelFetch)
	uvec4 control = floatBitsToUint(vec4(
		texelFetch(_control_maps, index[0], 0).r,
		texelFetch(_control_maps, index[1], 0).r,
		texelFetch(_control_maps, index[2], 0).r,
		texelFetch(_control_maps, index[3], 0).r));
	float auto_blend = clamp(fma(auto_slope * 2.0, (v_normal.y - 1.0), 1.0)
		- auto_height_reduction * 0.01 * v_vertex.y, 0.0, 1.0);
	uvec4 is_auto = (control & uvec4(auto_shader ? 0x1u : 0x0u)) |
		uvec4(lessThan(ivec4(index[0].z, index[1].z, index[2].z, index[3].z), ivec4(0)));
	uint u_auto = ((uint(auto_base_texture) & 0x1Fu) << 27u) |
		((uint(auto_overlay_texture) & 0x1Fu) << 22u) |
		((uint(fma(auto_blend, 255.0, 0.5)) & 0xFFu) << 14u);
	control = control * (1u - is_auto) + u_auto * is_auto;

	// Peso di ciascuna delle 5 texture (erba, terra, sottobosco, ghiaia, roccia): base e overlay dei 4 vertici, interpolati sul pixel
	float tw[5] = float[5](0., 0., 0., 0., 0.);
	for (int i = 0; i < 4; i++) {
		float blend = float(control[i] >> 14u & 0xFFu) * DIV_255;
		tw[min(int(control[i] >> 27u & 0x1Fu), 4)] += weights[i] * (1.0 - blend);
		tw[min(int(control[i] >> 22u & 0x1Fu), 4)] += weights[i] * blend;
	}

	// Quanta neve qui: segue le dune e quello che c'è attorno (alfa del color map, SnowLay), manca sui pendii
	float snow_depth = -1.0;
	vec3 mark = vec3(0.0);
	if (snow_amount > 0.0) {
		snow_depth = snow_amount * 1.4 - 0.9 + drift.r * 0.8 - (1.0 - v_normal.y) * 1.6 + (color_map.a - 0.5) * 2.0;
		vec2 far = abs(v_vertex.xz - player_pos.xz);
		float near = 1.0 - smoothstep(14.5, 16.0, max(far.x, far.y));
		if (near > 0.0) {
			vec2 at = v_vertex.xz / MARK_TILE;
			vec2 cell = floor(at);
			vec2 wrap = cell - MARK_GRID * floor(cell / MARK_GRID);
			vec4 m = textureLod(marks_map, vec3(at - cell, wrap.x + wrap.y * MARK_GRID), 0.0);
			float filled = clamp((marks_clock - m.a * 255.0) / MARK_FILL, 0.0, 1.0);
			mark = (m.rgb * 255.0 - 128.0) / 127.0 * (1.0 - filled) * near;
			snow_depth += mark.x * marks_deep;
		}
	}

	vec4 albedo_height = vec4(0.);
	vec4 normal_rough = vec4(0.);
	float normal_depth = 0.;
	float total = 0.;
	float sharpness = fma(56., blend_sharpness, 8.);
	for (int id = 0; id < 5; id++) {
		if (tw[id] <= 0.0 || snow_depth > 0.45) continue;   // texture assente sui 4 vertici: non leggerla (quasi ovunque se ne legge 1 sola)
		float s = _texture_uv_scale_array[id] * 0.5;
		vec3 tuv = vec3(fma(v_vertex.xz, vec2(s), vec2(0.5)), float(id));
		vec4 dd = base_dd * s;
		vec4 alb = textureGrad(_texture_array_albedo, tuv, dd.xy, dd.zw);
		alb.rgb = mix(GROUND_MEAN[id], alb.rgb, detail);
		alb.rgb = mix(vec3(dot(alb.rgb, vec3(0.3, 0.59, 0.11))), alb.rgb, ground_sat);
		alb.rgb *= _texture_color_array[id].rgb;
		// passaggio per altezza (vince la texture più alta), sfumato; il fattore tw[id] evita scalini dove una texture sparisce
		float w = tw[id] * exp2(sharpness * log2(tw[id] + alb.a * v_normal.y));
		albedo_height += alb * w;
		if (normal_maps) {
			vec4 nrm = textureGrad(_texture_array_normal, tuv, dd.xy, dd.zw);
			nrm.a = clamp(nrm.a + _texture_roughness_mod_array[id], 0., 1.);
			nrm.xyz = fma(nrm.xzy, vec3(2.0), vec3(-1.0));
			normal_rough += nrm * w;
			normal_depth += _texture_normal_depth_array[id] * w;
		}
		total += w;
	}
	float inv_total = 1.0 / max(total, 1e-8);

	ALBEDO = albedo_height.rgb * inv_total * color_map.rgb * (1.0 + patches * (drift.r - 0.6));
	if (v_trod > 0.01) {   // calpestato: erba piegata e terra smossa, più scura; dove il suolo sporge resiste
		float worn = smoothstep(0.15, 0.9, v_trod + (0.5 - albedo_height.a * inv_total) * 0.4);
		ALBEDO = mix(ALBEDO, mix(ALBEDO, GROUND_MEAN[1], 0.4) * 0.7, worn);
	}
	if (cloud_strength > 0.0) {
		float cloud = texture(cloud_map, (v_vertex.xz - cloud_offset) / cloud_period).r;
		ALBEDO = mix(ALBEDO, cloud_color, cloud * cloud_strength);
	}
	if (rain_amount > 0.0) {
		float h = total > 0.0 ? albedo_height.a * inv_total : 0.5;
		float hollow = textureLod(drift_map, v_vertex.xz / puddle_period + 0.31, 0.0).r;
		float level = drift.r * 0.5 + hollow * 0.5 + h * 0.12 + (1.0 - v_normal.y) * 5.0;   // il bordo lo mordono sassi ed erba
		float under = puddles * mix(0.75, 1.0, rain_amount) + 0.06 - level;
		float pool = smoothstep(0.0, 0.012, under);
		float deep = smoothstep(0.0, 0.1, under);                        // a riva si vede ancora il fondo
		float mud = smoothstep(-0.07, 0.0, under);                       // attorno la terra è zuppa
		vec3 to_eye = normalize(v_camera_pos - v_vertex);
		vec2 ring = pool > 0.0 ? (drop_rings(v_vertex.xz * 2.3) + drop_rings(v_vertex.xz * 1.6 + 7.7)) * pool : vec2(0.0);
		// il cielo che si vede nell'acqua: nuvole che scorrono col vento e, muovendosi, con la camera
		vec2 away = -to_eye.xz / max(to_eye.y, 0.25);
		vec2 up_there = v_vertex.xz + away * SKY_HEIGHT + ring * 5.0 + wind_dir * TIME * 0.6;
		float cloud = textureLod(drift_map, up_there / 30.0, 1.5).r;
		vec3 sky = mix(vec3(0.014, 0.019, 0.026), vec3(0.102, 0.122, 0.148), smoothstep(0.1, 0.95, cloud)) * air_tint;
		if (pool > 0.0) {
			// gli alberi: dove il raggio riflesso passa per una chioma (alfa del color map sotto 0,5, SnowLay)
			vec2 there = v_vertex.xz + away * CROWN_HEIGHT + ring * 1.2;
			vec3 at = get_index_uv(there * _vertex_density * _region_texel_size + 0.5 * _region_texel_size);
			float crown = at.z > -1.0 ? smoothstep(0.47, 0.3, textureLod(_color_maps, at, 0.0).a) : 0.0;
			sky = mix(sky, vec3(0.006, 0.01, 0.009), crown * 0.85);
		}
		sky *= 1.0 + dot(ring, vec2(0.5, -0.9)) * 1.6;
		float graze = 1.0 - to_eye.y;
		ALBEDO *= mix(1.0, mix(mix(0.76, 0.55, mud), 0.32, deep), rain_amount);
		EMISSION = sky * pool * mix(0.4, 0.85, deep) * (0.75 + 1.2 * graze * graze) * smoothstep(0.0, 0.5, rain_amount);
	}
	if (snow_amount > 0.0) {
		// Due strati: una spolverata che si ferma nelle parti basse (fra i fili d'erba e i sassi) e, dove si accumula,
		// il manto che copre tutto. Il suolo sotto la spolverata è bagnato, più scuro.
		float high = max(albedo_height.a * inv_total, 0.38);   // le crepe sottili non contano di più: la poca neve ne farebbe una ragnatela
		float dust = smoothstep(-0.62 + 0.3 * high, -0.2 + 0.25 * high, snow_depth);   // il bordo segue la grana: nudi prima i sassi
		float k = max(smoothstep(0.0, 0.26, snow_depth - high * 0.2), dust * (0.68 - 0.42 * smoothstep(0.1, 0.9, high)));
		ALBEDO *= 1.0 - 0.3 * dust;
		if (k > 0.0) {
			vec3 grain = textureGrad(snow_detail, v_vertex.xz / snow_tile, base_dd.xy / snow_tile, base_dd.zw / snow_tile).rgb;
			// nel fondo di un'orma arriva meno cielo: più scura e più blu; il bordo sollevato ne prende di più
			vec3 shade = mix(vec3(1.0), vec3(0.42, 0.51, 0.66), clamp(-mark.x, 0.0, 1.0)) * (1.0 + 0.2 * max(mark.x, 0.0));
			ALBEDO = mix(ALBEDO, SNOW_COLOR * mix(vec3(1.0), grain * 2.0, 0.8) * shade, k);
			EMISSION *= 1.0 - k;
			vec2 slope = ((drift.gb * 2.0 - 1.0) * snow_relief + mark.yz * marks_relief) * k;
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_normal - vec3(slope.x, 0.0, slope.y)), 0.0)).xyz);
		}
		// vento forte: la neve sciolta striscia sul suolo in lingue lunghe, che girano attorno alle dune
		float blow = smoothstep(0.38, 0.65, wind_strength + wind_gust * 0.35) * smoothstep(0.3, 0.6, snow_amount);
		if (blow > 0.01) {
			vec2 way = vec2(dot(v_vertex.xz, wind_dir), dot(v_vertex.xz, vec2(-wind_dir.y, wind_dir.x)));
			float run = textureLod(drift_map, vec2(way.x * 0.022 - TIME * 0.2, way.y * 0.21 + drift.b * 0.4), 0.0).g;
			ALBEDO = mix(ALBEDO, vec3(0.56, 0.63, 0.73), smoothstep(0.52, 0.85, run) * blow * 0.65);
		}
	}
	if (normal_maps && total > 0.0) {   // sotto la neve piena le texture non si leggono
		normal_rough *= inv_total;
		ROUGHNESS = clamp(normal_rough.a, 0., 1.);
		NORMAL_MAP = fma(normalize(normal_rough.xzy), vec3(0.5), vec3(0.5));
		NORMAL_MAP_DEPTH = normal_depth * inv_total;
	} else {
		ROUGHNESS = flat_roughness;
	}
	SPECULAR = 1. - ROUGHNESS;
}
