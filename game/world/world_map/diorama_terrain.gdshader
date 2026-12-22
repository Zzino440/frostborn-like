shader_type spatial;
render_mode cull_disabled;
// Suolo del plastico: colori puliti da `color_map` (RGB; A = acqua) × pennellate delle texture dipinte (ground_*_painted),
// scelte dai pesi di `mask_map` (R terra, G sottobosco, B roccia, A neve; il resto è erba). Delle texture conta solo
// la variazione attorno alla loro media (colore e chiaroscuro delle pennellate): la tinta la dà la mappa dei colori.
// Le normal map danno la luce del motore, la stessa di pini e rocce 3D. Mappe fatte da tools/world_map_ground.py.

uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nr : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_nr : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nr : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_nr : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(80.0, 64.0);   // metri coperti dalle mappe
uniform float tile_m = 1.8;             // metri per ripetizione della grana
uniform float grain : hint_range(0.0, 1.0) = 0.35;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.6;
uniform float macro_m = 14.0;           // metri delle pennellate larghe su tutto il plastico
uniform float macro : hint_range(0.0, 1.0) = 0.35;
// Ombre di nuvole che scorrono col vento (come cloud_map in terrain_light.gdshader): solo sul suolo, costo minimo.
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float cloud_scale = 0.012;      // ripetizioni per metro (una ogni ~80 m)
uniform vec2 cloud_drift = vec2(0.5, 0.15);   // m/s, come le nuvole del bordo
uniform float cloud_shadow : hint_range(0.0, 1.0) = 0.45;
uniform vec3 cloud_tint : source_color = vec3(0.7, 0.78, 0.95);

#include "res://game/world/ambience/snow.gdshaderinc"
varying vec2 p;
varying float snow_up;

void vertex() {
	p = VERTEX.xz;
	snow_up = NORMAL.y;
}

// Pennellate attorno a 1: colore del punto diviso la media della texture (mip più piccolo), due scale ruotate.
// textureGrad: si chiama dentro rami che cambiano da pixel a pixel, dove le derivate implicite non valgono.
vec3 strokes(sampler2D t, vec2 a, vec2 b, vec4 ga, vec4 gb) {
	vec3 c = (textureGrad(t, a, ga.xy, ga.zw).rgb + textureGrad(t, b, gb.xy, gb.zw).rgb) * 0.5;
	return c / max(textureLod(t, vec2(0.5), 12.0).rgb, vec3(0.05));
}

void fragment() {
	vec2 uv = p / size + 0.5;
	vec4 col = texture(color_map, uv);
	vec4 m = texture(mask_map, uv);
	float w_grass = max(1.0 - m.r - m.g - m.b - m.a, 0.0) + m.g;   // il sottobosco usa le pennellate dell'erba
	float w_dirt = m.r;
	float w_rock = m.b;
	float w_snow = m.a;
	float sum = w_grass + w_dirt + w_rock + w_snow + 0.0001;
	vec2 t1 = p / tile_m;
	vec2 t2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (tile_m * 2.3);
	// Solo le superfici presenti nel punto (sul telefono leggerle tutte e quattro era metà del costo della mappa).
	vec4 g1 = vec4(dFdx(t1), dFdy(t1));
	vec4 g2 = vec4(dFdx(t2), dFdy(t2));
	vec3 s = vec3(0.0);
	vec4 nr = vec4(0.0);
	if (w_grass > 0.01) {
		s += w_grass * strokes(grass_tex, t1, t2, g1, g2);
		nr += w_grass * textureGrad(grass_nr, t1, g1.xy, g1.zw);
	}
	if (w_dirt > 0.01) {
		s += w_dirt * strokes(dirt_tex, t1, t2, g1, g2);
		nr += w_dirt * textureGrad(dirt_nr, t1, g1.xy, g1.zw);
	}
	if (w_rock > 0.01) {
		s += w_rock * strokes(rock_tex, t1, t2, g1, g2);
		nr += w_rock * textureGrad(rock_nr, t1, g1.xy, g1.zw);
	}
	if (w_snow > 0.01) {
		s += w_snow * strokes(snow_tex, t1, t2, g1, g2);
		nr += w_snow * textureGrad(snow_nr, t1, g1.xy, g1.zw);
	}
	s /= sum;
	nr /= sum;
	// pennellate larghe: le strisce della terra dipinta, molto ingrandite, solo chiaroscuro
	vec2 m1 = p / macro_m;
	vec2 m2 = mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p / (macro_m * 1.7);
	vec3 big = strokes(dirt_tex, m1, m2, vec4(dFdx(m1), dFdy(m1)), vec4(dFdx(m2), dFdy(m2)));
	float b = dot(big, vec3(0.33));
	float sh = smoothstep(0.45, 0.62, texture(cloud_noise, (p - TIME * cloud_drift) * cloud_scale).r) * cloud_shadow;
	float water = col.a;
	ALBEDO = col.rgb * mix(vec3(1.0), s, grain * (1.0 - water)) * mix(1.0, b, macro) * mix(vec3(1.0), cloud_tint, sh);
	ALBEDO = mix(snow_on(ALBEDO, snow_up, b * 0.4), ALBEDO, water);   // il mare resta
	NORMAL_MAP = mix(nr.rgb, vec3(0.5, 0.5, 1.0), water);
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(nr.a, 0.4, water);
	SPECULAR = mix(0.2, 0.4, water);
}
