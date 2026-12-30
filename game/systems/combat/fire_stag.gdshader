shader_type spatial;
// Le bestie di fuoco (FireStag): brace che galoppa, o che vola (`flies`: il drago, tools/sculpt/fire_drake.py, dove R è quanto segue l'ala). Il corpo è pieno, così si legge anche sulla neve; brucia di più sull'orlo e sui palchi,
// e dietro si sfalda. Niente texture né ossa: le zampe girano qui, coi pesi scritti nel colore dei vertici (tools/sculpt/fire_stag.py:
// R quanto segue la zampa, G 0 davanti e 1 dietro, B verso la punta dei palchi).
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform float stride = 0.0;            // passo del galoppo, in giri: 0 = tutto disteso, 0,5 = raccolto
uniform float gone = 0.0;              // 0 = intero, 1 = tutto faville
uniform float seed = 0.0;
uniform bool flies = false;

const vec2 FORE = vec2(-0.24, 0.98);   // dove girano le zampe: z, y (qui corre verso −Z)
const vec2 HIND = vec2(0.42, 0.98);
const vec2 SHOULDER = vec2(0.10, 1.06);   // dove gira l'ala: x, y
const vec3 COAL = vec3(0.16, 0.012, 0.003);
const vec3 FIRE = vec3(1.0, 0.15, 0.012);
const vec3 GOLD = vec3(1.0, 0.50, 0.10);

varying vec3 v_at;
varying float v_horn;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	v_at = VERTEX;
	v_horn = COLOR.b;
	if (flies) {
		float beat = sin(stride * TAU);
		float turn = (0.22 + 0.50 * beat - 0.30 * COLOR.r * cos(stride * TAU)) * step(0.001, COLOR.r);      // la punta arriva dopo la spalla
		float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
		vec2 arm = vec2(abs(VERTEX.x), VERTEX.y) - SHOULDER;
		vec2 up = SHOULDER + vec2(arm.x * cos(turn) - arm.y * sin(turn), arm.x * sin(turn) + arm.y * cos(turn));
		VERTEX.xy = mix(VERTEX.xy, vec2(up.x * side, up.y), step(0.001, COLOR.r));
		float tail = clamp(VERTEX.z + 0.2, 0.0, 2.0);
		VERTEX.y += 0.10 * tail * sin(VERTEX.z * 2.6 - stride * TAU) - 0.06 * beat;
		VERTEX.x += 0.09 * tail * sin(VERTEX.z * 3.1 - stride * TAU * 0.5);
	} else {
		float curl = 0.5 - 0.5 * cos(stride * TAU);
		vec2 hip = COLOR.g > 0.5 ? HIND : FORE;
		float a = COLOR.r * curl * (COLOR.g > 0.5 ? 1.75 : -1.75);          // raccolto: le zampe passano sotto la pancia
		vec2 q = VERTEX.zy - hip;
		VERTEX.zy = hip + vec2(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a));
		float back = clamp((VERTEX.z + 0.3) * 0.9, 0.0, 1.4);
		VERTEX.x += sin(VERTEX.z * 7.0 - TIME * 22.0) * 0.03 * back;           // la coda del fuoco frusta
	}
}

void fragment() {
	vec3 p = v_at * vec3(6.5, 6.5, 4.2) + vec3(seed, 0.0, -TIME * 7.0);
	float n = noise(p) * 0.62 + noise(p * 2.3) * 0.38;
	float eaten = gone * 1.25 + smoothstep(-0.1, 1.5, v_at.z) * 0.44;     // intero davanti, a brandelli dietro
	float left = n - eaten;
	if (left < 0.0) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float heat = clamp((flies ? 0.08 : 0.24) + 0.42 * rim + 0.55 * v_horn + 1.25 * (n - 0.42) + smoothstep(0.08, 0.0, left) * 0.45, 0.0, 1.1);
	vec3 c = mix(COAL, FIRE, smoothstep(0.05, 0.55, heat));
	c = mix(c, GOLD, smoothstep(0.55, 1.15, heat));
	ALBEDO = c * (0.75 + 0.75 * heat);
}
