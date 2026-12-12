shader_type canvas_item;
// Fondo della rarità dietro l'icona di uno slot (ItemSlot): il colore del ColorRect (tema, tipo Rarity) si schiarisce
// in basso al centro e scurisce verso gli angoli, con un alone chiaro lungo il bordo; angoli tondi come lo slot.

uniform float corner = 10.0;       // raggio degli angoli in px, come gli StyleBoxFlat degli slot
uniform float glow_width = 9.0;    // spessore dell'alone interno in px

void fragment() {
	vec2 size = 1.0 / vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y)));   // misura del rettangolo in px
	vec2 q = abs(UV * size - size * 0.5) - (size * 0.5 - corner);
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;   // < 0 dentro, in px dal bordo
	vec3 base = COLOR.rgb;
	float r = smoothstep(0.0, 1.0, distance(UV, vec2(0.5, 0.8)) / 0.85);
	vec3 col = mix(base * 1.45, base * 0.32, r);
	float glow = 1.0 - smoothstep(0.0, glow_width, -edge);
	col = mix(col, base * 1.7 + 0.08, glow * 0.4);
	COLOR = vec4(col, clamp(0.5 - edge, 0.0, 1.0) * COLOR.a);
}
