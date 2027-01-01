shader_type canvas_item;
// Quello che della luce di un tumulo non cambia mai (BarrowBake, passo 2), un rettangolo per stanza, dalle altezze viste dall'alto:
// R quanta luce fredda ci arriva (di lato e dall'alto, dalla stessa parte del sole di fuori), G il buio di contatto attorno alle cose,
// B lo stesso ma largo, per polvere e muschio che si raccolgono dove nessuno passa.
render_mode unshaded, blend_disabled;

#include "barrow_bake.gdshaderinc"

const vec2 COLD = vec2(-0.642, -0.767);        // verso la luce fredda, in pianta…
const float RISE = 1.2;                        // …e quanti metri sale ogni metro
const int WAYS = 12;

void fragment() {
	vec2 at = map_rect.xy + FRAGCOORD.xy * metre;
	float here = tall(at);
	float cold = 0.0;
	for (int lane = -1; lane <= 1; lane++) {   // tre raggi che si aprono: vicino alla cosa l'ombra è netta, lontano sfuma
		vec2 way = COLD + vec2(-COLD.y, COLD.x) * (0.16 * float(lane));
		float open = 1.0;
		for (int i = 0; i < 12; i++) {
			float far = 0.12 + (float(i) + 0.33 * float(lane + 1)) * 0.2;
			open = min(open, smoothstep(-0.25, 0.12, here + far * RISE - tall(at + way * far)));
		}
		cold += open / 3.0;
	}
	float close_by = 0.0;
	float around = 0.0;
	for (int k = 0; k < WAYS; k++) {
		float turn = (float(k) + 0.5) * 6.2831853 / float(WAYS);
		vec2 way = vec2(cos(turn), sin(turn));
		float steep = 0.0;
		for (int i = 0; i < 4; i++) {
			float far = 0.14 + 0.2 * float(i);
			steep = max(steep, (tall(at + way * far) - here - 0.03) / far * (1.0 - 0.2 * float(i)));
		}
		close_by += clamp(steep, 0.0, 1.6) / 1.6;
		around += clamp((max(tall(at + way * 0.75), tall(at + way * 1.35)) - here) * 1.2, 0.0, 1.0);
	}
	COLOR = vec4(cold, 1.0 - 0.95 * close_by / float(WAYS), 1.0 - around / float(WAYS), 1.0);
}
