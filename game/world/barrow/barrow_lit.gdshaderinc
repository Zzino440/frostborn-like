// La pietra e gli arredi dei tumuli (docs/dungeon.md → «Come è fatta la luce»): lo stesso conto per tutti, un file per ogni cosa da
// disegnare, così ognuna paga solo il suo. Chi include dice che cos'è:
//   GROUND   il pavimento: si guarda sempre da sopra e non sparisce mai
//   POOL     acqua ferma o ghiaccio, in una conca di terra (BarrowRoom.add_puddle)
//   ATLAS    arredi: le UV sono sull'atlante (barrow_props_*), e B è brace invece che terra
//   GLOSSY   ferro: riflette anche asciutto
//   BARE     modello del gioco senza colori nei vertici (il baule)
//   HANGS    pezzi appesi (ferro, arredi): davanti al PG spariscono senza lasciare il piede
//   PLAIN, WHOLE   per la sonda delle prestazioni (PerfProbe): un colore solo, e senza `discard`
// La luce dei fuochi, le ombre e il contatto sono già disegnati in una mappa vista dall'alto (BarrowBake): il pixel ne legge una sola,
// quante che siano le torce. Tutto quello che cambia piano si fa per vertice: la luna, l'alone del PG, da che parte sta il fuoco, la foschia,
// quanto si vede. Un conto in più nel pixel costa un quarto di millisecondo sul telefono, uno nel vertice quasi niente.
// Colori dei vertici dal kit (make_barrow_kit.py): R luce nella fessura, G tinta del blocco, B terra,
// A quando sta davanti al PG: 1 si abbassa, 0,5 resta com'è (nel pavimento, da 0,5 a 0,7, quanti detriti ci sono sopra), 0,4 anche, ed è
// un sasso solo per terra, 0,2 sparisce sotto il pavimento, 0 è la cima di un muro (sparisce anche lei, e dietro il ciglio frana nel vuoto).
// UV: x quanto arde da sotto (canale), col meno quanto è fonda l'acqua. UV2: il perno del pezzo e i segni di BarrowRoom; x = -1000 per il
// carbone dei bracieri, -500 per quello degli sfiati.
#include "barrow_dark.gdshaderinc"
#include "barrow_wake.gdshaderinc"

// Il 3D del renderer Mobile ha 10 bit lineari (0–2): negli scuri sono quattro livelli in tutto, e la pietra andava a chiazze viola e verdi.
// Una grana di mezzo scalino li fonde, sfasata nei tre colori: insieme si vedrebbe un tratteggio.
const float STEP = 2.0 / 1023.0;
const float MOST = 1.6;                                // la luce che nella mappa vale 1 (barrow_bake_fire)
const vec3 COLD = vec3(-0.41, 0.77, -0.49);            // da dove scende la luce fredda: la parte del sole di fuori
const vec3 EYE = vec3(0.0, 0.766, 0.643);              // la camera, che guarda sempre così

uniform mediump sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;   // RGB trama, A altezza
uniform mediump sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform mediump sampler2D ground_tex : source_color, filter_linear_mipmap, repeat_enable;  // terra e ghiaia (tools/barrow_ground_tex.py), A altezza
#ifdef GROUND
uniform mediump sampler2D ground_normal : hint_normal, filter_linear_mipmap, repeat_enable;
#endif
#ifdef POOL
uniform mediump sampler2D crack_tex : source_color, filter_linear_mipmap, repeat_enable;   // le crepe del ghiaccio: più scura, più crepa
#endif
uniform mediump sampler2D light_map : filter_linear, repeat_disable, hint_default_white;   // R luce a terra, G sul muro (radici), B freddo, A contatto (BarrowBake)
uniform sampler2D way_map : filter_linear, repeat_disable, hint_default_black;     // RG verso del fuoco (XZ), B luna (sotto zero: lumini), A umido
uniform sampler2D edge_map : filter_linear, repeat_disable, hint_default_white;    // R luce a terra, G sul muro, B contatto, A quanto si vede: a mezzo metro (BarrowLight)
uniform mediump sampler2D mist_tex : filter_linear_mipmap, repeat_enable, hint_default_black;       // R, G: due nuvole diverse
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);      // angolo e 1/misura (mondo XZ) della mappa delle luci…
uniform vec4 edge_rect = vec4(0.0, 0.0, 1.0, 1.0);     // …e di quelle a mezzo metro
uniform float tile = 0.42;
uniform float ground_tile = 0.3;
uniform vec3 tint_a : source_color = vec3(0.47, 0.475, 0.475);        // stretti: fra un blocco e l'altro il valore cambia poco, come sui massi
uniform vec3 tint_b : source_color = vec3(0.525, 0.52, 0.50);
uniform mediump vec3 earth_color = vec3(1.0);                  // tinta della terra: moltiplica la texture
uniform mediump vec3 cover_color : source_color = vec3(0.16, 0.19, 0.10);   // muschio, fuliggine, brina, melma: quello che ricopre la pietra
uniform float cover = 0.3;
uniform mediump float glitter = 0.0;
#ifdef GLOSSY
uniform mediump float gloss = 0.03;                    // quanto riflette anche asciutto: ferro vecchio, non lucidato
#endif
uniform float damp = 0.4;
#ifdef POOL
uniform vec3 ripple = vec3(0.0, 0.0, 1.0);             // l'anello di un passo nell'acqua: dove (XZ) e a che punto è, 1 = finito (BarrowLight.ripple)
#endif

uniform vec3 torch_color : source_color = vec3(1.0, 0.56, 0.24);
uniform vec3 king_color : source_color = vec3(1.0, 0.56, 0.24);      // il fuoco della sala del re
uniform vec3 hand_color : source_color = vec3(0.92, 0.82, 0.7);
uniform float hand_light = 0.25;
uniform mediump vec3 ambient_color : source_color = vec3(0.16, 0.20, 0.28);
uniform vec3 shaft_color : source_color = vec3(0.55, 0.70, 1.0);
uniform vec3 glim_color : source_color = vec3(1.0, 0.68, 0.34);
uniform vec3 mist_color : source_color = vec3(0.35, 0.42, 0.50);
uniform float mist = 0.35;
uniform float exposure = 1.35;
uniform float night = 1.0;                             // prova «Buio»: meno di 1
uniform float asleep = 0.1;
uniform vec4 grow = vec4(0.0, 0.0, 1.0, 1.0);          // quello che ricopre la pietra cresce verso il re: z da cui comincia, 1/metri, quanto lì e quanto alla sua porta (BarrowRoom.grown)
uniform float stir = 1.0;                              // un segno del re: i fuochi si alzano o calano tutti insieme (BarrowOmen)
uniform vec3 live_x = vec3(0.0);                       // tre fuochi di un altro colore (trappole dove il fuoco non è arancione), uno per componente:
uniform vec3 live_y = vec3(0.0);                       // dove…
uniform vec3 live_z = vec3(0.0);
uniform vec3 live_power = vec3(0.0);                   // …quanto forti…
uniform mat3 live_color = mat3(0.0);                   // …e di che colore: una colonna l'uno
uniform float cut_height = 0.42;
uniform float cut_z = -100000.0;                       // z del PG per la dissolvenza: a scatti di mezzo metro, così da fermo nessun pezzo resta a metà (BarrowLight)
uniform vec2 aside = vec2(0.0);                        // il PG è entrato in una stanza di lato: z del passaggio, e quanto (−1 a ovest, 1 a est)

global uniform vec3 player_pos;

#ifdef GROUND
#define FROM_ABOVE                                     // il piano su cui sta la trama è quello di terra
#endif
#ifdef POOL
#define FROM_ABOVE
#endif
#ifdef FROM_ABOVE
#define FLAT                                           // il piano della trama si sa già nel vertice
#endif
#ifdef ATLAS
#define FLAT
#endif

varying vec2 v_map;
varying mediump vec3 v_fire;           // il fuoco qui, da vicino…
varying mediump vec3 v_faded;          // …e quando la luce si sta spegnendo
varying mediump vec4 v_rest;           // rgb le luci che non stanno nella mappa: alone del PG, luna, lumini, il freddo che c'è ovunque · w quello che scende di lato
#ifdef FLAT
varying mediump vec3 v_dir;            // da che parte sta il fuoco sul piano della trama · z quanto ci guarda la faccia
varying mediump vec3 v_mid;            // a metà fra il fuoco e la camera, lo stesso: per il riflesso
#else
varying mediump vec4 v_dir;            // da che parte sta il fuoco nel mondo · w quanto ci guarda la faccia
varying mediump vec4 v_mid;
#endif
varying mediump vec4 v_tint;           // w quanto manca la luce: lì i solchi della roccia si vedono di più, come nella spaccatura
varying mediump vec3 v_skin;           // da dove cominciano: x terra, y muschio, z umido
#ifdef FROM_ABOVE
varying mediump vec3 v_much;           // quanto sono: x muschio, y umido · z terra più o meno chiara
#else
varying mediump vec4 v_much;           // quanto sono: x muschio, y umido · z quanto è orizzontale la faccia · w quanto è lontana da terra: il buio di contatto sta in basso
#endif
varying mediump vec4 v_fog;            // foschia bassa, e il banco su quello che non si conosce · w quanto resta della superficie
#ifdef FROM_ABOVE
varying vec4 v_uv;                     // xy lastre, zw terra
#else
varying vec3 v_world;
varying vec3 v_gone;                   // x quanto si è dissolto, y sotto quale altezza resta · z la cima di un muro, da 1 (il ciglio) a 0 (dietro)
#ifdef ATLAS
varying vec2 v_uv;
varying mediump vec4 v_ember;          // quello che arde: colore, w quanto
#endif
#endif
#ifdef POOL
varying mediump float v_deep;
#endif

void vertex() {
	mediump vec4 paint = COLOR;
#ifdef BARE
	paint = vec4(1.0, 0.5, 0.0, 0.5);
#endif
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mediump vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 read = world.xz;
	mediump float tall_rock = 1.0;             // roccia alta che resta sempre intera: senza foschia davanti era una sagoma nera
	mediump float foot = 1.0;
	mediump float sunk = 0.0;                  // 1 = moncone
	mediump float crest = 1.0;                 // la cima di un muro, da 1 (il ciglio) a 0 (dietro, dove comincia il vuoto)
	mediump float pebble = abs(paint.a - 0.4) < 0.05 ? 1.0 : 0.0;       // col buio del piede e la luce letta dentro il muro, di un sasso solo si vedeva una «V» nera
#ifndef FROM_ABOVE
	mediump float cuts = abs(paint.a - 0.5) > 0.25 ? 1.0 : 0.0;
	float limit = paint.a < 0.25 ? -1.3 : cut_height + 0.09 * (sin(world.x * 4.3 + world.z * 6.1) + sin(world.z * 3.7 - world.x * 2.9));       // il piede che resta è a gobbe, non segato
	float way_side = UV2.y > 15000.0 ? 1.0 : UV2.y > 7500.0 ? -1.0 : 0.0;                   // accanto al passaggio di una stanza di lato (BarrowRoom.ASIDE)
	vec2 pin = UV2 == vec2(0.0) ? world.xz : (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y - (15000.0 + 5000.0 * way_side) * abs(way_side), 1.0)).xz;
	mediump float near = smoothstep(0.25, 0.75, round(pin.y * 2.0) * 0.5 - cut_z);                 // i perni stanno ogni mezzo metro, come le fermate di cut_z
	near = cuts * (way_side == 0.0 ? near : smoothstep(0.1, 0.9, aside.y * way_side) * step(abs(pin.y - aside.x), 3.0));
	// si dissolve a puntini (fragment) senza muoversi; la cima si abbassa solo quando ormai non si vede più: mai pietre schiacciate
	v_gone = vec3(near, limit + 0.01, 1.0);
	float y = near > 0.995 ? min(world.y, limit + max(world.y - limit, 0.0) * 0.003) : world.y;    // non proprio in piano: le facce schiacciate si litigavano a righe
#ifdef HANGS
	if (near > 0.995 && paint.a < 0.25) {                               // appeso al muro: non lascia niente. Schiacciato sulla roccia era un rametto nero
		y = -60.0;
	}
#endif
#ifndef HANGS
	if (paint.a < 0.1) {                                                // dietro, la cima dei muri torna roccia spenta come quella della spaccatura (BarrowRift), e finisce a blocchi (fragment)
		v_gone.z = paint.r;
		crest = smoothstep(0.0, 0.85, paint.r);
		paint.r = 0.9;
	}
#endif
	sunk = near > 0.995 ? clamp((world.y - y) * 3.0, 0.0, 1.0) : 0.0;
	VERTEX.y += (y - world.y) / length(MODEL_MATRIX[1].xyz);
	world.y = y;
	v_world = world;
	if (sunk > 0.0) {                                                   // il moncone si guarda da sopra: con la faccia di prima la trama si stirava in venature di legno, e la torcia lo accendeva come un muro
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), sunk) + vec3(0.0, 0.001, 0.0));
	}
	if (UV2.y < -7000.0) {                                              // sperone (BarrowRoom.ALONE): dentro la roccia sarebbe tutto nero, e legge un passo dentro la stanza
		float side = UV2.y < -13000.0 ? 1.0 : -1.0;
		float out_by = (world.x - pin.x) * side;
		read.x = pin.x + side * max(out_by, -out_by * 0.2);
	}
	tall_rock = UV2.y < -4000.0 || way_side != 0.0 ? 1.5 : 1.0;
	foot = UV2.y < -5500.0 || abs(UV2.y + 2000.0) < 300.0 ? 0.0 : 1.0 - pebble;    // un masso si prendeva tutto il buio del suo stesso piede: una sagoma nera
#endif
	mediump float up = max(n.y, 0.0);

	// Quello che non si conosce ancora, e quello che si illumina da vicino: qui in cima, dove i conti in sospeso sono pochi. In fondo, il telefono
	// doveva posarli in memoria e riprenderli, e un vertice costava un terzo di più.
	float reached = elsewhere(world.xz) ? 100.0 : wake.z - distance(world.xz, wake.xy);
	mediump float known = smoothstep(0.0, 4.0, reached) * (1.0 - smoothstep(0.0, 1.6, unknown_in(world.xz)));     // nemmeno la luna: si comincia dal nero
	mediump vec3 bank = vec3(0.0);
	if (known < 1.0) {
		bank = fog_bank(mist_tex, bank_point(world, CAMERA_POSITION_WORLD - world), deep_color) * (1.0 - known);
	}
	vec3 to_hand = player_pos + vec3(0.0, 1.6, 0.0) - world;
	float h2 = dot(to_hand, to_hand);
	mediump float hand = hand_light * pow(max(0.0, 1.0 - h2 / 42.0), 2.0) / (0.75 + h2 * 0.1);
	mediump vec3 more = hand_color * hand * (0.4 + 0.6 * max(dot(n, to_hand) / sqrt(h2 + 0.01), 0.0));
	if (live_power.x > 0.0) {
		vec3 dx = live_x - world.x;
		vec3 dy = live_y - world.y;
		vec3 dz = live_z - world.z;
		vec3 d2 = dx * dx + dy * dy + dz * dz;
		vec3 near_by = max(1.0 - d2 / 56.0, 0.0);
		more += live_color * (live_power * near_by * near_by / (0.7 + d2 * 0.3) * (0.35 + 0.65 * max((n.x * dx + n.y * dy + n.z * dz) / sqrt(d2 + 0.01), 0.0)));
	}

	vec2 spot = read + n.xz * (0.45 * (1.0 - sunk) * (1.0 - pebble));   // il muro legge la luce un passo dentro la stanza
	v_map = (spot - map_rect.xy) * map_rect.zw;
	vec2 rough = (spot - edge_rect.xy) * edge_rect.zw;
	mediump vec4 way = textureLod(way_map, rough, 0.0);
	mediump vec4 edge = textureLod(edge_map, rough, 0.0);
	mediump float seen = smoothstep(0.04, 0.85, edge.a) * (1.0 - sunk * 0.45) * crest;   // verso la camera e fuori dai muri la pietra si perde nel buio
	mediump float shown = exposure * seen * (1.0 - 0.4 * sunk);

	// i fuochi
	mediump float king = in_his_hall(world.xz);
	float place = world.x * 0.31 + world.z * 0.23;                         // le torce non tremano tutte insieme (stesso conto in barrow_air)
	mediump float flicker = 1.0 + 0.07 * sin(TIME * 1.9 + place * 2.0) + 0.05 * sin(TIME * 7.3 + place) + 0.04 * sin(TIME * 12.1 - place * 1.7);
	flicker *= mix(asleep, 1.0, smoothstep(0.0, 3.5, reached)) * night * stir;
	float drop = world.y - mix(2.3, 1.3, king);                             // a che altezza brucia
	mediump float halo = 1.0 / (1.0 + 0.15 * edge.g * drop * drop);               // sul muro la luce è tonda attorno al fuoco…
	halo *= 1.0 - smoothstep(2.3, 2.75, world.y) * (1.0 - up) * 0.8;       // …e la cima resta al buio
	mediump vec3 fire = mix(torch_color, king_color, king) * flicker;
	mediump float low = up * (1.0 - smoothstep(1.0, 2.0, world.y));        // piano e in basso: la luce che c'è a terra. Le cime stanno sopra i fuochi, e prendono quella del muro
	v_fire = fire * (mix(halo, 1.0, low) * shown);
	// il colore del fuoco sta vicino al fuoco: più in là la luce si spegne verso il grigio della pietra, e il PG in cuoio stacca dal pavimento
	v_faded = mix(v_fire, vec3(dot(v_fire, vec3(0.3, 0.59, 0.11))), 0.7) * vec3(0.76, 0.8, 0.87);
	mediump vec3 dir = normalize(vec3(way.x, mix(clamp(-drop, -0.8, 0.8), 0.75, up), way.y) + n * (0.3 * (1.0 - up)) + vec3(0.0, 0.02, 0.0));    // radente sul muro
	mediump vec3 middle = normalize(dir + EYE);

	// le altre luci: l'alone del PG e i fuochi di un altro colore, la luna dalle crepe, i lumini, il freddo
	more += (shaft_color * max(way.b, 0.0) + glim_color * (max(-way.b, 0.0) * flicker)) * (0.35 + 0.65 * up);
	more += fire * (0.16 * edge.r / (1.0 + edge.r * 0.62));             // quella che rimbalza: attorno a un fuoco nemmeno le ombre sono nere
	mediump float away = mix(1.0, 0.5, smoothstep(30.0, 170.0, h2)) * tall_rock;       // lontano dal PG anche il buio è più buio
	v_rest.rgb = (more + ambient_color * ((0.34 + 0.26 * n.y + 0.3 * max(n.z, 0.0)) * away)) * shown;
	mediump vec3 unlit = mix(ambient_color, deep_color, 0.55) * (mix(1.0, king_dark, king) * (0.34 + 0.5 * max(dot(n, vec3(-0.32, 0.86, 0.4)), 0.0)) * exposure * (1.0 - seen));      // roccia che nessun fuoco raggiunge: senza tinta, come quella della spaccatura (unlit_rock)
	v_rest.w = max(dot(n, COLD), 0.0) * 0.8 * away * shown;

#if !defined(FROM_ABOVE) && !defined(ATLAS)
	mediump vec3 ember = king_color * king_color * (max(UV.x, 0.0) * UV.x * edge.r * smoothstep(0.7, 1.6, edge.r) * flicker * shown);      // la parete di un canale: non basta una torcia, ci vuole il metallo
	v_rest.rgb += ember * 1.5;
#endif

	// la superficie: polvere, muschio e umido stanno dove non si passa, e crescono verso il re
	mediump float his = mix(1.0, mix(grow.z, grow.w, clamp((grow.x - world.z) * grow.y, 0.0, 1.0)), max(smoothstep(0.0, 3.0, world.z - king_from), smoothstep(0.0, 2.0, abs(world.x - king_at.x) - king_at.y)));       // la sua sala è com'è
	mediump float tint = mix(paint.g, 0.3, sunk);
	v_tint = vec4(mix(tint_a, tint_b, tint), 0.0);
	v_skin.x = (paint.b * (1.0 - sunk) + 0.07) * 4.17 * seen;             // dove non arriva la luce è tutta roccia: la terra lì veniva più chiara della pietra
	v_skin.y = ((1.0 - way.a) * 0.75 + up * 0.2 + 0.357 + (his - 1.0) * 0.14) * 3.3;
	v_skin.z = (way.a - 0.4 + damp * 0.35) * 5.5;
	v_much.x = min(cover * his, 1.0) * seen;
	v_much.y = damp * (0.35 + 0.65 * up) * seen;
	v_much.z = clamp(low * 1.6 - 0.4, 0.0, 1.0);

	// foschia bassa: due nuvole che scorrono, più fitta negli angoli, mai sopra il ginocchio
	mediump float lit = textureLod(light_map, v_map, 0.0).r;
	lit *= lit * MOST;
	vec2 drift = world.xz * 0.087;
	mediump float puff = textureLod(mist_tex, drift + TIME * vec2(0.012, 0.007), 1.0).r * textureLod(mist_tex, drift * 1.5 - TIME * vec2(0.016, -0.009), 1.0).g;
	mediump float haze = clamp(mist * exp(-max(world.y, 0.0) * 3.0) * (1.0 - sunk) * (0.35 + 0.5 * way.a + 0.7 * (1.0 - edge.b)) * puff * 3.2, 0.0, 0.7);
	v_fog.rgb = mist_color * ((ambient_color * (0.9 * away) + more * 0.5) * shown + v_fire * (lit * 0.5)) * haze;
	v_fog.w = 1.0 - haze * seen;                                           // dove non arriva la luce la foschia è nera: copriva la roccia bassa di fasce scure
#if !defined(FROM_ABOVE) && !defined(ATLAS)
	v_fog.rgb += ember * 0.7;
#endif
	v_fog.rgb = v_fog.rgb * known + bank;
	v_fog.w *= known;

	// il buio delle fessure toglie la luce dei fuochi, non il grigio della roccia che nessun fuoco raggiunge (`unlit`): lì faceva fasce nere
	mediump float dark = mix(paint.r, 0.9, sunk);
#ifndef FROM_ABOVE
	dark *= mix(1.0, mix(0.55, 1.0, smoothstep(0.0, 0.7, world.y)), (1.0 - up) * foot * (1.0 - sunk));        // il piede è scuro
#endif
#if defined(ATLAS) && !defined(BARE)
	mediump float coal = UV2.x < -700.0 ? 1.0 : 0.0;
	dark *= 1.0 - 0.9 * coal;
#endif
	v_fire *= dark;
	v_faded *= dark;
	v_rest *= dark;
	unlit *= 0.9;

#ifdef FROM_ABOVE
	v_uv = vec4(world.xz * tile + vec2(paint.g * 3.7, paint.g * 1.9), world.xz * ground_tile);        // ogni lastra pesca un altro pezzo di trama
	v_tint.rgb *= mix(1.5, 2.1, way.a);
	v_tint.w = 1.0 - seen;
	v_rest.rgb += unlit / v_tint.rgb;
	v_much.z = mix(0.82, 1.16, way.a);
#ifdef GROUND
	mediump float heap = clamp((paint.a - 0.5) * 5.0, 0.0, 1.0);          // i detriti: quanto ce n'è addosso lo dice il pezzo (alfa da 0,5 a 0,7, tools/blender/barrow_kit/litter.py)
	v_skin.y = max(v_skin.y, heap * 2.0 + 2.25);
	v_much.x = mix(v_much.x, 0.85 * seen, min(heap * 4.0, 1.0));
#endif
	v_dir = vec3(dir.x * 0.78, -dir.z * 0.78, 0.42 + 0.78 * max(dot(n, dir), 0.0));
	v_mid = vec3(middle.x, -middle.z, middle.y);
#ifdef POOL
	v_deep = max(-UV.x, 0.0);
#endif
#else
	v_much.w = max(max(smoothstep(0.1, 1.3, world.y), 1.0 - foot), max(sunk, 1.0 - seen));
	v_skin.y -= max(edge.b, 0.6 - 0.6 * foot) * 1.5;                     // un muro ne prende per tutta l'altezza, quanto il suo piede
#ifdef ATLAS
	v_uv = UV;
	v_tint.rgb *= 2.0;
	v_rest.rgb += unlit;
	v_much.x *= 0.35;
	mediump vec3 along = normalize(vec3(n.z, 0.001, -n.x));
	mediump vec3 above = cross(n, along);
	v_dir = vec3(dot(along, dir) * 0.78, dot(above, dir) * 0.78, 0.42 + 0.78 * dot(n, dir));
	v_mid = vec3(dot(along, middle), dot(above, middle), dot(n, middle));
#ifndef BARE
	mediump float hot = mix(paint.b, (0.3 + 0.7 * paint.g) * clamp(lit * 0.8 - 0.45, 0.0, 1.0) * 2.0, coal);       // un braciere spento non brilla
	fire = UV2.x < -300.0 && UV2.x > -700.0 ? vec3(1.0, 0.24, 0.04) * flicker : fire;        // la brace degli sfiati: rosso cupo, che l'avviso si distingua
	v_ember = vec4(fire * fire * (exposure * (0.85 + 0.2 * sin(TIME * 1.3 + world.x * 0.9 + world.z * 1.7))), hot);      // brace che cova sotto la crosta, più rossa della fiamma, e respira piano
#else
	v_ember = vec4(0.0);
#endif
#else
	v_tint.rgb *= mix(1.6, 2.0, way.a);
#ifdef GLOSSY
	v_rest.rgb += unlit;                                                 // il ferro al buio resta scuro: schiarito come la roccia, nel riflesso faceva righe bianche
#else
	v_tint.w = 1.0 - seen;
	v_rest.rgb += unlit / v_tint.rgb;
#endif
	v_dir = vec4(dir * 0.78, 0.42 + 0.78 * dot(n, dir));
	v_mid = vec4(middle, dot(n, middle));
#endif
#endif
}

#ifdef FLAT
#define FACING z
#else
#define FACING w
#endif

void fragment() {
#ifdef PLAIN
	ALBEDO = vec3(0.05);
#else
	float speck = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
#ifndef FROM_ABOVE
	if (v_gone.x > 0.0 && v_world.y > v_gone.y && speck < v_gone.x * 1.15) {          // oltre 1: di una catena quasi sparita restavano i puntini
#ifndef WHOLE
		discard;
#endif
	}
#endif
	mediump vec4 lamp = texture(light_map, v_map);
#ifndef FROM_ABOVE
	lamp.a = mix(lamp.a, 1.0, v_much.w);
#endif
#ifdef FROM_ABOVE
	vec2 on = v_uv.xy;
	mediump vec2 to_fire = v_dir.xy;
	mediump vec2 to_mid = v_mid.xy;
	mediump vec2 to_cold = vec2(-0.41, 0.49);
	mediump float power = lamp.r * lamp.r * MOST;
#else
#ifdef ATLAS
	vec2 on = v_uv;
	mediump vec2 to_fire = v_dir.xy;
	mediump vec2 to_mid = v_mid.xy;
	mediump vec2 to_cold = vec2(-0.3, 0.4);
#else
	vec3 an = abs(cross(dFdx(v_world), dFdy(v_world)));                // la faccia vera del triangolo: con le normali smussate, sui massi inclinati la trama si stirava in venature
	vec2 uv = v_world.xz;
	mediump vec2 to_fire = vec2(v_dir.x, -v_dir.z);
	mediump vec2 to_mid = vec2(v_mid.x, -v_mid.z);
	mediump vec2 to_cold = vec2(-0.41, 0.49);
	if (an.y < max(an.x, an.z)) {
		bool east = an.x > an.z;
		uv = vec2(east ? v_world.z : v_world.x, -v_world.y);
		to_fire = east ? v_dir.zy : v_dir.xy;
		to_mid = east ? v_mid.zy : v_mid.xy;
		to_cold = east ? vec2(-0.49, 0.77) : vec2(-0.41, 0.77);
	}
	vec2 on = uv * tile + COLOR.gg * vec2(3.7, 1.9);
#endif
	mediump float power = mix(lamp.g * lamp.g, lamp.r * lamp.r, v_much.z) * MOST;
#endif
	mediump vec4 stone = texture(stone_tex, on);
#if !defined(FROM_ABOVE) && !defined(HANGS) && !defined(WHOLE)
	if (v_gone.z < 0.46 - stone.a * 0.5) {                                // la cima dei muri finisce a blocchi, non dritta: dietro c'è il vuoto
		discard;
	}
#endif
	mediump vec2 bump = texture(stone_normal, on).xy * 2.0 - 1.0;
#ifdef ATLAS
	mediump vec3 color = stone.rgb * v_tint.rgb;
#else
	mediump vec3 color = stone.rgb * v_tint.rgb * mix(1.0, 0.3 + 1.2 * stone.a, v_tint.w);
#endif
	mediump float facing = v_dir.FACING;
	mediump float mirror = v_mid.FACING;
	mediump float soil = 0.0;
#ifndef ATLAS
	// terra e ghiaia salgono sull'orlo delle lastre sfrangiate dalla trama, mai con un taglio netto
	soil = clamp(v_skin.x - stone.a * 3.75, 0.0, 1.0);
#ifdef FROM_ABOVE
	mediump vec4 earth = texture(ground_tex, v_uv.zw);
	color = mix(color, earth.rgb * earth_color * v_much.z, soil);
	stone.a = mix(stone.a, earth.a, soil);                                // da qui in poi le conche sono quelle della terra: brina e muschio non disegnano le venature della lastra di sotto
#ifdef GROUND
	bump = mix(bump, texture(ground_normal, v_uv.zw).xy * 1.3 - 0.65, soil);
#endif
#else
	mediump vec4 earth = texture(ground_tex, uv * ground_tile);
	color = mix(color, earth.rgb * earth_color, soil);
#endif
	mediump float grain = earth.a * 1.9 - 0.05 + stone.a * 0.25;          // il muschio ha la grana della terra: con la sola altezza della pietra era una mano di vernice
#else
	mediump float grain = 0.6 + stone.a * 0.8;
#endif
	// polvere, muschio, fuliggine, brina: nelle crepe e nei giunti prima che sulle facce, e sopra le cose più che di fianco
	mediump float coat = v_skin.y - stone.a * 2.5;
#ifdef FROM_ABOVE
	coat -= lamp.a * 1.5;
#endif
	coat = clamp(coat, 0.0, 1.0) * v_much.x * (1.0 - soil * 0.5);
	color = mix(color, cover_color * grain, coat);
	// umido: macchie grandi, più scure e più lisce; il pavimento smette di essere la stessa lastra ripetuta
	mediump float wet = clamp(v_skin.z - stone.a * 1.9, 0.0, 1.0) * v_much.y;
	bump *= 0.9 - wet * 0.4;
	mediump float shiny = wet * (0.25 - 0.25 * stone.a) + coat * glitter * 0.5;       // brilla l'acqua negli avvallamenti: su tutta la chiazza era una patina di polvere
#ifdef POOL
	// riempie prima le conche della terra: il bordo è suo, non della mesh
	mediump float brim = v_deep * (1.65 - stone.a * 1.3);
	mediump float still = clamp(brim * 14.3 - 5.7, 0.0, 1.0);                         // acqua ferma, o ghiaccio
	wet = max(wet, clamp(brim * 2.9 - 0.17, 0.0, 1.0));
	if (glitter > 0.0) {                                                             // gelata: scura e profonda, coi veli, l'orlo di brina e le crepe della terra in bianco
		mediump float veil = texture(mist_tex, v_uv.zw * 0.77).r;
		mediump float crack = 1.0 - smoothstep(0.045, 0.092, dot(texture(crack_tex, v_uv.zw * 0.7).rgb, vec3(0.3, 0.59, 0.11)));
		color = mix(color, cover_color * (0.35 + stone.a * 0.5), clamp(brim * 3.3 - 0.33, 0.0, 1.0) * 0.35);
		color = mix(color, mix(mix(vec3(0.04, 0.085, 0.115), vec3(0.13, 0.21, 0.26), veil), vec3(0.68, 0.80, 0.86), crack * 0.85), still);
		bump *= 1.0 - still * 0.85;
	} else {                                                                         // acqua nera: increspata appena, il riflesso si spezza e si muove; liscia era una macchia piatta
		mediump vec2 wave = texture(mist_tex, v_uv.zw * vec2(1.0, 1.83) + TIME * vec2(0.012, -0.009), 2.5).rg + texture(mist_tex, v_uv.wz * 2.67 - TIME * vec2(0.014, 0.017), 2.5).gr - 0.95;
		vec2 off = v_uv.zw / ground_tile - ripple.xy;
		float far = length(off) + 0.001;
		float ring = far - ripple.z * 0.75;
		wave += off * (sin(ring * 42.0) * exp(-abs(ring) * 9.0) * (1.0 - ripple.z) * 5.0 / far);
		bump = mix(bump, wave * 0.3, still);
		color *= 1.0 - still * 0.75;
	}
	shiny = mix(shiny, 0.24, still);
#endif

	mediump vec3 warm = mix(v_faded, v_fire, clamp(power * 1.4 - 0.45, 0.0, 1.0)) * power;
	mediump vec3 light = v_rest.rgb + ambient_color * (v_rest.w * lamp.b * (1.0 + 1.3 * dot(bump, to_cold)));
	light = light * lamp.a + warm * (max(facing + dot(bump, to_fire), 0.3) * (0.55 + 0.45 * lamp.a));
	// riflesso bagnato (e ferro): la torcia si specchia dove è umido
	mediump float shine = clamp((mirror + dot(bump, to_mid)) * (1.0 - 0.45 * dot(bump, bump)), 0.0, 1.0);        // la normale piegata resta lunga uno: senza, una grata a terra era tutta bianca
	shine *= shine; shine *= shine; shine *= shine; shine *= shine;       // ^16
	mediump vec3 back = warm + v_rest.rgb;
#ifdef GLOSSY
	shiny += gloss;
	back -= v_rest.rgb * 0.8;                                             // il ferro riflette i fuochi, non il freddo che c'è ovunque: in una sala buia gli spigoli brillavano
#endif
#ifdef POOL
	shine = mix(shine, shine * shine * shine, still);
	light += ambient_color * (still * 0.35);                              // lontano dai fuochi un velo, o sembra una buca
#endif
	mediump vec3 shown = color * (1.0 - wet * 0.42) * light + back * (shine * shiny);
#ifdef GROUND
	if (glitter > 0.0) {                                                  // brina: puntini che si accendono e si spengono camminando
		vec2 cell = fract(floor(on * 90.0) * vec2(0.1031, 0.1369));
		cell += dot(cell, cell.yx + 33.33);
		mediump float spark = fract((cell.x + cell.y) * cell.y + dot(player_pos.xz, vec2(0.9, 0.7)));
		shown += (warm + v_rest.rgb) * (max(spark - 0.985, 0.0) * 107.0 * coat * glitter);
	}
#endif
#ifdef ATLAS
#ifndef BARE
	shown = shown * (1.0 - 0.75 * v_ember.w) + v_ember.rgb * (v_ember.w * (0.35 + 0.5 * stone.a));
#endif
#endif
	ALBEDO = shown * v_fog.w + v_fog.rgb + (fract(speck + vec3(0.0, 0.33, 0.67)) - 0.5) * STEP;
#endif
}
