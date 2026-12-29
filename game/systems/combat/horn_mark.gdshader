shader_type spatial;
// Il segno dei palchi bruciato a terra (HornMark): rovente un attimo, poi scuro finché svanisce. La forma è una texture sola, bianca = segno.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D shape : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float age = 0.0;
uniform float lasts = 3.4;
uniform float depth_bias = 0.3;        // come le crepe: i piccoli rilievi non lo tagliano

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float d = texture(shape, UV).r;     // 0,5 = il bordo
	float reach = length(UV - vec2(0.5, 0.86));
	float since = age - reach * 0.16;   // corre dalla fronte alle punte
	float inside = smoothstep(0.52, 0.62, d);
	float halo = smoothstep(0.15, 0.5, d) * 0.28;
	float heat = exp(-max(since, 0.0) * 3.6);
	vec3 hot = mix(vec3(0.80, 0.07, 0.005), vec3(1.0, 0.36, 0.05), heat);
	ALBEDO = mix(vec3(0.016, 0.011, 0.008), hot * (0.7 + 0.8 * heat), smoothstep(0.04, 0.4, heat));
	ALPHA = step(0.0, since) * max(inside * 0.8, halo * heat) * (1.0 - smoothstep(lasts * 0.55, lasts, age));
}
