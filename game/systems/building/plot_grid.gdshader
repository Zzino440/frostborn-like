shader_type spatial;
// Griglia del recinto in modalità costruzione: linee chiare sottili tra le caselle, bordo più marcato.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float cells = 12.0;

float lines(vec2 uv, float width) {
	vec2 g = abs(fract(uv - 0.5) - 0.5) / (fwidth(uv) * width);
	return 1.0 - clamp(min(g.x, g.y), 0.0, 1.0);
}

void fragment() {
	float inner = lines(UV * cells, 1.2);
	float border = lines(UV, 2.5);
	ALBEDO = vec3(1.0, 0.95, 0.85);
	ALPHA = max(inner * 0.35, border * 0.7);
}
