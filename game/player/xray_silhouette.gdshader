// Sagoma del personaggio quando è coperto da alberi, rocce, muri (material_overlay delle sue mesh, character_model.gd).
// Non disegna dove il personaggio si vede già (stencil = 1, scritto dai suoi materiali): così non copre sé stesso.
// Disegna solo dove davanti c'è qualcosa più vicino alla camera di almeno `min_gap` metri: i piedi nel terreno non si colorano.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled;
stencil_mode read, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(0.35, 0.85, 1.0, 0.35);
uniform float rim_power = 2.0;          // bordo più pieno, interno più trasparente
uniform float min_gap = 0.3;            // metri tra chi copre e il personaggio
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_dist = -scene.z / scene.w;
	if (-VERTEX.z - scene_dist < min_gap) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = color.rgb;
	ALPHA = mix(color.a, 1.0, rim);
}
