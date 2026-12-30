shader_type spatial;
// Fasci di luce fra gli alberi (SunShafts): un nastro lungo i raggi del sole, girato verso la camera attorno a quell'asse, con strisce e
// fumo dalla trama della nebbia. Solo luce aggiunta, sfumata ai lati, in alto e verso terra: niente tagli e niente lettura della profondità.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
global uniform vec3 player_pos;
uniform vec3 toward_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 light : source_color = vec3(1.0);
uniform float strength = 0.0;
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap, hint_default_white;   // air_fog_bank: R spessore, G luce
const float CLEAR = 0.2;                 // quanto resta del fascio davanti al PG: nello scontro si deve leggere

varying flat vec4 me;                    // larghezza (m), lunghezza (m), quanto è forte, sfasamento
varying flat vec3 hero;                  // il PG, visto dalla camera

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;       // dove il raggio tocca terra
	me = INSTANCE_CUSTOM;
	hero = (VIEW_MATRIX * vec4(player_pos + vec3(0.0, 1.0, 0.0), 1.0)).xyz;
	vec3 across = normalize(cross(toward_sun, INV_VIEW_MATRIX[3].xyz - at));
	VERTEX = at + toward_sun * (UV.y * me.y - 0.4) + across * VERTEX.x * me.x * mix(1.3, 0.75, UV.y);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float side = max(exp(-x * x * 5.0) - 0.0067, 0.0);
	float streak = texture(smoke, vec2(UV.x * me.x * 0.21 + me.w * 7.0 + TIME * 0.003, me.w + TIME * 0.005)).r;
	float drift = texture(smoke, vec2(UV.x * me.x * 0.07 - TIME * 0.008, UV.y * me.y * 0.04 + me.w * 3.0)).g;
	float lit = side * smoothstep(0.3, 0.75, streak) * mix(0.55, 1.2, drift) * smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.35, UV.y);
	float aside = length(VERTEX.xy * (hero.z / VERTEX.z) - hero.xy);      // m dal PG, sul suo piano
	ALBEDO = light * lit * me.z * strength * mix(CLEAR, 1.0, smoothstep(0.7, 2.4, aside));
}
