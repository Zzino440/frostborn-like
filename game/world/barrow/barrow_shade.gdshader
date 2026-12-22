shader_type spatial;
// Ombra morbida sotto i piedi di chi cammina nei tumuli (BarrowLight): un piano sfumato, più scuro vicino ai piedi.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float far = 1.0 - min(length(p), 1.0);
	ALBEDO = vec3(0.004, 0.004, 0.006);
	ALPHA = far * far * (3.0 - 2.0 * far) * 0.72;
}
