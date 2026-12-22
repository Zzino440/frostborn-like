shader_type spatial;
// Chiarore a terra di chi porta il sigillo (seal_bearer.gd): un alone ghiaccio che respira piano, più un filo al bordo.
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.56, 0.84, 0.96, 1.0);
uniform float strength = 0.42;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float halo = pow(max(1.0 - r, 0.0), 1.4);
	float rim = smoothstep(0.07, 0.0, abs(r - 0.78)) * 0.55;
	ALBEDO = color.rgb;
	ALPHA = (halo + rim) * strength * (0.82 + 0.18 * sin(TIME * 2.1));
}
