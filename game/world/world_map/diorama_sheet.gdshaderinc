// Dove leggere la texture cotta del plastico (`ground`): più fitta dove stanno i luoghi, larga sui monti lontani (`unwarp` della cottura).
// `p` in metri del plastico.
const float SCALE = 0.62;                // come la cottura: la neve al sole passa 1

vec2 sheet(vec2 p) {
	float x = abs(p.x);
	float u = x < 46.0 ? x / 46.0 * 0.36 : 0.36 + (x - 46.0) / 50.0 * 0.14;
	float v = p.y < -36.0 ? (p.y + 72.0) / 36.0 * 0.17 : p.y < 36.0 ? 0.17 + (p.y + 36.0) / 72.0 * 0.73 : 0.90 + (p.y - 36.0) / 24.0 * 0.10;
	return vec2(0.5 + sign(p.x) * u, v);
}

const vec3 SNOW = vec3(0.40, 0.47, 0.56);

// Il suolo nelle giornate di neve: bianco, con la luce e le ombre che c'erano nel colore cotto (`bare` = quanto è chiaro senza luce).
vec3 snowed(vec3 c, float bare) {
	return SNOW * min(dot(c, vec3(0.21, 0.72, 0.07)) / max(bare, 0.05), 1.7);
}
