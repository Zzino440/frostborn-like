shader_type spatial;
// Il pulviscolo che si vede solo dentro un fascio di luce (SunShafts): puntini che dondolano e si accendono a turno.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 light : source_color = vec3(1.0);
uniform float strength = 0.0;
varying float glint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + sin(TIME * vec3(0.3, 0.23, 0.27) + INSTANCE_CUSTOM.xyz * 40.0) * 0.3;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy * mix(0.025, 0.06, INSTANCE_CUSTOM.w), 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
	glint = 0.5 + 0.5 * sin(TIME * 1.3 + INSTANCE_CUSTOM.w * 60.0);
}

void fragment() {
	float d = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = light * strength * 4.5 * glint * d * sqrt(d);
}
