shader_type spatial;
render_mode unshaded, shadows_disabled;
// Suolo del plastico. Sole, ombre, cielo e colori sono già cotti in `ground` (tools/world_map_ground.py): qui restano la grana da
// vicino, le ombre delle nuvole, il chiarore del focolare e, nelle giornate di neve, il bianco sopra tutto. Tre letture a pixel, quattro d'inverno.

#include "res://game/world/world_map/diorama_air.gdshaderinc"
#include "res://game/world/world_map/diorama_sheet.gdshaderinc"
uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;   // pennellate attorno a 0,5: R prato, G roccia, B neve
uniform float winter = 0.0;              // 1 = oggi c'è neve dappertutto (Seasons.is_winter)

const float GRAIN_SPAN = 3.2;            // m per ripetizione
const float GRAIN = 0.55;
const vec2 HEARTH = vec2(1.1, 1.2);      // il focolare dell'accampamento
const vec3 GLOW = vec3(1.9, 0.85, 0.26);

varying vec3 at;
varying vec4 land;                       // roccia, neve, quanto è chiaro il suolo senza luce, quanto guarda in su
varying vec2 world;

void vertex() {
	at = VERTEX;
	land = COLOR;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 c = texture(ground, sheet(at.xz)).rgb / SCALE;
	vec3 stroke = texture(grain, vec2(at.x, at.z * 0.788 - at.y * 0.616) / GRAIN_SPAN).rgb * 2.0;   // come la vede la camera: sui ripidi non si stira
	c *= mix(1.0, mix(mix(stroke.r, stroke.g, land.r), stroke.b, land.g), GRAIN);
	float fire = exp(-dot(at.xz - HEARTH, at.xz - HEARTH) * 0.13);
	if (winter > 0.0) {
		float patch_ = texture(smoke, at.xz / 21.0).g;
		float here = patch_ * 0.5 + land.a - smoothstep(0.5, 1.0, land.r) * 0.35;
		here *= 1.0 - smoothstep(0.25, 0.75, fire + (patch_ - 0.5) * 0.7);
		c = mix(c, snowed(c, land.b), winter * smoothstep(0.62, 0.95, here));
	}
	c += c * GLOW * fire * (0.9 + 0.1 * sin(TIME * 9.0) * sin(TIME * 5.3));
	ALBEDO = c * cloud_shade(world);
}
