shader_type spatial;
// Pietre e cristalli che si accendono: come snow_prop.gdshader (stesse texture, stessa neve) più una luce propria.
// `glow` si comanda per istanza dal codice: mesh.set_instance_shader_parameter(&"glow", 1.0). SnowSkin non lo tocca (è già ShaderMaterial).
render_mode cull_disabled;
#include "res://game/world/ambience/snow.gdshaderinc"
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;   // G ruvidità, B metallo
uniform float roughness_value = 1.0;
uniform float metallic = 0.0;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D glow_tex : hint_default_white, filter_linear_mipmap, repeat_enable;  // dove si accende (bianco = tutto)
uniform vec4 glow_color : source_color = vec4(0.561, 0.839, 0.949, 1.0);               // #8fd6f2, il blu ghiaccio delle rune
uniform float glow_base = 0.0;       // luce che resta anche con glow = 0 (cristalli)
uniform float glow_energy = 1.6;     // luce aggiunta con glow = 1
uniform float glow_through = 1.0;    // quanta luce passa sotto la neve
uniform float pulse = 0.0;           // respiro lento della luce, 0 = ferma
instance uniform float glow : hint_range(0.0, 4.0) = 0.0;
varying float snow_up;
varying float beat;

void vertex() {
	snow_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	beat = 1.0 - pulse * (0.5 + 0.5 * sin(TIME * 1.7 + dot(NODE_POSITION_WORLD.xz, vec2(1.3, 2.1))));
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo.rgb;
	vec3 covered = snow_on(c, snow_up, c.g);
	vec4 orm = texture(orm_tex, UV);
	float buried = 1.0 - clamp(distance(covered, c) * 2.5, 0.0, 1.0) * (1.0 - glow_through);
	ALBEDO = covered;
	ROUGHNESS = orm.g * roughness_value;
	METALLIC = orm.b * metallic;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	EMISSION = glow_color.rgb * texture(glow_tex, UV).r * (glow_base + glow * glow_energy * beat) * buried;
}
