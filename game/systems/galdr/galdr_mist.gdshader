shader_type spatial;
// Corpo di nebbia (il Fratello lupo): bordo chiaro e pieno, dentro si intravede quello che c'è dietro, con veli che salgono.
// `veil` 0 = svanito.
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec4 color : source_color = vec4(0.62, 0.86, 0.96, 1.0);
uniform float veil = 1.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float drift = 0.5 + 0.5 * sin(at.y * 9.0 - TIME * 2.6 + sin(at.x * 7.0 + TIME) * 1.4);
	ALBEDO = color.rgb * (0.42 + 0.75 * rim);
	ALPHA = clamp(0.34 + 0.62 * rim + 0.12 * drift, 0.0, 1.0) * smoothstep(0.0, 1.0, veil * 1.6 - drift * 0.6);
}
