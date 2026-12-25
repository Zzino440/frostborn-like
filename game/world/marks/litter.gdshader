shader_type particles;
render_mode disable_velocity, disable_force;
// Foglie, aghi e fili d'erba lanciati da codice (Litter): salgono con la spinta, ricadono dondolando, si posano e spariscono.
// Ogni particella arriva con posto, velocità, colore e, in CUSTOM, misura (x), quota del terreno (y), vita in secondi (z) e un
// numero a caso (w).
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;

void start() {
	if (RESTART_CUSTOM) {
		ACTIVE = false;   // non l'ha lanciata Litter
	}
	USERDATA1 = vec4(0.0);   // età, giro su sé stessa, quanto è stesa a terra
}

void process() {
	float mine = CUSTOM.w;
	USERDATA1.x += DELTA;
	float t = USERDATA1.x / CUSTOM.z;
	if (t >= 1.0) {
		ACTIVE = false;
	}
	vec3 at = TRANSFORM[3].xyz;
	float ground = CUSTOM.y + 0.03;
	bool down = at.y <= ground && VELOCITY.y <= 0.0;
	if (down) {
		VELOCITY = vec3(0.0);
		at.y = ground;
	} else {
		float beat = USERDATA1.x * (5.0 + 3.0 * mine) + mine * 40.0;
		vec3 blow = vec3(wind_dir.x, 0.0, wind_dir.y) * (wind_strength + wind_gust) * 0.8;
		VELOCITY += (vec3(cos(beat), 0.0, sin(beat * 0.8)) * 5.0 + blow * 3.0 - vec3(0.0, 5.0, 0.0)) * DELTA;
		VELOCITY *= max(1.0 - 2.8 * DELTA, 0.0);   // frenate dall'aria: ricadono a meno di 2 m/s
		at += VELOCITY * DELTA;
		USERDATA1.y += DELTA * (4.0 + 7.0 * mine);
	}
	USERDATA1.z = mix(USERDATA1.z, float(down), 1.0 - exp(-DELTA * 9.0));
	float turn = mine * TAU;
	vec3 axis = normalize(vec3(cos(turn * 5.0), 0.35, sin(turn * 5.0)));
	float c = cos(USERDATA1.y);
	float s = sin(USERDATA1.y);
	vec3 x = normalize(mix(axis * axis.x * (1.0 - c) + vec3(c, axis.z * s, -axis.y * s), vec3(cos(turn), 0.0, sin(turn)), USERDATA1.z) + 0.0001);
	vec3 y = mix(axis * axis.y * (1.0 - c) + vec3(-axis.z * s, c, axis.x * s), vec3(0.0, 1.0, 0.0), USERDATA1.z);
	vec3 z = normalize(cross(x, y) + 0.0001);
	float size = max(CUSTOM.x * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.86, 1.0, t)), 0.0001);
	TRANSFORM = mat4(vec4(x * size, 0.0), vec4(cross(z, x) * size, 0.0), vec4(z * size, 0.0), vec4(at, 1.0));
}
