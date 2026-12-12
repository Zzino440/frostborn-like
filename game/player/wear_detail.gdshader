shader_type spatial;
render_mode cull_disabled;
// Lo stencil a 1 lo scrive anche CharacterModel._add_xray sui BaseMaterial3D: qui va nello shader (la sagoma non copre il capo).
stencil_mode write, compare_always, 1;

// Vestito con dettaglio per materiale (prova sul torso huscarl): sopra le texture del capo si ripete una texturina
// da 256 px scelta dalla maschera dei materiali (R maglia, G piastra, B cuoio; il resto senza dettaglio).
// Texturine: assets/items/wear/detail/ (tools/wear_detail_tiles.py), colore a media 0,5 usato come modulazione x2.
// Da lontano le mipmap della texturina diventano neutre: il dettaglio sparisce da solo, senza sfarfallio.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;   // G ruvidità, B metallo
uniform sampler2D mask_tex : hint_default_black, filter_linear;
uniform sampler2DArray detail_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray detail_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 17.0;                       // ripetizioni per unità UV (UV a densità uniforme)
uniform vec3 albedo_strength = vec3(0.7, 0.5, 0.5);      // maglia, piastra, cuoio
uniform vec3 normal_strength = vec3(1.0, 0.7, 0.6);

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 m = texture(mask_tex, UV).rgb;
	vec2 duv = UV * detail_scale;
	vec3 dcol = vec3(0.5);
	vec2 dxy = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float w = m[i];
		if (w > 0.01) {
			dcol += (texture(detail_albedo, vec3(duv, float(i))).rgb - 0.5) * w * albedo_strength[i];
			dxy += (texture(detail_normal, vec3(duv, float(i))).xy * 2.0 - 1.0) * w * normal_strength[i];
		}
	}
	ALBEDO = base * clamp(dcol * 2.0, 0.0, 2.0);
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	vec2 xy = texture(normal_tex, UV).xy * 2.0 - 1.0 + dxy;  // somma delle pendenze; Godot ricostruisce z
	xy /= max(1.0, length(xy));
	NORMAL_MAP = vec3(xy * 0.5 + 0.5, 1.0);
}
