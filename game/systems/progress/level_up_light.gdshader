shader_type spatial;
// Colonna di luce attorno al PG quando sale di livello (level_up_fx.tscn): piena ai piedi, si perde verso l'alto e ai lati.
// Additiva e senza ombre: un disegno trasparente solo, per due secondi.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.72, 0.44, 1.0);
instance uniform float fade = 1.0;

void fragment() {
	float up = 1.0 - UV.y * 2.0;   // il fianco del cilindro usa metà della texture: 0 ai piedi, 1 in cima
	float column = pow(1.0 - up, 1.7) * smoothstep(0.0, 0.05, up);
	float rays = 0.72 + 0.28 * sin(UV.x * 63.0 + TIME * 1.7) * sin(UV.x * 25.0 - TIME * 2.6);
	float side = pow(abs(dot(normalize(NORMAL), VIEW)), 1.4);
	ALBEDO = color.rgb * column * rays * side * fade * 0.85;
}
