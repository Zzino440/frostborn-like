shader_type spatial;
// Punte di ghiaccio (IceBurst): ognuna scivola fuori da terra lungo il suo asse, si assesta e rientra. Le muove la GPU: da fuori
// arriva solo `age`. INSTANCE_CUSTOM: x = secondi dopo il colpo in cui esce, y = quanto tarda a rientrare, z = quanto è chiara.
uniform float age = 0.0;
uniform float out_at = 1000.0;         // secondi in cui cominciano a rientrare
uniform vec3 deep = vec3(0.012, 0.055, 0.105);
uniform vec3 body = vec3(0.115, 0.32, 0.46);
uniform vec3 tip = vec3(0.72, 0.9, 1.0);
uniform float cold = 1.0;              // 1 ghiaccio, liscio e con un po' di luce dentro; 0 roccia

const float RISE = 0.09;
const float HIDDEN = 1.3;              // quanto scende per sparire sotto terra (la punta sta a 1, la base a -0,25)

varying vec2 spike;                    // altezza lungo la punta, quanto è chiara

void vertex() {
	float since = age - INSTANCE_CUSTOM.x;
	float up = clamp(since / RISE, 0.0, 1.0) * mix(1.15, 1.0, smoothstep(RISE, RISE + 0.13, since));
	float back = smoothstep(0.0, 0.3, age - out_at - INSTANCE_CUSTOM.y);
	spike = vec2(max(VERTEX.y, 0.0), INSTANCE_CUSTOM.z);
	VERTEX.y -= HIDDEN * (1.0 - up * (1.0 - back));
}

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 ice = mix(mix(deep, body, smoothstep(0.0, 0.45, spike.x)), tip, smoothstep(0.5, 1.0, spike.x) * 0.85);
	ALBEDO = ice * spike.y;
	ROUGHNESS = mix(0.95, 0.2, cold);
	SPECULAR = mix(0.25, 0.6, cold);
	EMISSION = (body * 0.12 + tip * edge * edge * 0.2) * cold;
}
