// Resa di pini, rocce e casa sul plastico (solo mappa del mondo; nel gioco restano i loro materiali). Dal 2026-12-22 fredda e spenta
// come le terre (style-guide → «Direzione»), non più pastello: il nome del file è rimasto.
// Toni scuri schiariti (gamma) senza perdere la tinta, luce che «avvolge» (lato in ombra non nero), ombre schiarite e azzurrine.
#include "res://game/world/world_map/diorama_air.gdshaderinc"
instance uniform float snow_here = 0.0;   // neve di quel luogo oggi (world_map.gd): qui si vedono tutti insieme, quella globale non basta
uniform float pastel_lift : hint_range(0.5, 1.0) = 0.9;   // gamma: sotto 1 schiarisce i toni scuri tenendo la tinta
uniform float pastel_sat : hint_range(0.0, 1.5) = 0.8;
uniform float wrap : hint_range(0.0, 1.0) = 0.25;           // luce che gira oltre il bordo in ombra
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.25;   // luce che resta nelle ombre portate
uniform vec3 shadow_tint : source_color = vec3(0.72, 0.8, 0.98);

vec3 pastel(vec3 c) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, pastel_sat);
	return pow(max(c, vec3(0.0)), vec3(pastel_lift));   // verso il bianco si perdeva il verde: pini grigi
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap), 0.0, 1.0);
	vec3 shade = mix(shadow_tint * shadow_floor, vec3(1.0), ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * d * shade / PI;
}
