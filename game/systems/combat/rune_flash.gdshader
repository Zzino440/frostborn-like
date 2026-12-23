shader_type spatial;
// La runa d'oro che si accende a terra sotto un colpo forte (RuneFlash): il segno dentro due cerchi. L'orlo scuro la stacca dalla
// neve. Un disegno solo, una texture piccola.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D glyph : filter_linear, repeat_disable;
uniform vec4 color : source_color = vec4(1.0, 0.72, 0.28, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float heat = 1.0;              // 1 = appena accesa, 0 = brace
uniform float fade = 1.0;
uniform float depth_bias = 0.6;        // come gli altri segni a terra: i piccoli rilievi non la tagliano

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

float band(float r, float at, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(r - at));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 at = p * 0.86 + 0.5;
	float inside = step(abs(at.x - 0.5), 0.5) * step(abs(at.y - 0.5), 0.5);
	float sign_here = texture(glyph, at).a * inside;
	float lines = max(sign_here, max(band(r, 0.86, 0.035), band(r, 0.74, 0.016) * 0.7));
	float halo = (1.0 - smoothstep(0.0, 0.95, r)) * 0.2 + band(r, 0.86, 0.12) * 0.35;
	ALBEDO = mix(color.rgb * mix(0.45, 1.0, max(lines, heat * 0.6)), hot.rgb, lines * heat);
	ALPHA = clamp(max(lines, halo * (0.35 + 0.65 * heat)), 0.0, 1.0) * fade * color.a;
}
