shader_type spatial;
// Gli anelli di una catena (GraveChain): uno dopo l'altro lungo la curva che passa per `spine`, girati di un quarto a turno.

const int POINTS = 14;

uniform vec3 spine[14];                        // nello spazio del nodo, che non gira mai
uniform float out_long = 6.0;                  // metri che ne restano fuori: gli anelli oltre non si vedono
uniform float pitch = 0.114;                   // metri fra un anello e il successivo
uniform float twang = 0.0;                     // tesa di colpo vibra di tanti metri
uniform vec3 color = vec3(0.17, 0.15, 0.136);  // lineare
uniform vec3 glow : source_color = vec3(0.3, 0.68, 1.0);
uniform float heat = 0.0;                      // quanto è accesa tutta…
uniform float pulse = 0.0;                     // …e quanto lo è la luce che ci corre lungo
uniform float pulse_at = 0.0;

varying float along;
varying float mine;                            // un numero a caso per ogni anello

vec3 at_point(float t) {                       // Catmull-Rom
	float x = clamp(t, 0.0, 1.0) * float(POINTS - 1);
	int i = min(int(x), POINTS - 2);
	float f = x - float(i);
	vec3 a = spine[max(i - 1, 0)], b = spine[i], c = spine[i + 1], d = spine[min(i + 2, POINTS - 1)];
	return b + 0.5 * f * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a)));
}

void vertex() {
	along = UV.x * pitch / out_long;
	mine = fract(sin(UV.x * 12.9898 + 3.1) * 43758.5453);
	vec3 here = at_point(along);
	vec3 way = at_point(along + 0.01) - at_point(along - 0.01);
	way = length(way) > 0.0001 ? normalize(way) : vec3(0.0, 0.0, 1.0);
	vec3 side = normalize(cross(way, abs(way.y) > 0.94 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, way);
	here += mix(side, up, 0.4) * twang * sin(along * PI) * sin(along * 21.0 - TIME * 95.0);
	float turn = 0.785 + 1.571 * mod(UV.x, 2.0) + (mine - 0.5) * 0.5;
	vec3 a = side * cos(turn) + up * sin(turn);
	vec3 b = up * cos(turn) - side * sin(turn);
	VERTEX = here + (a * VERTEX.x + b * VERTEX.y + way * VERTEX.z) * step(along, 1.0);
	NORMAL = normalize(a * NORMAL.x + b * NORMAL.y + way * NORMAL.z);
}

void fragment() {
	ALBEDO = color * mix(vec3(0.75, 0.78, 0.82), vec3(1.5, 1.08, 0.8), mine);      // ferro, e ruggine
	METALLIC = 0.3;
	ROUGHNESS = 0.55;
	float near = (along - pulse_at) / 0.09;
	EMISSION = glow * (heat + pulse * exp(-near * near)) * mix(0.7, 1.2, mine);
}
