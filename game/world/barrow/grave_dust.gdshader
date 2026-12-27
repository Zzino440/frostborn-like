shader_type spatial;
// La polvere di secoli addosso a chi si alza dal sarcofago (coffin_wake.gd): uno strato sopra i suoi materiali, che se ne va a chiazze
// dalla testa ai piedi. Dura quanto il risveglio, poi si toglie.
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_disabled;

uniform vec3 color : source_color = vec3(0.36, 0.32, 0.27);
uniform float gone = 0.0;                // 0 coperto, 1 pulito
uniform sampler2D lights : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;   // quello che in lui fa luce resta scoperto
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float speck = texture(grain, UV * 3.0).r;
	float left = smoothstep(gone * 1.25 - 0.25, gone * 1.25, speck);
	ALBEDO = color * (0.75 + 0.4 * texture(grain, UV * 9.0).r);
	ROUGHNESS = 1.0;
	vec3 lit = texture(lights, UV).rgb;
	ALPHA = left * mix(0.35, 0.72, speck) * step(gone, 0.999) * (1.0 - smoothstep(0.02, 0.3, max(lit.r, max(lit.g, lit.b))));
}
