shader_type canvas_item;
// La luce dei fuochi di un tumulo (BarrowBake, passo 3), un rettangolo per stanza: si ridisegna solo quando un fuoco cambia.
// Per ogni punto e ogni fuoco vicino cinque raggi, larghi quanto la fiamma, camminano sulle altezze: chi ne incontra una più alta di lui si
// ferma. Due luci dagli stessi passi: R quella che arriva a terra (o sulla cima della cosa che c'è lì), G quella ad altezza d'uomo, per i
// muri e i fianchi. Tutte e due come radice, che negli scuri tiene più scalini. B e A le ricopia dal passo prima: freddo e contatto.
render_mode unshaded, blend_disabled;

#include "barrow_bake.gdshaderinc"

const int FIRES = 24;                  // BarrowBake.FIRES
const float REACH = 7.6;               // BarrowLight.REACH
const float MOST = 1.6;                // la luce che vale 1 (barrow_lit), già smorzata: vicino al fuoco non sbianca
const int LANES = 5;
const int STEPS = 14;
const float WIDE = 0.17;               // metà fiamma: più è larga, più le ombre sfumano
const float CHEST = 1.35;

uniform sampler2D still_map : filter_nearest, repeat_disable;
uniform int many = 0;
uniform vec4 fires[24];                // xyz (mondo), w forza

void fragment() {
	vec2 at = map_rect.xy + FRAGCOORD.xy * metre;
	float here = tall(at);
	float low = 0.0;
	float high = 0.0;
	for (int k = 0; k < many; k++) {
		vec4 fire = fires[k];
		vec2 to = fire.xz - at;
		float flat_two = dot(to, to);
		if (flat_two > REACH * REACH) {
			continue;
		}
		float fade = 1.0 - flat_two / (REACH * REACH);
		fade *= fade * fire.w;
		float far = sqrt(flat_two);
		vec2 side = vec2(-to.y, to.x) / max(far, 0.01) * WIDE;
		float start = min(0.12 / max(far, 0.01), 1.0);
		float hold = mix(0.34, 0.95, smoothstep(0.5, 1.5, tall(fire.xz)));
		float end = max(1.0 - hold / max(far, 0.01), start);           // la cosa che regge il fuoco non gli fa ombra: una coppa è stretta, le fornaci del Fabbro no
		float open_low = 0.0;
		float open_high = 0.0;
		for (int lane = 0; lane < LANES; lane++) {
			vec2 way = to + side * (float(lane) - 2.0) * 0.5;
			float a = 1.0;
			float b = 1.0;
			for (int i = 0; i < STEPS; i++) {
				float t = mix(start, end, (float(i) + (float(lane) + 0.5) / float(LANES)) / float(STEPS));
				float rock = tall(at + way * t);
				a = min(a, smoothstep(-0.18, 0.1, mix(here + 0.04, fire.y, t) - rock));
				b = min(b, smoothstep(-0.18, 0.1, mix(max(here, CHEST), max(fire.y, CHEST), t) - rock));
			}
			open_low += a;
			open_high += b;
		}
		fade /= float(LANES);
		low += fade * open_low * 1.35 / pow(1.0 + flat_two * 0.2, 1.5) * smoothstep(-0.2, 0.5, fire.y - here);
		high += fade * open_high * 1.15 / (0.5 + flat_two * 0.3);
	}
	vec4 still = texture(still_map, (at - map_rect.xy) * map_rect.zw);
	float speck = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) - 0.5;
	vec2 light = vec2(low, high);
	COLOR = vec4(sqrt(light / (1.0 + light * 0.62) / MOST) + speck / 255.0, still.r, still.g);
}
