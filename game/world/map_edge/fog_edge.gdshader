shader_type spatial;
// Il margine del banco di nebbia: si sfilaccia verso la mappa, e nei buchi si vede il suolo.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

#include "res://game/world/map_edge/fog_bank.gdshaderinc"

void vertex() {
	VERTEX.y += lift((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 puff = puffs(world_pos.xz);
	float t = depth_at(world_pos.xz);
	ALBEDO = tone(puff.g);
	ALPHA = smoothstep(0.0, 1.0, t * 1.65 + (puff.r - 0.62) * 1.25);
}
