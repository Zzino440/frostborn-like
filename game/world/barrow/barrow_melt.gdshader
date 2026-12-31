shader_type spatial;
// Metallo fuso dei tumuli (docs/dungeon.md → «Il metallo fuso»): crepe nel pavimento, canali, colate, stampi. Opaco: sul telefono costa
// quanto un pezzo di pietra. Non illumina niente: la luce che fa attorno è cotta come quella delle torce (BarrowMelt, BarrowRoom.add_heat).
// La crosta scorre in due copie sfasate che si danno il cambio: la corrente può girare gli angoli senza stirare la trama.
// UV: x da sponda a sponda (0 in mezzo, 1 al bordo), y metri dalla sorgente. UV2: corrente sul piano (m/s), o il perno di un pezzo appeso.
// Colore: R quanto è caldo, G 1 = cola a piombo (in mezzo: ci sta arrivando), B 1 = si ravviva quando il PG ci passa accanto, A 0 = appeso (occhi della fornace,
// siviera): sparisce col suo pezzo quando il PG gli sta dietro; 0,75 = trabocca (BarrowSpill).
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D melt_tex : filter_linear_mipmap, repeat_enable, hint_default_black;     // R crosta (0,5 = metà della superficie), G nuvole, B rilievo delle scorie (tools/barrow_melt_tex.py)
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_white;           // R luce a terra, A quanto si vede (BarrowLight)
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 king_color : source_color = vec3(1.0, 0.46, 0.17);
#include "barrow_wake.gdshaderinc"
uniform float asleep = 0.1;
uniform float stir = 1.0;                              // un colpo di maglio del re: le crepe si aprono (BarrowOmen)
instance uniform float flood = 1000.0;                 // fin dove è arrivato il metallo (UV.y): prima è un solco vuoto
instance uniform float heat = 1.0;                     // 1 = com'è nei vertici, meno = si raffredda
instance uniform float surge = -100.0;                 // l'onda più calda che corre nel canale (UV.y)

global uniform vec3 player_pos;

varying vec3 v_world;
varying vec2 v_flow;
varying float v_heat;
varying float v_lit;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_flow = COLOR.a < 0.5 ? vec2(0.0) : UV2;
	if (COLOR.a < 0.5 && (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).z - player_pos.z > 0.5) {
		VERTEX.y -= 60.0;
	}
	if (COLOR.a > 0.5 && COLOR.a < 0.9) {                                      // quello che trabocca (BarrowSpill): dove non è ancora arrivato sta sotto le lastre
		VERTEX.y -= 0.42 * (1.0 - smoothstep(-0.7, 0.3, flood - UV.y));
	}
	float near = 1.0 - smoothstep(0.5, 2.6, distance(v_world.xz, player_pos.xz));
	v_heat = COLOR.r * heat * (1.0 + 0.3 * COLOR.b * near) * stir;
	v_lit = elsewhere(v_world.xz) ? 1.0 : mix(asleep, 1.0, smoothstep(0.0, 3.5, wake.z - distance(v_world.xz, wake.xy))) * smoothstep(0.0, 4.0, wake.z - distance(v_world.xz, wake.xy));
}

void fragment() {
	vec2 at = v_world.xz * 0.25;                                               // una ripetizione ogni quattro metri: zolle di mezzo metro
	vec3 skin = vec3(0.0);
	if (COLOR.g > 0.0) {                                                      // cadendo la crosta si rompe in fili
		skin = texture(melt_tex, vec2(v_world.x * 0.5 + v_world.z * 0.1, v_world.y * 0.14 - v_world.z * 0.14 + TIME * 0.42)).rgb * vec3(0.45, 1.0, 1.0);
	}
	if (COLOR.g < 1.0) {
		float lag = texture(melt_tex, at * 0.3, 3.0).g;                       // il cambio non avviene ovunque insieme: non si vede (sfocata: i blocchi della compressione graffiavano la crosta)
		float one = fract(TIME * 0.22 + lag);
		float two = fract(one + 0.5);
		vec3 flat_skin = mix(texture(melt_tex, at - v_flow * 1.14 * (one - 0.5)).rgb, texture(melt_tex, at + 0.37 - v_flow * 1.14 * (two - 0.5)).rgb, abs(one * 2.0 - 1.0));
		skin = mix(flat_skin, skin, COLOR.g);
	}
	float bank = smoothstep(0.36, 0.86, UV.x + 0.3 * (texture(melt_tex, v_world.xz * 0.6).b - 0.5));       // le sponde sono mangiate, non un filo
	float hot = v_heat * (0.8 + 0.4 * skin.g) * (0.94 + 0.06 * sin(TIME * 1.1 + v_world.x * 0.8 + v_world.z * 1.3));
	hot += 0.35 * heat * exp(-pow((UV.y - surge) / 1.5, 2.0));
	float come = smoothstep(0.0, 0.5, flood - UV.y);
	hot = max(hot, 1.1 * come * (1.0 - come) * 4.0 * heat) * come * (1.0 - bank);        // la testa della colata è la parte più calda
	float gap = 1.0 - smoothstep(hot * 0.75 - 0.12, hot * 0.75 + 0.04, skin.r);        // più è caldo, meno crosta ci sta sopra
	float glow = gap * clamp(hot * 1.15 - skin.r * 0.55, 0.0, 1.5);
	vec3 deep = king_color * king_color * king_color;
	vec4 lamp = texture(light_map, (v_world.xz - map_rect.xy) * map_rect.zw);
	vec3 slag = vec3(0.062, 0.054, 0.052) * (0.1 + 1.6 * skin.b * skin.b) * (0.12 + 0.28 * smoothstep(0.0, 0.5, lamp.r) + king_color * min(lamp.r, 1.0) * 0.3);      // carbone, non mattone: il rosso lo fanno le vene
	vec3 shown = mix(slag, deep * 0.5, smoothstep(0.02, 0.3, glow));
	shown = mix(shown, king_color * vec3(1.0, 0.85, 0.7), smoothstep(0.25, 0.65, glow));
	shown = mix(shown, mix(king_color, vec3(1.0, 0.78, 0.32), 0.55), smoothstep(0.65, 1.35, glow));
	shown += deep * 0.05 * hot * (1.0 - gap);                                    // la crosta sottile lascia passare un po' di rosso
	float seen = smoothstep(0.04, 0.85, lamp.a);
	float speck = 52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)));
	ALBEDO = shown * seen * v_lit + (fract(speck + vec3(0.0, 0.33, 0.67)) - 0.5) * 2.0 / 1023.0;    // la grana di barrow_stone
}
