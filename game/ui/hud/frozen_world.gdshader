shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Il mondo dietro i pannelli (hud.gd → _snapshot): l'ultimo fotogramma sfocato e schiarito, disegnato una volta sola in una
// texture piccola. Una griglia di TAPS × TAPS letture coi pesi di una gaussiana; il filtro lineare fa il resto ingrandendola.

const int TAPS = 13;
const float SIGMA = 2.8;               // quanto sfoca, in pixel della texture piccola
const float STEP = 0.9;

uniform sampler2D frame : filter_linear, repeat_disable;

void fragment() {
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int y = 0; y < TAPS; y++) {
		for (int x = 0; x < TAPS; x++) {
			vec2 off = (vec2(float(x), float(y)) - float(TAPS - 1) * 0.5) * STEP;
			float w = exp(-dot(off, off) / (2.0 * SIGMA * SIGMA));
			sum += textureLod(frame, UV + off * SCREEN_PIXEL_SIZE, 0.0).rgb * w;
			weight += w;
		}
	}
	vec3 c = sum / weight;
	COLOR = vec4(c / (c + 0.35) * 1.1, 1.0);   // le notti si alzano, la neve non brucia
}
