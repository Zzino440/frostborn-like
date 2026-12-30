shader_type spatial;
// La chiazza chiara dove un fascio di luce tocca terra (SunShafts).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 light : source_color = vec3(1.0);
uniform float strength = 0.0;

void fragment() {
	float d = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = light * strength * 0.35 * d * sqrt(d);
}
