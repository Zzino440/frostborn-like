// Sagoma del personaggio quando è coperto da alberi, rocce, muri (material_overlay delle sue mesh, character_model.gd).
// Non disegna dove il personaggio si vede già (stencil = 1, scritto dai suoi materiali): così non copre sé stesso.
// Disegna solo dove davanti c'è qualcosa più vicino alla camera di almeno `min_gap` metri: i piedi nel terreno non si colorano.
// Test di profondità invertito (passa dove qualcosa copre) con i vertici avvicinati alla camera di min_gap lungo il raggio
// di vista (sullo schermo la forma non cambia). Prima leggeva la profondità della scena: sul telefono costava una copia
// del depth buffer a ogni fotogramma, ~0,9 ms (docs/optimization.md).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_back, shadows_disabled;
stencil_mode read, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(0.35, 0.85, 1.0, 0.35);
uniform float rim_power = 2.0;          // bordo più pieno, interno più trasparente
uniform float min_gap = 0.3;            // metri tra chi copre e il personaggio

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(v);
	POSITION = PROJECTION_MATRIX * vec4(v * max(d - min_gap, 0.05) / d, 1.0);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = color.rgb;
	ALPHA = mix(color.a, 1.0, rim);
}
