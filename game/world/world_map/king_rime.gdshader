shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// Il freddo di Skarde. Colore del vertice: R e G caso, B che cos'è: 0 luccichio sul ghiaccio, 0,5 neve soffiata via da una punta,
// 1 aria gelata che striscia fuori dalla porta.
#include "res://game/world/world_map/king_cards.gdshaderinc"
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;

varying vec3 who;
varying float shine;

void vertex() {
	vec2 c = corner(UV);
	who = COLOR.rgb;
	shine = 0.0;
	if (who.b < 0.25) {
		shine = pow(max(sin(TIME * (0.7 + 0.8 * who.r) + who.g * 40.0), 0.0), 18.0);
		VERTEX = heart(VERTEX, c) + (vec3(c.x, 0.0, 0.0) + TALL * c.y) * (0.25 + 0.55 * shine);
	} else if (who.b < 0.75) {
		VERTEX = heart(VERTEX, c) + vec3(c.x * 4.2 + 1.9, 0.0, 0.0) + TALL * (c.y * 1.7 - 0.25);
	} else {
		VERTEX = heart_lying(VERTEX, c) + vec3(c.x * 4.4 + 0.3 * sin(TIME * 0.3 + who.r * 9.0), 0.0, -c.y * 3.0);
	}
}

void fragment() {
	vec2 c = abs(corner(UV));
	if (who.b < 0.25) {
		ALBEDO = vec3(0.86, 0.95, 1.0);
		ALPHA = shine * clamp(0.011 / (dot(c, c) + 0.55 * min(c.x, c.y) + 0.012) - 0.045, 0.0, 1.0) * smoothstep(0.5, 0.2, max(c.x, c.y)) * 0.85;   // un punto con quattro raggi appena accennati
	} else if (who.b < 0.75) {
		float n = texture(smoke, vec2(UV.x * 0.32 - TIME * 0.09 + who.r, UV.y * 0.42 + who.g)).r * 0.6 + texture(smoke, vec2(UV.x * 0.75 - TIME * 0.2, UV.y + who.r * 3.0)).r * 0.4;
		ALBEDO = vec3(0.66, 0.73, 0.81);
		ALPHA = smoothstep(0.40, 0.78, n) * smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.25, UV.x) * smoothstep(0.5, 0.06 + 0.3 * UV.x, c.y) * (0.5 + 0.35 * sin(TIME * 0.4 + who.r * 20.0));
	} else {
		float n = texture(smoke, vec2(UV.x * 0.36 + who.r + TIME * 0.012, UV.y * 0.3 - TIME * 0.03)).r;
		ALBEDO = vec3(0.60, 0.69, 0.79);
		ALPHA = smoothstep(0.32, 0.75, n) * smoothstep(0.25, 0.04, dot(c, c)) * mix(0.62, 0.3, who.r);
	}
}
