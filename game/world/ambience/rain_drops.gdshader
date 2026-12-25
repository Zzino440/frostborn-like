shader_type spatial;
// Gocce di pioggia (Rain): trattini lungo la caduta, girati verso la camera. Ogni quadratino ricade sempre, ogni volta in un punto nuovo:
// VERTEX sono i suoi numeri a caso, la posizione si calcola qui. Le nasconde il terreno, non serve sapere dov'è.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
global uniform vec3 air_tint;
uniform float amount : hint_range(0.0, 1.0) = 0.0;   // quante se ne vedono
uniform float fallen = 0.0;                          // metri caduti da quando piove
uniform vec2 lean = vec2(0.0);                       // metri di lato per metro di caduta
uniform vec3 focus = vec3(0.0);                      // dove guarda la camera, a terra
const vec3 BOX = vec3(13.5, 11.5, 10.5);             // mezza larghezza, altezza, mezza profondità
const float BELOW = 2.5;                             // metri sotto il centro a cui arrivano: nelle conche si vedono lo stesso

vec2 dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void vertex() {
	float way = VERTEX.y * BOX.y + fallen * (0.88 + 0.24 * UV2.y);
	float lap = floor(way / BOX.y);
	float high = BOX.y * (lap + 1.0) - way;
	vec2 land = fract(VERTEX.xz + dice(vec2(lap, UV2.x * 977.0))) * 2.0 * BOX.xz;
	land = mod(land - focus.xz + BOX.xz, 2.0 * BOX.xz) - BOX.xz + focus.xz;   // ferma nel mondo mentre la camera si muove
	vec3 along = normalize(vec3(lean.x, -1.0, lean.y));
	vec3 at = vec3(land.x, focus.y - BELOW + high, land.y) - vec3(lean.x, 0.0, lean.y) * high;
	vec3 eye = CAMERA_POSITION_WORLD - at;
	float far = length(eye);
	float wide = max(0.006, far * 0.0008);            // mai più sottile di un pixel
	at += normalize(cross(along, eye)) * wide * (UV.x * 2.0 - 1.0) + along * mix(0.45, 0.85, VERTEX.x) * (UV.y - 0.5);
	COLOR.a = step(UV2.x, amount) * mix(0.5, 1.0, UV2.y) * smoothstep(3.0, 6.5, far);
	VERTEX = COLOR.a > 0.0 ? at : vec3(0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	ALBEDO = vec3(0.62, 0.7, 0.79) * air_tint;
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALPHA = COLOR.a * across * smoothstep(0.0, 0.55, UV.y) * smoothstep(1.0, 0.93, UV.y) * 0.42;   // testa netta, coda che sfuma
}
