shader_type spatial;
render_mode unshaded, shadows_disabled;
// Il mare di nebbia dove è pieno: opaco e disegnato per primo (render_priority -1), quello che sta sotto non costa niente.
#include "res://game/world/world_map/cloud_sea.gdshaderinc"

void vertex() {
	VERTEX.y += puff(VERTEX.xz) * 1.2 * smoothstep(-0.6, 2.0, VERTEX.y);
	at = VERTEX;
}

void fragment() {
	ALBEDO = tone(puffs(at.xz).g);
}
