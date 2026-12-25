shader_type spatial;
// wind_sway.gdshader in versione pastello, per il plastico (lo mette world_map.gd al posto dei materiali dei modelli).
// Con bend e flutter a 0 non si muove: così vale anche per le rocce.
render_mode cull_disabled;

#include "res://game/world/ambience/wind_sway.gdshaderinc"
#include "res://game/world/world_map/pastel.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = snow_by(pastel(c.rgb), snow_up, c.g, snow_here) * cloud_shade((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
	ROUGHNESS = roughness_value;
}
