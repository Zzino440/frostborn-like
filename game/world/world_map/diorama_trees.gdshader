shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Boschi del plastico: ogni albero (e ogni masso) è un rettangolo solo con la foto del modello vero, ripreso dall'angolo fisso della
// camera (tools/godot/bake_world_map.gd). La luce è nel colore dell'istanza. Le istanze sono già in fila da nord a sud, quindi si
// mischiano nell'ordine giusto. Si piegano col vento, e la raffica passa sui boschi come un'onda chiara.

#include "res://game/world/world_map/diorama_air.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float winter = 0.0;

const vec2 CELLS = vec2(16.0, 6.0);      // tre fasce di due righe: senza neve, con un po', carichi
const float FORWARD = 1.1;               // m verso la camera, solo per la profondità: il piede non affonda nel suolo

varying flat vec2 cell;
varying vec3 tint;

void vertex() {
	vec2 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	float number = INSTANCE_CUSTOM.x + 0.5;
	float band = floor(number / 32.0);
	if (winter > INSTANCE_CUSTOM.y) {
		band = max(band, INSTANCE_CUSTOM.y < 0.45 ? 2.0 : 1.0);
	}
	cell = vec2(floor(mod(number, 16.0)), band * 2.0 + floor(mod(number, 32.0) / 16.0));
	float up = max(VERTEX.y, 0.0);
	float narrow = mix(1.0, INSTANCE_CUSTOM.z, step(0.5, VERTEX.y));
	VERTEX.x *= narrow;
	UV.x = 0.5 + (UV.x - 0.5) * narrow;
	float gust = smoothstep(0.45, 0.75, textureLod(smoke, (root - AIR * TIME * 5.0) / 44.0, 3.0).r);
	float swing = sin(TIME * 1.3 + root.x * 0.7 + root.y * 0.4 + INSTANCE_CUSTOM.y * 3.0);
	VERTEX.x += up * up * (swing * 0.012 + gust * (0.035 + 0.012 * swing)) * (1.2 - INSTANCE_CUSTOM.z);
	tint = COLOR.rgb * cloud_shade(root) * (1.0 + 0.22 * gust) * mix(vec3(1.12, 1.03, 0.84), vec3(0.88, 0.97, 1.06), INSTANCE_CUSTOM.y);   // non tutti dello stesso verde
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 near = PROJECTION_MATRIX * (view + vec4(0.0, 0.0, FORWARD, 0.0));
	POSITION = PROJECTION_MATRIX * view;
	POSITION.z = near.z / near.w * POSITION.w;
}

void fragment() {
	vec4 c = texture(atlas, (cell + UV) / CELLS);
	ALBEDO = c.rgb * tint;
	ALPHA = c.a;
}
