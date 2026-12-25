shader_type spatial;
// Il banco di nebbia oltre il margine: pieno e opaco. Si disegna prima del terreno, che sotto non si calcola: mezzo schermo di
// nebbia costa meno del suolo che copre.
render_mode unshaded, shadows_disabled;

#include "res://game/world/map_edge/fog_bank.gdshaderinc"

void vertex() {
	VERTEX.y += lift((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = tone(puffs(world_pos.xz).g);
}
