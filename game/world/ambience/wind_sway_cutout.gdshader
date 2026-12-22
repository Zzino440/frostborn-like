shader_type spatial;
// Come wind_sway.gdshader, per le fronde: con ritaglio alfa.
render_mode cull_disabled;

#include "res://game/world/ambience/wind_sway.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo * COLOR;   // COLOR = tinta dell'istanza (felci: ZoneProps.fern_tint), bianco per le altre piante
	ALBEDO = snow_on(c.rgb, snow_up, c.g);
	// con cull_disabled Godot ribalta la normale sulle facce viste da dietro: le fronde hanno normali
	// fatte apposta verso l'esterno della chioma, ribaltate uscivano scure o chiare a caso
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = roughness_value;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
}
