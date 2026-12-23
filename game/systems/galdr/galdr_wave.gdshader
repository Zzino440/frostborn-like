shader_type spatial;
// L'onda dei galdr disegnata a terra (GaldrEffect.wave): un fronte luminoso che corre dal centro, con la scia dietro. Con
// `rough` il bordo è a lingue (fuoco, radici, fulmine), con `rings` sono più anelli in fila (urlo). Un solo disegno, senza
// texture: il rumore è calcolato, basta un'ottava doppia.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float size = 8.0;              // metri: lato del disegno
uniform vec4 color : source_color = vec4(0.94, 0.27, 0.04, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.7, 0.24, 1.0);   // sul fronte
uniform float front = 0.0;             // metri dal centro a cui è arrivata
uniform float width = 0.35;            // metri del fronte
uniform float trail = 1.2;             // metri della scia dietro il fronte
uniform float rough = 0.0;             // metri di lingue sul bordo
uniform float rings = 1.0;
uniform float gap = 1.0;               // metri fra un anello e il precedente
uniform float fade = 1.0;
uniform float depth_bias = 0.35;       // come l'anello del bersaglio: i piccoli rilievi non la tagliano

// Coi numeri interi: coi decimali due caselle vicine non davano lo stesso valore, e più passavano i minuti più il fuoco si
// spezzava in quadretti.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = length(p);
	float n = 0.0;
	if (rough > 0.0) {
		n = noise(p * 2.2 + vec2(0.0, TIME * 1.6)) * 0.65 + noise(p * 5.1 - vec2(TIME * 2.3, 0.0)) * 0.35;
	}
	float edge = front - (n - 0.35) * rough;
	float line = 0.0;
	float glow = 0.0;
	for (float i = 0.0; i < rings; i += 1.0) {
		float d = edge - i * gap - r;      // metri dietro il fronte
		float here = edge - i * gap > 0.0 ? 1.0 - i / rings * 0.6 : 0.0;
		line = max(line, here * smoothstep(width, 0.0, abs(d)));
		glow = max(glow, here * step(0.0, d) * exp(-d * 3.0 / trail));
	}
	float shade = rough > 0.0 ? 0.45 + 0.75 * n : 1.0;
	ALBEDO = mix(color.rgb, hot.rgb, line * line);
	ALPHA = clamp((line * 0.95 + glow * 0.6 * shade) * fade * color.a, 0.0, 0.95) * smoothstep(size * 0.5, size * 0.5 - 0.25, r);
}
