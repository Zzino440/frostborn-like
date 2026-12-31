shader_type spatial;
// L'ombra vera di chi cammina nei tumuli (docs/dungeon.md → «Come è fatta la luce»): la sua figura, animazione e arma comprese, stesa sul
// pavimento dalla parte opposta ai fuochi. È un passaggio in più delle sue mesh, già in posa: una luce con le ombre ridisegnerebbe ogni
// corpo in una mappa sua. Da che parte e quanto lunga lo dicono le mappe della stanza (BarrowLight): non c'è niente da aggiornare a ogni
// fotogramma. Lontano dai fuochi non si vede: lì la luce viene da ogni parte.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 2;       // ogni punto del pavimento una volta sola: gambe, vestiti e ombre vicine non si sommano

const float FLOOR = 0.035;             // sopra le lastre
const float TOWARDS = 0.05;            // metri verso la camera: passa sopra ai sassolini
const float LONGEST = 1.15;            // metri a terra per ogni metro d'altezza, al più

uniform sampler2D way_map : filter_linear, repeat_disable, hint_default_black;     // RG verso i fuochi (XZ): corto = dall'alto, o da più parti
uniform sampler2D edge_map : filter_linear, repeat_disable, hint_default_white;    // R luce a terra, B vicino a un muro o a un pilastro
uniform vec4 edge_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float strength = 1.0;          // sulla scala il PG non ha un pavimento piano: 0

varying vec2 v_at;                     // nella mappa
varying mediump vec2 v_fall;           // quanto è scura ai piedi, e a che punto è della sua lunghezza

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 feet = MODEL_MATRIX[3].xz;
	vec2 way = textureLod(way_map, (feet - edge_rect.xy) * edge_rect.zw, 0.0).xy;
	float side = clamp(length(way), 0.001, 0.98);
	float place = feet.x * 0.31 + feet.y * 0.23;
	float long = min(side / sqrt(1.0 - side * side), LONGEST) * (1.0 + 0.03 * sin(TIME * 7.3 + place) + 0.02 * sin(TIME * 12.1 - place));       // dondola coi fuochi
	way /= side;
	world.xz -= way * (long * max(world.y, 0.0));
	v_at = (world.xz - edge_rect.xy) * edge_rect.zw;
	v_fall = vec2(strength * smoothstep(0.08, 0.45, side), dot(feet - world.xz, way) / (long * 1.9 + 0.3));
	world.y = FLOOR;
	world += normalize(CAMERA_POSITION_WORLD - world) * TOWARDS;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

void fragment() {
	mediump vec4 here = texture(edge_map, v_at);
	ALBEDO = vec3(0.0);
	ALPHA = v_fall.x * 0.88 * here.r / (here.r + 0.12) * smoothstep(0.4, 0.55, here.b) * (1.0 - 0.65 * smoothstep(0.2, 1.15, v_fall.y));       // toglie la luce dei fuochi, non quella che c'è ovunque
}
