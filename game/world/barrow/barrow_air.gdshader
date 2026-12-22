shader_type spatial;
// Tutto quello che brilla nell'aria di una stanza dei tumuli, in una sola chiamata (BarrowAir): fiamme con l'alone, braci che
// salgono, pulviscolo nei fasci, gocce, neve sottile, fasci di luce. Il moto è tutto qui, dal tempo e dal seme: la CPU non fa niente,
// e una stanza nascosta non costa. Somma di colore: nessun ordine da rispettare.
// INSTANCE_CUSTOM: x tipo, y seme, z forza, w quanto alone (fiamma) o quanto spazio (braci, pulviscolo). COLOR = colore.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

const float FLAME = 0.0;
const float GLOW = 1.0;
const float EMBER = 2.0;
const float DUST = 3.0;
const float DRIP = 4.0;
const float SNOW = 5.0;
const float SHAFT = 6.0;

uniform vec4 wake = vec4(0.0, 0.0, 100.0, -100000.0);
uniform float asleep = 0.1;
uniform float night = 1.0;
global uniform vec3 player_pos;

varying flat vec4 v_what;          // tipo, seme, forza, alone
varying vec3 v_color;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	float kind = INSTANCE_CUSTOM.x;
	float seed = INSTANCE_CUSTOM.y;
	float force = INSTANCE_CUSTOM.z;
	float room = INSTANCE_CUSTOM.w;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	float woken = at.z > wake.w ? 1.0 : mix(asleep, 1.0, smoothstep(0.0, 2.5, wake.z - distance(at.xz, wake.xy)));
	float open = at.z > wake.w ? 1.0 : smoothstep(0.0, 4.0, wake.z - distance(at.xz, wake.xy));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	bool lowered = length(MODEL_MATRIX[2].xyz) < 1.5 && at.y > 1.3 && at.z > player_pos.z + 0.9;                  // sul muro abbassato davanti al PG la torcia non c'è più; z doppia = su un muro che resta intero
	if (kind == FLAME) {
		force *= lowered ? 0.0 : woken;
		float place = at.x * 0.31 + at.z * 0.23;                             // trema con la luce che fa (barrow_stone)
		force *= 1.0 + 0.09 * sin(TIME * 1.9 + place * 2.0) + 0.07 * sin(TIME * 7.3 + place) + 0.05 * sin(TIME * 12.1 - place * 1.7);
		size *= 0.55 + 0.45 * min(force, 1.2);
		at += up * size.y * 0.48;                                            // il piede sta sulla brace anche visto dall'alto
		at += normalize(INV_VIEW_MATRIX[3].xyz - at) * size.y * 0.6;         // un passo verso la camera: la punta non entra nel muro
		size *= 1.0 + room * 2.0;                                            // il piano tiene anche l'alone
	} else if (kind == GLOW) {
		right = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, 0.0, -1.0);
	} else if (kind == EMBER) {
		float t = fract(TIME * (0.16 + seed * 0.14) + seed * 7.0);
		at += vec3(sin(t * 7.0 + seed * 40.0) * 0.14 + (fract(seed * 17.0) - 0.5) * room, t * (1.1 + seed), cos(t * 6.0 + seed * 23.0) * 0.12 + (fract(seed * 31.0) - 0.5) * room);
		force *= lowered ? 0.0 : woken * night * (1.0 - t) * smoothstep(0.0, 0.08, t);
	} else if (kind == DUST) {
		float t = TIME * (0.05 + seed * 0.05) + seed * 60.0;
		at += vec3(sin(t * 1.7) * room, sin(t * 1.1 + 2.0) * 0.9, cos(t * 1.3) * room);
		force *= 0.4 + 0.6 * sin(TIME * 0.9 + seed * 50.0);
	} else if (kind == DRIP) {
		float t = fract(TIME * (0.18 + seed * 0.1) + seed * 9.0) * 6.0;      // cade in un sesto del giro, poi si aspetta la prossima
		at.y -= t * t * 2.8;
		force *= t < 1.0 ? 1.0 : 0.0;
		up = vec3(0.0, 1.0, 0.0);
	} else if (kind == SNOW) {
		float t = fract(TIME * (0.05 + seed * 0.04) + seed * 13.0);
		at += vec3(sin(t * 9.0 + seed * 30.0) * 0.35, -t * 2.6, cos(t * 8.0 + seed * 20.0) * 0.35);
		force *= smoothstep(0.0, 0.1, t) * smoothstep(1.0, 0.85, t) * (0.5 + 0.5 * sin(TIME * 3.0 + seed * 90.0));
	} else if (kind == SHAFT) {
		up = normalize(vec3(0.16, 1.0, -0.12));
		right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		at.y += size.y * 0.5;
	}
	force *= open;
	if (force <= 0.003) {
		size = vec2(0.0);
	}
	vec3 world = at + right * VERTEX.x * size.x + up * VERTEX.y * size.y;
	v_what = vec4(kind, seed, force, room);
	v_color = COLOR.rgb;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	float kind = v_what.x;
	float force = v_what.z;
	vec2 p = UV * 2.0 - 1.0;                // −1…1, y in basso
	vec3 light = vec3(0.0);
	if (kind == FLAME) {
		float scale = 1.0 + v_what.w * 2.0;
		float far = 1.0 - min(length(p), 1.0);
		vec2 q = p * scale;
		float y = 0.5 - q.y * 0.5 + 0.1;    // 0 in basso alla lingua
		float shape = 0.0;
		if (y > 0.0 && y < 1.1 && abs(q.x) < 1.0) {
			float t = TIME * (1.7 + v_what.y * 0.5) + v_what.y * 37.0;
			float slow = noise(vec2(q.x * 1.3 + v_what.y * 9.0, y * 1.8 - t));
			float fine = noise(vec2(q.x * 3.6 - v_what.y * 5.0, y * 4.6 - t * 1.9));
			float sway = (slow - 0.5) * 1.1 * y + (fine - 0.5) * 0.45 * y;           // si piega di più in punta
			float x = q.x + sway;
			float body = 0.62 * pow(max(1.0 - y, 0.0), 0.75) * smoothstep(-0.12, 0.2, y);
			float tongue = 0.3 * max(1.0 - abs(y - 0.3) * 2.2, 0.0) * (fine * 1.4 - 0.2);      // lingue che si staccano di lato
			float inside = 1.0 - abs(x) / max(body + tongue, 0.02);
			shape = clamp(inside * 1.45 - (slow * 0.55 + fine * 0.5) * y * 1.25, 0.0, 1.0) * smoothstep(0.0, 0.1, y);
			shape *= smoothstep(0.03, 0.14, body);                                     // la punta svanisce: assottigliandosi faceva dei fili
		}
		vec3 deep = v_color * v_color;
		float amber = clamp((v_color.r - v_color.b) * 1.5, 0.0, 1.0);           // il cuore sbianca solo nel fuoco vero: azzurro e verde restano tali
		vec3 heart = mix(mix(deep, v_color, 0.4), mix(v_color, vec3(1.0, 0.95, 0.75), 0.4), amber);
		light = mix(deep * 1.3, heart, smoothstep(0.35, 1.0, shape)) * smoothstep(0.0, 0.4, shape) * mix(0.62, 1.35, amber);
		light += mix(deep, v_color, far) * far * far * far * 0.34 * min(v_what.w, 1.0);
	} else if (kind == GLOW) {
		float r = length(p);
		light = v_color * (1.0 - smoothstep(0.15, 1.0, r)) * (0.65 + 0.35 * noise(p * 3.0 + TIME * 0.5));
	} else if (kind == SHAFT) {
		float side = 1.0 - smoothstep(0.1, 1.0, abs(p.x) * (1.25 - 0.25 * p.y));
		float along = smoothstep(1.0, 0.45, p.y) * smoothstep(-1.0, -0.2, p.y);
		light = v_color * side * side * along * (0.7 + 0.3 * noise(vec2(p.x * 3.0 + TIME * 0.05, p.y * 0.6 + TIME * 0.03)));
	} else {
		float r = length(p);
		light = v_color * (1.0 - smoothstep(0.1, 1.0, r));
	}
	ALBEDO = light * force;
}
