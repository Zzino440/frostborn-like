shader_type spatial;
// Schizzi della pioggia a terra (Rain): un cerchietto che si apre e, sopra, qualche goccia che rimbalza. Ognuno dura un terzo di secondo e
// ricomincia altrove. Come le gocce, tutto si calcola dai numeri a caso del quadratino.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
global uniform vec3 air_tint;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 focus = vec3(0.0);
uniform sampler2D ground : hint_default_black, filter_linear, repeat_disable;   // altezza del terreno (Wind.read_ground)
const vec2 BOX = vec2(12.0, 8.5);
const float SPAN = 96.0;
varying float life;
varying float crown;                   // 0 = cerchio a terra, 1 = gocce che rimbalzano, in piedi verso la camera

vec2 dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void vertex() {
	float beat = TIME * mix(2.6, 3.6, UV2.y) + VERTEX.y * 7.0;
	float lap = floor(beat);
	life = beat - lap;
	crown = step(0.5, fract(UV2.x * 95.0));
	vec2 land = fract(VERTEX.xz + dice(vec2(lap, UV2.x * 977.0))) * 2.0 * BOX;
	land = mod(land - focus.xz + BOX, 2.0 * BOX) - BOX + focus.xz;
	vec3 at = vec3(land.x, textureLod(ground, land / SPAN + 0.5, 0.0).r + 0.035, land.y);
	vec2 corner = UV * 2.0 - 1.0;
	float size = mix(0.06, 0.11, UV2.y);
	if (crown > 0.5) {
		at += (INV_VIEW_MATRIX[0].xyz * corner.x + vec3(0.0, 1.0, 0.0) * (1.0 - UV.y) * 1.5) * size;
	} else {
		at.xz += corner * size;
	}
	COLOR.a = step(UV2.x, amount);
	VERTEX = COLOR.a > 0.0 ? at : vec3(0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (crown > 0.5) {                 // tre gocce ad arco
		float t = life;
		a = 0.0;
		for (int i = -1; i < 2; i++) {
			vec2 drop = vec2(float(i) * 0.75 * t, 1.0 - 2.0 * (t * (1.0 - t) * 3.0) * (i == 0 ? 1.0 : 0.7));
			a = max(a, smoothstep(0.26, 0.08, distance(p, drop)));
		}
	} else {
		float d = length(p);
		a = smoothstep(0.2, 0.0, abs(d - life * 0.78)) * 0.55;
	}
	ALBEDO = vec3(0.66, 0.74, 0.82) * air_tint;
	ALPHA = COLOR.a * a * (1.0 - life) * 0.6;
}
