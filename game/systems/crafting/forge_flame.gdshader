// Fiamma bassa della fucina (docs/gameplay.md → «Stazioni e metallo»): un piano sempre girato verso la camera attorno a Y,
// forma e guizzi calcolati qui (niente texture), somma di colore (blend_add). `intensity` 0–1 per istanza dalla fucina,
// `seed` per istanza perché più lingue vicine non guizzino uguali.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float intensity = 1.0;
instance uniform float seed = 0.0;
uniform vec3 core_color : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 edge_color : source_color = vec3(1.0, 0.28, 0.04);
uniform float speed = 1.7;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	// Come billboard_mode = Y dello StandardMaterial3D: resta in piedi e si gira verso la camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float y = 1.0 - UV.y;   // 0 in basso
	float t = TIME * speed + seed * 17.0;
	float n = noise(vec2(UV.x * 4.0 + seed * 5.0, y * 3.0 - t)) * 0.65 + noise(vec2(UV.x * 9.0, y * 7.0 - t * 1.8)) * 0.35;
	float width = mix(0.46, 0.03, y);
	float dx = abs(UV.x - 0.5 + (n - 0.5) * 0.3 * y);
	float body = 1.0 - smoothstep(width * 0.35, width, dx);
	float top = 1.0 - smoothstep(0.2, 0.95, y + n * 0.4);
	float base = smoothstep(0.0, 0.12, y);
	float shape = clamp(body * top * base, 0.0, 1.0);
	ALBEDO = mix(edge_color, core_color, shape * shape) * shape * intensity * 1.4;
}
