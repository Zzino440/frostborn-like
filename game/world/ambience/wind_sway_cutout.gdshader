shader_type spatial;
// Come wind_sway.gdshader, per le fronde: con ritaglio alfa. La neve sta dove la foglia è piena e lascia nude le punte: quanto è
// piena lo dice l'alfa della stessa texture, molto rimpicciolita (una lettura in più, da un'immagine minuscola e solo con la neve).
render_mode cull_disabled;

#define LEAF_SNOW
#include "res://game/world/ambience/wind_sway.gdshaderinc"

void fragment() {
	vec4 leaf = texture(albedo_tex, UV);
	vec4 c = leaf * albedo * COLOR;   // COLOR = tinta dell'istanza (felci: ZoneProps.fern_tint), bianco per le altre piante
	c.rgb *= 1.0 - 0.2 * rain_amount;
	float white = 0.0;
	if (foot == 0.0) {                    // stoffe (vele, stendardi): solo un velo dove sono in piano
		c.rgb = mix(c.rgb, snow_by(c.rgb, snow_up, c.g * 1.6, snow_amount), 0.45);
	} else if (snow_amount > 0.0 && !IN_SHADOW_PASS) {
		vec4 soft = textureLod(albedo_tex, UV, 6.0);
		float raised = clamp(dot(leaf.rgb, vec3(0.3, 0.6, 0.1)) / (dot(soft.rgb, vec3(0.3, 0.6, 0.1)) + 0.02) - 1.0, -1.0, 1.0);   // nervature e bordi, contro le pieghe scure
		float over = soft.a + snow_lay.x + 0.09 * raised;
		white = smoothstep(0.0, 0.14, over);
		float lit = clamp((dFdx(soft.a) + dFdy(soft.a)) * VIEWPORT_SIZE.y / -VERTEX.z * 0.17, -1.0, 1.0);                         // il cuscino prende luce dall'alto a sinistra
		float body = clamp(0.46 + 0.42 * lit + 0.25 * raised + 0.35 * smoothstep(0.0, 0.35, over), 0.0, 1.0);
		c.rgb *= 1.0 - 0.42 * smoothstep(-0.30, 0.02, over) * (1.0 - white);                                                      // ombra sotto il bordo
		c.rgb = mix(c.rgb, SNOW_COLOR * 0.66, snow_lay.y * (0.6 + 0.4 * raised));                                                 // spolverata sul verde che resta
		c.rgb = mix(c.rgb, SNOW_COLOR * mix(vec3(0.42, 0.54, 0.78), vec3(1.22, 1.19, 1.15), body), white);
		c.a = max(c.a, white * smoothstep(0.55, 0.75, soft.a));                                                                   // riempie i vuoti fra una fogliolina e l'altra
	}
	ALBEDO = c.rgb * mix(depth_in, 1.0, white * 0.4);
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
