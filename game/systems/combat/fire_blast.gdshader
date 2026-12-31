shader_type spatial;
// Lo scoppio di un dardo di fuoco (FireBlast), tutto in una draw call: lampo, fiammata, scintille, onda a terra, fumo, braci.
// Il moto è qui, dall'età dello scoppio e dal seme: la CPU cambia un numero a fotogramma. Colore già moltiplicato, come barrow_air:
// chi fa luce si somma (ALPHA 0), fiamma e fumo coprono. Niente lettura di schermo o profondità.
// La fiammata è uno scoppio simulato e cotto a fotogrammi (tools/flame/sim_torch_flame.py --shape blast): A calore, B fumo, RG moto.
// INSTANCE_CUSTOM: x tipo, y seme, z ritardo (secondi), w durata. COLOR: xyz velocità (m/s; per l'onda x = quanta polvere in più), w metri da terra a cui parte.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

const float FLASH = 0.0;
const float BALL = 1.0;                // davanti a chi è preso: piccola, che lui si veda
const float BACK = 2.0;                // dietro: grande, la sua sagoma ci sta davanti
const float SPARK = 3.0;
const float WAVE = 4.0;
const float SMOKE = 5.0;
const float EMBER = 6.0;

const vec2 CELLS = vec2(5.0, 4.0);
const float MOVE = 0.32;               // moto massimo fra due fotogrammi, in larghezze di fotogramma
const vec3 WARMTH = vec3(0.0, -0.811, -2.644);         // logaritmo del colore del fuoco (1, 0,57, 0,16): lo stesso di Fire
const float FALL = 9.0;                // m/s² delle scintille
const float DRAG = 3.4;

uniform sampler2D blast_tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_disable, hint_default_black;      // quattro nuvolette (R)
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform vec3 air_tint;
instance uniform float age = 0.0;

varying flat vec4 v_what;              // tipo, seme, quanto della sua vita è passato (0–1), forza

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

// Dove sta una scintilla dopo `t` secondi: l'aria la frena, poi cade; a terra si ferma.
vec3 flight(vec3 speed, float t, float drop) {
	vec3 p = speed * (1.0 - exp(-DRAG * t)) / DRAG;
	p.y -= FALL * (t / DRAG - (1.0 - exp(-DRAG * t)) / (DRAG * DRAG));
	p.y = max(p.y, 0.03 - drop);
	return p;
}

// Quanto è caldo (0–1) → colore: orlo rosso cupo, corpo arancio, cuore chiaro ma mai bianco.
vec3 blaze(float heat) {
	float glow = 0.1 * smoothstep(0.0, 0.08, heat) + 0.9 * smoothstep(0.08, 0.5, heat) + 0.75 * smoothstep(0.55, 1.0, heat);
	return exp2(WARMTH * mix(4.2, 0.72, smoothstep(0.02, 0.88, heat))) * glow;
}

vec4 gas_at(vec2 l, float beat, vec2 dx, vec2 dy) {
	float part = fract(beat);
	float now = min(floor(beat), 19.0);
	float next = min(now + 1.0, 19.0);
	vec2 a = vec2(mod(now, CELLS.x), floor(now / CELLS.x + 0.001));
	vec2 b = vec2(mod(next, CELLS.x), floor(next / CELLS.x + 0.001));
	vec2 to_a = (textureGrad(blast_tex, (a + l) / CELLS, dx * 8.0, dy * 8.0).rg - 0.5) * vec2(2.0, -2.0) * MOVE;
	vec2 to_b = (textureGrad(blast_tex, (b + l) / CELLS, dx * 8.0, dy * 8.0).rg - 0.5) * vec2(2.0, -2.0) * MOVE;
	return mix(textureGrad(blast_tex, (a + clamp(l - to_a * part, 0.01, 0.99)) / CELLS, dx, dy), textureGrad(blast_tex, (b + clamp(l + to_b * (1.0 - part), 0.01, 0.99)) / CELLS, dx, dy), part);
}

void vertex() {
	float kind = INSTANCE_CUSTOM.x;
	float seed = INSTANCE_CUSTOM.y;
	float lived = age - INSTANCE_CUSTOM.z;
	float t = clamp(lived / INSTANCE_CUSTOM.w, 0.0, 1.0);
	float force = 1.0;
	float drop = COLOR.a;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - at);
	if (kind == FLASH) {
		size *= 0.7 + 0.5 * t;
		force = (1.0 - t) * (1.0 - t);
		at += eye * 0.35;
	} else if (kind == BALL || kind == BACK) {
		size *= mix(0.8, 1.08, 1.0 - (1.0 - t) * (1.0 - t));
		float turn = (fract(seed * 37.0) - 0.5) * 1.3;                       // appena storta: il fumo deve salire
		vec3 r0 = right;
		right = r0 * cos(turn) + up * sin(turn);
		up = up * cos(turn) - r0 * sin(turn);
		at.y += 0.08 * t * t * size.y;
		if (kind == BACK) {                                                  // via dalla camera, ma il bordo in basso resta sopra la terra
			float low = -min(right.y * VERTEX.x * size.x + up.y * VERTEX.y * size.y, 0.0);
			at -= eye * min(0.55, (drop - low - 0.06) / max(eye.y, 0.2));
		} else {
			at += eye * 0.3;
		}
	} else if (kind == SPARK) {
		vec3 speed = COLOR.xyz;
		vec3 head = flight(speed, lived, drop);
		vec3 tail = flight(speed, max(lived - 0.04, 0.0), drop);
		vec3 dash = head - tail;
		float len = max(length(dash), size.x);
		up = dash / max(length(dash), 1e-4);
		up = length(dash) < 1e-3 ? INV_VIEW_MATRIX[1].xyz : up;
		right = normalize(cross(up, eye));
		at += head - up * len * 0.5;
		size = vec2(size.x * (1.0 - 0.45 * t), len + size.x);
		force = smoothstep(1.0, 0.6, t);
	} else if (kind == WAVE) {
		right = normalize(MODEL_MATRIX[0].xyz);
		up = normalize(MODEL_MATRIX[1].xyz);
		size *= 1.0 - pow(1.0 - t, 3.0 + 3.0 * COLOR.x) * 0.85;              // quella del colpo forte scatta al bordo e ci resta
		at += eye * 0.3;                                                     // come l'avviso a terra: i piccoli rilievi non la tagliano
		force = (1.0 - t * t) * (1.0 + COLOR.x);
	} else if (kind == SMOKE) {
		float turn = seed * 40.0 + (fract(seed * 19.0) - 0.5) * 1.6 * t;
		at += COLOR.xyz * (1.0 - (1.0 - t) * (1.0 - t)) + vec3(wind_dir.x, 0.0, wind_dir.y) * (0.1 + 0.4 * wind_strength) * t * t;
		vec3 r0 = right;
		right = r0 * cos(turn) + up * sin(turn);
		up = up * cos(turn) - r0 * sin(turn);
		size *= mix(0.55, 1.35, sqrt(t));
		force = smoothstep(0.0, 0.2, t) * (1.0 - t) * (1.0 - t * t);
	} else {                                                                 // brace: scappa un poco, poi sale ondeggiando e si spegne
		float turn = seed * 60.0 + lived * (3.0 + 4.0 * fract(seed * 13.0));
		at += COLOR.xyz * (1.0 - exp(-4.0 * lived)) * 0.25 + vec3(sin(turn) * 0.12 * t, (0.55 + 0.6 * fract(seed * 7.0)) * lived, cos(turn * 0.8) * 0.1 * t);
		size *= 1.0 - 0.5 * t;
		force = smoothstep(0.0, 0.08, t) * (1.0 - t * t * t) * (0.65 + 0.35 * sin(lived * 31.0 + seed * 60.0));
	}
	if (lived < 0.0 || t >= 1.0 || force <= 0.003) {
		size = vec2(0.0);
	}
	v_what = vec4(kind, seed, t, force);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = at + right * VERTEX.x * size.x + up * VERTEX.y * size.y;
}

void fragment() {
	float kind = v_what.x;
	float seed = v_what.y;
	float t = v_what.z;
	float force = v_what.w;
	vec2 p = UV * 2.0 - 1.0;
	vec3 light = vec3(0.0);
	float cover = 0.0;
	if (kind == BALL || kind == BACK) {
		vec2 l = UV;
		l.x = fract(seed * 57.3) < 0.5 ? l.x : 1.0 - l.x;
		// ciuffi piccoli sopra la fiammata cotta: ingrandita, da sola sarebbe liscia
		vec2 fine = l * vec2(15.0, 12.0) + vec2(seed * 40.0, t * 5.0);
		float rough = noise(fine) * 0.6 + noise(fine * 2.3 + 7.0) * 0.4;
		l = clamp(l + (vec2(rough, noise(fine * 1.3 + 19.0)) - 0.5) * 0.045, 0.01, 0.99);
		vec4 gas = gas_at(l, pow(t, 0.9) * 19.0, dFdx(UV) / CELLS * 0.7, dFdy(UV) / CELLS * 0.7);
		float gone = 0.42 * smoothstep(0.2, 0.9, t) + 0.55 * max(rough - 0.35, 0.0) * smoothstep(0.0, 0.5, t) * (1.0 - 0.6 * gas.a);                         // si consuma dai bordi: niente lembi grandi e lisci che restano
		float heat = clamp((gas.a - gone) / (1.0 - gone) * (1.15 - 0.25 * t), 0.0, 1.0);
		float smoke = min(gas.b * 1.6, 1.0) * smoothstep(0.0, 0.3, t) * smoothstep(1.0, 0.6, t);
		light = blaze(heat);
		cover = clamp(max(smoothstep(0.0, 0.3, heat) * 0.95, smoke * 0.75), 0.0, 0.95);
		light += vec3(0.05, 0.026, 0.016) * smoke * (1.0 - cover);
	} else if (kind == FLASH) {
		float r = length(p);
		float rays = noise(p / max(r, 1e-3) * 3.5 + seed * 30.0) * 0.55 + 0.45;      // non un disco: raggi disuguali (dalla direzione: con l'angolo resta una riga dove fa il giro)
		float core = max(1.0 - r / max(rays, 0.05), 0.0);
		light = exp2(WARMTH * mix(1.6, 0.6, core)) * core * core * 2.6 * force;
	} else if (kind == SPARK) {
		float along = 1.0 - UV.y;                                             // 1 = la testa
		float body = (1.0 - smoothstep(0.25, 1.0, abs(p.x))) * smoothstep(0.0, 0.75, along) * smoothstep(1.0, 0.9, along);
		light = exp2(WARMTH * mix(0.45, 2.3, t)) * body * 1.7 * force;
	} else if (kind == WAVE) {
		// polvere e scintillio spinti in fuori, a strisce: mai un cerchio netto, che a terra vuol dire «togliti di lì»
		float r = length(p);
		vec2 way = p / max(r, 1e-3);
		float rays = noise(way * 5.0 + seed * 20.0 + r - t * 0.5) * 0.7 + noise(way * 14.0 - seed * 9.0 + r) * 0.5;
		float body = smoothstep(0.15 + 0.35 * t, 0.8, r) * (1.0 - smoothstep(0.62, 1.0, r + 0.25 * rays - 0.12));
		body *= smoothstep(0.25, 0.95, rays + 0.25 * (1.0 - t) - 0.12 * max(force - 1.0, 0.0));      // più è densa, più è a strisce
		cover = min(body * 0.5 * force, 0.85);
		light = exp2(WARMTH * mix(1.7, 3.0, t)) * body * (1.0 - t) * 0.5 * min(force, 1.0) + vec3(0.17, 0.14, 0.11) * air_tint * cover;
	} else if (kind == SMOKE) {
		vec2 cell = vec2(step(0.5, fract(seed * 11.0)), step(0.5, fract(seed * 23.0)));
		cover = min(texture(puff_tex, (clamp(UV, 0.0, 1.0) + cell) * 0.5).r * force * 1.15, 0.8);
		light = (vec3(0.045, 0.042, 0.04) * air_tint + vec3(0.5, 0.17, 0.04) * pow(1.0 - t, 5.0) * 0.6) * cover;
	} else {
		light = exp2(WARMTH * mix(1.15, 2.8, t)) * (1.0 - smoothstep(0.1, 1.0, length(p))) * 2.6 * force;
	}
	ALBEDO = light;
	ALPHA = cover;
}
