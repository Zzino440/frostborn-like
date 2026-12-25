shader_type spatial;
// Al posto degli StandardMaterial3D dei modelli d'ambiente: stesse texture (ORM: G ruvidità, B metallo) più la neve dall'alto.
render_mode cull_disabled;
#include "res://game/world/ambience/snow.gdshaderinc"
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool vertex_tint = false;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 rough_channel = vec4(0.0, 1.0, 0.0, 0.0);
uniform float roughness_value = 1.0;
uniform float metallic = 0.0;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float bend = 0.0;   // non usato qui: WorldMap._pastel_of copia i parametri per nome, senza questo le rocce del plastico ondeggerebbero
varying float snow_up;
void vertex() {
	snow_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo.rgb;
	if (vertex_tint) c *= COLOR.rgb;
	vec4 orm = texture(rough_tex, UV);
	ALBEDO = snow_on(c, snow_up, c.g);
	ROUGHNESS = slick(dot(orm, rough_channel) * roughness_value);
	METALLIC = orm.b * metallic;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
