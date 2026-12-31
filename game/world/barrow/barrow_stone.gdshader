shader_type spatial;
// Pietra dei tumuli (docs/dungeon.md → «Come è fatta la luce»). Una sola per tutto il kit, senza UV e senza luci vere:
// - la trama si proietta dal mondo, sulla faccia che guarda il pezzo;
// - le torce ferme sono già cotte in due mappe viste dall'alto (BarrowLight): qui si leggono e basta, quante che siano;
// - per vertice restano solo l'alone del PG e al massimo tre fuochi che cambiano (trappole, bracieri che prendono);
// - i muri fra la camera e il PG si dissolvono da soli e ne resta il piede; le colonne restano intere (dietro c'è la sagoma del PG);
// - foschia bassa, umido, gelo e fuliggine stanno qui dentro: nessuno strato trasparente sopra il pavimento.
// Colori dei vertici dal kit (make_barrow_kit.py): R luce nella fessura, G tinta del blocco, B terra,
// A quando sta davanti al PG: 1 si abbassa, 0,5 resta com'è, 0 sparisce sotto il pavimento.
// UV (la scrive la stanza): x quanto arde da sotto (canale), col meno quanto è fonda l'acqua; y = 1 solo nebbia, quello che c'è sotto non si
// sa ancora. UV2: il centro dei pilastri; x = -1000 per il carbone dei bracieri.
render_mode unshaded, shadows_disabled, fog_disabled;

#include "barrow_dark.gdshaderinc"
#include "barrow_wake.gdshaderinc"

// Il 3D del renderer Mobile ha 10 bit lineari (0–2): negli scuri sono quattro livelli in tutto, e la pietra andava a chiazze viola e verdi.
// Una grana di mezzo scalino li fonde, sfasata nei tre colori: insieme si vedrebbe un tratteggio.
const float STEP = 2.0 / 1023.0;
const int LIVE = 3;

uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;   // RGB trama, A altezza
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mist_tex : filter_linear_mipmap, repeat_enable, hint_default_black;       // R, G: due nuvole diverse
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_white;   // R luce a terra, G sul muro, B contatto, A quanto si vede
uniform sampler2D way_map : filter_linear, repeat_disable, hint_default_black;     // RG verso del fuoco (XZ), B luna (sotto zero: lumini), A umido
uniform sampler2D ground_tex : source_color, filter_linear_mipmap, repeat_enable;           // terra e ghiaia delle terre (tools/barrow_ground_tex.py)
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);      // angolo e 1/misura (mondo XZ)
uniform float tile = 0.42;
uniform float ground_tile = 0.3;
uniform vec3 tint_a : source_color = vec3(0.47, 0.475, 0.475);        // stretti: fra un blocco e l'altro il valore cambia poco, come sui massi
uniform vec3 tint_b : source_color = vec3(0.525, 0.52, 0.50);
uniform vec3 earth_color = vec3(1.0);                  // tinta della terra: moltiplica la texture
uniform bool bare = false;                             // modello del gioco senza colori nei vertici (il baule): vale tutto in luce
uniform bool atlas = false;                            // arredi: UV sull'atlante (barrow_props_*), e B è brace invece che terra
uniform bool charred = false;                          // torcia: la brace è legna annerita con le crepe accese
uniform float gloss = 0.0;                             // ferro: riflette anche asciutto

uniform vec3 torch_color : source_color = vec3(1.0, 0.56, 0.24);
uniform vec3 king_color : source_color = vec3(1.0, 0.56, 0.24);      // il fuoco della sala del re
uniform vec3 hand_color : source_color = vec3(0.92, 0.82, 0.7);
uniform float hand_light = 0.4;
uniform vec3 ambient_color : source_color = vec3(0.16, 0.20, 0.28);
uniform vec3 shaft_color : source_color = vec3(0.55, 0.70, 1.0);
uniform vec3 glim_color : source_color = vec3(1.0, 0.68, 0.34);
uniform vec3 mist_color : source_color = vec3(0.35, 0.42, 0.50);
uniform float mist = 0.35;
uniform float damp = 0.4;
uniform vec3 cover_color : source_color = vec3(0.16, 0.19, 0.10);   // muschio, fuliggine, brina, melma: quello che ricopre la pietra
uniform float cover = 0.3;
uniform float glitter = 0.0;
uniform float exposure = 1.35;
uniform float night = 1.0;                             // prova «Buio»: meno di 1
uniform float asleep = 0.1;
uniform vec4 grow = vec4(0.0, 0.0, 1.0, 1.0);          // quello che ricopre la pietra cresce verso il re: z da cui comincia, 1/metri, quanto lì e quanto alla sua porta (BarrowRoom.grown)
uniform float stir = 1.0;                              // un segno del re: i fuochi si alzano o calano tutti insieme (BarrowOmen)

uniform vec4 live[3];              // xyz posizione, w forza (0 = spento)
uniform vec4 live_color[3];
uniform float cut_height = 0.42;
uniform float cut_z = -100000.0;                       // z del PG per la dissolvenza: a scatti di mezzo metro, così da fermo nessun pezzo resta a metà (BarrowLight)
uniform vec2 aside = vec2(0.0);                        // il PG è entrato in una stanza di lato: z del passaggio, e quanto (−1 a ovest, 1 a est)

global uniform vec3 player_pos;

varying vec3 v_world;
varying vec3 v_normal;
varying vec3 v_light;
varying vec3 v_dir;
varying vec3 v_view;
varying vec4 v_mix;                // x taglio, y tremolio e sveglia, z ambiente, w altezza 0–1
varying vec2 v_map;
varying vec2 v_open;               // x 0 = la stanza dietro la porta che si sta aprendo, dove la luce non è ancora arrivata · y metri dentro quello che non si vede (unknown_in)
varying vec4 v_fire;               // rgb colore del fuoco qui, w a che altezza brucia
varying vec2 v_gone;                // x quanto si è dissolto, y sotto quale altezza resta
varying vec4 v_top;                // x buio in cima ai muri, y contatto in basso (meno = al piede non più scuro di così), z 1 = carbone di un braciere, w quanto arde da sotto (canale)

void vertex() {
	if (bare) {
		COLOR = vec4(1.0, 0.5, 0.0, 0.5);
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float cuts = abs(COLOR.a - 0.5) > 0.25 ? 1.0 : 0.0;
	float limit = COLOR.a < 0.25 ? -1.3 : cut_height + 0.09 * (sin(world.x * 4.3 + world.z * 6.1) + sin(world.z * 3.7 - world.x * 2.9));       // il piede che resta è a gobbe, non segato
	float way_side = UV2.y > 15000.0 ? 1.0 : UV2.y > 7500.0 ? -1.0 : 0.0;                   // accanto al passaggio di una stanza di lato (BarrowRoom.ASIDE)
	vec2 pin = UV2 == vec2(0.0) ? world.xz : (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y - (15000.0 + 5000.0 * way_side) * abs(way_side), 1.0)).xz;
	float near = smoothstep(0.25, 0.75, round(pin.y * 2.0) * 0.5 - cut_z);                 // i perni stanno ogni mezzo metro, come le fermate di cut_z
	near = cuts * (way_side == 0.0 ? near : smoothstep(0.1, 0.9, aside.y * way_side) * step(abs(pin.y - aside.x), 3.0));
	// si dissolve a puntini (fragment) senza muoversi; la cima si abbassa solo quando ormai non si vede più: mai pietre schiacciate
	v_gone = vec2(near, limit);
	bool gone = (atlas || gloss > 0.0) && COLOR.a < 0.25;               // appeso al muro: non lascia niente. Schiacciato sulla roccia era un rametto nero
	float y = near > 0.995 && !gone ? min(world.y, limit + max(world.y - limit, 0.0) * 0.003) : world.y;    // non proprio in piano: le facce schiacciate si litigavano a righe
	vec4 blend;
	blend.x = clamp((world.y - y) * 3.0, 0.0, 1.0);
	VERTEX.y += (y - world.y) / length(MODEL_MATRIX[1].xyz);
	world.y = y;
	v_world = world;
	vec2 inside = n.xz * 0.45;                                          // il muro legge la luce un passo dentro la stanza
	if (blend.x > 0.0) {                                                // il moncone si guarda da sopra: con la faccia di prima la trama si stirava in venature di legno, e la torcia lo accendeva come un muro
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), blend.x) + vec3(0.0, 0.001, 0.0));
		inside *= 1.0 - blend.x;
	}
	v_normal = n;
	v_view = INV_VIEW_MATRIX[3].xyz - world;
	vec2 read = world.xz;
	if (UV2.y < -7000.0) {                                              // sperone (BarrowRoom.ALONE): dentro la roccia sarebbe tutto nero, e legge un passo dentro la stanza
		float side = UV2.y < -13000.0 ? 1.0 : -1.0;
		float out_by = (world.x - pin.x) * side;
		read.x = pin.x + side * max(out_by, -out_by * 0.2);
	}
	v_map = (read + inside - map_rect.xy) * map_rect.zw;
	float up = max(n.y, 0.0);
	blend.w = clamp(world.y / 1.8, 0.0, 1.0) * (1.0 - up * 0.6 * (1.0 - smoothstep(1.0, 2.0, world.y)));
	v_top = vec4(1.0 - smoothstep(2.3, 2.75, world.y) * (1.0 - up) * 0.8,
			UV2.y < -7000.0 ? 2.4 : UV2.y < -5500.0 || abs(UV2.y + 2000.0) < 300.0 ? -0.6 : mix(mix(0.45, 1.0, smoothstep(0.0, 0.7, world.y)), 1.0, up),          // sperone: dà alla camera solo facce in ombra · masso, o cosa stesa a terra (BarrowRoom.SQUAT, LOW)
			UV2.x < -500.0 ? 1.0 : 0.0,
			atlas || bare ? 0.0 : UV.x);

	float king = in_his_hall(world.xz);
	v_fire = vec4(mix(torch_color, king_color, king), mix(2.6, 1.3, king));
	float place = world.x * 0.31 + world.z * 0.23;                         // le torce non tremano tutte insieme (stesso conto in barrow_air)
	float flicker = 1.0 + 0.07 * sin(TIME * 1.9 + place * 2.0) + 0.05 * sin(TIME * 7.3 + place) + 0.04 * sin(TIME * 12.1 - place * 1.7);
	float lit = elsewhere(world.xz) ? 1.0 : mix(asleep, 1.0, smoothstep(0.0, 3.5, wake.z - distance(world.xz, wake.xy)));
	blend.y = flicker * lit * night * stir;
	v_open = vec2(elsewhere(world.xz) ? 1.0 : smoothstep(0.0, 4.0, wake.z - distance(world.xz, wake.xy)), unknown_in(world.xz));     // nemmeno la luna: si comincia dal nero

	vec3 to_hand = player_pos + vec3(0.0, 1.6, 0.0) - world;
	float h2 = dot(to_hand, to_hand);
	vec3 hl = to_hand / sqrt(h2 + 0.01);
	float hand = hand_light * pow(max(0.0, 1.0 - h2 / 42.0), 2.0) / (0.75 + h2 * 0.1);
	v_light = hand_color * hand * (0.4 + 0.6 * max(dot(n, hl), 0.0));
	v_dir = hl * hand;
	blend.z = mix(1.0, 0.4, smoothstep(30.0, 170.0, h2));               // lontano dal PG anche il buio è più buio
	blend.z *= UV2.y < -4000.0 || way_side != 0.0 ? 2.2 : 1.0;          // roccia alta che resta sempre intera: senza foschia davanti era una sagoma nera
	for (int i = 0; i < LIVE; i++) {
		if (live[i].w > 0.0) {
			vec3 to = live[i].xyz - world;
			float d2 = dot(to, to);
			vec3 l = to / sqrt(d2 + 0.01);
			float reach = live[i].w * pow(max(0.0, 1.0 - d2 / 56.0), 2.0) / (0.7 + d2 * 0.3);
			v_light += live_color[i].rgb * reach * (0.35 + 0.65 * max(dot(n, l), 0.0));
			v_dir += l * reach;
		}
	}
	v_mix = blend;
}

void fragment() {
	float speck = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (v_gone.x > 0.0 && v_world.y > v_gone.y + 0.01 && speck < v_gone.x * 1.15) {          // oltre 1: di una catena quasi sparita restavano i puntini
		discard;
	}
	vec3 an = abs(cross(dFdx(v_world), dFdy(v_world)));                // la faccia vera del triangolo: con le normali smussate, sui massi inclinati la trama si stirava in venature
	vec2 uv;
	vec3 tangent;
	vec3 binormal;
	if (an.y > an.x && an.y > an.z) {
		uv = v_world.xz;
		tangent = vec3(1.0, 0.0, 0.0);
		binormal = vec3(0.0, 0.0, -1.0);
	} else if (an.x > an.z) {
		uv = vec2(v_world.z, -v_world.y);
		tangent = vec3(0.0, 0.0, 1.0);
		binormal = vec3(0.0, 1.0, 0.0);
	} else {
		uv = vec2(v_world.x, -v_world.y);
		tangent = vec3(1.0, 0.0, 0.0);
		binormal = vec3(0.0, 1.0, 0.0);
	}
	float cap = atlas ? 0.0 : smoothstep(0.5, 0.95, v_mix.x);          // sopra un moncone: una pietra sola, non le facce dei blocchi una sull'altra
	uv = atlas ? UV : uv * tile + vec2(COLOR.g * 3.7, COLOR.g * 1.9) * step(cap, 0.0);        // ogni blocco pesca un altro pezzo di trama
	vec4 stone = texture(stone_tex, uv);
	vec2 bump = texture(stone_normal, uv).xy * 2.0 - 1.0;
	vec4 lamp = texture(light_map, v_map);
	vec4 way = texture(way_map, v_map);
	float foot = max(lamp.b, -v_top.y);                                 // un masso si prendeva tutto il buio del suo stesso piede: una sagoma nera
	float up = max(v_normal.y, 0.0);
	float grain = bare ? 0.0 : stone.a - 0.5;
	if (!atlas && gloss == 0.0 && COLOR.a < 0.25 && COLOR.r < 0.42 * texture(mist_tex, v_world.xz * 0.31).r - 0.02) {     // la cima dei muri finisce a gobbe, non dritta: dietro c'è il vuoto (BarrowRift)
		discard;
	}
	// terra e ghiaia: salgono sull'orlo delle lastre sfrangiate dalla trama, mai con un taglio netto
	float soil = atlas ? v_mix.x : smoothstep(0.38, 0.62, COLOR.b * (1.0 - cap) - grain * 0.9);

	// umido: macchie grandi, più scure e più lisce; il pavimento smette di essere la stessa lastra ripetuta
	float brim = max(-v_top.w, 0.0) * (1.0 - grain * 1.3);               // una pozza riempie prima le conche della terra: il bordo è suo, non della mesh
	float still = smoothstep(0.4, 0.47, brim);                          // acqua ferma, o ghiaccio
	float his = mix(1.0, mix(grow.z, grow.w, clamp((grow.x - v_world.z) * grow.y, 0.0, 1.0)), max(smoothstep(0.0, 3.0, v_world.z - king_from), smoothstep(0.0, 2.0, abs(v_world.x - king_at.x) - king_at.y)));       // la sua sala è com'è
	float wet = min(damp * his, 1.0) * smoothstep(0.62 - damp * 0.35, 0.78 - damp * 0.35, way.a - grain * 0.35) * (0.35 + 0.65 * up);
	wet = max(wet, max(still, smoothstep(0.06, 0.4, brim)));
	vec3 n = normalize(v_normal + (tangent * bump.x + binormal * bump.y) * (0.9 - wet * 0.65 - still * 0.2) * (atlas ? 1.0 : 1.0 - soil * 0.7));
	float water = glitter > 0.0 ? 0.0 : still;
	if (water > 0.0) {                                                  // acqua nera: increspata appena, il riflesso si spezza e si muove; liscia era una macchia piatta
		vec2 wave = textureLod(mist_tex, v_world.xz * vec2(0.3, 0.55) + TIME * vec2(0.012, -0.009), 2.5).rg + textureLod(mist_tex, v_world.zx * 0.8 - TIME * vec2(0.014, 0.017), 2.5).gr - 0.95;
		n = normalize(mix(n, v_normal, water * 0.8) + (tangent * wave.x + binormal * wave.y) * 0.3 * water);
	}
	vec3 color = stone.rgb * mix(tint_a, tint_b, mix(COLOR.g, 0.3, cap)) * (atlas ? 2.0 : mix(1.65, 1.95, way.a));
	float dip = grain;                                                  // le conche, dove si posa quello che ricopre: della pietra, o della terra dove c'è terra
	if (atlas) {
		color = mix(color, vec3(0.033, 0.023, 0.015) * (0.95 + grain), soil);
	} else {
		vec4 ground = texture(ground_tex, (an.y > 0.5 ? v_world.xz : uv) * ground_tile);       // RGB colore, A altezza
		color = mix(color, ground.rgb * earth_color, soil);
		dip = mix(grain, ground.a - 0.5, soil);
	}
	float coat = min(cover * his, 1.0) * (atlas ? 0.35 : 1.0) * smoothstep(0.5, 0.74, (1.0 - way.a) * 0.75 + up * 0.2 + (1.0 - foot) * 0.45 + COLOR.b * (atlas ? 0.0 : 0.12) - dip * 0.75 + (his - 1.0) * 0.14) * (1.0 - soil * 0.5);       // nelle crepe e nei giunti prima che sulle facce: ci arriva vicino al re
	if (!atlas && COLOR.a < 0.75) {                                     // i detriti: quanto ce n'è addosso lo dice il pezzo (alfa da 0,5 a 0,7, tools/blender/barrow_kit/litter.py)
		coat = max(coat, 0.85 * smoothstep(0.25, 0.75, clamp((COLOR.a - 0.5) * 5.0, 0.0, 1.0) - dip * 0.9));
	}
	color = mix(color, cover_color * (1.0 + dip * 0.8), coat);
	color *= 1.0 - wet * 0.3 - still * 0.6;
	if (glitter > 0.0 && brim > 0.0) {                                  // gelata: scura e profonda, coi veli, l'orlo di brina e le crepe della terra in bianco
		float veil = texture(mist_tex, v_world.xz * 0.23).r;
		float crack = 1.0 - smoothstep(0.045, 0.092, dot(texture(ground_tex, v_world.xz * 0.21).rgb, vec3(0.3, 0.59, 0.11)));
		vec3 ice = mix(mix(vec3(0.04, 0.085, 0.115), vec3(0.13, 0.21, 0.26), veil), vec3(0.68, 0.80, 0.86), crack * 0.85);
		color = mix(color, cover_color * (0.35 + stone.a * 0.5), smoothstep(0.1, 0.4, brim) * 0.35);
		color = mix(color, ice, still);
	}
	color = mix(color, vec3(0.03, 0.026, 0.024) * (0.5 + stone.a), v_top.z);      // carbone, finché non brucia

	// luce: le torce cotte, l'alone del PG, il freddo che scende dalle crepe
	float drop = v_world.y - v_fire.w;
	float halo = lamp.g / (1.0 + 0.15 * lamp.g * drop * drop);          // sul muro la luce è tonda attorno al fuoco
	float power = mix(lamp.r, halo, max(v_mix.w, 1.0 - up)) * v_mix.y * v_top.x;
	power = power / (1.0 + power * 0.62);                               // vicino al fuoco non sbianca
	vec3 static_way = vec3(way.x, mix(clamp(-drop, -0.8, 0.8), 0.75, up), way.y) + v_normal * (0.3 * (1.0 - up));    // radente sul muro
	vec3 dir = normalize(static_way * (power + 0.02) + v_dir);
	float face = 0.42 + 0.78 * max(dot(n, dir), 0.0);
	// il colore del fuoco sta vicino al fuoco: più in là la luce si spegne verso il grigio della pietra, e il PG in cuoio stacca dal pavimento
	vec3 faded = mix(v_fire.rgb, vec3(dot(v_fire.rgb, vec3(0.3, 0.59, 0.11))), 0.75) * vec3(0.72, 0.78, 0.88);
	vec3 warm = mix(faded, v_fire.rgb, smoothstep(0.5, 1.3, power)) * power;
	vec3 light = (warm + v_light) * face;
	vec3 other = shaft_color * max(way.b, 0.0) + glim_color * max(-way.b, 0.0) * v_mix.y;      // luna, o lumini (con il meno)
	light += other * (0.35 + 0.65 * max(n.y, 0.0));
	light += ambient_color * v_mix.z * (0.6 + 0.4 * n.y);
	float dark = mix(COLOR.r, 0.9, cap) * mix(foot, 1.0, max(smoothstep(0.6, 1.8, v_world.y) * 0.7, v_mix.x)) * (v_top.y < 0.0 ? 1.0 : v_top.y < 1.5 ? v_top.y : mix(v_top.y, 1.0, smoothstep(0.3, 0.8, power)));       // uno sperone accanto a un braciere sbiancava
	vec3 shown = color * light * dark;

	// riflesso bagnato (e ferro): la torcia si specchia dove è umido
	vec3 middle = normalize(dir + normalize(v_view));
	float shine = max(dot(n, middle), 0.0);
	shine *= shine; shine *= shine; shine *= shine; shine *= shine;       // ^16
	shine = mix(shine, shine * shine * shine, water);
	shown += (warm + v_light * 0.6 + other * 0.6) * (shine * (wet * mix(0.12, 0.225 - 0.08 * water, still) + gloss + coat * glitter * 0.5) * dark);
	if (glitter > 0.0) {                                                  // brina: puntini che si accendono camminando
		vec2 cell = floor((atlas ? v_world.xz * tile + v_world.y : uv) * 90.0);
		float spark = fract(sin(dot(cell, vec2(127.1, 311.7)) + dot(v_view.xz, vec2(0.9, 0.7)) * 0.35) * 437.585);
		shown += (warm + v_light + other + shaft_color * 0.12) * smoothstep(0.985, 1.0, spark) * coat * glitter * 1.6;
	}

	// foschia bassa: due nuvole che scorrono, più fitta negli angoli, mai sopra il ginocchio
	float low = exp(-max(v_world.y, 0.0) * 3.0) * (1.0 - v_mix.x);
	float puff = texture(mist_tex, v_world.xz * 0.085 + vec2(TIME * 0.012, TIME * 0.007)).r * texture(mist_tex, v_world.xz * 0.13 - vec2(TIME * 0.016, -TIME * 0.009)).g;
	float haze = clamp(mist * low * (0.25 + 1.5 * (1.0 - lamp.b) + 0.4 * way.a) * puff * 3.2, 0.0, 0.8);
	shown = mix(shown, mist_color * (ambient_color * 1.6 * v_mix.z + warm * 0.5 + v_light * 0.35 + other * 0.5), haze);

	shown += still * ambient_color * v_mix.z * (0.05 + 0.1 * puff);        // acqua ferma lontano dai fuochi: un velo, o sembra una buca

	shown += v_fire.rgb * v_fire.rgb * (max(v_top.w, 0.0) * v_top.w * lamp.r * smoothstep(0.7, 1.6, lamp.r) * (0.25 + 1.3 * stone.a) * v_mix.y);        // la parete di un canale: non basta una torcia, ci vuole il metallo

	// bordo: verso la camera e fuori dai muri la pietra si perde nel buio, a chiazze
	float seen = smoothstep(0.04, 0.85, lamp.a * (1.0 + (1.0 - lamp.a) * (grain * 1.1 + (way.a - 0.5) * 0.9))) * (1.0 - cap * 0.45);
	shown *= mix(1.0, 0.6, v_mix.x) * exposure;
	shown = mix(atlas ? shown * 0.15 : unlit_rock(stone, v_normal, ambient_color, v_world.xz) * exposure, shown, seen);
	float hot = mix(atlas ? COLOR.b : 0.0, 0.3 + 0.7 * COLOR.g, v_top.z);
	hot *= v_top.z < 0.5 ? 1.0 : clamp(power * 0.8 + length(v_light) - 0.45, 0.0, 1.0);            // un braciere spento non brilla
	if (charred) {    // la testa della torcia: legna annerita, crepe più rosse della fiamma che si accendono e si spengono a chiazze
		float crack = 1.0 - smoothstep(0.25, 0.62, stone.a);
		float breath = 0.5 + 0.5 * sin(TIME * 1.3 + dot(v_world, vec3(11.0, 17.0, 13.0)) + stone.a * 5.0) * sin(TIME * 0.47 + dot(v_world, vec3(5.0, -9.0, 7.0)));
		shown *= 1.0 - 0.9 * hot;
		shown += v_fire.rgb * v_fire.rgb * hot * hot * (0.08 + crack * (0.35 + 1.1 * breath)) * v_mix.y;
	} else if (atlas) {      // brace che cova sotto la crosta: più rossa della fiamma, e respira piano
		shown *= 1.0 - 0.75 * hot;
		shown += v_fire.rgb * v_fire.rgb * hot * (0.35 + 0.5 * stone.a) * v_mix.y * (0.85 + 0.2 * sin(TIME * 1.3 + v_world.x * 0.9 + v_world.z * 1.7));
	} else {
		shown += v_fire.rgb * hot * (0.4 + 0.9 * stone.a) * v_mix.y * 1.3;                 // braci
	}
	float known = v_open.x * (v_open.y < 0.1 ? 1.0 : 1.0 - smoothstep(0.0, 1.6, v_open.y)) * (atlas ? 1.0 : 1.0 - UV.y);
	if (known < 1.0) {
		shown = mix(fog_bank(mist_tex, bank_point(v_world, v_view), deep_color), shown, known);
	}
	ALBEDO = shown + (fract(speck + vec3(0.0, 0.33, 0.67)) - 0.5) * STEP;
}
