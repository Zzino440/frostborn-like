shader_type spatial;
// Il fiato che si vede (BreathFan): fili d'aria fra la bocca e il bordo di un ventaglio, ognuno con una scia chiara che corre. La mesh è
// una sola per tutti: qui si aprono alla misura del colpo e si girano verso la camera.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float arc = 1.2;                       // radianti
uniform float reach = 5.0;                     // metri
uniform vec3 mouth = vec3(0.0, 1.2, 0.3);      // nello spazio del nodo, che guarda verso +Z
uniform float out_way = -1.0;                  // -1 aspira, 1 soffia
uniform float run = 0.0;                       // quanta strada hanno fatto le scie
uniform float shown = 0.0;
uniform float wide = 1.0;
uniform vec3 far_color : source_color = vec3(0.8, 0.74, 0.68);
uniform vec3 near_color : source_color = vec3(1.0, 0.2, 0.1);
uniform float thick = 0.5;
uniform float waves = 0.0;                     // più di 0: i fili corrono tutti insieme, a fronti (una voce); tanti per volta

varying float along;                           // 0 bocca, 1 bordo
varying float side;
varying flat float seed;

// VERTEX = (parte dell'arco, altezza al bordo, quanto arriva lontano)
vec3 path(float t, vec3 thread) {
	float turn = thread.x * arc * smoothstep(0.0, 0.4, t) + (seed - 0.5) * 0.9 * t * (1.0 - t);
	vec3 p = vec3(sin(turn), 0.0, cos(turn)) * reach * thread.z * t;
	p.xz += mouth.xz * (1.0 - t);
	p.y = mix(mouth.y, thread.y, pow(t, 0.8));
	return p;
}

void vertex() {
	seed = UV2.x;
	along = UV.y;
	side = UV.x;
	vec3 here = (MODELVIEW_MATRIX * vec4(path(along, VERTEX), 1.0)).xyz;
	vec3 next = (MODELVIEW_MATRIX * vec4(path(along + 0.03, VERTEX), 1.0)).xyz;
	vec3 across = normalize(cross(next - here, here));
	POSITION = PROJECTION_MATRIX * vec4(here + across * side * UV2.y * wide * mix(0.35, 1.0, along), 1.0);
}

void fragment() {
	float alone = -out_way * along * 1.15 + run * (0.8 + 0.5 * seed) + seed * 7.3;
	float x = fract(waves > 0.0 ? run - out_way * along * waves + 0.16 * seed : alone);     // 0 = la testa della scia
	float dash = smoothstep(0.0, 0.05, x) * (1.0 - smoothstep(0.05, waves > 0.0 ? 0.4 : 0.62, x));
	float edge = 1.0 - side * side;
	ALBEDO = mix(near_color, far_color, smoothstep(0.05, 0.5, along));
	ALPHA = shown * thick * dash * edge * edge * smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.55, 1.0, along));
}
