// Neve del mondo: un solo parametro globale 0..1 (project.godot → shader_globals), letto da terreno, piante, rocce, rovine e pezzi.
global uniform float snow_amount;
const vec3 SNOW_COLOR = vec3(0.52, 0.57, 0.64);   // lineare: con la luce D sopra ~0.6 il bianco si satura e il suolo diventa piatto

// c = colore finale; up = Y della normale nel mondo (0 = parete, 1 = piano); g = valore 0..1 già letto (bordi a chiazze, niente letture in più)
vec3 snow_on(vec3 c, float up, float g) {
	float k = smoothstep(0.0, 0.35, snow_amount * 2.0 - 0.3 - (1.0 - up) * 1.6 - g * 0.6);
	return mix(c, SNOW_COLOR * (0.8 + 0.5 * g), k);
}
