shader_type spatial;
// Il tetto di nebbia sopra il passaggio di una porta ancora chiusa (BarrowRoom._dark_box): lo stesso banco che copre quello che non si conosce,
// così muri, pavimenti e roccia dietro combaciano. Costa due letture di nebbia, e per il resto non c'è niente da vedere.
render_mode unshaded, shadows_disabled, fog_disabled;

#include "barrow_dark.gdshaderinc"

const float STEP = 2.0 / 1023.0;       // mezzo scalino del buffer a 10 bit (barrow_lit)

uniform sampler2D mist_tex : filter_linear_mipmap, repeat_enable, hint_default_black;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float speck = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	ALBEDO = fog_bank(mist_tex, bank_point(v_world, CAMERA_POSITION_WORLD - v_world), deep_color) + (fract(speck + vec3(0.0, 0.33, 0.67)) - 0.5) * STEP;
}
