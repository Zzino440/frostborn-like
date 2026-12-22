// Fiamma del focolare (docs/progression.md → «Il focolare»): come quella della fucina (forge_flame.gdshader) ma sul prato
// chiaro, dove una somma di colore sparirebbe: qui la lingua copre quello che ha dietro. Un piano sempre girato verso la
// camera attorno a Y; forma e guizzi calcolati qui, niente texture. `intensity` e `seed` per istanza.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float intensity = 1.0;
instance uniform float seed = 0.0;
uniform vec3 core_color : source_color = vec3(1.0, 0.9, 0.55);
uniform vec3 mid_color : source_color = vec3(1.0, 0.52, 0.1);
uniform vec3 edge_color : source_color = vec3(0.86, 0.16, 0.02);
uniform float speed = 1.6;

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
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));   // cresce col gradino del focolare
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)) * size.x, 0.0),
			vec4(0.0, size.y, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float y = 1.0 - UV.y;   // 0 in basso
	float t = TIME * speed + seed * 17.0;
	float n = noise(vec2(UV.x * 4.0 + seed * 5.0, y * 3.0 - t)) * 0.65 + noise(vec2(UV.x * 9.0, y * 7.0 - t * 1.8)) * 0.35;
	float width = mix(0.46, 0.05, pow(y, 0.75)) * smoothstep(-0.16, 0.24, y);   // pancia sopra la legna, stretta in basso
	float dx = abs(UV.x - 0.5 + (n - 0.5) * 0.34 * y);
	float body = 1.0 - smoothstep(width * 0.45, width, dx);
	float top = 1.0 - smoothstep(0.45, 1.0, y + (n - 0.35) * 0.55);
	float base = smoothstep(0.0, 0.2, y + (n - 0.5) * 0.12);
	float shape = clamp(body * top * base, 0.0, 1.0);
	float heat = shape * (1.15 - y * 0.75) * (0.7 + 0.6 * n);   // lingue più calde e più fredde anche dentro
	vec3 color = mix(edge_color, mid_color, smoothstep(0.08, 0.45, heat));
	ALBEDO = mix(color, core_color, smoothstep(0.45, 0.95, heat)) * (0.9 + 0.35 * intensity);
	ALPHA = smoothstep(0.04, 0.5, shape) * 0.92 * min(intensity, 1.0);
}
