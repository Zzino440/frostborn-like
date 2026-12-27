shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Chi torna dal Senza Nome: luci in fila che arrivano dal prato, passano sulle pietre in mezzo all'acqua e spariscono nella porta, che ogni
// volta si ravviva (king_pulse → arrival). Colore del vertice: R il posto nella fila, G caso, B 1 = il riflesso nell'acqua.
#include "res://game/world/world_map/king_pulse.gdshaderinc"
#include "res://game/world/world_map/king_cards.gdshaderinc"
uniform vec3 color : source_color = vec3(0.72, 0.95, 0.68);

varying float lit;

void vertex() {
	vec2 c = corner(UV);
	float s = fract(TIME / TRIP + COLOR.r);
	float z = mix(8.8, -0.15, s);                                             // dal prato alla porta
	float x = mix(0.16 * cos(3.3 * (4.85 - z)), 0.55 * sin(z * 1.4), smoothstep(5.0, 6.6, z));   // da una pietra all'altra
	float step_ = abs(sin(z * 3.3));
	lit = smoothstep(0.0, 0.14, s) * smoothstep(1.0, 0.965, s) * (0.86 + 0.14 * sin(TIME * 5.0 + COLOR.g * 40.0));
	if (COLOR.b > 0.5) {
		lit *= smoothstep(4.6, 4.0, z) * 0.45;
		VERTEX = vec3(x + c.x * 1.1 + 0.05 * sin(TIME * 2.6 + c.y * 9.0), 0.17, z + 0.75 - c.y * 2.6);
	} else {
		VERTEX = vec3(x, 0.98 + 0.08 * step_, z) + (vec3(c.x, 0.0, 0.0) + TALL * c.y) * 1.7 + TOWARD * 0.3;
	}
}

void fragment() {
	vec2 c = corner(UV) * 2.0;
	float d = dot(c, c);
	ALBEDO = (color * (exp(-d * 5.5) - 0.0041) * 0.38 + (color * 0.5 + 0.5) * exp(-d * 70.0) * 1.1) * lit * step(d, 1.0);
}
