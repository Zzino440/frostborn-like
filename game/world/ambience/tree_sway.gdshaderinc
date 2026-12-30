// Alberi da script (tools/trees/README.md), parte comune a fronde e legno: vento a tre velocità, colpi, caduta, suolo sotto il piede.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
#include "res://game/world/ambience/snow.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float height = 5.1;
uniform float bend = 0.045;
uniform float crust = 0.0;                      // la neve che porta sempre, anche quando attorno non ce n'è (Picchi di ferro); quella che cade si aggiunge
instance uniform float wind_weight = 1.0;
instance uniform float snow_shed = 0.0;
instance uniform vec2 whip = vec2(0.0);         // colpi, caduta, schianto: di quanti metri si spostano cima e punte dei rami, nel verso del modello
instance uniform float felled = 0.0;            // 0 in piedi; 1 abbattuto: i rami che finirebbero sotto terra si piegano lungo il suolo; oltre 1, i metri di cui sprofonda

float wood_noise(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

vec3 sway(vec3 v, float flex, float phase, mat4 model, float time) {
	vec3 origin = model[3].xyz;
	float seed = dot(origin.xz, vec2(0.37, 0.21));
	float wave = 0.5 + 0.5 * sin(dot(origin.xz, wind_dir) * 0.12 - time * 1.6);
	float gust = wind_gust * mix(0.55, 1.0, wave);
	float force = wind_strength + gust;
	float lean = force * (0.75 + 0.25 * sin(time * 0.9 + seed)) + 0.3 * force * sin(time * 1.9 + seed * 1.7);
	float h = clamp(v.y / height, 0.0, 1.2);
	vec3 dir = normalize(inverse(mat3(model)) * vec3(wind_dir.x, 0.0, wind_dir.y));
	vec3 o = dir * (bend * height * h * h * lean);                                   // 1: il tronco
	float b = phase * 6.283;
	float f2 = flex * flex;
	float lag = flex * 1.3;                                                            // la punta arriva dopo l'attacco: il ramo frusta, non si inclina tutto insieme
	float lee_side = dot(v.xz, dir.xz) / (length(v.xz) + 0.35);                         // 1 = dalla parte dove va il vento
	o.y += f2 * (0.055 * force * (sin(time * 1.7 + seed + b - lag) + 0.6 * sin(time * 2.9 + b * 2.3 - lag * 1.5)) + gust * (0.030 * sin(time * 5.6 + b * 3.1 - lag * 2.4) - 0.06 + 0.10 * lee_side));   // 2: ogni ramo per conto suo
	o += dir * f2 * (0.05 * force * sin(time * 1.3 + b * 1.7 - lag) + 0.07 * gust);
	o += vec3(1.0, 0.5, -0.8) * f2 * (0.010 * (0.4 + force) * sin(time * 5.3 + dot(v, vec3(2.3, 1.7, 3.1))) + 0.007 * gust * sin(time * 11.0 + dot(v, vec3(5.1, 3.3, 4.7))));   // 3: gli aghi
	o.y -= f2 * 0.17 * (1.0 - (1.0 - snow_amount) * (1.0 - crust)) * smoothstep(snow_shed - 0.08, snow_shed + 0.02, phase + 0.02);   // la neve pesa; quando cade il ramo torna su
	o *= wind_weight;
	vec2 out_ = v.xz / (length(v.xz) + 0.05);
	o.xz += (whip - out_ * dot(whip, out_) * 0.7 * flex) * (0.30 * h * h + f2);         // il ramo si piega di lato, non si allunga
	return o;
}

// Il piede segue il terreno e ne prende colore e luce: altezze, aspetto e pendenza del suolo, un punto per metro attorno all'origine (GroundMaps)
global uniform highp sampler2D floor_height : filter_nearest, repeat_disable;
global uniform highp sampler2D floor_look : filter_linear, repeat_disable;      // rgb = colore medio del suolo, lineare; a = quanta neve si posa
global uniform highp sampler2D floor_lean : filter_linear, repeat_disable;      // da che parte pende il terreno
global uniform mediump sampler2D floor_drift : filter_linear, repeat_enable;    // le dune (`drift_map` del terreno): r altezza, gb pendenza
const int FLOOR_SIDE = 128;

float floor_at(vec2 p) {                          // la superficie vera: triangoli da 1 m, diagonale (0,0)-(1,1)
	if (textureSize(floor_height, 0).x != FLOOR_SIDE) return -1000.0;              // fuori da una mappa (viewer, prove): niente suolo
	vec2 b = floor(p);
	vec2 f = p - b;
	ivec2 i = ivec2(b) + FLOOR_SIDE / 2;
	float a = texelFetch(floor_height, i, 0).r;
	float e = texelFetch(floor_height, i + ivec2(1), 0).r;
	if (f.x >= f.y) {
		float c = texelFetch(floor_height, i + ivec2(1, 0), 0).r;
		return a + (c - a) * f.x + (e - c) * f.y;
	}
	float d = texelFetch(floor_height, i + ivec2(0, 1), 0).r;
	return a + (d - a) * f.y + (e - d) * f.x;
}

// Abbattuto: quello che finirebbe sotto terra si piega verso la cima e si posa, lungo quanto era; `pile` = quanto sta sopra il suolo.
vec3 settle(vec3 p, float flex, float phase, mat4 model, inout vec3 n) {
	vec3 w = (model * vec4(p, 1.0)).xyz;
	if (flex > 0.001) {
		float axis = (model * vec4(0.0, p.y, 0.0, 1.0)).y;                             // il tronco a questa altezza
		float pile = 0.03 + 0.17 * fract(phase * 5.7) * (0.25 + 0.75 * flex);
		float room = max(axis - floor_at(w.xz) - pile, 0.03);
		float drop = axis - w.y;
		if (drop > room) {
			w.xz += normalize(model[1].xz + vec2(1e-4)) * sqrt(drop * drop - room * room) * 0.85;
			w.y = floor_at(w.xz) + pile;
			n = normalize(mix(n, normalize(inverse(mat3(model)) * vec3(0.0, 1.0, 0.0)), smoothstep(0.0, 0.3, drop - room) * 0.75));
		}
	}
	float under = max(felled - 1.0, 0.0);
	if (flex > 0.001) w.y = mix(w.y, floor_at(w.xz), min(under * 1.1, 0.85));                   // sprofondando la chioma si affloscia: nessun ramo resta dritto fuori dal suolo
	w.y -= under;
	return (inverse(model) * vec4(w, 1.0)).xyz;
}
