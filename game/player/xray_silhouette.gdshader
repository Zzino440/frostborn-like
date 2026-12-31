// Il personaggio coperto da alberi, rocce, muri (material_overlay delle sue mesh, character_model.gd): un velo appena visibile,
// e sopra il contorno sottile (`next_pass`, xray_outline.gdshader).
// Non disegna dove il personaggio si vede già (stencil = 1, scritto dai suoi materiali): così non copre sé stesso. Dove passa
// scrive 1 anche lui: braccia e vestiti sovrapposti non si sommano, e il contorno resta solo fuori dalla figura.
// Disegna solo dove davanti c'è qualcosa più vicino alla camera di almeno `min_gap` metri: i piedi nel terreno non si colorano.
// Test di profondità invertito (passa dove qualcosa copre) con i vertici avvicinati alla camera di min_gap lungo il raggio
// di vista (sullo schermo la forma non cambia). Prima leggeva la profondità della scena: sul telefono costava una copia
// del depth buffer a ogni fotogramma, ~0,9 ms (docs/optimization.md).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_back, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(0.62, 0.80, 0.95, 0.075);
uniform float min_gap = 0.3;            // metri tra chi copre e il personaggio

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(v);
	POSITION = PROJECTION_MATRIX * vec4(v * max(d - min_gap, 0.05) / d, 1.0);
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
