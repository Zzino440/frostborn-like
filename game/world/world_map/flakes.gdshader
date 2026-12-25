shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Neve che cade sopra le terre dove oggi nevica (diorama.gd): fiocchi mossi qui, una draw call per tutte.
const float TALL = 7.0;                  // m da cui cadono

varying float fade;

void vertex() {
	float fall = fract(INSTANCE_CUSTOM.x + TIME * (0.10 + 0.07 * INSTANCE_CUSTOM.y));
	vec3 side = vec3(fall * 2.2 + 0.35 * sin(TIME * 1.7 + INSTANCE_CUSTOM.x * 40.0), TALL * (1.0 - fall), fall * 0.9);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + side, 1.0);
	fade = smoothstep(0.0, 0.15, fall) * smoothstep(1.0, 0.85, fall);
}

void fragment() {
	ALBEDO = vec3(0.74, 0.80, 0.88);
	ALPHA = smoothstep(1.0, 0.3, length(UV * 2.0 - 1.0)) * fade * 0.85;
}
