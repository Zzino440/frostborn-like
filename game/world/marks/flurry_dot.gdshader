shader_type spatial;
// Sbuffo: fumo rivolto alla camera, ognuno girato a modo suo e con una delle quattro forme di `puff`, col colore dell'aria (di notte non
// brilla), come i fiocchi di wind_particles.tscn. I grumi piccoli restano puntini.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
global uniform vec3 air_tint;
uniform float light = 1.0;               // meno nei tumuli, dove non c'è il cielo
uniform sampler2D puff : hint_default_white, filter_linear_mipmap, repeat_disable;

varying flat float grit;                 // 1 = grumo, 0 = polvere

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].z += size * 0.6;   // un po' verso la camera: a terra il suolo ne taglierebbe metà
	grit = 1.0 - smoothstep(0.07, 0.12, size);
	float turn = float(INSTANCE_ID) * 2.4;
	UV = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * (UV - 0.5) + 0.5;
	UV2 = vec2(float(INSTANCE_ID % 2), float((INSTANCE_ID / 2) % 2)) * 0.5;
}

void fragment() {
	ALBEDO = COLOR.rgb * air_tint * light;
	float r = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALPHA = COLOR.a * mix(texture(puff, clamp(UV, 0.0, 1.0) * 0.5 + UV2).r, r * (0.6 + 0.8 * r), grit);
}
