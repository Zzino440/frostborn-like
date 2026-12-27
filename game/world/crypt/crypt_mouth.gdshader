shader_type spatial;
// Gli ingressi delle cripte (CryptEntrance; docs/dungeon.md → «Gli ingressi»). La pietra ha la trama stesa dal mondo, spostata da un masso
// all'altro; gli arredi (`atlas`) prendono quella dipinta dei tumuli. L'ombra è cotta nei vertici, così in fondo al cunicolo è nero davvero
// anche a mezzogiorno. Il chiarore freddo che sale da sotto è cotto anche lui: si accende quando il PG si avvicina (`awake`).
// Colori dei vertici (tools/blender/barrow_kit/mouths.py): R luce, G tinta del pezzo, B quello che lo ricopre (0 roccia, 0,5 terra, 1 zolle)
// o, negli arredi, quanto brilla da sé; A quanto lo tocca il chiarore.
#include "res://game/world/ambience/snow.gdshaderinc"
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;       // colore e altezza (alfa)
uniform sampler2D atlas_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool atlas = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D soil_tex : source_color, filter_linear_mipmap, repeat_enable;        // la terra smossa: nei giunti, sui gradini, al piede dei massi
uniform sampler2D cover_tex : source_color, filter_linear_mipmap, repeat_enable;       // quello che ci cresce o ci si posa sopra: il suolo di quella terra
uniform float ground_level = 0.0;                                     // quota della soglia
uniform vec3 ground_color = vec3(1.0);                                // la tinta del suolo di quella terra (ZoneProps.ground_tint)
uniform float span = 2.2;                                             // metri di una ripetizione della trama
uniform vec3 glow_color : source_color = vec3(0.42, 0.66, 0.9);
uniform float glow = 0.6;
uniform float awake = 0.0;                                            // 0 dorme, 1 il PG è vicino (CryptEntrance)

uniform float soil_scale = 0.21;                                      // ripetizioni al metro nel terreno: metà di `uv_scale` (terrain_assets.tres)
uniform float cover_scale = 0.21;
global uniform vec4 air_fog;                                          // la nebbia di adesso (Ambience): colore lineare, quanto copre in fondo
global uniform vec4 air_reach;                                        // da dove a dove, in metri dalla camera; quota e forza di quella che riempie le conche

const float GROUND_SAT = 0.7;                                         // terra e zolle continuano la trama e il colore del terreno (terrain_light.gdshader)

varying vec3 at;
varying vec3 up_normal;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(up_normal);
	vec4 c;
	vec3 own = vec3(0.0);
	if (atlas) {
		c = texture(atlas_tex, UV);
		c.rgb *= tint * mix(0.62, 1.18, COLOR.g);
		own = c.rgb * COLOR.b * 2.5;
	} else {
		vec3 w = pow(abs(n), vec3(4.0));
		vec3 p = at / span + vec3(7.31, 3.17, 5.73) * COLOR.g;
		vec4 side = texture(stone_tex, abs(n.x) > abs(n.z) ? p.zy : p.xy);
		vec4 top = texture(stone_tex, p.xz);
		c = mix(side, top, w.y / (w.y + max(w.x, w.z)));
		float grain = c.a;
		c.rgb *= tint * mix(0.8, 1.16, COLOR.g) * mix(0.55, 1.2, grain);
		vec2 flat_at = at.xz - n.xz * (at.y - ground_level);                             // la quota srotolata lungo il pendio: niente strisce dove è ripido
		vec4 soil = texture(soil_tex, flat_at * soil_scale + 0.5);
		vec4 turf = texture(cover_tex, flat_at * cover_scale + 0.5);
		soil.rgb = mix(vec3(dot(soil.rgb, vec3(0.3, 0.59, 0.11))), soil.rgb, GROUND_SAT) * ground_color * mix(0.86, 1.12, COLOR.g);
		turf.rgb = mix(vec3(dot(turf.rgb, vec3(0.3, 0.59, 0.11))), turf.rgb, GROUND_SAT) * ground_color * mix(0.86, 1.12, COLOR.g);
		c = mix(c, soil, smoothstep(grain - 0.22, grain + 0.22, COLOR.b * 3.0 - 0.25));
		float grown = smoothstep(soil.a - 0.22, soil.a + 0.22, COLOR.b * 3.0 - 1.75);
		c = mix(c, turf, grown);
		if (snow_amount > 0.0) {                                                         // sul suolo intatto la spolverata del terreno, che si ferma nelle parti basse
			float high = max(c.a, 0.38);
			float dust = smoothstep(-0.62 + 0.3 * high, -0.2 + 0.25 * high, snow_amount * 1.4 - 0.5 - (1.0 - n.y) * 1.6);
			c.rgb = mix(c.rgb * (1.0 - 0.3 * dust * grown), SNOW_COLOR, dust * grown * (0.68 - 0.42 * smoothstep(0.1, 0.9, high)));
		}
	}
	float lit = COLOR.r;
	vec3 seen = snow_by(c.rgb * (1.0 - 0.32 * rain_amount), n.y, c.a, snow_amount * smoothstep(0.3, 0.72, lit));      // al riparo, verso la porta, non nevica
	ALBEDO = seen * lit;
	float breath = 0.82 + 0.18 * sin(TIME * 1.3 + at.x * 0.7) * sin(TIME * 0.47);
	EMISSION = (glow_color * (0.12 + c.rgb) * COLOR.a * glow + own) * awake * breath;
	ROUGHNESS = slick(0.93);
	SPECULAR = (0.25 + 0.25 * rain_amount) * lit;
	// La nebbia di Godot riempirebbe la trincea di bianco e il buio della porta sparirebbe: qui ce n'è un terzo, e nel nero quasi niente
	float far = air_fog.a * smoothstep(air_reach.x, air_reach.y, length(VERTEX));
	float low = 1.0 - exp(min(0.0, (at.y - air_reach.z) * air_reach.w));
	FOG = vec4(air_fog.rgb, max(far, low * 0.32) * mix(0.2, 1.0, smoothstep(0.0, 0.4, lit)));
}
