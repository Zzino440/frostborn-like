shader_type spatial;
// Vegetazione mossa dal vento. Stesso aspetto dello StandardMaterial del .glb (texture, ritaglio
// alfa, doppia faccia), più: la pianta si piega dal piede e le fronde fremono.
// Il vento arriva dai parametri globali (project.godot → shader_globals) scritti dal nodo Wind
// (game/world/ambience/wind.gd). Il materiale lo crea tools/godot/import_vegetation.gd all'import.
render_mode cull_disabled;

global uniform vec2 wind_dir;        // direzione nel mondo (x, z), lunghezza 1
global uniform float wind_strength;  // vento di fondo, 0..1 circa
global uniform float wind_gust;      // raffica in corso, 0..1 circa

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float alpha_scissor = 0.5;
uniform float roughness_value = 0.9;
uniform float base_y = 0.0;          // piede della pianta, in spazio del modello
uniform float height = 6.0;          // altezza della pianta dal piede, in metri
uniform float bend = 0.06;           // piegamento: spostamento della cima per metro d'altezza a vento 1
uniform float flutter = 0.0;         // fremito delle fronde in metri (0 = corteccia, legno)

instance uniform float wind_weight = 1.0;   // 1 = normale, meno = più rigida, 0 = ferma (albero a terra, ceppo)

void vertex() {
	vec3 origin = NODE_POSITION_WORLD;
	float phase = dot(origin.xz, vec2(0.37, 0.21));
	// la raffica passa come un'onda nella direzione del vento: gli alberi non si piegano tutti insieme
	float wave = 0.5 + 0.5 * sin(dot(origin.xz, wind_dir) * 0.12 - TIME * 1.6);
	float gust = wind_gust * mix(0.55, 1.0, wave);
	float force = wind_strength + gust;
	float lean = force * (0.75 + 0.25 * sin(TIME * 0.9 + phase)) + 0.3 * force * sin(TIME * 1.9 + phase * 1.7);
	float h = clamp((VERTEX.y - base_y) / height, 0.0, 1.2);
	vec3 dir = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(wind_dir.x, 0.0, wind_dir.y));
	vec3 offset = dir * (bend * height * h * h * lean);
	offset.y -= bend * height * h * h * lean * lean * 0.25;   // piegandosi la cima si abbassa un po'
	float f = sin(TIME * 5.3 + dot(VERTEX, vec3(2.3, 1.7, 3.1)) + phase);
	offset += vec3(f, f * 0.4, -f * 0.7) * flutter * h * (0.35 + force);
	VERTEX += offset * wind_weight;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = c.rgb;
	ROUGHNESS = roughness_value;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
}
