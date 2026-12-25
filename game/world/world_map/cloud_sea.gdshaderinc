// Il mare di nebbia attorno al mondo (e i banchi sulle terre ancora chiuse): una pelle sola che fa gobbe e scorre col vento, stessa
// tecnica della nebbia ai bordi delle mappe (fog_bank.gdshaderinc). Coordinate locali al plastico.
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;   // air_fog_bank_v01.png: R spessore, G luce
uniform sampler2D land : filter_linear_mipmap, repeat_disable;   // quote del plastico (diorama.gd)

const vec2 AIR = vec2(0.92, 0.39);       // come diorama_air.gdshaderinc
const vec2 SPAN = vec2(46.0, 19.0);      // m per ripetizione: banchi grandi e sbuffi
const vec2 SPEED = vec2(0.45, 0.95);     // m/s, diverse: la forma cambia invece di scivolare
const vec3 DARK = vec3(0.30, 0.37, 0.45);
const vec3 LIT = vec3(0.62, 0.68, 0.74);

varying vec3 at;

vec2 sheet(vec2 p) {                     // dove leggere `land`: angolo nord-ovest e misure, come diorama.gd
	return (p - vec2(-96.0, -72.0)) / vec2(192.0, 132.0);
}

float puff(vec2 p) {                     // gobba, -1..1 circa
	return (textureLod(smoke, (p - AIR * TIME * SPEED.x) / SPAN.x, 2.0).r - 0.45) * 2.0;
}

vec2 puffs(vec2 p) {                     // spessore e luce, 0..1
	return texture(smoke, (p - AIR * TIME * SPEED.x) / SPAN.x).rg * 0.60 + texture(smoke, (p - AIR * TIME * SPEED.y) / SPAN.y + 0.37).rg * 0.40;
}

vec3 tone(float light) {
	return mix(DARK, LIT, smoothstep(0.1, 0.85, light));
}
