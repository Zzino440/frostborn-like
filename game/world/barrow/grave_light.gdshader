shader_type spatial;
// La luce che esce dal sarcofago mentre si apre (coffin_wake.gd): teli in piedi dentro la vasca, uno dietro l'altro. Sale a filamenti,
// si perde in alto e ai lati, e passa solo dove il coperchio si è già scostato.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.4, 0.7, 1.0);
uniform float strength = 0.0;
uniform float lid = -10.0;               // dove comincia il coperchio (x, metri): di là non passa
uniform sampler2D mist : hint_default_white, filter_linear_mipmap, repeat_enable;

varying float across;

void vertex() {
	across = VERTEX.x;
	UV2 = MODEL_MATRIX[3].xz * 0.37;     // ogni telo la sua trama
}

void fragment() {
	float high = 1.0 - UV.y;
	float wisp = texture(mist, vec2(UV.x * 0.45 + UV2.x, high * 0.16 - TIME * 0.05 + UV2.y)).r * texture(mist, vec2(UV.x * 0.8 - UV2.y, high * 0.3 - TIME * 0.09)).r;
	float side = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float free = 1.0 - smoothstep(lid - 0.12, lid + 0.02, across);
	ALBEDO = color * strength * side * free * pow(1.0 - high, 1.8) * smoothstep(0.02, 0.6, wisp * 2.2);
}
