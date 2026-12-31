shader_type spatial;
// Incisione sulla pietra dei tumuli (segni, fasce a catena, cerchio della sala): un piano appena sopra la pietra che ne disegna
// solo il solco, scuro dentro e chiaro sul bordo in basso. `glow` per istanza: il segno si accende (soluzione, porta aperta), tanto quanto
// dice il rosso della texture (bianca, tranne lo stampo del Fabbro che ha la crosta). La luce è quella della mappa dei fuochi, come per la
// pietra di sotto (BarrowBake): con le luci vere il cerchio del re costava quanto mezzo pavimento.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

#include "barrow_wake.gdshaderinc"                                      // i segni di là aspettano la luce

const float MOST = 1.6;                                                 // la luce che nella mappa vale 1 (barrow_bake_fire)

uniform mediump sampler2D sign_tex : filter_linear_mipmap, repeat_enable;
uniform mediump sampler2D light_map : filter_linear, repeat_disable, hint_default_black;        // R luce a terra, G sul muro (BarrowBake)
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform mediump vec3 groove : source_color = vec3(0.035, 0.034, 0.04);
uniform mediump vec3 edge : source_color = vec3(0.62, 0.60, 0.56);
uniform mediump float depth = 0.85;
uniform vec2 repeat = vec2(1.0);
uniform vec3 torch_color : source_color = vec3(1.0, 0.56, 0.24);
uniform vec3 king_color : source_color = vec3(1.0, 0.56, 0.24);         // il fuoco della sala del re
uniform vec3 ambient_color : source_color = vec3(0.16, 0.20, 0.28);
uniform float king_from = -100000.0;                                    // dove comincia (barrow_dark)
uniform float stir = 1.0;
uniform vec2 aside = vec2(0.0);
instance uniform vec4 glow : source_color = vec4(1.0, 0.62, 0.25, 0.0);   // colore e forza
instance uniform float light = 0.5;                                       // quanta luce arriva lì (0–1)

instance uniform float stays = 0.0;                                       // 1 = sta su un pezzo che non si abbassa davanti al PG (lastre)
instance uniform float fill = 2.0;                                        // fin dove si è acceso, dall'alto del disegno (0–1): lo stampo che si riempie

global uniform vec3 player_pos;
varying vec2 v_uv;
varying vec2 v_map;
varying mediump float v_shown;
varying mediump float v_up;
varying mediump vec3 v_cold;
varying mediump vec3 v_warm;
varying flat mediump vec4 v_glow;                                       // i valori per istanza passano da qui: letti nel pixel costano una fila di accessi alla memoria
varying flat mediump vec2 v_how;                                        // luce, e fin dove si è acceso

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float hold = INSTANCE_CUSTOM.x;                                         // le fasce se ne vanno col loro muro (BarrowRoom.hold)
	float hide = hold < 1500.0 ? smoothstep(0.25, 0.7, world.z - hold - player_pos.z) : step(abs(world.z - aside.x), 12.0) * smoothstep(0.1, 0.9, aside.y * (hold < 2500.0 ? -1.0 : 1.0));
	hide *= smoothstep(0.3, 0.6, world.y) * (1.0 - stays);
	v_shown = 1.0 - max(hide, elsewhere(world.xz) ? 0.0 : 1.0 - smoothstep(0.0, 4.0, wake.z - distance(world.xz, wake.xy)));
	v_uv = UV * repeat;
	v_map = (world.xz + n.xz * 0.45 - map_rect.xy) * map_rect.zw;           // il muro legge la luce un passo dentro la stanza
	v_up = max(n.y, 0.0);
	v_glow = glow;
	v_how = vec2(light * 0.5, fill);
	v_cold = ambient_color * (1.1 * light);
	v_warm = mix(torch_color, king_color, step(world.z, king_from)) * (1.35 * MOST * stir * light);
}

void fragment() {
	mediump vec4 sign = texture(sign_tex, v_uv);
	mediump float cut = sign.a;
	mediump float lip = clamp(texture(sign_tex, v_uv - vec2(0.0, 0.012)).a - cut, 0.0, 1.0);
	mediump vec4 lamp = texture(light_map, v_map);
	mediump float power = mix(lamp.g, lamp.r, v_up);
	mediump vec3 shown = mix(groove, edge, lip) * (v_cold + v_warm * (power * power)) + edge * (lip * v_how.x);
	mediump float alpha = max(cut * depth, lip * 0.55);
	if (v_glow.a > 0.0) {                                                    // acceso: arde nel solco, e attorno un alone
		mediump float halo = textureLod(sign_tex, v_uv, 3.5).a;
		float past = (v_how.y - UV.y) * 9.0;
		mediump float come = smoothstep(0.0, 0.08, v_how.y - UV.y) * v_glow.a;
		shown += v_glow.rgb * (come * (1.0 + 2.0 * exp(-past * past)) * (cut * 1.5 * sign.r + halo * 0.35));
		alpha = max(alpha, halo * come * 0.5);
	}
	ALBEDO = shown;
	ALPHA = clamp(alpha, 0.0, 1.0) * v_shown;
}
