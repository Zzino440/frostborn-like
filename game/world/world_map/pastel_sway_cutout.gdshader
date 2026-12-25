shader_type spatial;
// wind_sway_cutout.gdshader in versione pastello, per le fronde sul plastico.
render_mode cull_disabled;

#include "res://game/world/ambience/wind_sway.gdshaderinc"
#include "res://game/world/world_map/pastel.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = snow_by(pastel(c.rgb), snow_up, c.g, snow_here) * cloud_shade((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
	if (!FRONT_FACING) NORMAL = -NORMAL;   // come wind_sway_cutout: normali delle fronde verso l'esterno
	ROUGHNESS = roughness_value;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
}
