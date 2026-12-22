// Cristalli di gelo (la forma dei cristalli di ferro, fatta di ghiaccio): faccette azzurre che sembrano accese da dentro, bordi
// chiari, più scure verso la roccia. Nessuna texture. Li mette deposit.gd (DepositData.ore_material).
shader_type spatial;

uniform vec3 deep : source_color = vec3(0.08, 0.3, 0.46);
uniform vec3 ice : source_color = vec3(0.45, 0.8, 0.95);
uniform float glow = 0.55;

varying float up;
varying float face;

void vertex() {
	up = clamp(VERTEX.y * 2.2, 0.0, 1.0);
	vec3 n = floor(NORMAL * 4.0 + 0.5);
	face = fract(sin(dot(n, vec3(12.9, 78.2, 37.7))) * 43758.5);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = mix(deep, ice, clamp(up * 0.6 + face * 0.4, 0.0, 1.0));
	ALBEDO = c;
	EMISSION = (c * (0.35 + 0.65 * up) + ice * rim * 0.6) * glow;
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
}
