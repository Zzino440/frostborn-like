shader_type spatial;
// Nebbia ai bordi della mappa: strati piatti e trasparenti, densi in base alla distanza dal centro
// (distanza "quadrata": max(|x|, |z|)). Volumetrica e FogVolume non esistono col renderer Mobile.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 fog_color : source_color = vec4(0.8, 0.83, 0.86, 1.0);
uniform float inner = 44.0;      // qui la nebbia comincia
uniform float outer = 54.0;      // qui è piena
uniform float layer_alpha = 0.6;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float drift = 0.014;     // velocità con cui la nebbia scorre nella direzione del vento
global uniform vec3 air_tint;    // l'aria di adesso (game/world/ambience/ambience.gd)
global uniform vec2 wind_dir;    // game/world/ambience/wind.gd

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = max(abs(world_pos.x), abs(world_pos.z));
	float t = smoothstep(inner, outer, d);
	float n = texture(noise, world_pos.xz * 0.025 + TIME * drift * wind_dir).r;
	ALBEDO = fog_color.rgb * pow(air_tint, vec3(2.2));   // lineare
	ALPHA = clamp(t * (0.55 + 0.9 * n), 0.0, 1.0) * mix(layer_alpha, 1.0, smoothstep(outer, outer + 6.0, d));
}
