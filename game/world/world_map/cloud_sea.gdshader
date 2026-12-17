shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Banco di nuvole basso attorno al plastico: piano orizzontale, alfa dal rumore che scorre piano, trasparente dentro
// l'ellisse `clear` (le zone) e pieno oltre, con lingue irregolari. Più strati a quote diverse = volume.
// Scartate le particelle (trasparenze sovrapposte: caro sulle GPU dei telefoni). Coordinate locali alla mappa del mondo.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 clear = vec2(42.0, 34.0);   // semiassi (m) dell'ellisse libera
uniform float scale = 0.02;              // ripetizioni del rumore per metro
uniform vec2 drift = vec2(0.5, 0.15);    // m/s
uniform float seed = 0.0;
uniform float density : hint_range(0.0, 1.0) = 1.0;
uniform vec3 top_color : source_color = vec3(0.96, 0.97, 0.98);
uniform vec3 shade_color : source_color = vec3(0.7, 0.75, 0.82);

varying vec2 q;

void vertex() {
	q = VERTEX.xz;
}

float cloud(vec2 at) {
	vec2 t = TIME * drift;
	float n1 = texture(noise_tex, (at - t) * scale + seed).r;
	float n2 = texture(noise_tex, (at - t * 1.4) * scale * 2.1 + seed * 1.7).r;
	float r = length(at / clear);
	float cover = smoothstep(0.9, 1.35, r + (n1 - 0.5) * 0.5);
	return cover * 1.4 + (n1 * 0.75 + n2 * 0.25 - 0.5) * 1.1;
}

void fragment() {
	float d = cloud(q);
	// rilievo finto: il lato verso il sole (in alto a sinistra) è chiaro, quello opposto in ombra
	float toward_sun = cloud(q + vec2(-2.5, -2.5));
	float light = clamp(0.7 + (d - toward_sun) * 2.5, 0.0, 1.0);
	ALBEDO = mix(shade_color, top_color, light);
	ALPHA = smoothstep(0.25, 0.75, d) * density;
}
