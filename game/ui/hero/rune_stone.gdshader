shader_type canvas_item;
render_mode unshaded;
// La pietra di una runa (RuneStone): sagoma arrotondata in alto e scheggiata, il segno tracciato col gesso e sopra il solco, che
// lo scalpello scava tratto per tratto. Incisa, il solco resta acceso. I tratti arrivano dai dati: niente immagini in più.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;      // colore, altezza nell'alfa
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D rough : repeat_enable, filter_linear;             // macchie morbide: bordi irregolari
uniform vec2 box = vec2(132.0, 152.0);                              // la pietra più il margine per l'alone
uniform float halo = 14.0;
uniform vec4 strokes[5];                                            // inizio e fine, fra 0 e 1
uniform int count = 1;
uniform float cut = 0.0;                                            // quanto è già scavato
uniform float heat = 0.0;                                           // lo scalpello sta lavorando
uniform float lit = 0.0;                                            // incisa
uniform float flash = 0.0;
uniform float shift = 0.0;                                          // ogni scheda ha la sua pietra
uniform vec3 ice : source_color = vec3(0.561, 0.839, 0.949);

const float GRAIN = 210.0;            // pixel per ripetizione della pietra
const float WIDTH = 0.046;            // mezza larghezza del solco, parte del lato del segno

varying float shown;                  // la dissolvenza della scheda: in fragment COLOR è già moltiplicato per la trama

void vertex() {
	shown = COLOR.a;
}

vec3 nearest(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	vec2 away = p - a - ab * clamp(dot(p - a, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0);
	float d = length(away);
	return vec3(away / max(d, 0.001), d);
}

void fragment() {
	vec2 px = UV * box;
	vec2 face = box - 2.0 * halo;
	vec2 q = px - box * 0.5;
	vec2 blots = texture(rough, px / 190.0 + shift).rg;
	vec2 half_face = face * 0.5 * vec2(mix(0.88, 1.0, smoothstep(-0.5, 0.5, q.y / face.y)), 1.0);
	float corner = q.y < 0.0 ? face.x * 0.36 : 8.0;
	vec2 d = abs(q) - half_face + corner;
	float edge = corner - length(max(d, 0.0)) - min(max(d.x, d.y), 0.0) - 1.0 - blots.x * 6.0;
	vec2 out_dir = sign(q) * (min(d.x, d.y) > 0.0 ? normalize(d) : d.x > d.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));

	vec4 rock = texture(stone, px / GRAIN + shift);
	vec3 n = vec3((texture(relief, px / GRAIN + shift).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.6, 1.0);
	n.xy += out_dir * (1.0 - smoothstep(0.0, 9.0, edge)) * 1.3;

	float side = min(face.x * 1.2, face.y * 0.96);
	vec2 corner_px = box * 0.5 - side * 0.5;
	float wide = side * WIDTH * (0.86 + 0.34 * blots.y);
	float drawn = 1000.0;
	vec3 groove = vec3(0.0, 0.0, 1000.0);
	vec2 tip = vec2(-1000.0);
	for (int i = 0; i < count; i++) {
		vec2 a = corner_px + strokes[i].xy * side;
		vec2 b = corner_px + strokes[i].zw * side;
		drawn = min(drawn, nearest(px, a, b).z);
		float part = clamp(cut * float(count) - float(i), 0.0, 1.0);
		if (part > 0.0) {
			tip = mix(a, b, part);
			vec3 near = nearest(px, a, tip);
			if (near.z < groove.z) {
				groove = near;
			}
		}
	}
	float dug = smoothstep(wide, wide - 1.6, groove.z);
	float depth = clamp(1.0 - groove.z / wide, 0.0, 1.0);
	n.xy -= groove.xy * dug * 1.25;
	n = normalize(n);

	vec3 color = rock.rgb * vec3(0.80, 0.87, 0.93) * (0.72 + 0.56 * rock.a);
	float sky = max(dot(n, normalize(vec3(-0.45, -0.75, 0.75))), 0.0);
	vec3 light = vec3(0.34, 0.40, 0.47) + vec3(0.72, 0.76, 0.80) * sky;
	vec3 ray = vec3(tip + vec2(-10.0, -18.0) - px, 34.0);
	light += vec3(1.0, 0.74, 0.46) * max(dot(n, normalize(ray)), 0.0) * heat * 1.3 / (1.0 + dot(ray, ray) / 2600.0);
	color *= light * (1.0 - dug * (0.38 + 0.3 * depth));
	color *= 1.0 - 0.35 * smoothstep(wide + 2.5, wide, groove.z) * (1.0 - dug);      // l'orlo in ombra

	// il gesso: una riga rotta dalla grana, dove lo scalpello non è ancora passato
	float line = smoothstep(wide * 0.62, wide * 0.62 - 1.6, drawn) * smoothstep(0.12, 0.5, rock.a + blots.x * 0.5);
	color = mix(color, vec3(0.90, 0.92, 0.91), line * (1.0 - dug) * 0.88);

	// il solco acceso, e l'alone nella pietra attorno
	color = mix(color, ice * (0.62 + 0.62 * depth), dug * max(lit, flash));
	color += ice * exp(-max(groove.z - wide, 0.0) / (5.0 + 9.0 * flash)) * (1.0 - dug) * (0.22 * lit + 0.75 * flash);
	color = mix(color, vec3(1.0), dug * flash * 0.75);
	// la scheggia calda sotto lo scalpello
	color += vec3(1.0, 0.70, 0.36) * exp(-length(px - tip) / 4.5) * heat;

	float solid = smoothstep(0.0, 1.4, edge);
	vec2 border = min(px, box - px);
	float around = exp(min(edge, 0.0) / (4.0 + 5.0 * flash)) * (0.20 * lit + 0.60 * flash) * smoothstep(0.0, halo, min(border.x, border.y) + 4.0);
	COLOR = vec4(mix(ice, color, solid), max(solid, around * (1.0 - solid)) * shown);
}
