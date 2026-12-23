shader_type spatial;
// Come wind_sway.gdshader, per le fronde: con ritaglio alfa.
render_mode cull_disabled;

#include "res://game/world/ambience/wind_sway.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo * COLOR;   // COLOR = tinta dell'istanza (felci: ZoneProps.fern_tint), bianco per le altre piante
	ALBEDO = mix(c.rgb, snow_on(c.rgb, snow_up, c.g * 1.6), (height < 1.5 ? 0.45 : 0.72) * (1.0 - snow_shed));   // le fronde si scrollano: il verde si vede sempre, di più nelle piante basse
	ALBEDO *= depth_in;
	// con cull_disabled Godot ribalta la normale sulle facce viste da dietro: le fronde hanno normali
	// fatte apposta verso l'esterno della chioma, ribaltate uscivano scure o chiare a caso
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = roughness_value;
	if (foot > 0.0) {
		AO = mix(0.35, 1.0, smoothstep(0.0, foot, foot_h));
		AO_LIGHT_AFFECT = 0.4;
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
}
