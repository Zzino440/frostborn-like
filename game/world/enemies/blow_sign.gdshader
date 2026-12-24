shader_type spatial;
// Il lampo di chi sta per colpire (BlowSign): una stella a quattro punte e un anello che le si stringe addosso. L'orlo scuro li stacca
// dalla neve. Sempre girato verso la camera e sopra i corpi. Un disegno solo, senza texture.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.42, 0.24, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float left = 1.0;              // 1 → 0: quanto manca al colpo

void vertex() {
	float side = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * side, INV_VIEW_MATRIX[1] * side, INV_VIEW_MATRIX[2] * side, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float born = 1.0 - smoothstep(0.86, 1.0, left);      // si apre in un decimo di secondo
	float now = 1.0 - smoothstep(0.0, 0.6, left);        // si scalda mentre il colpo arriva
	float at = mix(0.34, 0.9, left);
	float ring = 1.0 - smoothstep(0.035, 0.06, abs(r - at));
	float ring_edge = 1.0 - smoothstep(0.06, 0.12, abs(r - at));
	float tips = pow(abs(p.x), 0.5) + pow(abs(p.y), 0.5);
	float size = sqrt(mix(0.5, 0.78, now)) * mix(0.3, 1.0, born);
	float star = 1.0 - smoothstep(size - 0.09, size, tips);
	float star_edge = 1.0 - smoothstep(size - 0.02, size + 0.14, tips);
	float core = 1.0 - smoothstep(0.0, mix(0.16, 0.3, now), r);
	ALBEDO = mix(vec3(0.16, 0.03, 0.01), mix(color.rgb, hot.rgb, max(core, star * now * 0.6)), max(ring, star));
	ALPHA = clamp(max(max(ring, star), 0.55 * max(ring_edge, star_edge)), 0.0, 1.0) * mix(0.0, 1.0, born) * color.a;
}
