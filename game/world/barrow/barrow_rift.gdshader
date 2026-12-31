shader_type spatial;
// La spaccatura attorno alle stanze dei tumuli (BarrowRift): roccia al buio, la luce dei fuochi che trabocca dal bordo basso, due veli di
// nebbia a due quote, lumini, e in fondo metallo, ghiaccio o acqua nera. Veli, lumini e fondo non sono piani trasparenti: si trova dove
// lo sguardo li buca, quindi scorrono davanti alla roccia mentre si cammina e non costano uno strato. Nessuna luce vera.
// Colori dei vertici come il kit: R luce nella fessura, G quale pezzo di trama. UV: x luce che trabocca, y metri dal pavimento (/ 20).
render_mode unshaded, shadows_disabled, fog_disabled;

#include "barrow_dark.gdshaderinc"
#include "barrow_wake.gdshaderinc"

const float STEP = 2.0 / 1023.0;       // mezzo scalino del buffer a 10 bit (barrow_lit)
const float ROOM = 3.4;                // metri fra un lumino e l'altro

uniform mediump sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform mediump sampler2D mist_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 torch_color : source_color = vec3(1.0, 0.56, 0.24);
uniform vec3 ambient_color : source_color = vec3(0.16, 0.20, 0.28);
uniform float deep_mist = 0.7;                                         // quanta nebbia
uniform vec4 deep_glow : source_color = vec4(1.0, 0.4, 0.1, 0.0);      // quello che fa luce in fondo; alfa = quanta
uniform vec4 pool_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);     // il fondo: metallo, ghiaccio, acqua; alfa 0 = non se ne vede
uniform float pool_deep = 6.5;
uniform vec4 lights_color : source_color = vec4(1.0, 0.7, 0.4, 0.0);   // lumini; alfa = quanti (0 = nessuno)
uniform vec4 lights = vec4(2.4, 0.1, 0.0, 0.0);                        // quota, raggio, m/s verso nord, 1 = a coppie: occhi
uniform float exposure = 1.35;
uniform float night = 1.0;
uniform float stir = 1.0;

varying vec3 v_world;
varying vec3 v_normal;
varying vec3 v_view;
varying mediump vec3 v_cold;           // la roccia che nessun fuoco raggiunge (barrow_dark), qui
varying mediump vec3 v_warm;           // il fuoco che trabocca dal bordo delle stanze
varying mediump vec2 v_how;            // x quanto tremolano i fuochi · y quanto si conosce di qui

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = NORMAL;
	v_view = INV_VIEW_MATRIX[3].xyz - v_world;
	float place = v_world.x * 0.31 + v_world.z * 0.23;
	v_how.x = (1.0 + 0.07 * sin(TIME * 1.9 + place * 2.0) + 0.05 * sin(TIME * 7.3 + place)) * night * stir;
	v_cold = mix(ambient_color, deep_color, 0.55) * (mix(1.0, king_dark, in_his_hall(v_world.xz)) * (0.25 + 0.75 * COLOR.r));
	v_warm = mix(vec3(dot(torch_color, vec3(0.3, 0.59, 0.11))) * vec3(0.95, 0.9, 0.85), torch_color, 0.35) * (UV.x * 0.42 * v_how.x);
	// il banco di nebbia si sfuma su tre metri e più: basta un punto per vertice, dove lo sguardo lo passa
	vec2 at = bank_point(v_world, v_view);
	v_how.y = (1.0 - smoothstep(-1.4, 1.6, unknown_in(at))) * (elsewhere(at) ? 1.0 : smoothstep(0.0, 4.0, wake.z - distance(at, wake.xy)));
}

// Uno ogni tanto fra le caselle di un piano: si accende e si spegne, e se cammina vanno tutti dalla stessa parte.
float lit_dots(vec2 at) {
	at.y += TIME * lights.z;
	vec2 id = floor(at / ROOM);
	vec3 draw = fract(id.xyx * vec3(0.1031, 0.1030, 0.0973));                       // a caso, senza seni: sul telefono costano
	draw += dot(draw, draw.yxz + 33.33);
	draw = fract((draw.xxy + draw.yzz) * draw.zyx);
	vec2 off = (at - (id + 0.2 + 0.6 * draw.xy) * ROOM) * vec2(1.0, 0.77);          // visto dall'alto un tondo a terra si schiaccia
	off.x = mix(off.x, abs(off.x) - 0.1, lights.w);
	float d = dot(off, off) / (lights.y * lights.y);
	float breath = sin(TIME * (0.35 + 0.4 * draw.x) + draw.y * 40.0);
	breath = mix(0.75 + 0.25 * breath, smoothstep(0.1, 0.25, breath) * step(0.02, fract(TIME * (0.21 + 0.1 * draw.y) + draw.x)), lights.w);     // gli occhi si aprono, guardano, sbattono
	float all = lights.w * clamp((1.0 - stir) * 3.0, 0.0, 1.0);                     // passa la muta: quelli chiusi si aprono, e ce n'è di più
	breath = mix(breath, 1.0, all);
	return step(draw.z, lights_color.a * (1.0 + 1.2 * all)) * breath * (0.4 + 0.6 * draw.y) * (exp(-d * 6.0) + 0.13 * exp(-d * 0.35) * (1.0 - lights.w));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(v_world), dFdy(v_world)));            // la faccia vera, non quella fra un punto e l'altro: la trama non si stira
	n *= sign(dot(n, v_view));
	vec3 an = abs(n);
	vec2 uv = an.y > max(an.x, an.z) ? v_world.xz : an.x > an.z ? v_world.zy : v_world.xy;
	mediump vec4 stone = texture(stone_tex, uv * 0.24 + vec2(COLOR.g * 0.7, 0.0));
	float down = max(-v_world.y, 0.0);
	mediump vec3 face = normalize(n + v_normal);

	mediump vec3 rock = stone.rgb * ((0.35 + 1.1 * stone.a) * (0.34 + 0.5 * max(dot(face, vec3(-0.32, 0.86, 0.4)), 0.0)) * v_cold + (0.3 + stone.a) * v_warm);
	rock += stone.rgb * (0.4 + stone.a) * deep_glow.rgb * (deep_glow.a * v_how.x * (1.0 - 0.6 * max(face.y, 0.0)) * smoothstep(0.5, 8.0, down));

	vec2 ray = v_view.xz / v_view.y;
	mediump float cloud = texture(mist_tex, (v_world.xz - ray * (2.4 + v_world.y)) * 0.050 + TIME * vec2(0.0065, 0.0040)).r;
	mediump float under = texture(mist_tex, (v_world.xz - ray * (5.6 + v_world.y)) * 0.037 - TIME * vec2(0.0048, -0.0031)).g;
	if (pool_color.a > 0.0 && down > pool_deep) {
		vec2 at = v_world.xz - ray * (pool_deep + v_world.y);
		mediump float crust = texture(stone_tex, at * 0.10 + TIME * vec2(0.0035, -0.0060) * deep_glow.a).a;
		mediump float still = texture(mist_tex, at * 0.09 + TIME * 0.006).g;
		mediump float hot = smoothstep(0.32, 0.08, crust + 0.6 * (still - 0.40));
		rock = pool_color.rgb * (0.4 + crust + 1.2 * smoothstep(0.55, 0.85, still)) + deep_glow.rgb * mix(deep_glow.rgb, vec3(1.25), hot * hot * 0.5) * (deep_glow.a * 2.2 * v_how.x * hot);
		down = pool_deep;
	}
	mediump float veil = smoothstep(0.30, 0.95, cloud) * 0.6 * smoothstep(0.0, 1.8, down - 2.4);
	veil = mix(veil, 1.0, smoothstep(0.15, 0.80, under) * 0.8 * smoothstep(0.0, 2.2, down - 5.6));
	veil = mix(veil, 1.0, 1.0 - exp(-down * 0.11)) * deep_mist;
	mediump vec3 fog = deep_color * (0.25 + 1.8 * cloud * under + 0.25 * under) + deep_glow.rgb * (deep_glow.a * 0.12 * v_how.x * under * smoothstep(2.0, 7.0, down));
	mediump vec3 shown = mix(rock * exposure, fog, veil);
	if (lights_color.a > 0.0 && down > lights.x) {
		shown += lights_color.rgb * (lit_dots(v_world.xz - ray * (lights.x + v_world.y)) * smoothstep(0.0, 0.8, down - lights.x));
	}
	shown *= 1.0 - smoothstep(5.0, 18.0, UV.y * 20.0);
	if (v_how.y < 1.0) {
		shown = mix(fog_bank(mist_tex, bank_point(v_world, v_view), deep_color), shown, v_how.y);
	}
	float speck = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	ALBEDO = shown + (fract(speck + vec3(0.0, 0.33, 0.67)) - 0.5) * STEP;
}
