// I quadrati di `Air` (tools/blender/barrow_kit/mounds.py): un'unità di lato, già girati verso la camera della mappa, che non gira mai.
// Lo shader ne ritrova il centro e li rifà della misura che vuole.
const vec3 TALL = vec3(0.0, 0.6157, -0.7880);          // l'alto dello schermo: inclinazione 52°, come WorldMapCamera
const vec3 TOWARD = vec3(0.0, 0.7880, 0.6157);         // verso la camera

vec2 corner(vec2 uv) {
	return vec2(uv.x - 0.5, 0.5 - uv.y);
}

vec3 heart(vec3 v, vec2 c) {
	return v - vec3(c.x, 0.0, 0.0) - TALL * c.y;
}

vec3 heart_lying(vec3 v, vec2 c) {
	return v - vec3(c.x, 0.0, -c.y);
}
