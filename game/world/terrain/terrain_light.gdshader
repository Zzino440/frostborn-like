// Terreno leggero (pensato per il telefono): nato da addons/terrain_3d/extras/shaders/lightweight.gdshader (Terrain3D, licenza MIT,
// © Cory Petkovsek, Roope Palmroos e contributori), riscritto per le nostre 5 texture e le nostre mappe (tutte 128 m attorno
// all'origine, senza buchi). Quello che Terrain3D tiene spezzato in regioni e impacchettato in bit lo mette in ordine GroundMaps una
// volta al caricamento: qui resta una lettura per i pesi, una per la tinta e una per ogni texture presente. Il suolo non ha riflessi
// (ruvidità 1, specular 0): la luce ambiente la somma da sé e Godot non legge il cielo tre volte per moltiplicarlo per zero
// (docs/optimization.md → «60 FPS»).
// Nell'editor resta lo shader completo di Terrain3D, per dipingere.
shader_type spatial;
render_mode diffuse_burley, specular_disabled, ambient_light_disabled, skip_vertex_transform;

uniform vec3 _target_pos = vec3(0.f);          // questi quattro li dà Terrain3D
uniform float _mesh_size = 48.f;
uniform float _vertex_spacing = 1.0;
uniform float _subdiv = 1.0;
uniform float _texture_uv_scale_array[32];
uniform vec4 _texture_color_array[32];
uniform highp sampler2DArray _texture_array_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// GroundMaps: un punto per metro, `GROUND_SIDE` di lato, centrati sull'origine
uniform highp sampler2D ground_height : filter_nearest, repeat_disable;
uniform mediump sampler2D ground_weights : filter_linear_mipmap, repeat_disable;          // erba, terra, sottobosco, ghiaia; il resto è roccia
uniform mediump sampler2D ground_tint : source_color, filter_linear, repeat_disable;      // tinta dipinta; A = quanta neve si posa (SnowLay)
const int GROUND_SIDE = 128;
global uniform vec3 ambient_now;               // luce ambiente di adesso, lineare (Ambience)

varying vec3 v_vertex;
varying vec3 v_normal;
varying float v_trod;   // quanto è calpestato, 0..1 (GroundMarks): letto qui e non per pixel
global uniform sampler2D trod_map : filter_linear, repeat_disable;
const float TROD_SPAN = 96.0;

vec2 ground_uv(vec2 at) {
	return (at + 0.5) / float(GROUND_SIDE) + 0.5;
}

float height_at(vec2 at) {
	return texelFetch(ground_height, clamp(ivec2(round(at)) + GROUND_SIDE / 2, ivec2(0), ivec2(GROUND_SIDE - 1)), 0).r;
}

void vertex() {
	v_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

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
	vec2 start_pos = v_vertex.xz;
	vec2 end_pos = v_vertex.xz - shift * scale;
	v_vertex.xz -= shift * scale * vertex_lerp;

	const vec2 right = vec2(1.0, 0.0);
	const vec2 down = vec2(0.0, 1.0);
	float h = height_at(start_pos);
	float u = height_at(start_pos + right);
	float v = height_at(start_pos + down);
	if (vertex_lerp > 0.0) {
		h = mix(h, height_at(end_pos), vertex_lerp);
		u = mix(u, height_at(end_pos + right), vertex_lerp);
		v = mix(v, height_at(end_pos + down), vertex_lerp);
	}
	v_vertex.y = h;
	v_normal = normalize(vec3(h - u, 1.0, h - v));
	v_trod = 1.0 - textureLod(trod_map, v_vertex.xz / TROD_SPAN + 0.5, 0.0).r;

	VERTEX = (VIEW_MATRIX * vec4(v_vertex, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_normal, 0.0)).xyz);
}

////////////////////////
// Fragment
////////////////////////

#include "res://game/world/ambience/snow.gdshaderinc"

// Macchie larghe e neve (docs/world.md → «Neve»): una mappa piccola ripetuta ogni drift_period metri, letta una volta sola.
// R = altezza delle dune, G e B = pendenza lungo x e z (comfy/tools/snow_maps.py). La mette GameMap.
group_uniforms ground;
uniform mediump sampler2D drift_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float drift_period = 27.0;
uniform mediump float detail : hint_range(0., 1.) = 0.6;        // contrasto delle texture del suolo: 1 = com'è il file
uniform mediump float ground_sat : hint_range(0., 1.) = 0.7;
uniform mediump float patches : hint_range(0., 1.) = 0.3;       // quanto le macchie larghe schiariscono e scuriscono
uniform float edge_wobble = 4.0;                                // metri di spostamento dei bordi fra le texture, a pendenza piena
group_uniforms;

// Ombre di nuvole (game/world/ambience/cloud_shadows.gd): rumore ripetuto ogni cloud_period metri che scorre col vento
group_uniforms clouds;
uniform mediump sampler2D cloud_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec2 cloud_offset = vec2(0.0);
uniform float cloud_period = 64.0;
uniform mediump float cloud_strength = 0.0;
uniform mediump vec3 cloud_color : source_color = vec3(0.16, 0.19, 0.25);
group_uniforms;

// Una delle 5 texture del suolo, dove ce n'è (quasi ovunque è una sola). Passaggio per altezza (vince la più alta), sfumato: la
// potenza 6 dice quanto (con 8 e i pesi a un metro le chiazze sembravano ritagliate); il fattore `share` evita scalini dove una texture sparisce. `mean` = suo colore medio lineare: ricalcolarlo
// se cambia. Niente `mediump` fra i parametri: Godot non saprebbe più ottimizzare lo shader («SPIR-V Parsing error»).
void lay(inout vec4 sum, inout float total, int id, float share, vec3 mean, float up) {
	if (share < 0.002) {
		return;
	}
	float s = _texture_uv_scale_array[id] * 0.5;
	mediump vec4 tex = texture(_texture_array_albedo, vec3(v_vertex.xz * s + 0.5, float(id)));
	mediump vec3 c = mix(mean, tex.rgb, detail);
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, ground_sat) * _texture_color_array[id].rgb;
	float w = share + tex.a * up;
	w *= w;
	w *= w * w * share;
	sum += vec4(c, tex.a) * w;
	total += w;
}

const vec3 DIRT_MEAN = vec3(0.121, 0.085, 0.052);

// Pioggia (docs/world.md → «Pioggia»): il suolo si scurisce e nelle conche si ferma l'acqua, che riflette il cielo e trema a ogni goccia.
group_uniforms rain;
global uniform vec3 air_tint;
uniform float puddle_period = 8.0;                              // metri di ripetizione delle buche piccole, dentro le conche larghe
uniform float puddles : hint_range(0., 1.) = 0.3;               // quanta terra piana finisce sott'acqua a pioggia piena
const float SKY_HEIGHT = 16.0;                                  // metri a cui stanno le nuvole riflesse: più in alto, più scorrono con la camera
const float CROWN_HEIGHT = 4.0;                                 // …e le chiome, che nell'acqua si vedono scure
group_uniforms;

// Neve: grana, rilievo e segni (game/world/marks/ground_marks.gd): riquadri di 4 m attorno al PG, uno strato ciascuno. R altezza
// (0,5 = intatta, 0 = schiacciata al suolo, 1 = sollevata), G e B pendenza lungo x e z, A neve caduta fino ad allora (la nuova li riempie).
group_uniforms snow;
uniform mediump sampler2D snow_detail : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;   // grana, media 0,5
uniform float snow_tile = 6.5;                                  // metri per ripetizione della grana
uniform float snow_relief : hint_range(0., 1.) = 0.3;           // pendenza delle dune nella luce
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

void fragment() {
	mediump vec3 drift = texture(drift_map, v_vertex.xz / drift_period).rgb;
	mediump vec4 tint = texture(ground_tint, ground_uv(v_vertex.xz));
	// le chiazze sono dipinte a un punto per metro: spostandone la lettura con le dune i bordi ondeggiano invece di andare dritti
	mediump vec4 share = textureLod(ground_weights, ground_uv(v_vertex.xz + (drift.gb - 0.5) * edge_wobble), 1.0);
	bool covered = false;   // sotto la neve piena le texture non si leggono

	// Quanta neve qui: segue le dune e quello che c'è attorno (alfa della tinta, SnowLay), manca sui pendii
	float snow_depth = -1.0;
	vec3 mark = vec3(0.0);
	if (snow_amount > 0.0) {
		snow_depth = snow_amount * 1.4 - 0.9 + drift.r * 0.8 - (1.0 - v_normal.y) * 1.6 + (tint.a - 0.5) * 2.0;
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
		covered = snow_depth > 0.45;
	}

	vec4 sum = vec4(0.0);
	float total = 0.0;
	if (!covered) {
		lay(sum, total, 0, share.r, vec3(0.077, 0.079, 0.033), v_normal.y);
		lay(sum, total, 1, share.g, DIRT_MEAN, v_normal.y);
		lay(sum, total, 2, share.b, vec3(0.056, 0.043, 0.033), v_normal.y);
		lay(sum, total, 3, share.a, vec3(0.132, 0.127, 0.109), v_normal.y);
		lay(sum, total, 4, 1.0 - dot(share, vec4(1.0)), vec3(0.161, 0.160, 0.143), v_normal.y);
	}
	sum /= max(total, 1e-8);

	ALBEDO = sum.rgb * tint.rgb * (1.0 + patches * (drift.r - 0.6));
	if (v_trod > 0.01) {   // calpestato: erba piegata e terra smossa, più scura; dove il suolo sporge resiste
		float worn = smoothstep(0.15, 0.9, v_trod + (0.5 - sum.a) * 0.4);
		ALBEDO = mix(ALBEDO, mix(ALBEDO, DIRT_MEAN, 0.4) * 0.7, worn);
	}
	if (cloud_strength > 0.0) {
		float cloud = texture(cloud_map, (v_vertex.xz - cloud_offset) / cloud_period).r;
		ALBEDO = mix(ALBEDO, cloud_color, cloud * cloud_strength);
	}
	if (rain_amount > 0.0) {
		float h = total > 0.0 ? sum.a : 0.5;
		float hollow = textureLod(drift_map, v_vertex.xz / puddle_period + 0.31, 0.0).r;
		float level = drift.r * 0.5 + hollow * 0.5 + h * 0.12 + (1.0 - v_normal.y) * 5.0;   // il bordo lo mordono sassi ed erba
		float under = puddles * mix(0.75, 1.0, rain_amount) + 0.06 - level;
		float pool = smoothstep(0.0, 0.012, under);
		float deep = smoothstep(0.0, 0.1, under);                        // a riva si vede ancora il fondo
		float mud = smoothstep(-0.07, 0.0, under);                       // attorno la terra è zuppa
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_vertex);
		vec2 ring = pool > 0.0 ? (drop_rings(v_vertex.xz * 2.3) + drop_rings(v_vertex.xz * 1.6 + 7.7)) * pool : vec2(0.0);
		// il cielo che si vede nell'acqua: nuvole che scorrono col vento e, muovendosi, con la camera
		vec2 away = -to_eye.xz / max(to_eye.y, 0.25);
		vec2 up_there = v_vertex.xz + away * SKY_HEIGHT + ring * 5.0 + wind_dir * TIME * 0.6;
		float cloud = textureLod(drift_map, up_there / 30.0, 1.5).r;
		vec3 sky = mix(vec3(0.014, 0.019, 0.026), vec3(0.102, 0.122, 0.148), smoothstep(0.1, 0.95, cloud)) * air_tint;
		if (pool > 0.0) {
			// gli alberi: dove il raggio riflesso passa per una chioma (alfa della tinta sotto 0,5, SnowLay)
			vec2 there = v_vertex.xz + away * CROWN_HEIGHT + ring * 1.2;
			float crown = smoothstep(0.47, 0.3, textureLod(ground_tint, ground_uv(there), 0.0).a);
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
		float high = max(sum.a, 0.38);   // le crepe sottili non contano di più: la poca neve ne farebbe una ragnatela
		float dust = smoothstep(-0.62 + 0.3 * high, -0.2 + 0.25 * high, snow_depth);   // il bordo segue la grana: nudi prima i sassi
		float k = max(smoothstep(0.0, 0.26, snow_depth - high * 0.2), dust * (0.68 - 0.42 * smoothstep(0.1, 0.9, high)));
		ALBEDO *= 1.0 - 0.3 * dust;
		if (k > 0.0) {
			vec3 grain = texture(snow_detail, v_vertex.xz / snow_tile).rgb;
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
	EMISSION += ALBEDO * ambient_now;
	ROUGHNESS = 1.0;
}
