shader_type particles;
// Sbuffi lanciati da codice (Flurry): ogni particella arriva già con posto, velocità, colore e, in CUSTOM, misura (x), caduta (y),
// freno (z) e vita in secondi (w). Qui solo il moto, la crescita e la sfumatura.
void start() {
	if (RESTART_CUSTOM) {
		ACTIVE = false;   // non l'ha lanciata Flurry
	}
	USERDATA1 = vec4(0.0, COLOR.a, 0.0, 0.0);
}

void process() {
	USERDATA1.x += DELTA;
	float t = USERDATA1.x / max(CUSTOM.w, 0.01);
	if (t >= 1.0) {
		ACTIVE = false;
	}
	VELOCITY.y -= CUSTOM.y * DELTA;
	VELOCITY *= max(1.0 - CUSTOM.z * DELTA, 0.0);
	COLOR.a = USERDATA1.y * smoothstep(0.0, 0.1, t) * (1.0 - t * t);
	float size = CUSTOM.x * mix(0.7, 1.6, sqrt(clamp(t, 0.0, 1.0)));
	TRANSFORM[0].xyz = vec3(size, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, size, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, size);
}
