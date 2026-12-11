shader_type spatial;
// Come wind_sway.gdshader, per le fronde: con ritaglio alfa.
render_mode cull_disabled;

#include "res://game/world/ambience/wind_sway.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = c.rgb;
	ROUGHNESS = roughness_value;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
}
