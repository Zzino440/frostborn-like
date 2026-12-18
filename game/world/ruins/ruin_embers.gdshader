// Braci sotto la cenere del fuocherello spento (ruin_campfire.tscn): chiazze che si accendono e si spengono piano,
// spostandosi; un disco orizzontale additivo sopra la cenere, coperto dai legni. Niente luce vera (60 FPS sul telefono).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 hot : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 deep : source_color = vec3(0.55, 0.07, 0.01);
uniform float strength = 1.8;
uniform float speed = 0.05;               // quanto scorrono le chiazze
uniform float threshold = 0.42;           // più alto = meno braci accese
uniform sampler2D noise_tex : repeat_enable, filter_linear;
instance uniform float seed = 0.0;

void fragment() {
	vec2 uv = UV - 0.5;
	float mask = smoothstep(0.5, 0.18, length(uv));
	vec2 p = UV * 1.5 + vec2(seed * 3.1, seed * 1.7);
	float n1 = texture(noise_tex, p + vec2(TIME * speed, TIME * speed * 0.6)).r;
	float n2 = texture(noise_tex, p * 2.3 - vec2(TIME * speed * 0.7, -TIME * speed * 1.1)).r;
	float heat = smoothstep(threshold, threshold + 0.3, n1 * 0.6 + n2 * 0.4) * mask;
	float breath = 0.7 + 0.3 * sin(TIME * 1.1 + seed * 6.28) * sin(TIME * 0.37 + seed * 2.0);
	ALBEDO = mix(deep, hot, heat * heat) * heat * strength * breath;
}
