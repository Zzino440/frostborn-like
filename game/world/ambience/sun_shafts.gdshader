shader_type spatial;
// Lame di luce fra gli alberi (SunShafts): un fascio largo disteso lungo i raggi del sole e girato verso la camera attorno a quell'asse,
// fatto di strisce più e meno forti (i rami in mezzo). Solo luce aggiunta, sfumata ai lati, in alto e verso terra: nessuna texture.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform vec3 toward_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 light : source_color = vec3(1.0);
uniform float strength = 0.0;

varying float faint;
varying vec2 comb;        // passo e sfasamento delle strisce

void vertex() {
	// istanza: posto dove tocca terra; INSTANCE_CUSTOM.x larghezza (m), y lunghezza (m), z quanto è forte, w sfasamento
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 across = normalize(cross(toward_sun, INV_VIEW_MATRIX[3].xyz - at));
	vec3 p = at + toward_sun * UV.y * INSTANCE_CUSTOM.y + across * VERTEX.x * INSTANCE_CUSTOM.x * mix(1.25, 0.8, UV.y);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = p;
	faint = INSTANCE_CUSTOM.z * strength * (0.65 + 0.35 * sin(TIME * 0.35 + INSTANCE_CUSTOM.w * 6.28));
	comb = vec2(INSTANCE_CUSTOM.x * 5.0, INSTANCE_CUSTOM.w * 40.0 + TIME * 0.12);
}

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float rays = 0.5 + 0.3 * sin(UV.x * comb.x + comb.y) + 0.2 * sin(UV.x * comb.x * 2.3 - comb.y * 1.7);
	ALBEDO = light * faint * side * side * (3.0 - 2.0 * side) * rays * rays * smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.4, UV.y);
}
