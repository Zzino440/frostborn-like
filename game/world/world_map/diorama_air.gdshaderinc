// L'aria del plastico: le stesse nuvole fanno ombra su suolo, boschi e modellini, tutte insieme e nello stesso punto.
uniform sampler2D smoke : hint_default_black, repeat_enable, filter_linear_mipmap;   // air_fog_bank_v01.png: R spessore, G luce (tools/fog_tex.py)

const vec2 AIR = vec2(0.92, 0.39);       // da che parte va il vento, come il nodo Wind della mappa
const float CLOUD_SPAN = 95.0;           // m per ripetizione
const float CLOUD_SPEED = 1.1;           // m/s
const float CLOUD_SHADE = 0.60;          // luce che resta sotto una nuvola

float cloud_shade(vec2 at) {
	return mix(1.0, CLOUD_SHADE, smoothstep(0.52, 0.78, textureLod(smoke, (at - AIR * TIME * CLOUD_SPEED) / CLOUD_SPAN, 2.0).r));
}
