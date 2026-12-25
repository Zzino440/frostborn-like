// Neve del mondo: un solo parametro globale 0..1 (project.godot → shader_globals), letto da terreno, piante, rocce, rovine e pezzi.
global uniform float snow_amount;
const vec3 SNOW_COLOR = vec3(0.38, 0.44, 0.53);   // lineare: più chiara, al sole si brucia e cumuli e ombre spariscono

// Pioggia di adesso, 0..1 (Ambience): tutto si bagna, più scuro e più lucido. Terra e pozze: terrain_light.gdshader.
global uniform float rain_amount;

float slick(float roughness) {
	return roughness * (1.0 - 0.45 * rain_amount);
}

// Neve sugli oggetti (il terreno ha la sua, terrain_light.gdshader). c = colore finale; up = Y della normale nel mondo
// (0 = parete, 1 = piano); g = valore 0..1 già letto (bordi mossi, niente letture in più). Bordo largo e fianchi più blu:
// uno strato posato, non un taglio netto fra bianco e roccia.
vec3 snow_by(vec3 c, float up, float g, float amount) {
	float k = smoothstep(0.0, 0.55, amount * 1.5 - 0.1 - (1.0 - up) * 1.7 - g * 0.6);
	return mix(c, SNOW_COLOR * mix(vec3(0.62, 0.74, 0.92), vec3(1.0), clamp(up, 0.0, 1.0)) * (0.92 + 0.25 * g), k);
}

vec3 snow_on(vec3 c, float up, float g) {
	return snow_by(c * (1.0 - 0.32 * rain_amount), up, g, snow_amount);
}
