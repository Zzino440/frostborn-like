shader_type spatial;
// Quanto è alto quello che ferma la luce in un tumulo, visto dall'alto (BarrowBake, passo 1): pilastri, arche, massi, roccia. In metri / 4.
// Il motore alla fine passa da lineare a sRGB: qui si fa il conto al contrario, così nella mappa resta il numero com'è.
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;

varying float v_tall;

void vertex() {
	v_tall = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y * 0.25;
}

void fragment() {
	float tall = clamp(v_tall, 0.0, 1.0);
	ALBEDO = vec3(tall < 0.04045 ? tall / 12.92 : pow((tall + 0.055) / 1.055, 2.4));
}
