// Parte comune degli shader del vento (wind_sway.gdshader = legno opaco, wind_sway_cutout.gdshader = fronde
// con ritaglio alfa). Il ritaglio solo dove serve: sulle GPU dei telefoni costa anche dove non taglia niente.
global uniform vec2 wind_dir;        // direzione nel mondo (x, z), lunghezza 1
global uniform float wind_strength;  // vento di fondo, 0..1 circa
global uniform float wind_gust;      // raffica in corso, 0..1 circa
global uniform vec3 player_pos;      // piedi del PG (lo scrive player.gd); lontano se non c'è un PG
global uniform sampler2D trod_map : filter_linear, repeat_disable;   // calpestato della mappa, 1 = intatto (GroundMarks)
const float TROD_SPAN = 96.0;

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
uniform float crown = 0.36;          // raggio della chioma in altezze della pianta: dentro e in basso è più scura (0 = non è un albero)
uniform float foot = 0.35;           // altezza in metri dell'ombra al piede: la pianta esce dal suolo, non ci sta appoggiata (0 = niente)

#include "res://game/world/ambience/snow.gdshaderinc"
varying float snow_up;
varying float foot_h;
varying float depth_in;              // luce che arriva a questo punto della chioma: poca vicino al tronco e in basso, piena in punta

instance uniform float wind_weight = 1.0;   // 1 = normale, meno = più rigida, 0 = ferma (albero a terra, ceppo)
instance uniform float snow_shed = 0.0;     // neve già caduta dai rami, 0..1 (SnowShed)
#ifdef LEAF_SNOW
varying vec2 snow_lay;               // foglie sotto la neve: quanta se ne posa qui, quanto si spolvera il resto
#endif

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
		// calpestata: si sdraia tutto attorno al piede e ci resta
		float trod = 1.0 - textureLod(trod_map, origin.xz / TROD_SPAN + 0.5, 0.0).r;
		VERTEX = vec3(VERTEX.x * (1.0 + 0.25 * trod * h), mix(VERTEX.y, base_y + (VERTEX.y - base_y) * 0.22, trod), VERTEX.z * (1.0 + 0.25 * trod * h));
		offset *= 1.0 - 0.8 * trod;
	}
	depth_in = 1.0;
	if (height > 1.5 && crown > 0.0) {   // solo alberi; la chioma si stringe salendo
		float edge = length(VERTEX.xz) / (height * crown * mix(1.0, 0.4, min(h, 1.0)));
		depth_in = mix(0.42, 1.08, smoothstep(0.1, 0.95, edge)) * mix(0.72, 1.08, min(h, 1.0));
	}
	VERTEX += offset * wind_weight;
	snow_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
#ifdef LEAF_SNOW
	float load = snow_amount * (1.0 - snow_shed) * mix(0.6, 1.0, smoothstep(0.45, 0.95, depth_in));     // i rami coperti da altri ne prendono meno
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float uneven = 0.08 * sin(dot(at.xz, vec2(5.1, 3.7)) + at.y * 2.3);                                // nessun ramo uguale all'altro
	snow_lay = vec2(mix(-1.44, -0.94, smoothstep(0.02, 0.12, load)) + 0.44 * load - 0.3 * (1.0 - snow_up) + uneven + (height > 1.5 ? 0.05 : 0.0),
			0.3 * smoothstep(0.0, 0.4, load) * clamp(snow_up * 1.5, 0.0, 1.0));
#endif
}

