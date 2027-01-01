shader_type spatial;
// Tutto quello che brilla nell'aria di una stanza dei tumuli, in una sola chiamata (BarrowAir): fiamme con l'alone, braci che
// salgono, pulviscolo nei fasci, gocce, neve sottile, fasci di luce. Il moto è tutto qui, dal tempo e dal seme: la CPU non fa niente,
// e una stanza nascosta non costa. Colore già moltiplicato: chi fa luce si somma (ALPHA 0), fumo e fuliggine coprono e basta.
// INSTANCE_CUSTOM: x tipo, y seme, z forza, w quanto alone (fiamma; da 1,4 in su è una candela) o quanto spazio (braci, pulviscolo).
// COLOR = colore. Le fiamme sono un fuoco simulato e cotto a fotogrammi (tools/flame/sim_torch_flame.py): la texture dice quanto è
// caldo, qui si mescolano due fotogrammi seguendo il moto del gas e il calore diventa colore. PYRE è il fuoco largo di focolari e bivacchi.
// Fuori dai tumuli lo usa Fire (`open_air`): niente onda della stanza, e il fumo sale a sbuffi piegati dal vento.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

const float FLAME = 0.0;
const float GLOW = 1.0;
const float EMBER = 2.0;
const float DUST = 3.0;
const float DRIP = 4.0;
const float SNOW = 5.0;
const float SHAFT = 6.0;
const float SOOT = 7.0;
const float SMOKE = 8.0;
const float PUFF = 9.0;
const float PYRE = 10.0;

const vec2 CELLS = vec2(8.0, 4.0);     // fotogrammi della fiamma nella texture, FPS al secondo; ognuno è alto due volte la larghezza
const vec2 PYRE_CELLS = vec2(6.0, 5.0);
const float FPS = 15.0;
const float MOVE = 0.32;               // moto massimo fra due fotogrammi, in larghezze di fotogramma
const float FOOT = 0.17;               // dove sta il centro della legna nel fotogramma, dal basso
const float PYRE_FOOT = 0.13;
const float CANDLE = 1.4;

uniform sampler2D flame_tex : filter_linear_mipmap, repeat_disable, hint_default_black;     // A calore, B fumo, RG moto
uniform sampler2D pyre_tex : filter_linear_mipmap, repeat_disable, hint_default_black;      // lo stesso, per il fuoco largo
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_disable, hint_default_black;      // quattro nuvolette (R)

uniform bool open_air = false;
#include "barrow_wake.gdshaderinc"
uniform float asleep = 0.1;
uniform float night = 1.0;
uniform bool resized = false;                          // la fiamma cambia grandezza mentre arde: la sua velocità la conta Fire.keep_time
uniform float drift = 0.0;                             // di quanti secondi è avanti o indietro rispetto a TIME, se `resized`
uniform vec2 stir = vec2(1.0, 0.0);                    // un segno del re: forza dei fuochi, e quanto li piega la folata (BarrowOmen)
uniform vec2 aside = vec2(0.0);                        // il PG è entrato in una stanza di lato: z del passaggio, e quanto (−1 a ovest, 1 a est)
global uniform vec3 player_pos;
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform vec3 air_tint;

varying flat vec4 v_what;          // tipo, seme, forza, alone
varying vec3 v_color;
varying flat vec3 v_warmth;        // logaritmo del colore: la scala di temperatura è una sua potenza
varying flat float v_dusk;         // quanto scendono le punte: il fuoco vero fino al rosso scuro, quello freddo meno, o sul pavimento azzurro sparisce
varying flat float v_glare;        // un fuoco pallido abbaglia di più: meno forza, che il cuore non diventi bianco
varying flat vec4 v_beat;          // fiamma: fotogramma, specchio, piega, accensione
varying vec2 v_halo;               // fiamma: punto nell'alone (1 = bordo)
varying vec2 v_at;                 // fiamma: punto nel fotogramma (0–1, y in basso); fuori c'è solo l'alone

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

// La strada di una scintilla (t 0–1), in metri da dove parte.
vec3 spark(float t, float seed) {
	float turn = seed * 40.0 + t * (5.0 + seed * 5.0);
	return vec3(sin(turn) * 0.2 * t + (fract(seed * 77.0) - 0.5) * t * 0.7, (1.5 + seed * 0.9) * t * (1.35 - 0.35 * t), cos(turn * 0.8) * 0.16 * t);
}

// Il gas (calore in A, fumo in B) in un punto del fuoco, al fotogramma `beat`: il moto si legge sfocato, la compressione lo fa a quadretti.
vec4 gas_at(sampler2D sheet, vec2 cells, vec2 l, float beat, vec2 dx, vec2 dy) {
	float part = fract(beat);
	float now = mod(floor(beat), cells.x * cells.y);
	float next = mod(now + 1.0, cells.x * cells.y);
	vec2 a = vec2(mod(now, cells.x), floor(now / cells.x + 0.001));
	vec2 b = vec2(mod(next, cells.x), floor(next / cells.x + 0.001));
	vec2 to_a = (textureGrad(sheet, (a + l) / cells, dx * 8.0, dy * 8.0).rg - 0.5) * vec2(2.0, -1.0) * MOVE;
	vec2 to_b = (textureGrad(sheet, (b + l) / cells, dx * 8.0, dy * 8.0).rg - 0.5) * vec2(2.0, -1.0) * MOVE;
	return mix(textureGrad(sheet, (a + clamp(l - to_a * part, 0.01, 0.99)) / cells, dx, dy), textureGrad(sheet, (b + clamp(l + to_b * (1.0 - part), 0.01, 0.99)) / cells, dx, dy), part);
}

// Colore di un fuoco a questo calore (0–1): le punte cupe e trasparenti, il corpo pieno, il cuore chiaro ma mai bianco.
vec3 blaze(float heat) {
	return exp2(v_warmth * mix(v_dusk, 0.62, smoothstep(0.08, 0.98, heat)));
}

void vertex() {
	float kind = INSTANCE_CUSTOM.x;
	float seed = INSTANCE_CUSTOM.y;
	float force = INSTANCE_CUSTOM.z;
	float room = INSTANCE_CUSTOM.w;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	float woken = elsewhere(at.xz) ? 1.0 : mix(asleep, 1.0, smoothstep(0.0, 2.5, wake.z - distance(at.xz, wake.xy)));
	float open = elsewhere(at.xz) ? 1.0 : smoothstep(0.0, 4.0, wake.z - distance(at.xz, wake.xy));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float stays = length(MODEL_MATRIX[2].xyz) - 1.0;                         // sul muro abbassato davanti al PG la torcia non c'è più (BarrowAir.put)
	bool lowered = !open_air && at.y > 1.3 && (stays < 1500.0 ? at.z - stays > player_pos.z + 0.9 : abs(at.z - aside.x) < 12.0 && aside.y * (stays < 2500.0 ? -1.0 : 1.0) > 0.5);
	if (kind == FLAME || kind == PYRE) {
		force *= lowered ? 0.0 : woken;
		force *= 1.0 + 1.3 * (woken - asleep) * (1.0 - woken);               // quando prende divampa, poi si calma
		float place = at.x * 0.31 + at.z * 0.23;                             // trema con la luce che fa (barrow_lit)
		float beat = 0.09 * sin(TIME * 1.9 + place * 2.0) + 0.07 * sin(TIME * 7.3 + place) + 0.05 * sin(TIME * 12.1 - place * 1.7);
		beat += open_air ? 0.0 : 0.04 * sin(TIME * 27.0 + place * 2.3) - 0.03 * sin(TIME * 1.9 + place * 2.0);      // una testa di 11 cm sbuffa quattro volte al secondo
		force *= (1.0 + beat) * stir.x;
		// un fuoco piccolo è più svelto, e lento sembra un fuoco grande visto da lontano: sotto terra, dove sono tutti a misura d'uomo, di più
		// se la grandezza cambia, TIME per una velocità che cambia farebbe scorrere i fotogrammi all'impazzata
		float swift = 1.2 / size.y;
		swift = open_air || swift < 1.0 ? clamp(sqrt(swift), 0.8, 1.6) : min(pow(swift, 0.75), 2.2);
		float seconds = resized ? TIME + drift : TIME * swift;
		v_beat = vec4(seconds * FPS * (0.92 + 0.16 * fract(seed * 13.7)) + seed * 320.0, fract(seed * 57.3) < 0.5 ? -1.0 : 1.0,
				0.16 * (fract(seed * 91.1) - 0.5) + 0.07 * sin(TIME * 0.8 + seed * 40.0) + 0.04 * sin(TIME * 2.3 + seed * 17.0) + stir.y * (1.0 + 0.3 * sin(TIME * 9.0 + place * 3.0)), min(force, 1.3));
		size *= (0.5 + 0.5 * min(force, 1.25)) * vec2(1.0 + 0.2 * (fract(seed * 23.9) - 0.5), 1.0 + 0.24 * (fract(seed * 71.3) - 0.5));
		vec2 frame = kind == PYRE ? size * vec2(1.25, 1.2) : room < CANDLE ? size * vec2(1.3, 1.36) : size;         // il fotogramma, col fumo sopra le punte
		float foot = kind == PYRE ? PYRE_FOOT : room < CANDLE ? FOOT : 0.1;
		vec2 low = vec2(-0.5, -foot) * frame;
		vec2 high = vec2(0.5, 1.0 - foot) * frame;
		float halo = room * size.y * (room < CANDLE ? 0.62 : 1.5);
		vec2 heart = vec2(0.0, size.y * 0.3);
		vec2 spot = mix(min(low, heart - halo), max(high, heart + halo), VERTEX.xy + 0.5);
		v_at = vec2(spot.x / frame.x + 0.5, 1.0 - foot - spot.y / frame.y);
		v_halo = (spot - heart) / max(halo, 0.001);
		// il piede sta nella gabbia, fra le sbarre davanti e quelle dietro; salendo viene verso la camera, che la punta non entri nel muro
		at += normalize(INV_VIEW_MATRIX[3].xyz - at) * (size.y * 0.13 + max(spot.y, 0.0) * 0.95 + max(-spot.y, 0.0) * 0.5);
		at += right * spot.x + up * (spot.y - (room < CANDLE ? size.y * 0.13 : 0.0));
		size = vec2(0.0);
	} else if (kind == GLOW) {
		right = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, 0.0, -1.0);
	} else if (kind == EMBER) {
		// rara: parte, sale piegando sempre di più e si spegne; il resto del giro non c'è
		float pace = 0.22 + seed * 0.16;
		float t = fract(TIME * pace + seed * 7.0) * 2.2;
		vec3 path = spark(t, seed);
		vec3 dash = (spark(t + 0.05, seed) - path) * (pace * 0.4);
		float climb = open_air ? 1.0 : clamp(room * 4.0, 0.45, 1.0);         // da una torcia non salgono due metri
		path *= climb;
		dash *= climb;
		at += path + (vec3(fract(seed * 17.0), 0.0, fract(seed * 31.0)) - vec3(0.5, 0.0, 0.5)) * room;
		vec2 along = vec2(dot(dash, right), dot(dash, up));
		vec3 r0 = right;
		vec2 way = normalize(along + vec2(0.0, 1e-5));
		right = r0 * way.y - up * way.x;
		up = r0 * way.x + up * way.y;
		size = vec2(size.x * 0.7, size.x * 0.8 + length(along) * 2.4) * (1.0 - 0.5 * min(t, 1.0));
		force *= t < 1.0 && !lowered ? woken * night * smoothstep(0.0, 0.06, t) * (1.0 - t * t) * (0.75 + 0.25 * sin(TIME * 23.0 + seed * 60.0)) : 0.0;
		v_beat = vec4(t);
	} else if (kind == DUST) {
		float t = TIME * (0.05 + seed * 0.05) + seed * 60.0;
		at += vec3(sin(t * 1.7) * room, sin(t * 1.1 + 2.0) * 0.9, cos(t * 1.3) * room);
		force *= 0.4 + 0.6 * sin(TIME * 0.9 + seed * 50.0);
	} else if (kind == DRIP) {
		float t = fract(TIME * (0.18 + seed * 0.1) + seed * 9.0) * 6.0;      // cade in un sesto del giro, poi si aspetta la prossima
		at.y -= t * t * 2.8;
		force *= t < 1.0 ? 1.0 : 0.0;
		up = vec3(0.0, 1.0, 0.0);
	} else if (kind == SNOW) {
		float t = fract(TIME * (0.05 + seed * 0.04) + seed * 13.0);
		at += vec3(sin(t * 9.0 + seed * 30.0) * 0.35, -t * 2.6, cos(t * 8.0 + seed * 20.0) * 0.35);
		force *= smoothstep(0.1, 0.4, t) * smoothstep(1.0, 0.85, t) * (0.5 + 0.5 * sin(TIME * 3.0 + seed * 90.0));      // più in alto, accanto ai muri, starebbe nel nero
	} else if (kind == SHAFT) {
		// il fascio è luce fra la camera e quello che ha dietro: chi ci entra lo dirada, o sembrerebbe un fantasma
		force *= 1.0 - 0.8 * (1.0 - smoothstep(1.2, 3.0, distance(at.xz - vec2(0.0, 1.0), player_pos.xz)));
		up = normalize(vec3(0.2, 1.0, -0.16));
		right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		at += up * size.y * 0.5;
	} else if (kind == SOOT) {               // piatta sul muro, sopra la torcia: guarda da dove dice la sua base
		right = normalize(MODEL_MATRIX[0].xyz);
		up = vec3(0.0, 1.0, 0.0);
		force *= lowered ? 0.0 : 1.0;
	} else if (kind == PUFF) {
		// uno sbuffo: sale rallentando per `room` metri, si allarga, gira su sé stesso e lo piega il vento
		float t = fract(TIME * 0.24 * sqrt(2.6 / room) + seed);
		float turn = seed * 40.0 + (fract(seed * 19.0) - 0.5) * 2.4 * t;
		vec2 lean = wind_dir * (0.12 + 0.55 * wind_strength) * t * t * room;
		at += vec3(lean.x + sin(seed * 71.0) * 0.12 * t, room * (1.0 - (1.0 - t) * (1.0 - t)) * 0.75 + room * 0.25 * t, lean.y);
		vec3 r0 = right;
		right = r0 * cos(turn) + up * sin(turn);
		up = up * cos(turn) - r0 * sin(turn);
		size *= mix(0.4, 1.9, sqrt(t));
		force *= smoothstep(0.0, 0.22, t) * (1.0 - t) * (1.0 - t * t);
		v_beat = vec4(t, step(0.5, fract(seed * 11.0)), step(0.5, fract(seed * 23.0)), 0.0);
	} else if (kind == SMOKE) {
		force *= lowered ? 0.0 : woken;
		at += normalize(INV_VIEW_MATRIX[3].xyz - at) * 0.45 + up * size.y * 0.5;
	}
	force *= open;
	if (force <= 0.003) {
		size = vec2(0.0);
		at = kind == FLAME || kind == PYRE ? MODEL_MATRIX[3].xyz : at;
	}
	vec3 world = at + right * VERTEX.x * size.x + up * VERTEX.y * size.y;
	v_what = vec4(kind, seed, force, room);
	v_color = COLOR.rgb;
	vec3 pure = COLOR.rgb / max(max(COLOR.r, COLOR.g), max(COLOR.b, 0.001));
	float pale = min(pure.r, min(pure.g, pure.b));                           // un fuoco quasi bianco prende più tinta, che si legga la scala
	pure.b = pure.g > max(pure.r, pure.b) ? mix(pure.b, 1.0, 0.4) : pure.b;   // verde: verso l'acqua, non verso il limone
	v_glare = 1.0 + 0.2 * step(pure.r, 0.6) - 0.32 * smoothstep(0.35, 0.75, pale);
	v_warmth = log2(max(pure, vec3(0.02))) * sqrt(clamp(-1.43 / log(clamp(pale, 0.02, 0.98)), 0.4, 2.6));
	v_dusk = mix(2.5, 3.1, step(pure.g, pure.r) * step(pure.b, pure.r));
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	float kind = v_what.x;
	float force = v_what.z;
	vec2 p = UV * 2.0 - 1.0;                // −1…1, y in basso
	vec3 light = vec3(0.0);
	float cover = 0.0;
	if (kind == FLAME || kind == PYRE) {
		float heat = 0.0;
		float smoke = 0.0;
		vec2 l = v_at;
		float rise = 1.0 - l.y;                                                // 0 in fondo al fotogramma
		if (v_what.w > CANDLE) {                                               // candela: fiamma ferma, a goccia, che appena oscilla
			float y = rise * 1.1 - 0.1;
			float x = (l.x - 0.5) * 2.0 + y * y * (v_beat.z * 2.5 + 0.14 * sin(TIME * 5.1 + v_what.y * 30.0));
			float wide = 0.52 * sqrt(max(y, 0.0)) * (1.0 - y) * 1.9;
			heat = y > 0.0 && y < 1.0 ? smoothstep(0.0, 0.7, 1.0 - abs(x) / max(wide, 0.02)) * mix(0.45, 1.0, smoothstep(0.05, 0.4, y)) : 0.0;
		} else {
			float foot = kind == PYRE ? PYRE_FOOT : FOOT;
			vec2 cells = kind == PYRE ? PYRE_CELLS : CELLS;
			l.x = (l.x - 0.5) * v_beat.y - v_beat.z * v_beat.y * max(rise - foot, 0.0) * (kind == PYRE ? 0.7 : 1.6) + 0.5;
			vec2 dx = dFdx(l) / cells * 0.7;                                   // un po' più nitida: da lontano il cuore non si perde nella media
			vec2 dy = dFdy(l) / cells * 0.7;
			if (l.x > 0.0 && l.x < 1.0 && l.y > 0.0 && l.y < 1.0) {
				vec4 gas = kind == PYRE ? gas_at(pyre_tex, cells, l, v_beat.x, dx, dy) : gas_at(flame_tex, cells, l, v_beat.x, dx, dy);
				float weak = max(1.0 - v_beat.w, 0.0);                             // un fuoco che cova: si accorcia dalle punte e si fa più cupo
				heat = clamp(gas.a * (1.14 - weak * 0.35) - weak * (0.15 + rise * 0.5), 0.0, 1.0);
				smoke = gas.b * min(v_beat.w, 1.0) * smoothstep(foot + 0.02, foot + 0.25, rise);      // non sotto la legna
			}
		}
		light = blaze(heat) * smoothstep(0.0, 0.55, heat) * (0.85 + 0.65 * heat) * v_glare;
		cover = clamp(max(heat * 1.5, smoke * 0.55), 0.0, 0.93);
		light += (exp2(v_warmth * 2.0) * 0.1 + 0.012) * smoke * (1.0 - cover) * (1.0 - rise);      // il fumo prende luce da sotto e si perde in alto
		float far = max(1.0 - length(v_halo), 0.0);
		light += exp2(v_warmth * 1.6) * far * far * far * 0.3 * min(v_what.w, 1.0) * v_what.z * (1.0 - cover);
		force = 1.0;
	} else if (kind == EMBER) {
		light = exp2(v_warmth * mix(0.9, 3.2, v_beat.x)) * (1.0 - smoothstep(0.1, 1.0, length(p)));
	} else if (kind == SOOT) {
		vec2 q = vec2(p.x * (1.15 + 0.45 * p.y), p.y);                         // stretta in basso, si allarga salendo
		float patches = 0.7 + 0.75 * noise(q * vec2(2.5, 1.6) + v_what.y * 30.0) * noise(q * 6.0 + v_what.y * 11.0 + 5.0) * 1.6;
		cover = clamp((1.0 - smoothstep(0.15, 1.0, abs(q.x))) * smoothstep(1.0, 0.3, p.y) * smoothstep(-1.0, 0.2, p.y) * patches, 0.0, 1.0) * force;
	} else if (kind == PUFF) {
		cover = texture(puff_tex, (clamp(UV, 0.0, 1.0) + v_beat.yz) * 0.5).r * min(force, 1.0);
		float low = 1.0 - v_beat.x;
		light = (v_color * air_tint + vec3(0.9, 0.34, 0.08) * low * low * low * low * 0.8) * cover;        // appena sopra il fuoco prende la sua luce
		force = 1.0;
	} else if (kind == SMOKE) {
		// un filo scuro che ondeggia, si allarga e si perde; da sotto prende un po' della luce del fuoco
		float y = 1.0 - UV.y;
		float seed = v_what.y * 40.0;
		float x = p.x + (0.34 * sin(y * 4.6 - TIME * 1.1 + seed) + 0.13 * sin(y * 10.0 - TIME * 2.1 + seed * 1.7)) * y;
		float thick = (1.0 - smoothstep(0.0, 0.14 + 0.5 * y, abs(x))) * smoothstep(0.0, 0.25, y) * (1.0 - y);
		thick *= 0.35 + 0.9 * noise(vec2(x * 3.5 + seed, y * 5.0 - TIME * 1.7));
		cover = thick * 0.6 * min(force, 1.0);
		light = (exp2(v_warmth * 1.7) * 0.1 * (1.0 - y) + 0.018) * thick;
	} else if (kind == GLOW) {
		float r = length(p);
		float glows = noise(p * mix(3.0, 7.0, v_what.w) + TIME * 0.5);      // fra i carboni degli sfiati (1) non arde tutto uguale
		light = v_color * (1.0 - smoothstep(0.15, 1.0, r)) * mix(0.65 + 0.35 * glows, 0.2 + 1.1 * glows * glows, v_what.w);
	} else if (kind == SHAFT) {
		// polvere nella luce, non una tenda: larghe velature che si allargano scendendo e si perdono prima di terra (lì resta la chiazza cotta)
		float x = p.x * (1.25 - 0.25 * p.y);
		float side = 1.0 - smoothstep(0.0, 1.0, abs(x));
		float along = smoothstep(1.0, 0.2, p.y) * smoothstep(-1.0, 0.5, p.y);       // più fitto in basso: in cima si scioglie nel buio
		float rays = 0.25 + 1.15 * noise(vec2(x * 3.4 + v_what.y * 40.0, TIME * 0.05)) + 0.35 * noise(vec2(x * 8.0 - v_what.y * 23.0, p.y * 0.5 + TIME * 0.09));
		light = v_color * side * along * rays;
	} else {
		float r = length(p);
		light = v_color * (1.0 - smoothstep(0.1, 1.0, r));
	}
	ALBEDO = light * force;
	ALPHA = cover;
}
