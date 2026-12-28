shader_type spatial;
// Una benda sciolta (LinenBand): una striscia sola, stesa lungo la curva che passa per `spine` e girata verso la camera, con le sue
// torsioni. Orli sfilacciati; bruciata ha la brace lungo l'orlo.
render_mode cull_disabled, specular_disabled, shadows_disabled;

const int POINTS = 14;

uniform vec3 spine[14];                        // nello spazio del nodo, che non gira mai
uniform float half_width = 0.075;
uniform float seed = 0.0;
uniform float shown = 1.0;                     // 0 = ridotta a un filo
uniform vec3 color = vec3(0.23, 0.18, 0.12);                                 // lineare: quello del corpo, già moltiplicato per la terra in cui è sepolto
uniform vec3 glow : source_color = vec3(1.0, 0.42, 0.1);
uniform float heat = 0.0;                      // quanto si accende di `glow`
uniform float burnt = 0.0;

varying float along;
varying float side;
varying float turn;

vec3 at_point(float t) {                       // Catmull-Rom
	float x = clamp(t, 0.0, 1.0) * float(POINTS - 1);
	int i = min(int(x), POINTS - 2);
	float f = x - float(i);
	vec3 a = spine[max(i - 1, 0)], b = spine[i], c = spine[i + 1], d = spine[min(i + 2, POINTS - 1)];
	return b + 0.5 * f * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a)));
}

float dice(float x) {
	return fract(sin(x * 12.9898 + seed * 7.31) * 43758.5453);
}

float torn(float x) {                          // rumore a una dimensione: l'orlo
	float i = floor(x);
	return mix(dice(i), dice(i + 1.0), smoothstep(0.0, 1.0, x - i));
}

void vertex() {
	side = VERTEX.x;
	along = UV.y;
	vec3 here = at_point(along);
	vec3 way = at_point(along + 0.02) - at_point(along - 0.02);
	way = length(way) > 0.0001 ? normalize(way) : vec3(0.0, 1.0, 0.0);
	vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz - here;
	vec3 across = cross(way, eye);
	across = length(across) > 0.0001 ? normalize(across) : vec3(1.0, 0.0, 0.0);
	turn = 0.75 * sin(along * 8.0 + seed * 5.0) + 0.3 * sin(along * 21.0 + seed);
	vec3 up = cross(across, way);
	across = across * cos(turn) + up * sin(turn);
	NORMAL = normalize(cross(way, across));
	VERTEX = here + across * side * half_width * shown * (1.0 - 0.35 * along);
}

void fragment() {
	float edge = 1.0 - 0.42 * torn(along * 46.0 + (side > 0.0 ? 90.0 : 0.0)) - 0.25 * torn(along * 170.0 + side * 3.0);
	float in_from_edge = edge - abs(side);
	if (in_from_edge < 0.0 || along > 1.0 - 0.06 * torn(side * 3.0 + 40.0)) {
		discard;
	}
	float stain = torn(along * 13.0 + 7.0);
	vec3 cloth = color * (0.62 + 0.38 * smoothstep(0.0, 0.3, in_from_edge)) * mix(0.72, 1.08, stain) * (0.86 + 0.14 * step(0.5, fract(along * 120.0)));
	vec3 coal = mix(vec3(0.02, 0.017, 0.016), color * 0.5, smoothstep(0.45, 0.8, stain));
	float ember = burnt * smoothstep(0.24, 0.02, in_from_edge) * smoothstep(0.25, 0.7, torn(along * 31.0 + 3.0));
	ALBEDO = mix(cloth, coal, burnt);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * 0.10 + glow * (ember * 2.4 + heat * 0.55 * (0.35 + 0.65 * smoothstep(0.0, 0.5, in_from_edge)));
}
