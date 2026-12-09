// Cristalli di minerale dei giacimenti (MultiMesh di deposit.gd, mesh rock_ore_*_base_model_v02.obj).
// Metallo con luminosità e ruvidità diverse per faccia (i riflessi cambiano faccia per faccia); dalla base sale
// una patina ossidata irregolare (ruggine, malachite) che lega il cristallo alla roccia. Un materiale per minerale.
shader_type spatial;

uniform vec3 metal_color : source_color = vec3(0.5);
uniform vec3 patina_color : source_color = vec3(0.5);
uniform float metallic = 1.0;
uniform float roughness = 0.3;
uniform float patina_top = -0.015;   // patina piena sotto questa quota (metri della mesh; fondo della cavità a -0,036)
uniform float patina_fade = 0.02;

varying vec3 lp;
varying vec3 ln;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;  // faccette piatte: una normale per faccia
}

void fragment() {
	vec3 face = hash3(floor(ln * 8.0 + 0.5) + floor(lp * 25.0));
	float n = hash3(floor(lp * 120.0)).x;
	float p = 1.0 - smoothstep(patina_top, patina_top + patina_fade, lp.y + (n - 0.5) * 0.02);
	ALBEDO = mix(metal_color * (0.75 + 0.5 * face.x), patina_color * (0.8 + 0.4 * n), p);
	METALLIC = mix(metallic, 0.1, p);
	ROUGHNESS = mix(roughness * (0.6 + 0.8 * face.y), 0.85, p);
}
