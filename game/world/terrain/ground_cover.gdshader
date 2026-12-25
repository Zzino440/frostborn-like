shader_type spatial;
// Manto a terra (GroundCover): ciuffi d'erba, d'erica e di fiori, sassolini, rametti. Geometria piena, niente ritagli alfa né
// texture: sulle GPU dei telefoni costa meno del terreno che copre. Il colore arriva già giusto: tinta dell'istanza (il suolo che ha
// sotto) per i colori dei vertici (dal piede scuro alla punta).
render_mode cull_disabled, diffuse_lambert, specular_disabled;

global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
global uniform vec3 player_pos;
global uniform sampler2D trod_map : filter_linear, repeat_disable;   // calpestato, 1 = intatto (GroundMarks)
const float TROD_SPAN = 96.0;

#include "res://game/world/ambience/snow.gdshaderinc"

uniform float grows = 1.0;                         // 1 = erba: si piega e prende la luce del suolo; 0 = sassi e legnetti
uniform float sway = 0.11;                         // spostamento della punta (m) a vento 1
const vec3 STRAW = vec3(0.17, 0.125, 0.065);       // l'erba d'inverno, lineare

varying float white;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	// INSTANCE_CUSTOM: x quello che nel terreno decide la neve qui (dune, pendio, cose attorno), y un numero a caso, z 1 = spunta
	// anche dalla neve alta
	float depth = snow_amount > 0.0 ? snow_amount * 1.4 - 0.9 + INSTANCE_CUSTOM.x : -1.0;
	float buried = smoothstep(-0.1, 0.4, depth);
	if (grows > 0.5) {
		float high = COLOR.a;                      // altezza lungo il filo: 0 piede, 1 punta
		float trod = 1.0 - textureLod(trod_map, origin.xz / TROD_SPAN + 0.5, 0.0).r;
		vec2 away = origin.xz - player_pos.xz;
		float near = (1.0 - smoothstep(0.1, 0.7, length(away))) * step(abs(player_pos.y - origin.y), 1.5);
		float flat_down = max(trod * 0.8, near * 0.55);
		VERTEX.y *= 1.0 - flat_down;
		VERTEX.xz *= 1.0 + 0.5 * flat_down * high;
		// un'onda che corre sul prato, più il fremito di ogni ciuffo
		float wave = 0.5 + 0.5 * sin(dot(origin.xz, wind_dir) * 0.45 - TIME * 2.1 + INSTANCE_CUSTOM.y);
		float force = wind_strength * (0.4 + 0.9 * wave) + wind_gust * (0.5 + 0.8 * wave);
		float lean = force * (0.8 + 0.2 * sin(TIME * 4.3 + INSTANCE_CUSTOM.y * 40.0)) * sway * (1.0 - 0.8 * flat_down);
		vec3 push = vec3(wind_dir.x, 0.0, wind_dir.y) * lean + vec3(away.x, 0.0, away.y) * near * 0.35;
		VERTEX += push * mat3(MODEL_MATRIX) / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz) * high * high;
		VERTEX *= mix(1.0, INSTANCE_CUSTOM.z, buried);
		VERTEX.y -= buried * 0.05;
		COLOR.rgb = mix(COLOR.rgb, STRAW * mix(0.35, 1.15, high), clamp(snow_amount * 1.2, 0.0, 0.8));
		white = smoothstep(-0.75, 0.2, depth) * smoothstep(0.35, 1.0, high) * 0.55;
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else {
		VERTEX.y -= buried * 0.06;
		float up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
		white = smoothstep(0.35, 0.75, up) * smoothstep(-0.6, 0.0, depth);
	}
}

void fragment() {
	ALBEDO = mix(COLOR.rgb * (1.0 - 0.32 * rain_amount), SNOW_COLOR, white);
	ROUGHNESS = 1.0;
	if (grows > 0.5 && !FRONT_FACING) NORMAL = -NORMAL;   // cull_disabled la gira sulle facce viste da dietro
}
