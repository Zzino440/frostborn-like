// Il banco di nebbia ai bordi della mappa (map_edge.gd): una pelle sola che segue il terreno, si alza verso l'esterno e fa gobbe
// che scorrono col vento. Comune al margine (fog_edge.gdshader, trasparente e sfilacciato) e al resto (fog_deep.gdshader, pieno):
// stesso conto, così la giunta non si vede. Distanza dal centro «quadrata»: max(|x|, |z|).
// Volumetrica e FogVolume non esistono col renderer Mobile, e la profondità non si legge (docs/optimization.md).

uniform vec4 fog_color : source_color = vec4(0.8, 0.83, 0.86, 1.0);
uniform float inner = 44.0;      // qui la nebbia comincia
uniform float outer = 54.0;      // qui è piena
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;   // R spessore, G luce (tools/fog_tex.py)
global uniform vec3 air_tint;    // l'aria di adesso (game/world/ambience/ambience.gd)
global uniform vec2 wind_dir;    // game/world/ambience/wind.gd

const vec2 SPAN = vec2(26.0, 12.0);    // metri per ripetizione delle due letture: banchi grandi e sbuffi
const vec2 SPEED = vec2(0.35, 0.75);   // m/s: scorrono a velocità diverse, così il fumo cambia forma invece di scivolare
const vec3 DARK = vec3(0.47, 0.55, 0.61);   // le pieghe, rispetto a `fog_color`
const vec3 LIT = vec3(0.97, 1.02, 1.04);    // le cime
const float LOW = 0.15;          // m dal suolo dove comincia
const float HIGH = 0.9;          // e dove è piena
const float PUFFS = 1.3;         // quanto sono alte le gobbe, m

varying vec3 world_pos;

vec2 big_uv(vec2 at) {
	return (at - wind_dir * TIME * SPEED.x) / SPAN.x;
}

float depth_at(vec2 at) {        // 0 dove comincia, 1 dove è piena, oltre 1 più in là
	return (max(abs(at.x), abs(at.y)) - inner) / (outer - inner);
}

float lift(vec2 at) {
	float t = clamp(depth_at(at), 0.0, 1.0);
	return mix(LOW, HIGH, t) + textureLod(smoke, big_uv(at), 3.0).r * PUFFS * t;
}

vec2 puffs(vec2 at) {            // spessore e luce, 0..1
	return texture(smoke, big_uv(at)).rg * 0.62
			+ texture(smoke, (at - wind_dir * TIME * SPEED.y) / SPAN.y + 0.37).rg * 0.38;
}

vec3 tone(float light) {
	return fog_color.rgb * pow(air_tint, vec3(2.2)) * mix(DARK, LIT, smoothstep(0.1, 0.9, light));   // lineare
}
