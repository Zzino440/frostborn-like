shader_type spatial;
// La scintilla di un colpo che entra (HitSpark): un lampo stretto di traverso, il cuore e cinque raggi che scappano. Sempre girata
// verso la camera e un po' davanti al corpo. `age` va da 0 a 1.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float age = 0.0;
uniform float turn = 0.0;              // radianti: da che parte è steso il lampo, sullo schermo
uniform float seed = 0.0;
uniform float ahead = 0.7;             // metri verso la camera

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	at.xyz -= normalize(at.xyz) * ahead;
	POSITION = PROJECTION_MATRIX * (at + vec4(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0, 0.0));
}

// Un raggio lungo l'asse x fra `from` e `to`, spesso `thick` al centro e a punta ai due capi.
float ray(vec2 p, float from, float to, float thick) {
	float along = clamp((p.x - from) / (to - from), 0.0, 1.0);
	float body = thick * 4.0 * along * (1.0 - along);
	return step(from, p.x) * step(p.x, to) * (1.0 - smoothstep(body * 0.3, body + 0.004, abs(p.y)));
}

mat2 spin(float a) {
	return mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float gone = age * age;
	float out_to = 1.0 - pow(1.0 - age, 3.0);
	float light = ray(spin(turn) * p, -0.35 - 0.4 * out_to, 0.35 + 0.4 * out_to, 0.14 * (1.0 - gone));
	light = max(light, (1.0 - smoothstep(0.0, 0.3 * (1.0 - age), length(p))) * (1.0 - gone));
	for (int i = 0; i < 5; i++) {
		float own = fract(sin(seed + float(i) * 12.9898) * 43758.5453);
		float a = (float(i) + own * 0.8) * 1.2566;
		light = max(light, ray(spin(a) * p, 0.12 + out_to * (0.25 + 0.25 * own), 0.2 + out_to * (0.5 + 0.28 * own), 0.03 * (1.0 - gone)) * 0.8);
	}
	ALBEDO = mix(color.rgb, vec3(1.0), light * light * (1.0 - age) * 0.6);
	ALPHA = light * color.a * (1.0 - gone);
}
