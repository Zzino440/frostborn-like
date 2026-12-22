shader_type spatial;
// Avviso a terra di un colpo pericoloso (Telegraph): forma tenue con il bordo netto, e un riempimento che arriva al bordo
// nell'istante del colpo. Un solo disegno, senza texture: costa quanto l'anello del bersaglio.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform int shape = 0;                 // 0 cerchio, 1 linea, 2 cono
uniform vec4 color : source_color = vec4(0.95, 0.42, 0.28, 1.0);
uniform float progress = 0.0;          // 0 → 1 = arriva il colpo
uniform float fade = 1.0;
uniform float stays = 0.0;             // 1 = colpo già arrivato, la forma resta a terra e pulsa (braci, ghiaccio)
uniform float half_arc = 0.6;          // cono: mezzo angolo in radianti
uniform vec2 size = vec2(3.0, 3.0);    // metri: larghezza e lunghezza del disegno
uniform float depth_bias = 0.35;       // come l'anello del bersaglio: i piccoli rilievi non lo tagliano

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float edge;    // metri dal bordo della forma: positivo = dentro
	float reach;   // 0 all'origine del colpo, 1 al bordo lontano
	if (shape == 1) {
		vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
		edge = min(min(size.x * 0.5 - abs(p.x), p.y), size.y - p.y);
		reach = UV.y;
	} else {
		vec2 p = (UV - 0.5) * size;
		float r = length(p);
		edge = size.x * 0.5 - r;
		reach = r / (size.x * 0.5);
		if (shape == 2) {   // si apre verso +Z (UV.y cresce)
			float side = half_arc - abs(atan(p.x, p.y));
			edge = min(edge, side * r);
		}
	}
	float aa = max(fwidth(edge), 0.004);
	float inside = smoothstep(-aa, aa, edge);
	float rim = inside * (1.0 - smoothstep(0.05, 0.05 + aa * 2.0, edge));
	float glow = inside * exp(-max(edge, 0.0) * 5.0) * 0.35;
	float fill = inside * (1.0 - smoothstep(progress - 0.02, progress + 0.005, reach));
	ALBEDO = color.rgb * (0.85 + 0.35 * rim);
	float body = 0.13 * inside + 0.24 * fill + 0.7 * rim + glow;
	if (stays > 0.5) {   // macchie che si muovono piano, bordo più tenue: non sta per arrivare niente, è la terra che brucia
		vec2 m = (UV - 0.5) * size;
		float spots = sin(m.x * 5.1 + TIME * 1.7) * sin(m.y * 4.3 - TIME * 1.3) + 0.5 * sin((m.x + m.y) * 7.7 + TIME * 2.6);
		body = inside * (0.3 + 0.16 * spots) + 0.3 * rim + glow;
		ALBEDO *= 1.0 + 0.45 * max(spots, 0.0);
	}
	ALPHA = color.a * fade * clamp(body, 0.0, 0.92);
}
