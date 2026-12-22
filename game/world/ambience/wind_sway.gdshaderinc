// Parte comune degli shader del vento (wind_sway.gdshader = legno opaco, wind_sway_cutout.gdshader = fronde
// con ritaglio alfa). Il ritaglio solo dove serve: sulle GPU dei telefoni costa anche dove non taglia niente.
global uniform vec2 wind_dir;        // direzione nel mondo (x, z), lunghezza 1
global uniform float wind_strength;  // vento di fondo, 0..1 circa
global uniform float wind_gust;      // raffica in corso, 0..1 circa
global uniform vec3 player_pos;      // piedi del PG (lo scrive player.gd); lontano se non c'è un PG

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float alpha_scissor = 0.5;
uniform float roughness_value = 0.9;
uniform float base_y = 0.0;          // piede della pianta, in spazio del modello
uniform float height = 6.0;          // altezza della pianta dal piede, in metri
uniform float bend = 0.06;           // piegamento: spostamento della cima per metro d'altezza a vento 1
uniform float flutter = 0.0;         // fremito delle fronde in metri (0 = corteccia, legno)
uniform float push = 0.0;            // piante basse: quanto si scostano al passaggio del PG (metri in cima, 0 = niente)
uniform float push_radius = 0.8;
uniform float foot = 0.35;           // altezza in metri dell'ombra al piede: la pianta esce dal suolo, non ci sta appoggiata (0 = niente)

#include "res://game/world/ambience/snow.gdshaderinc"
varying float snow_up;
varying float foot_h;

instance uniform float wind_weight = 1.0;   // 1 = normale, meno = più rigida, 0 = ferma (albero a terra, ceppo)

void vertex() {
	foot_h = (VERTEX.y - base_y) * length(MODEL_MATRIX[1].xyz);
	// origine dell'istanza (nel MultiMesh di Terrain3D è il ciuffo, non la cella: NODE_POSITION_WORLD sarebbe la cella)
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(0.37, 0.21));
	// la raffica passa come un'onda nella direzione del vento: gli alberi non si piegano tutti insieme
	float wave = 0.5 + 0.5 * sin(dot(origin.xz, wind_dir) * 0.12 - TIME * 1.6);
	float gust = wind_gust * mix(0.55, 1.0, wave);
	float force = wind_strength + gust;
	float lean = force * (0.75 + 0.25 * sin(TIME * 0.9 + phase)) + 0.3 * force * sin(TIME * 1.9 + phase * 1.7);
	float h = clamp((VERTEX.y - base_y) / height, 0.0, 1.2);
	mat3 to_model = inverse(mat3(MODEL_MATRIX));
	vec3 dir = normalize(to_model * vec3(wind_dir.x, 0.0, wind_dir.y));
	vec3 offset = dir * (bend * height * h * h * lean);
	offset.y -= bend * height * h * h * lean * lean * 0.25;   // piegandosi la cima si abbassa un po'
	float f = sin(TIME * 5.3 + dot(VERTEX, vec3(2.3, 1.7, 3.1)) + phase);
	offset += vec3(f, f * 0.4, -f * 0.7) * flutter * h * (0.35 + force);
	if (push > 0.0) {
		// il PG scosta la pianta: la cima si allontana dai suoi piedi e si abbassa
		vec2 away = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - player_pos.xz;
		float k = (1.0 - smoothstep(0.0, push_radius, length(away))) * step(abs(player_pos.y - origin.y), 2.0);
		vec3 a = to_model * vec3(normalize(away + vec2(1e-4)).x, 0.0, normalize(away + vec2(1e-4)).y);
		offset += (a - vec3(0.0, 0.6, 0.0)) * push * k * h * h;
	}
	VERTEX += offset * wind_weight;
	snow_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

