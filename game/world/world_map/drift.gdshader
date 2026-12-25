shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Neve soffiata via dalle cime: un velo per cima, attaccato alla cresta, che si allunga col vento e si strappa.
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;

varying float luck;

void vertex() {
	luck = INSTANCE_CUSTOM.x;
	VERTEX.x += 0.42;
}

void fragment() {
	float n = texture(smoke, vec2(UV.x * 0.35 - TIME * 0.10, UV.y * 0.5 + luck * 7.0)).r * 0.6 + texture(smoke, vec2(UV.x * 0.8 - TIME * 0.21, UV.y * 1.1 + luck * 3.0)).r * 0.4;
	float body = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.2, UV.x) * smoothstep(0.5, 0.05 + 0.25 * UV.x, abs(UV.y - 0.5));
	float blow = 0.55 + 0.45 * sin(TIME * 0.35 + luck * 20.0);       // va e viene
	ALBEDO = vec3(0.60, 0.67, 0.75);
	ALPHA = smoothstep(0.38, 0.8, n) * body * blow * 0.75;
}
