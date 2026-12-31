shader_type canvas_item;
// Il fondo della minimappa in un disegno solo (minimap.gd): la ripresa del terreno, che sfuma nella nebbia dove finisce la terra, il
// bordo del cerchio più scuro e il ritaglio tondo. Niente clip_children né rettangoli sovrapposti: sul telefono si pagano
// (docs/optimization.md → «Pannelli aperti e interfaccia»).

uniform sampler2D ground : filter_linear, repeat_disable;
uniform bool has_ground = false;
uniform mat2 turn = mat2(1.0);         // dal cerchio (−1…1) ai metri
uniform vec2 at;                       // centro della vista, metri dal centro della terra
uniform float land = 32.0;             // metà lato della terra, m
uniform float image = 36.0;            // metà lato della ripresa, m
uniform vec3 fog = vec3(0.212, 0.267, 0.31);
uniform vec3 blank = vec3(0.078, 0.106, 0.129);   // sotto terra

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 tint = blank;
	if (has_ground) {
		vec2 m = turn * p + at;
		float corner = land * 0.3;
		vec2 q = abs(m) - land + corner;
		float out_by = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
		tint = mix(texture(ground, m / (2.0 * image) + 0.5).rgb, fog, smoothstep(-3.0, 1.5, out_by));
	}
	tint *= 1.0 - 0.38 * smoothstep(0.68, 1.0, r);
	COLOR = vec4(tint, COLOR.a * clamp((1.0 - r) / fwidth(r) + 0.5, 0.0, 1.0));
}
