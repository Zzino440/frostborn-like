shader_type spatial;
// Anello a trattini sotto il bersaglio agganciato (canvas UI, scheda Esplorazione: ambra #e3a24a, tratteggiato).
// Su un quadrato piatto: niente texture, gira piano.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.89, 0.635, 0.29, 1.0);
uniform float dashes = 14.0;
uniform float spin = 0.08;             // giri al secondo
uniform float fade = 1.0;              // 1 = pieno, meno = bersaglio a terra
// Altezza del terreno sotto ogni vertice della griglia 9×9 (TargetRing.GRID), rispetto all'origine dell'anello:
// l'anello si piega su dossi e pendenze invece di esserne tagliato.
uniform float heights[81];
uniform float size = 1.3;              // TargetRing.SIZE

void vertex() {
	ivec2 g = ivec2(round((VERTEX.xz / size + 0.5) * 8.0));
	VERTEX.y = heights[g.y * 9 + g.x];
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r);
	float ring = smoothstep(0.80 - aa, 0.80 + aa, r) * (1.0 - smoothstep(0.94 - aa, 0.94 + aa, r));
	float t = fract(atan(p.y, p.x) / TAU * dashes + TIME * spin * dashes);
	float dash = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 0.63, t));
	float glow = 0.18 * (1.0 - smoothstep(0.3, 0.86, r));   // velo dentro l'anello: si vede anche sull'erba
	ALBEDO = color.rgb;
	ALPHA = color.a * fade * max(ring * dash, glow);
}
