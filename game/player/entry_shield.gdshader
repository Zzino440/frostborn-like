shader_type spatial;
// Scudo d'ingresso nelle zone (Player.shield): guscio azzurro ghiaccio trasparente, bordo luminoso (fresnel) che pulsa
// piano; `fade` lo spegne nell'ultimo secondo. Additivo e senza ombre: costa un solo disegno trasparente.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0);
	ALBEDO = color.rgb * (0.08 + rim * 0.9) * pulse * fade;
}
