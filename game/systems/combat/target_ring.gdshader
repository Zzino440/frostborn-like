shader_type spatial;
// Anello a terra (bersaglio ambra, bottino verde, raccolta crema): filo luminoso, linea sottile piena con bagliore
// morbido ai due lati e un'ombra scura appena fuori che lo stacca sul terreno chiaro (scelta dell'utente, 2026-12-18).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.89, 0.635, 0.29, 1.0);
uniform float fade = 1.0;              // 1 = pieno, meno = bersaglio a terra
// Altezza del terreno sotto ogni vertice della griglia 9×9 (TargetRing.GRID), rispetto all'origine dell'anello:
// l'anello si piega su dossi e pendenze invece di esserne tagliato.
uniform float heights[81];
uniform float size = 1.3;              // TargetRing.SIZE
// Il terreno disegnato non ha le altezze di get_height (geomorph tra i LOD, diagonali alternate): su creste e
// pendii lo bucherebbe. L'anello si sposta di tanto verso la camera lungo la visuale: stessa posizione a schermo,
// i piccoli rilievi non lo coprono più, un oggetto alto (roccia, lupo, chioma) sì, come prima.
uniform float depth_bias = 0.3;

void vertex() {
	ivec2 g = ivec2(round((VERTEX.xz / size + 0.5) * 8.0));
	VERTEX.y = heights[g.y * 9 + g.x];
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r);
	float core = 1.0 - smoothstep(0.0175 - aa, 0.0175 + aa, abs(r - 0.86));
	float glow = exp(-abs(r - 0.86) * 14.0) * 0.55;
	float shade = exp(-max(r - 0.88, 0.0) * 22.0) * step(0.88, r) * 0.35;
	ALBEDO = color.rgb * clamp((core + glow) / max(core + glow + shade, 1e-4), 0.0, 1.0);
	ALPHA = color.a * fade * max(max(core, glow), shade) * (1.0 - smoothstep(0.95, 1.0, r));   // niente taglio al bordo del quadrato
}
