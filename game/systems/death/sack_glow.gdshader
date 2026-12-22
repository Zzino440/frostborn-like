shader_type spatial;
// Filo di luce sopra il sacco (death_sack.tscn): un cilindro sottile, additivo, che sfuma verso l'alto e ai lati. Si vede da
// lontano tra gli alberi senza una luce vera.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 color : source_color = vec3(0.56, 0.84, 0.95);
uniform float strength = 0.55;

void fragment() {
	float side = pow(abs(dot(NORMAL, VIEW)), 2.0);           // pieno al centro, niente ai bordi
	float rise = pow(UV.y * 2.0 > 1.0 ? 1.0 : UV.y * 2.0, 1.6);   // UV.y = 0 in cima al cilindro, 0,5 in fondo al fianco
	float breath = 0.8 + 0.2 * sin(TIME * 1.7);
	ALBEDO = color * strength * side * rise * breath;
}
