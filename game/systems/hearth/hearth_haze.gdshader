shader_type spatial;
// Il chiarore del focolare nell'aria, di notte e col brutto tempo (BaseHearth): un alone caldo rivolto alla camera, sopra tutto quello
// che gli sta attorno. Un riquadro solo.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
instance uniform float force = 0.0;

void vertex() {
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + VERTEX * length(MODEL_MATRIX[0].xyz) * vec3(1.0, 0.8, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	float d = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = vec3(1.0, 0.42, 0.13) * 0.3 * force * d * d;
}
