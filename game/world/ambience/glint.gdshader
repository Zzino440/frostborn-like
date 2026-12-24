shader_type spatial;
// Cristalli di ghiaccio nell'aria dei picchi (airs/air_frost.tscn): punti che si accendono un attimo quando girandosi prendono la
// luce, e per il resto non si vedono.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
global uniform vec3 air_tint;

void vertex() {
	float wide = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * wide, INV_VIEW_MATRIX[1] * wide, INV_VIEW_MATRIX[2] * wide, MODEL_MATRIX[3]);
	COLOR.a = pow(0.5 + 0.5 * sin(INSTANCE_CUSTOM.y * 2.0 + TIME * (1.0 + INSTANCE_CUSTOM.x)), 14.0);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.75, 0.88, 1.0) * air_tint;
	ALPHA = COLOR.a * clamp(1.0 - 3.0 * sqrt(p.x * p.y) - max(p.x, p.y), 0.0, 1.0);   // stella a quattro punte
}
