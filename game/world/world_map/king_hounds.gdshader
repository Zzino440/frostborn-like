shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, shadows_disabled, cull_disabled;
// I cani di Vemund: di nebbia, corrono ancora attorno al tumulo e si disfano dove finisce la luce. Un pezzo solo per tutti e quattro.
// Colore del vertice: R fase della zampa, G quanto oscilla, B quanto si disfa (1 = gli occhi dentro la porta), A quale cane.
#include "res://game/world/world_map/king_cards.gdshaderinc"
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;
uniform vec3 mist : source_color = vec3(0.62, 0.70, 0.73);
uniform vec3 eyes : source_color = vec3(1.0, 0.72, 0.22);

const vec3 RING = vec3(5.75, 5.95, -0.75);             // mezze misure e centro dell'anello, come RUN in mounds.py
const float LAP = 9.0;                                 // secondi per un giro
const float STRIDE = 10.5;

varying float seen;
varying float thin;
varying vec2 body;

void vertex() {
	int i = int(COLOR.a * 8.0 + 0.5);
	thin = COLOR.b;
	if (thin > 0.98) {                                 // occhi: G quale dei due, R quale paio
		vec2 c = corner(UV);
		float t = TIME * 0.21 + COLOR.r;
		float open = smoothstep(0.0, 0.03, fract(t)) * smoothstep(0.72, 0.69, fract(t)) * (1.0 - smoothstep(0.03, 0.0, abs(fract(t * 2.7) - 0.5)));
		VERTEX = heart(VERTEX, c) + vec3(c.x * 0.17, 0.0, 0.0) + TALL * c.y * 0.13 * open;
		seen = open;
		body = c;
	} else {
		float a = float(i) * PI * 0.5;
		vec3 q = VERTEX - vec3(cos(a) * RING.x, 0.0, RING.z - sin(a) * RING.y);
		body = vec2(q.x, q.y);
		float gait = TIME * STRIDE + float(i) * 2.1;
		float leg = gait + COLOR.r * TAU;
		q.x += sin(leg) * COLOR.g * 0.62;
		q.y += max(cos(leg), 0.0) * COLOR.g * 0.34;
		q.y += (0.12 * sin(gait + 1.0) + 0.09 * sin(gait + q.x * 1.7)) * (1.0 - 0.7 * COLOR.g) + 0.14;
		float ahead = TIME * TAU / LAP - vec4(0.0, 0.42, 0.70, 1.15)[i] + q.x / 5.85;
		float wide = vec4(0.0, 0.45, -0.25, 0.25)[i] - q.z;
		VERTEX = vec3(-cos(ahead) * (RING.x + wide), q.y, RING.z + sin(ahead) * (RING.y + wide));
		seen = smoothstep(-0.30, 0.25, sin(ahead));      // davanti al tumulo si vedono, dietro no
		vec3 out_ = vec3(-cos(ahead), 0.0, sin(ahead));
		vec3 along = vec3(sin(ahead), 0.0, cos(ahead));
		NORMAL = along * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - out_ * NORMAL.z;
	}
}

void fragment() {
	if (thin > 0.98) {
		ALBEDO = eyes * 1.5;
		ALPHA = seen * smoothstep(0.25, 0.12, dot(body, body));
	} else {
		float n = texture(smoke, body * vec2(0.17, 0.26) + vec2(TIME * 0.13, 0.0)).r;
		float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
		float low = smoothstep(-0.1, 0.8, body.y);                                     // le zampe si perdono nell'erba
		ALBEDO = mist * mix(0.6, 1.0, rim * rim);
		ALPHA = seen * smoothstep(thin * 0.9 + 0.1, thin * 0.9 + 0.55, n + 0.2) * mix(0.30, 0.72, rim) * mix(0.25, 1.0, low) * (1.0 - thin * 0.75);
	}
}
