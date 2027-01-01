shader_type spatial;
// Il giorno oltre la porta di un tumulo (BarrowDay): il terreno di fuori per un passo, poi foschia chiara che si sfrangia nel buio della
// collina. Niente luci: quella che entra è cotta nella pietra (BarrowRoom.shafts). UV: x di traverso (−1…1), y dalla soglia in fuori (0–1);
// COLOR.r = quanta luce.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D mist_tex : filter_linear_mipmap, repeat_enable, hint_default_black;       // R, G: due nuvole diverse
uniform sampler2D ground_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 day_color : source_color = vec3(0.8, 0.88, 1.0);
uniform vec3 ground_color = vec3(1.0);         // tinta della terra: moltiplica la texture
instance uniform float level = 1.0;            // 0 = la via è ancora chiusa

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = v_world.xz + vec2(0.0, v_world.y * 0.8);                           // sul fondale che sale le nuvole non si stirano
	float a = texture(mist_tex, at * 0.085 + TIME * vec2(0.010, 0.006)).r;
	float b = texture(mist_tex, at * 0.150 - TIME * vec2(0.013, -0.008)).g;
	float cloud = a * b * 2.4;
	float out_by = UV.y + (a - 0.5) * 0.35;
	float side = abs(UV.x);
	float shown = smoothstep(0.0, 0.07, UV.y) * (1.0 - smoothstep(0.5, 1.0, out_by + (b - 0.5) * 0.3)) * (1.0 - smoothstep(0.15, 0.95, side + (b - 0.5) * 0.6));
	shown *= (1.0 - smoothstep(0.7, 1.0, side)) * (1.0 - smoothstep(0.85, 1.0, UV.y));        // il foglio finisce prima del suo orlo
	vec3 ground = texture(ground_tex, v_world.xz * 0.21).rgb * ground_color * 1.5;
	vec3 color = day_color * COLOR.r * mix(ground, vec3(0.42 + 0.62 * cloud), smoothstep(0.0, 0.17, out_by));
	shown = clamp(shown, 0.0, 1.0) * level;
	ALBEDO = color * shown;
	ALPHA = shown;
}
