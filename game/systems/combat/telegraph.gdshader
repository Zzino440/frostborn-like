shader_type spatial;
// Avviso a terra di un colpo pericoloso (Telegraph): la terra si crepa in tutta la forma, e dal punto del colpo le crepe si aprono e
// si accendono fino al bordo, dove arrivano nell'istante del colpo. Un solo disegno e una lettura di texture (tools/crack_tex.py).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;   // rosso = distanza dalla crepa, verde = dalle fessure, blu = grana
uniform int shape = 0;                 // 0 cerchio, 1 linea, 2 cono
uniform vec4 color : source_color = vec4(0.95, 0.42, 0.28, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.8, 0.52, 1.0);      // dove si sta aprendo
uniform float progress = 0.0;          // 0 → 1 = arriva il colpo
uniform float fade = 1.0;
uniform float stays = 0.0;             // 1 = colpo già arrivato, le crepe restano accese e respirano (braci, ghiaccio)
uniform float half_arc = 0.6;          // cono: mezzo angolo in radianti
uniform vec2 size = vec2(3.0, 3.0);    // metri: larghezza e lunghezza della forma
uniform vec2 patch = vec2(0.0);        // quale pezzo della trama: due avvisi vicini non sono uguali
uniform float depth_bias = 0.35;       // come l'anello del bersaglio: i piccoli rilievi non lo tagliano

const float TILE = 6.0;                // metri, come in crack_tex.py
const float REACH = 0.3;
const float RAGGED = 0.12;             // il bordo rotto sta fra quello vero e questi metri più in fuori: chi si vede fuori è fuori
const float THREAD = 0.5;              // una linea più stretta di così (la mira di un arco) è una crepa sola, dritta
const vec3 DEEP = vec3(0.010, 0.008, 0.007);

varying vec2 at;                       // metri dal punto del colpo, y lungo il verso

void vertex() {
	at = VERTEX.xz;
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec3 map = texture(cracks, at / TILE + patch).rgb;
	float grain = map.b;
	float edge;    // metri dal bordo della forma: positivo = dentro
	float reach;   // 0 nel punto del colpo, 1 al bordo lontano
	if (shape == 1) {
		edge = min(min(size.x * 0.5 - abs(at.x), at.y), size.y - at.y);
		reach = at.y / size.y;
	} else {
		float r = length(at);
		edge = size.x * 0.5 - r;
		reach = r / (size.x * 0.5);
		if (shape == 2) {   // si apre verso +Z
			edge = min(edge, (half_arc - abs(atan(at.x, at.y))) * r);
		}
	}
	edge += grain * RAGGED;
	float inside = smoothstep(0.0, 0.025, edge);
	float open = 1.0 - smoothstep(progress - 0.03, progress + 0.03, reach + (grain - 0.5) * 0.12);
	float front = exp(-abs(reach - progress) * 7.0);
	float late = smoothstep(0.65, 1.0, progress);
	float breath = 0.0;
	if (stays > 0.5) {
		open = 1.0;
		front = 0.0;
		late = 0.0;
		breath = 0.5 + 0.5 * sin(TIME * 2.6 + grain * 9.0);
	}

	float seam = map.r * REACH;        // metri dalla crepa
	float mouth = mix(0.034, mix(0.022, 0.062, grain) * (1.25 - 0.55 * reach), open);   // chiusa è un'ombra, aperta è una bocca, più larga dove cade il colpo
	float crack = 1.0 - smoothstep(mouth * 0.4, mouth, seam);
	float hair = (1.0 - smoothstep(0.004, 0.018, map.g * REACH)) * 0.6;
	float glow = exp(-seam * 20.0) * open;                       // la luce che esce sui fianchi delle zolle
	float rim = exp(-abs(edge - 0.045) * 24.0);
	float veil = 1.0;
	if (shape == 1 && size.x < THREAD) {
		float off = abs(at.x + (grain - 0.5) * 0.07);
		crack = 1.0 - smoothstep(0.012, 0.022 + 0.03 * open, off);
		glow = exp(-off * 20.0) * open;
		hair = 0.0;
		rim = 0.6 * exp(-off * 26.0);    // si vede tutta dal primo istante
		veil = exp(-off * 9.0);
	}

	float heat = 0.42 + 0.75 * front + 0.6 * late + (0.3 + 0.4 * breath) * stays;
	float light = max(crack * open, glow * 0.62 * heat);
	light = max(light, rim * (0.5 + 0.45 * late));
	light = clamp(light, 0.0, 0.97) * inside;
	float dark = (0.24 + 0.26 * exp(-max(edge, 0.0) * 6.0) + 0.42 * max(crack, hair) + 0.18 * open) * inside;
	dark = clamp(dark, 0.0, 0.8) * veil;

	vec3 lit = mix(color.rgb, hot.rgb, clamp(crack * (0.25 + 0.75 * max(front, late)) + 0.35 * breath, 0.0, 1.0)) * (0.75 + 0.65 * heat);
	float cover = light + dark * (1.0 - light);
	ALBEDO = (lit * light + DEEP * dark * (1.0 - light)) / max(cover, 0.001);
	ALPHA = cover * color.a * fade;
}
