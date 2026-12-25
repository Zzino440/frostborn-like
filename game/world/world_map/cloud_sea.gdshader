shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Il margine del mare di nebbia: si sfilaccia dove tocca i monti, con lo spessore vero sopra il terreno.
#include "res://game/world/world_map/cloud_sea.gdshaderinc"

void vertex() {
	VERTEX.y += puff(VERTEX.xz) * 1.2 * smoothstep(-0.6, 2.0, VERTEX.y);
	at = VERTEX;
}

void fragment() {
	vec2 s = puffs(at.xz);
	float thick = at.y - texture(land, sheet(at.xz)).r;
	ALBEDO = tone(s.g) * mix(0.82, 1.0, smoothstep(0.0, 2.4, thick));
	ALPHA = smoothstep(0.0, 1.0, thick * 0.55 + (s.r - 0.5) * 1.3);
}
