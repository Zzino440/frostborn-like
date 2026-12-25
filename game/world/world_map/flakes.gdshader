shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Neve e pioggia sopra le terre dove oggi cadono (diorama.gd): mosse qui, una draw call per tutte. INSTANCE_CUSTOM.z = 1 è una goccia.
const float TALL = 7.0;                  // m da cui cadono

varying float fade;

void vertex() {
	float drop = INSTANCE_CUSTOM.z;
	float fall = fract(INSTANCE_CUSTOM.x + TIME * mix(0.10 + 0.07 * INSTANCE_CUSTOM.y, 0.9 + 0.3 * INSTANCE_CUSTOM.y, drop));
	vec3 side = vec3(fall * 2.2 + 0.35 * sin(TIME * 1.7 + INSTANCE_CUSTOM.x * 40.0) * (1.0 - drop), TALL * (1.0 - fall), fall * 0.9);
	vec3 shape = VERTEX * mix(vec3(1.0), vec3(0.26, 4.4, 1.0), drop) - vec3(VERTEX.y * 1.1 * drop, 0.0, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(shape, 1.0)).xyz + side, 1.0);
	fade = smoothstep(0.0, 0.15, fall) * smoothstep(1.0, 0.85, fall);
}

void fragment() {
	ALBEDO = vec3(0.74, 0.80, 0.88);
	ALPHA = smoothstep(1.0, 0.3, length(UV * 2.0 - 1.0)) * fade * 0.85;
}
