shader_type spatial;
// I tumuli dei re sul plastico (docs/world.md → «Mappa del mondo» → *Tumuli dei re*). Forme e colori dei vertici vengono da
// tools/blender/barrow_kit/mounds.py: R luce (angoli e ombra del sole già dentro), G tinta, B quello che ricopre la pietra (0,5 terra,
// 1 zolle o neve) o quanto un arredo fa luce da sé, A quanto lo tocca il chiarore del re (1 = brace viva, nelle crepe).
// Al piede prende il colore cotto del suolo che ha sotto: dal prato sale al tumulo senza un orlo.
#include "res://game/world/ambience/snow.gdshaderinc"
#include "res://game/world/world_map/pastel.gdshaderinc"
#include "res://game/world/world_map/diorama_sheet.gdshaderinc"
#include "res://game/world/world_map/king_pulse.gdshaderinc"
uniform bool atlas = false;                                                            // gli arredi: trama dipinta (barrow_props_atlas.py)
uniform sampler2D atlas_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;       // colore e altezza (alfa)
uniform sampler2D cover_tex : source_color, filter_linear_mipmap, repeat_enable;       // colore e altezza (alfa)
uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_disable;         // il suolo cotto del plastico
uniform vec3 tint = vec3(1.0);
uniform vec3 cover_tint = vec3(1.0);
uniform vec3 soil_tint = vec3(0.8, 0.66, 0.52);
uniform float span = 3.4;                                                              // metri del modello per ripetizione
uniform float iced = 0.0;                                                              // quanta neve ha addosso tutto l'anno
uniform float melt = 0.0;                                                              // 1 = la pietra è calda, qui la neve non si ferma
uniform vec3 glow_color : source_color = vec3(1.0, 0.4, 0.1);
uniform float glow = 0.0;
uniform int rhythm = 0;                                                                // king_pulse: 0 respiro, 1 martellate, 2 a ogni luce che entra
uniform vec3 origin;                                                                   // dove sta il plastico nel mondo (WorldMap)
uniform float winter = 0.0;                                                            // 1 = oggi c'è neve dappertutto, come diorama_terrain

varying vec3 at;
varying vec3 own_normal;
varying vec3 seat;                                                                     // xz sul plastico, y altezza dal suolo

void vertex() {
	at = VERTEX;
	own_normal = NORMAL;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seat = vec3(w.x - origin.x, w.y - MODEL_MATRIX[3].y, w.z - origin.z);
}

void fragment() {
	vec3 n = normalize(own_normal);
	vec4 c;
	float shine = 0.0;
	float snow = snow_here * (1.0 - melt);
	if (atlas) {
		c = texture(atlas_tex, UV);
		c.rgb *= tint * mix(0.62, 1.18, COLOR.g);
		shine = COLOR.b;
		snow = max(snow, iced);
	} else {
		vec3 w = pow(abs(n), vec3(4.0));
		vec3 p = at / span + vec3(7.31, 3.17, 5.73) * COLOR.g;                         // ogni masso legge la trama altrove
		c = mix(texture(stone_tex, abs(n.x) > abs(n.z) ? p.zy : p.xy), texture(stone_tex, p.xz), w.y / (w.y + max(w.x, w.z)));
		float grain = c.a;
		c.rgb *= tint * mix(0.78, 1.18, COLOR.g) * mix(0.55, 1.2, grain);
		vec4 turf = texture(cover_tex, at.xz / 4.6);
		turf.rgb = mix(turf.rgb * mix(soil_tint, cover_tint, smoothstep(0.62, 0.85, COLOR.b)) * mix(0.84, 1.14, COLOR.g), vec3(0.34, 0.39, 0.46), iced);
		float grown = smoothstep(grain - 0.25, grain + 0.25, COLOR.b * 3.0 - 0.3);
		c = mix(c, turf, grown);
		snow = max(snow, iced * COLOR.b);
	}
	vec3 seen = snow_by(pastel(c.rgb), n.y, c.a, snow) * COLOR.r * (1.0 - step(0.95, COLOR.a));
	float foot = atlas ? 0.0 : smoothstep(mix(0.11, 0.30, smoothstep(0.35, 0.5, COLOR.b)), 0.0, seat.y + (c.a - 0.5) * 0.1);   // zolle e terra larghe, pietre appena
	vec3 below = texture(ground, sheet(seat.xz)).rgb / SCALE;
	below = mix(below, snowed(below, mix(0.10, 0.22, iced)), winter);
	ALBEDO = seen * (1.0 - foot) * cloud_shade(seat.xz + origin.xz);
	float pulse = rhythm == 1 ? 0.42 + 0.95 * hammer(TIME) : rhythm == 2 ? 0.55 + 1.1 * arrival(TIME) : 0.7 + 0.3 * breath(TIME + at.x * 0.4);
	float hot = COLOR.r * (0.55 + 0.6 * pulse) * (0.6 + 0.4 * max(n.y, 0.0)) - (1.0 - c.a) * 0.35;   // brace viva: scura nelle crepe e sui fianchi, dove si raffredda
	vec3 ember = glow_color * vec3(0.55, 0.3, 0.25) * smoothstep(0.02, 0.4, hot) + glow_color * vec3(1.0, 1.1, 1.0) * smoothstep(0.35, 1.0, hot);
	vec3 lit = mix(glow_color * (0.08 + c.rgb) * COLOR.a * pulse, ember, step(0.95, COLOR.a));
	EMISSION = (lit + glow_color * c.rgb * shine * 2.4 * pulse) * glow * (1.0 - foot)
			+ below * foot * cloud_shade(seat.xz + origin.xz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
