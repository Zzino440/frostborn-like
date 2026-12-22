shader_type spatial;
// Pietra dei tumuli (docs/dungeon.md → «Come è fatta la luce»). Una sola per tutto il kit, senza UV:
// - la trama si proietta dal mondo, sulla faccia che guarda il pezzo;
// - le torce sono punti passati dalla mappa (posizione e forza): luce calda calcolata ai vertici e rifinita per pixel con la
//   normale, che trema un poco. Nessuna luce vera sulla pietra: costa come un materiale semplice;
// - tutto quello che sta fra la camera e il PG si abbassa da solo: il PG non resta mai nascosto da un muro.
// Colori dei vertici dal kit (make_barrow_kit.py): R luce nella fessura, G tinta del blocco, B terra,
// A quando sta davanti al PG: 1 si abbassa, 0,5 resta com'è, 0 sparisce sotto il pavimento.
render_mode specular_disabled;

const int TORCHES = 8;

uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;   // RGB trama, A altezza
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float tile = 0.42;
uniform vec3 tint_a : source_color = vec3(0.40, 0.42, 0.44);
uniform vec3 tint_b : source_color = vec3(0.57, 0.55, 0.52);
uniform vec3 earth_color : source_color = vec3(0.20, 0.165, 0.13);
uniform vec3 torch_color : source_color = vec3(1.0, 0.56, 0.24);
uniform vec3 hand_color : source_color = vec3(1.0, 0.72, 0.45);
uniform float hand_light = 0.55;
uniform float light_scale = 1.35;
uniform float cut_height = 0.42;
uniform vec4 torches[8];          // xyz posizione, w forza (0 = spenta)
uniform bool atlas = false;       // arredi: UV del pezzo sull'atlante (barrow_props_*), e B è brace invece che terra

global uniform vec3 player_pos;

varying vec3 v_world;
varying vec3 v_normal;
varying vec3 v_light;
varying vec3 v_dir;
varying float v_cut;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float cuts = abs(COLOR.a - 0.5) > 0.25 ? 1.0 : 0.0;
	float limit = COLOR.a < 0.25 ? -0.3 : cut_height;
	float depth = UV2 == vec2(0.0) ? world.z : (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).z;   // UV2: il centro del pilastro
	float near = smoothstep(0.25, 0.95, depth - player_pos.z) * cuts;
	float y = min(world.y, mix(max(world.y, limit), limit, near));
	v_cut = clamp((world.y - y) * 3.0, 0.0, 1.0);
	VERTEX.y += (y - world.y) / length(MODEL_MATRIX[1].xyz);
	world.y = y;
	v_world = world;
	v_normal = n;
	vec3 light = vec3(0.0);
	vec3 dir = vec3(0.0, 0.35, 0.0);
	for (int i = 0; i < TORCHES; i++) {
		float power = torches[i].w;
		if (power > 0.0) {
			vec3 to = torches[i].xyz - world;
			float d2 = dot(to, to);
			float phase = float(i) * 2.4;
			float flicker = 1.0 + 0.07 * sin(TIME * 8.3 + phase) + 0.05 * sin(TIME * 13.7 + phase * 1.7);
			float reach = power * flicker * max(0.0, 1.0 - d2 / 72.0) / (0.55 + d2 * 0.27);
			vec3 l = to / sqrt(d2 + 0.01);
			light += torch_color * reach * (0.35 + 0.65 * max(dot(n, l), 0.0));
			dir += l * reach;
		}
	}
	vec3 to_hand = player_pos + vec3(0.0, 1.5, 0.0) - world;
	float h2 = dot(to_hand, to_hand);
	float hand = hand_light * max(0.0, 1.0 - h2 / 30.0) / (0.8 + h2 * 0.28);
	vec3 hl = to_hand / sqrt(h2 + 0.01);
	light += hand_color * hand * (0.4 + 0.6 * max(dot(n, hl), 0.0));
	dir += hl * hand;
	v_light = light * light_scale;
	v_dir = dir;
}

void fragment() {
	vec3 an = abs(v_normal);
	vec2 uv;
	vec3 tangent;
	vec3 binormal;
	if (an.y > an.x && an.y > an.z) {
		uv = v_world.xz;
		tangent = vec3(1.0, 0.0, 0.0);
		binormal = vec3(0.0, 0.0, -1.0);
	} else if (an.x > an.z) {
		uv = vec2(v_world.z, -v_world.y);
		tangent = vec3(0.0, 0.0, 1.0);
		binormal = vec3(0.0, 1.0, 0.0);
	} else {
		uv = vec2(v_world.x, -v_world.y);
		tangent = vec3(1.0, 0.0, 0.0);
		binormal = vec3(0.0, 1.0, 0.0);
	}
	uv = atlas ? UV : uv * tile + vec2(COLOR.g * 3.7, COLOR.g * 1.9);   // ogni blocco pesca un altro pezzo di trama
	vec4 stone = texture(stone_tex, uv);
	vec3 bump = texture(stone_normal, uv).xyz * 2.0 - 1.0;
	vec3 n = normalize(v_normal + (tangent * bump.x + binormal * bump.y) * 0.85);
	vec3 color = stone.rgb * mix(tint_a, tint_b, COLOR.g) * 2.0;
	float soil = atlas ? 0.0 : smoothstep(0.35, 0.75, COLOR.b + (0.5 - stone.a) * 0.6);
	color = mix(color, earth_color * (0.55 + stone.a * 0.8), soil);
	float gap = COLOR.r;
	color = mix(color, vec3(0.026, 0.023, 0.021), v_cut * 0.94);     // il taglio si legge come pietra tagliata, non come un buco
	float facing = 0.45 + 0.75 * max(dot(n, normalize(v_dir)), 0.0);
	ALBEDO = color * gap;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = color * v_light * facing * gap * (1.0 - v_cut);
	EMISSION += atlas ? (stone.rgb * 0.6 + stone.a) * torch_color * COLOR.b : vec3(0.0);
	ROUGHNESS = 1.0;
}
