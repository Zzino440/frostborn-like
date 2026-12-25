shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// La nebbia sopra una terra: fitta su quelle ancora chiuse, un velo dove ristagna sempre. Segue il suolo e ha lo spessore vero, come il
// margine del mare di nebbia: niente tagli contro le rocce. Con `cover` che scende si buca e se ne va.
#include "res://game/world/world_map/cloud_sea.gdshaderinc"
instance uniform vec2 spot = vec2(0.0);  // il centro, in metri del plastico
instance uniform float cover = 1.0;
const float RADIUS = 10.0;

varying float edge;                      // 0 al centro, 1 sul bordo

void vertex() {
	edge = length(VERTEX.xz) / RADIUS;
	at.xz = spot + VERTEX.xz;
	at.y = textureLod(land, sheet(at.xz), 2.0).r + (2.3 + puff(at.xz) * 0.9) * smoothstep(1.05, 0.25, edge);
	VERTEX.y = at.y;
}

void fragment() {
	vec2 s = puffs(at.xz);
	float thick = at.y - texture(land, sheet(at.xz)).r;
	ALBEDO = tone(s.g) * mix(0.78, 0.95, smoothstep(0.0, 2.4, thick));
	ALPHA = smoothstep(0.0, 1.1, (1.0 - edge) * 1.8 + (s.r - 0.5) * 1.8 - (1.0 - cover) * 2.9) * smoothstep(-0.1, 1.1, thick + (s.r - 0.5)) * 0.94;
}
