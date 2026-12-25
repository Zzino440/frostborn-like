shader_type spatial;
// Vegetazione mossa dal vento, parti opache (corteccia, legno). Stesso aspetto dello StandardMaterial
// del .glb (texture, doppia faccia), più: la pianta si piega dal piede. Fronde: wind_sway_cutout.gdshader.
// Il vento arriva dai parametri globali (project.godot → shader_globals) scritti dal nodo Wind
// (game/world/ambience/wind.gd). Il materiale lo crea tools/godot/import_vegetation.gd all'import.
render_mode cull_disabled;

#include "res://game/world/ambience/wind_sway.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = mix(c.rgb, snow_on(c.rgb, snow_up, c.g), COLOR.a * (1.0 - snow_shed));   // COLOR.a = quanta neve prende il punto (poca sulle bacche); 1 dove il modello non ha colore per vertice
	ROUGHNESS = slick(roughness_value);
	if (foot > 0.0) {
		AO = mix(0.35, 1.0, smoothstep(0.0, foot, foot_h));
		AO_LIGHT_AFFECT = 0.4;
	}
}
