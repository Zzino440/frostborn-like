shader_type spatial;
// Cortina di fiamme della Vampa: un cilindro aperto che si allarga; le lingue salgono e si sfilacciano verso l'alto.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, fog_disabled;

uniform float fade = 1.0;
uniform float turns = 14.0;            // lingue lungo il giro

float hash(vec2 p) {                   // coi numeri interi, come in galdr_wave
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	i.x = mod(i.x, turns);
	float next = mod(i.x + 1.0, turns);
	return mix(mix(hash(i), hash(vec2(next, i.y)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(vec2(next, i.y + 1.0)), f.x), f.y);
}

void fragment() {
	float up = 1.0 - UV.y;
	float n = noise(vec2(UV.x * turns, UV.y * 2.4 + TIME * 5.0)) * 0.7 + noise(vec2(UV.x * turns, UV.y * 5.0 + TIME * 8.0)) * 0.3;
	float body = smoothstep(up * 1.05 - 0.12, up * 1.05 + 0.22, n * fade + 0.12);
	float base = 1.0 - smoothstep(0.0, 0.9, up);
	ALBEDO = mix(vec3(0.85, 0.12, 0.02), vec3(1.0, 0.5, 0.12), base * body) * body * (0.35 + 0.65 * base) * fade;
}
