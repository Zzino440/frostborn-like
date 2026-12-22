// Terra battuta attorno al focolare (docs/progression.md → «Il focolare»): annerita vicino al fuoco, si scioglie nel prato
// senza un bordo netto. Con il pavimento attorno al suo posto c'è la lastra di pietra (base_hearth.gd → `paved`).
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform sampler2D earth : source_color, filter_linear_mipmap, repeat_enable;   // colore e altezza (canale alfa)

void fragment() {
	vec4 tex = texture(earth, UV * 1.3);
	float away = length(UV - 0.5) * 2.0 + (tex.a - 0.5) * 0.4;   // 0 al centro, 1 sul bordo, sfrangiato dall'altezza
	ALBEDO = tex.rgb * mix(0.3, 0.95, smoothstep(0.3, 0.85, away));
	ROUGHNESS = 0.95;
	ALPHA = 1.0 - smoothstep(0.68, 1.0, away);
}
