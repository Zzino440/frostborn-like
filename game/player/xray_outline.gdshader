// Il contorno del personaggio coperto (secondo passaggio di xray_silhouette.gdshader): la stessa figura allargata di `px` punti,
// disegnata solo dove il velo non c'è (stencil). Si allarga dal centro del corpo verso fuori, sullo schermo: lo spessore è lo
// stesso da vicino e da lontano, e non servono normali lisce.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(0.80, 0.88, 0.94, 1.0);
uniform float px = 1.2;                 // con lo schermo alto 720
uniform float min_gap = 0.3;            // come il velo (CharacterModel.set_outline_gap)

const vec4 MIDDLE = vec4(0.0, 0.95, 0.0, 0.0);
const vec4 TOP = vec4(0.0, 1.9, 0.0, 0.0);

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(v);
	vec4 p = PROJECTION_MATRIX * vec4(v * max(d - min_gap, 0.05) / d, 1.0);
	mat4 to_screen = PROJECTION_MATRIX * VIEW_MATRIX;
	vec4 mid = to_screen * (MODEL_MATRIX[3] + MIDDLE);
	vec4 top = to_screen * (MODEL_MATRIX[3] + TOP);
	float tall = abs(top.y / top.w - mid.y / mid.w);
	vec2 off = (p.xy / p.w - mid.xy / mid.w) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0) / tall;
	p.xy += clamp(off * vec2(7.0, 1.6), -1.0, 1.0) * px * 2.0 / VIEWPORT_SIZE * p.w * (VIEWPORT_SIZE.y / 720.0);
	POSITION = p;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
