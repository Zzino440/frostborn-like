// Bagliore della bocca della fucina (docs/gameplay.md → «Stazioni e metallo»): disco steso dentro la bocca, somma di colore,
// più caldo al centro e mosso da macchie che respirano; si vede dalla camera dall'alto. `intensity` 0–1 per istanza.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float intensity = 1.0;
uniform vec3 center_color : source_color = vec3(1.0, 0.62, 0.2);
uniform vec3 edge_color : source_color = vec3(0.75, 0.12, 0.02);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float n = noise(UV * 5.0 + vec2(TIME * 0.6, -TIME * 0.4));
	float a = (1.0 - smoothstep(0.2, 1.0, r)) * (0.65 + 0.35 * n);
	ALBEDO = mix(edge_color, center_color, 1.0 - r) * a * intensity * 1.3;
}
