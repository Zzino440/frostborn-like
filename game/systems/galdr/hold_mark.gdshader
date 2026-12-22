shader_type spatial;
// Anello che si consuma (HoldMark): quanto resta fermo un nemico.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.56, 0.84, 0.95, 1.0);
uniform float left = 1.0;
uniform float depth_bias = 0.5;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.74, 0.79, r) * (1.0 - smoothstep(0.93, 0.98, r));
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float here = 1.0 - smoothstep(left - 0.01, left, turn);
	ALBEDO = color.rgb;
	ALPHA = color.a * (ring * mix(0.18, 0.95, here) + 0.12 * (1.0 - smoothstep(0.0, 0.8, r)));
}
