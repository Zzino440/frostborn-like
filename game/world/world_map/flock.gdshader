shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Corvi in volo sopra il plastico: girano in cerchio e battono le ali, tutto qui. Nei dati: raggio, giri al secondo (col verso),
// a che punto del giro, quota.
varying float dark;

void vertex() {
	float turn = (TIME * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z) * TAU;
	float beat = sin(TIME * 9.0 + INSTANCE_CUSTOM.z * 50.0) * smoothstep(-0.3, 0.4, sin(TIME * 0.8 + INSTANCE_CUSTOM.z * 30.0));   // battono, poi planano
	VERTEX.y += abs(VERTEX.x) * (0.25 + 0.75 * beat);
	float lean = sign(INSTANCE_CUSTOM.y);
	vec2 ahead = vec2(-sin(turn), cos(turn)) * lean;                 // davanti al becco (-Z del modello)
	vec3 p = vec3(-ahead.y * VERTEX.x - ahead.x * VERTEX.z, VERTEX.y + VERTEX.x * 0.3 * lean, ahead.x * VERTEX.x - ahead.y * VERTEX.z);
	VERTEX = p + vec3(cos(turn) * INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.w + 0.5 * sin(TIME * 0.5 + INSTANCE_CUSTOM.z * 9.0), sin(turn) * INSTANCE_CUSTOM.x);
	dark = 0.6 + 0.4 * beat;
}

void fragment() {
	ALBEDO = vec3(0.022, 0.026, 0.034) * dark;
}
