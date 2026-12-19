shader_type canvas_item;
// Fondo della rarità dietro l'icona di uno slot (ItemSlot). Il colore del ColorRect (tema, tipo Rarity) è quello pieno
// dei bordi; verso il centro sfuma in un'ardesia desaturata e più scura (misurato sugli esempi: bordo saturazione ~0,8,
// centro ~0,4; su richiesta dell'utente il centro è ancora più spento e il colore resta stretto sul bordo), più acceso in alto a sinistra, più spento in basso a destra.
// Sta dentro la cornice dello slot (StyleBoxTexture del tema, Rarity/styles/frame): angoli tondi come lei, rientrato di 1 px.

uniform float corner = 7.0;            // raggio degli angoli in px, come le caselle nell'atlas (tools/ui/make_ui_atlas.py)
uniform float inset = 1.0;             // spessore del filo della cornice
uniform float center_color = 0.22;     // quanto colore resta al centro (0 = grigio, 1 = come il bordo)
uniform float center_light = 0.6;      // luminosità del centro rispetto al bordo

void fragment() {
	vec2 size = 1.0 / vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y)));   // misura del rettangolo in px
	vec2 half_size = size * 0.5 - inset;
	vec2 p = abs(UV * size - size * 0.5);
	vec2 q = p - (half_size - corner);
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;   // < 0 dentro, in px dal bordo
	vec3 base = COLOR.rgb;
	vec3 gray = vec3(dot(base, vec3(0.3, 0.59, 0.11)));
	vec3 center = mix(gray, base, center_color) * center_light;
	float diag = clamp(dot(UV, vec2(0.5, 0.5)), 0.0, 1.0);    // 0 in alto a sinistra, 1 in basso a destra
	vec3 outer = base * mix(1.2, 0.88, diag);
	float t = pow(smoothstep(0.1, 0.66, distance(UV, vec2(0.55, 0.54)) * 1.15), 1.6);   // colore stretto sul bordo
	vec3 col = mix(center, outer, t);
	COLOR = vec4(col, clamp(0.5 - edge, 0.0, 1.0) * COLOR.a);
}
