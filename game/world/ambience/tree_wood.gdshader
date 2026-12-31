shader_type spatial;
// Tronco, rami, piede, tacca, ceppo e fondo del tronco caduto.
// Vertici: COLOR r = luce, g = legno secco, b = quanto flette, a = 0 pigna, 0.2–1 raggio del ramo; UV2 = fase, peso del suolo (x 1 = bordo del ceppo,
// 3 = legno fresco; .5 con un peso del suolo = tronco steso e la sua lettiera).
#include "res://game/world/ambience/tree_sway.gdshaderinc"
uniform sampler2D cut_tex : source_color, filter_linear_mipmap, repeat_enable;       // legno fresco: testa, faccia dell'accetta, fibre
uniform sampler2D floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // la texture del terreno sotto l'albero (litter_id), A = altezza
uniform vec3 floor_mean = vec3(0.056, 0.043, 0.033);                                 // il suo colore medio, lineare, e quanto si ripete: come in terrain_light.gdshader
const float FLOOR_SCALE = 0.21;
uniform float girth = 0.19;                   // raggio del tronco alla tacca: lo stesso di hit_radius nella scena dell'albero
uniform float bark_v = 0.458;                 // quanta texture passa in un metro di tronco, lì
uniform float bark_deep = 9.0;                // quanto è scura la corteccia: più è chiara, più è basso (betulla)
instance uniform float chop = 0.0;            // quanto è entrata la tacca, 0-1
instance uniform float chop_dir = 0.0;        // da dove arriva l'accetta: angolo attorno al tronco, nel verso del modello
instance uniform float cut_new = 0.0;         // legno tagliato: 1 = adesso, 0 = da tempo, scuro e spento
const float CUT_Y = 0.68;                     // le stesse misure di tools/trees/cut.py e felling.gd
const float CUT_HALF = 0.12;
const float CUT_DEEP = 1.2368;                // in raggi
varying vec4 notch;           // lungo il taglio, di lato, altezza; 3 = legno fresco di ceppo e troncone, modellato con l'accetta che arriva da +x
varying vec4 bark;            // luce, legno secco, pigna, quanto prende la neve portata dal vento
varying vec4 foot;            // 1 = segue il terreno (radici, lettiera, pigne cadute); neve che il suolo ha qui; altezza sulla neve ammucchiata, sul suolo
varying vec4 place;           // dove sul terreno (xz), altezza nell'albero, quanto guarda in su
varying vec4 soil;            // colore del suolo qui sotto, tinta di quest'albero
varying vec3 floor_n;         // da che parte guarda il suolo, nella vista
varying float wire;           // quanto un rametto è più sottile di un pixel

void vertex() {
	vec3 v = VERTEX;
	float deep = girth * CUT_DEEP;
	vec2 to_axe = vec2(cos(chop_dir), sin(chop_dir));
	float kind = UV2.x;
	if (kind > 2.5) {
		mat2 turn = mat2(to_axe, vec2(-to_axe.y, to_axe.x));
		v.xz = turn * v.xz;
		NORMAL.xz = turn * NORMAL.xz;
	}
	notch = vec4(dot(v.xz, to_axe), dot(v.xz, vec2(-to_axe.y, to_axe.x)), v.y, kind);
	bool stump = abs(UV2.x - 1.0) < 0.02;                                                // ultimo anello del ceppo
	if ((felled > 0.0 || stump) && kind < 2.5 && abs(v.y - CUT_Y) < 0.05) {      // la corteccia arriva fin dove il legno ha ceduto
		float away = CUT_HALF * pow(max(notch.x - girth + deep, 0.0) / deep, 0.85);
		if (notch.x < girth - deep) away = -0.020 - 0.013 * sin(5.0 * atan(-notch.y, notch.x) + 1.3);
		float to = CUT_Y + (stump ? -away : away);
		UV.y -= (to - v.y) * bark_v;
		v.y = to;
	} else if (felled > 0.0 && kind < 2.5 && v.y < CUT_Y) {                      // il piede resta al ceppo
		v = vec3(0.0, CUT_Y + CUT_HALF, 0.0);
	}
	if (chop > 0.0 && kind < 0.5 && abs(v.y - CUT_Y) < 0.13) {                  // i tre anelli della tacca: bordo, fondo, bordo
		float ring = round((v.y - CUT_Y) / 0.12);
		float to = CUT_Y + ring * CUT_HALF * (0.45 + 0.55 * chop);
		UV.y -= (to - v.y) * bark_v;                                            // la corteccia non scorre
		v.y = to;
		notch.z = to;
		if (ring == 0.0) v.xz -= to_axe * max(notch.x - (girth - deep * chop), 0.0);
	}
	VERTEX = v + sway(v, COLOR.b, UV2.x, MODEL_MATRIX, TIME);
	wire = 0.0;
	float twig_up = 2.0;                                                         // un rametto prende la neve solo sopra: tutto bianco, su un suolo bianco sparirebbe
	if (COLOR.a > 0.1 && COLOR.a < 0.99 && PROJECTION_MATRIX[3][3] < 0.5) {      // un rametto più sottile di un pixel si spezzerebbe in puntini, ognuno con la sua luce:
		float r = (COLOR.a - 0.2) * 0.04;                                       // non scende mai sotto, guarda tutto in su e si confonde con quello che ha dietro
		float px = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		wire = 1.0 - clamp(r / (0.75 * px), 0.0, 1.0);
		VERTEX += NORMAL * max(0.75 * px * smoothstep(0.0, 0.004, r) - r, 0.0);
		twig_up = NORMAL.y;
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.85 * smoothstep(1.7, 0.7, r / px)));
	}
	float hug = textureSize(floor_height, 0).x == FLOOR_SIDE ? UV2.y : 0.0;
	float lay = -1.0;
	vec2 ground_at = (MODEL_MATRIX * vec4(v, 1.0)).xz;
	soil = vec4(vec3(0.05), mix(0.9, 1.1, wood_noise(floor(MODEL_MATRIX[3].xz * 7.0))));
	floor_n = vec3(0.0, 0.0, 1.0);
	float far = max(length(v.xz), 0.001);
	float out_ = far * 0.19 / girth;
	float fall = clamp((0.56 - out_) / 0.36, 0.0, 1.0);
	float collar = 0.165 * fall * fall - 0.008 - 0.10 * smoothstep(0.44, 0.62, out_);      // il profilo della neve che si ammucchia attorno al tronco: arriva piatta al suolo
	float above = v.y - collar;
	float over = v.y;
	if (hug > 0.0) {
		vec2 there = (ground_at + 0.5) / float(FLOOR_SIDE) + 0.5;
		vec4 look = textureLod(floor_look, there, 0.0);
		vec3 dune = textureLod(floor_drift, ground_at / 27.0, 0.0).rgb;
		soil.rgb = look.rgb * (1.0 + 0.3 * (dune.r - 0.6));
		lay = snow_amount > 0.0 ? snow_amount * 1.4 - 0.9 + look.a + dune.r * 0.8 : -1.0;
		float rise = floor_at(ground_at) + v.y * length(MODEL_MATRIX[1].xyz) - (MODEL_MATRIX * vec4(v, 1.0)).y;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, rise * hug, 0.0);                  // in verticale anche se l'oggetto è inclinato (tronchi a terra)
		// dove il suolo è tutto bianco il piede diventa un colletto di neve: le valli si riempiono, le radici restano gobbe appena accennate, le punte
		// spariscono. Prima no: attorno si vedono ancora gli aghi, e del colletto si vedrebbe l'orlo
		float cover = smoothstep(0.08, 0.38, lay) * min(hug * 2.2, 1.0) * step(kind, 0.3);      // un tronco steso non ha colletto
		float y = v.y - 0.060 * smoothstep(-0.65, -0.25, lay) * (1.0 - smoothstep(0.0, 0.07, v.y)) * hug;      // appena imbianca, la lettiera fra una radice e l'altra lascia il posto al suolo vero
		y = mix(y, collar + 0.14 * max(v.y - collar, 0.0), cover);
		VERTEX.y += y - v.y;
		float tilt = 1.3 * fall * fall * smoothstep(0.18, 0.62, fall) / far;                 // all'orlo guarda in su come il suolo: non si vede dove comincia
		NORMAL = normalize(mix(NORMAL, normalize(vec3(v.x * tilt, 1.0, v.z * tilt)), 0.96 * cover));
		vec2 lean = textureLod(floor_lean, there, 0.0).rg;                                   // e pende come il suolo, dune comprese: prende la stessa luce
		dune = vec3(dune.g * 2.0 - 1.0, 0.0, dune.b * 2.0 - 1.0) * 0.3 * smoothstep(0.0, 0.26, lay - 0.1);
		dune = normalize(vec3(lean.x, 1.0, lean.y)) - dune;
		floor_n = (VIEW_MATRIX * vec4(dune, 0.0)).xyz;
		vec3 up = dune * mat3(MODEL_MATRIX);
		NORMAL = normalize(NORMAL + vec3(up.x, 0.0, up.z) / up.y * NORMAL.y * hug);
		above = y - collar;
		over = y;
	}
	foot = vec4(hug, lay, above, over);
	place = vec4(ground_at, v.y, twig_up < 1.5 ? twig_up : normalize(NORMAL).y);                          // la neve si è posata con l'albero in piedi: cadendo non cambia lato
	bark = vec4(COLOR.rg, step(COLOR.a, 0.1), max(dot(normalize(MODEL_NORMAL_MATRIX * NORMAL).xz, -wind_dir), 0.0) * (1.0 - snow_shed));
	if (felled > 0.0) {
		vec3 m = NORMAL;
		VERTEX = settle(VERTEX, COLOR.b, UV2.x, MODEL_MATRIX, m);
		NORMAL = m;
	}
}

// Neve del terreno in un punto alto `high`: la stessa formula di terrain_light.gdshader. `dusted` = quanto è spolverato, e bagnato, sotto
float floor_snow(float lay, float high, out float dusted) {
	high = max(high, 0.38);
	dusted = smoothstep(-0.62 + 0.3 * high, -0.2 + 0.25 * high, lay);
	return max(smoothstep(0.0, 0.26, lay - high * 0.2), dusted * (0.68 - 0.42 * smoothstep(0.1, 0.9, high)));
}

void fragment() {
	vec4 skin = clamp(bark, 0.0, 1.0);                 // sull'orlo di un ramo sottile, con l'antialiasing, i valori dei vertici escono dai limiti: puntini bianchi
	float hug = foot.x;
	float lay = foot.y;
	float foot_h = place.z;
	vec4 t = notch.w > 2.5 ? vec4(texture(cut_tex, UV).rgb, 0.0) : texture(albedo_tex, UV);
	float fresh = notch.w > 2.5 ? 1.0 : 0.0;
	vec3 c = t.rgb * mix(soil.a * albedo.rgb, vec3(1.0), fresh);
	if (chop > 0.0 && notch.w < 0.5) {
		float k = 1.0 - abs(notch.z - CUT_Y) / (CUT_HALF * (0.45 + 0.55 * chop));   // 1 in fondo alla tacca, 0 al bordo
		float inside = k > 0.0 ? notch.x - girth * (1.0 - CUT_DEEP * chop * k) : -1.0;
		vec3 wood = texture(cut_tex, vec2(0.5 + 0.5 * clamp(notch.y / girth * 0.5 + 0.5, 0.02, 0.98), 0.02 + 0.40 * (1.0 - k))).rgb;
		fresh = smoothstep(0.004, 0.012, inside);
		c = mix(c * (1.0 - 0.55 * smoothstep(-0.010, 0.004, inside)), wood * mix(1.05, 0.30, smoothstep(0.20, 0.95, k)), fresh);
		vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = normalize(mix(NORMAL, flat_n * (flat_n.z < 0.0 ? -1.0 : 1.0), fresh));
	}
	c = mix(c, dot(c, vec3(0.4, 0.5, 0.1)) * vec3(0.68, 0.42, 0.24), fresh * (1.0 - cut_new));      // il taglio invecchia: più scuro e spento
	float rough = clamp(t.g * bark_deep, 0.0, 1.0);                                 // 0 = fessura, 1 = scaglia: la neve si ferma sulle scaglie, con l'orlo rotto
	float l = dot(c, vec3(0.4, 0.5, 0.1));
	c = mix(c, l * vec3(1.42, 1.08, 0.76), skin.y * 0.8);                       // legno secco: più grigio e più chiaro
	c = mix(c, l * vec3(1.75, 1.10, 0.66), skin.z);                            // pigne: bruno caldo
	float drifted = smoothstep(0.12, 0.38, lay) * (1.0 - smoothstep(0.012, 0.034, foot.z - 0.024 * (rough - 0.5))) * step(0.02, hug);     // dove il piede è sotto quella neve
	float floor_k = max(t.a, drifted) * step(0.02, hug) * (1.0 - skin.z);                  // la lettiera ai piedi: stesso colore del suolo attorno
	float blot = sin(foot_h * 7.3 + notch.y * 17.0) * sin(foot_h * 3.1 - notch.x * 13.0 + 1.7) + (0.45 + 0.45 * sin(foot_h * 4.7 + notch.x * 9.0)) * sin(foot_h * 27.0 + 3.0 * sin(foot_h * 11.0 + notch.y * 31.0));
	float stuck = clamp(skin.w * 1.80 - 0.72 + 0.42 * blot + (rough - 0.55) * 0.5, 0.0, 1.0) * smoothstep(0.0, 0.14, skin.w) * smoothstep(0.15, 0.5, foot_h);      // la neve portata dal vento resta attaccata al fusto da un lato, a chiazze
	float up = max(clamp(place.w, -1.0, 1.0), smoothstep(0.30, 0.62, stuck) * 0.92);
	float k = smoothstep(0.08, 0.30, (1.0 - (1.0 - snow_amount) * (1.0 - crust * (1.0 - smoothstep(0.0, 0.3, hug)))) * 1.5 - 0.1 - (1.0 - up) * 1.7 + (rough - 0.6) * 0.30);      // la formula di snow_by, col bordo più netto
	float dusted;
	if (hug > 0.0) k = mix(k, min(k, floor_snow(lay, rough, dusted)), hug);      // le radici sono bianche quanto il suolo da cui escono
	k *= 1.0 - snow_shed * mix(0.6 * smoothstep(0.15, 0.50, foot_h), 1.0, fresh);     // scrollato, il piede tiene la sua; sul taglio nuovo nessuna
	c = mix(c, vec3(0.055, 0.047, 0.037), 0.55 * clamp(wire, 0.0, 1.0));
	c = mix(c, SNOW_COLOR * mix(vec3(0.62, 0.74, 0.92), vec3(1.0), clamp(mix(place.w, up, 0.30), 0.0, 1.0)) * (0.94 + 0.12 * rough), k);
	vec2 dx = dFdx(place.xy) * FLOOR_SCALE;
	vec2 dy = dFdy(place.xy) * FLOOR_SCALE;
	float lit = mix(mix(0.35, 1.1, skin.x), 1.05, k * 0.7);
	if (floor_k > 0.0) {                                                      // la terra ai piedi è quella del terreno, aghi e neve compresi
		vec4 g = textureGrad(floor_tex, place.xy * FLOOR_SCALE + 0.5, dx, dy);
		vec3 ground = mix(floor_mean, g.rgb, 0.6);
		ground = soil.rgb * mix(vec3(dot(ground, vec3(0.3, 0.59, 0.11))), ground, 0.7) / mix(vec3(dot(floor_mean, vec3(0.3, 0.59, 0.11))), floor_mean, 0.7);
		float w = floor_snow(lay, g.a, dusted);
		ground = mix(ground * (1.0 - 0.3 * dusted), SNOW_COLOR, w);
		float blow = smoothstep(0.38, 0.65, wind_strength + wind_gust * 0.35) * smoothstep(0.3, 0.6, snow_amount);      // la neve sciolta che striscia col vento forte
		if (blow > 0.01) {
			vec2 way = vec2(dot(place.xy, wind_dir), dot(place.xy, vec2(-wind_dir.y, wind_dir.x)));
			float run = textureLod(floor_drift, vec2(way.x * 0.022 - TIME * 0.2, way.y * 0.21 + textureLod(floor_drift, place.xy / 27.0, 0.0).b * 0.4), 0.0).g;
			ground = mix(ground, vec3(0.56, 0.63, 0.73), smoothstep(0.52, 0.85, run) * blow * 0.65);
		}
		c = mix(c, ground, floor_k);
		float rise = smoothstep(0.0, 0.05, foot.w);                            // all'orlo, dove il piede esce dal suolo, ha anche la sua luce: non si vede dove comincia
		lit = mix(lit, mix(1.0, mix(mix(0.35, 1.02, skin.x), 1.0, max(w * 0.7, drifted)), rise), floor_k);
		NORMAL = normalize(mix(NORMAL, mix(normalize(floor_n), NORMAL, rise), floor_k));
	}
	c *= 1.0 - mix(0.32, 0.24, floor_k) * rain_amount;
	ALBEDO = c * lit;
	ROUGHNESS = mix(slick(0.92), 1.0, floor_k);
	SPECULAR = 0.25 * (1.0 - floor_k);
}
