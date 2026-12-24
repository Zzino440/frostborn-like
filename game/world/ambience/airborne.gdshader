shader_type particles;
render_mode disable_velocity, disable_force;
// Quello che il vento porta in giro: aghi, foglie, erba secca, cenere (scene in airs/, una per tipo di terra; le mette Wind).
// Non nascono e non muoiono: riempiono una scatola attorno a dove guarda la camera e, uscendo da un lato, rientrano dall'altro.
// Ognuno sente il vento del punto in cui è, con la stessa onda di raffica che piega gli alberi (wind_sway.gdshaderinc): si posa,
// resta a terra e lo rialza la raffica che si sente passare.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;

uniform vec3 box = vec3(17.0, 4.5, 13.0);   // mezza larghezza, altezza, mezza profondità in metri
uniform vec2 drift = vec2(0.4, 6.0);        // m/s nel verso del vento, a vento 0 e a vento 1
uniform float fall = 0.5;                   // m/s verso terra
uniform float flutter = 0.4;                // m/s avanti e indietro mentre cade: poco un ago, tanto una foglia
uniform float tumble = 2.5;                 // giri su sé stesso (rad/s, di più col vento)
uniform float lift = 2.0;                   // m/s in su nel pieno di una raffica
uniform float grip : hint_range(0.0, 1.0) = 0.4;   // raffica che ci vuole per staccarlo da terra
uniform float rest = 5.0;                   // secondi a terra prima di svanire e tornare dall'alto
uniform float few : hint_range(0.0, 1.0) = 0.25;   // parte che si vede senza raffiche
uniform vec2 size = vec2(0.18, 0.3);        // metri di lunghezza, il più piccolo e il più grande
uniform sampler2D tints : source_color, filter_linear, repeat_disable;
uniform sampler2D ground : hint_default_black, filter_linear, repeat_disable;   // altezza del terreno (Wind.read_ground)
const float SPAN = 96.0;

float dice(uint n) {
	n = (n ^ 61u) ^ (n >> 16u);
	n *= 9u;
	n ^= n >> 4u;
	n *= 0x27d4eb2du;
	n ^= n >> 15u;
	return float(n) / 4294967295.0;
}

float soil(vec2 at) {
	return textureLod(ground, at / SPAN + 0.5, 0.0).r;
}

void start() {
	uint n = INDEX * 7u + 13u;
	vec2 at = EMISSION_TRANSFORM[3].xz + (vec2(dice(n), dice(n + 1u)) * 2.0 - 1.0) * box.xz;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(at.x, soil(at) + dice(n + 2u) * box.y, at.y);
	VELOCITY = vec3(0.0);
	CUSTOM = vec4(dice(n + 3u), dice(n + 4u) * TAU, 0.0, 0.0);   // carattere, giro, quanto è steso a terra, quanto è comparso
	COLOR = textureLod(tints, vec2(dice(n + 5u), 0.5), 0.0);
	USERDATA1 = vec4(0.0);                                       // x = da quanto è fermo a terra
}

void process() {
	float mine = CUSTOM.x;
	vec3 at = TRANSFORM[3].xyz;
	vec3 ahead = vec3(wind_dir.x, 0.0, wind_dir.y);
	float wave = 0.5 + 0.5 * sin(dot(at.xz, wind_dir) * 0.12 - TIME * 1.6);
	float gust = wind_gust * mix(0.55, 1.0, wave);
	float force = clamp(wind_strength + gust, 0.0, 1.0);
	float pull = smoothstep(grip, grip + 0.3, gust + 0.2 * mine - 0.1);
	float beat = TIME * (1.5 + mine) + mine * 40.0;
	float high = at.y - soil(at.xz);
	bool down = high < 0.06;

	vec3 want = ahead * mix(drift.x, drift.y, force) * (0.65 + 0.7 * mine);
	want += (vec3(-ahead.z, 0.0, ahead.x) * cos(beat) + ahead * 0.5 * sin(beat * 0.7)) * flutter * (0.6 + force);
	want.y -= fall * (0.6 + 0.8 * sin(beat) * sin(beat));       // in fondo a ogni dondolio cade più svelto
	want.y += lift * pull * (0.35 + 0.65 * sin(beat * 0.9 + 2.0)) * (1.0 - smoothstep(0.3, 1.0, high / box.y));
	if (down) {
		want = vec3(want.x * pull, lift * pull * (0.4 + mine), want.z * pull);
	}
	VELOCITY = mix(VELOCITY, want, 1.0 - exp(-DELTA * mix(1.6, 4.5, max(force, float(down)))));
	at += VELOCITY * DELTA;

	CUSTOM.w = min(CUSTOM.w + DELTA * 1.6, 1.0);
	vec2 off = at.xz - EMISSION_TRANSFORM[3].xz;
	vec2 inside = mod(off + box.xz, 2.0 * box.xz) - box.xz;
	if (distance(off, inside) > 0.1) {
		at.y += soil(at.xz + inside - off) - soil(at.xz);
		at.xz += inside - off;
		CUSTOM.w = 0.0;
	}
	USERDATA1.x = down && pull < 0.05 ? USERDATA1.x + DELTA : 0.0;
	float stay = rest * (0.6 + 0.8 * mine);
	if (USERDATA1.x > stay) {
		at.y = soil(at.xz) + box.y;
		CUSTOM.w = 0.0;
	}
	at.y = max(at.y, soil(at.xz) + 0.04);

	CUSTOM.z = mix(CUSTOM.z, float(down && pull < 0.05), 1.0 - exp(-DELTA * 5.0));
	CUSTOM.y += DELTA * tumble * (0.5 + 0.4 * length(VELOCITY)) * (1.0 - CUSTOM.z);
	vec3 axis = normalize(vec3(dice(INDEX + 90u) - 0.5, (dice(INDEX + 91u) - 0.5) * 0.7, dice(INDEX + 92u) - 0.5) + 0.001);
	float c = cos(CUSTOM.y);
	float s = sin(CUSTOM.y);
	vec3 flat_x = vec3(cos(mine * TAU), 0.0, sin(mine * TAU));
	vec3 x = normalize(mix(axis * axis.x * (1.0 - c) + vec3(c, axis.z * s, -axis.y * s), flat_x, CUSTOM.z) + 0.0001);
	vec3 y = mix(axis * axis.y * (1.0 - c) + vec3(-axis.z * s, c, axis.x * s), vec3(0.0, 1.0, 0.0), CUSTOM.z);
	vec3 z = normalize(cross(x, y) + 0.0001);
	y = cross(z, x);
	vec2 edge = smoothstep(vec2(0.0), vec2(1.5), box.xz - abs(at.xz - EMISSION_TRANSFORM[3].xz));
	float shown = smoothstep(0.0, 0.12, mix(few, 1.0, wind_gust) - fract(float(INDEX) * 0.618034));
	shown *= CUSTOM.w * edge.x * edge.y * (1.0 - smoothstep(stay - 0.8, stay, USERDATA1.x));
	float wide = max(mix(size.x, size.y, dice(INDEX + 93u)) * shown, 0.0001);
	TRANSFORM = mat4(vec4(x * wide, 0.0), vec4(y * wide, 0.0), vec4(z * wide, 0.0), vec4(at, 1.0));
}
