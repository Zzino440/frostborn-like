shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Le faville di Ketill: escono dal camino, dal ferro sull'incudine e dalle crepe a ogni martellata che batte lì sotto.
// Colore del vertice: R da che parte, G quanto in alto, B primo o secondo colpo, A quanto dura.
#include "res://game/world/world_map/king_pulse.gdshaderinc"
#include "res://game/world/world_map/king_cards.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0, 0.5, 0.14);

varying float left;

void vertex() {
	vec2 c = corner(UV);
	vec3 from = heart(VERTEX, c);
	float now = TIME - COLOR.b * SECOND;
	float t = mod(now, BEAT);
	float turn = TAU * COLOR.r + floor(now / BEAT) * 2.4;                       // ogni colpo le manda altrove
	vec3 v = vec3(cos(turn) * 1.2, 2.2 + 2.6 * COLOR.g, sin(turn) * 1.2) * (0.7 + 0.5 * COLOR.a);
	vec3 along = normalize(v + vec3(1.2, -3.4, 0.4) * t);
	float thick = 0.0022 * distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(from, 1.0)).xyz) / length(MODEL_MATRIX[0]);   // mai sotto un pixel
	left = 1.0 - t / (0.6 + 1.3 * COLOR.a);
	VERTEX = from;
	if (left > 0.0) {
		VERTEX += v * t + vec3(0.6, -1.7, 0.2) * t * t + along * c.y * (0.18 + thick * 3.0) + normalize(cross(along, TOWARD)) * c.x * max(thick, 0.07);
	}
}

void fragment() {
	ALBEDO = color * (0.6 + 2.0 * left) * smoothstep(0.5, 0.1, abs(UV.x - 0.5)) * smoothstep(0.5, 0.2, abs(UV.y - 0.5)) * min(left * 3.0, 1.0);
}
