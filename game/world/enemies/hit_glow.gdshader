shader_type spatial;
// Il lampo addosso a chi prende un colpo (Enemy): accende i bordi e schiarisce appena il resto, così il corpo si legge ancora.
render_mode unshaded, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.93, 0.8);
uniform float strength = 0.0;

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = color;
	ALPHA = strength * mix(0.22, 1.0, smoothstep(0.15, 0.85, edge));
}
