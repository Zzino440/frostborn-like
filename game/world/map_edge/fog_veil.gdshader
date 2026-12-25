shader_type canvas_item;
// Il banco di nebbia che si attraversa uscendo da una mappa (fog_veil.gd): arriva dal lato `from` dello schermo, lo copre e passa
// oltre. Ha il colore e le pieghe del banco ai bordi (fog_bank.gdshaderinc), che però passa per la resa del 3D: `shown` la imita.

uniform vec3 fog_color = vec3(0.8, 0.83, 0.86);
uniform vec2 from = vec2(0.0, -1.0);     // il lato da cui arriva, sullo schermo
uniform float passage = 0.0;              // 0 non c'è, 1 copre tutto, 2 è passato
uniform sampler2D noise : repeat_enable, filter_linear;   // R spessore, G luce (tools/fog_tex.py)
global uniform vec3 air_tint;             // l'aria di adesso (game/world/ambience/ambience.gd)

const float SOFT = 0.55;                  // quanto è sfumato il fronte (quota di schermo)
const float SMOKE = 0.5;                  // quanto è frastagliato
const vec3 DARK = vec3(0.71, 0.76, 0.80); // pieghe e cime come nel banco, qui in valori dello schermo
const vec3 LIT = vec3(0.99, 1.01, 1.02);

// Tarata sui colori letti dallo schermo con le cinque atmosfere (2026-12-24): entro 0,05.
vec3 shown(vec3 color) {
	return pow(color, vec3(0.75)) * clamp(color * 2.2 + 0.25, 0.0, 1.0);
}

float front(float place, float at) {
	return smoothstep(place, place + SOFT, mix(-SMOKE * 0.5, 1.0 + SMOKE * 0.5 + SOFT, clamp(at, 0.0, 1.0)));
}

void fragment() {
	float along = dot(UV - 0.5, from) / (abs(from.x) + abs(from.y)) + 0.5;
	vec2 smoke = texture(noise, UV * vec2(0.8, 0.45) - from * TIME * 0.05).rg;
	float place = 1.0 - along + (smoke.r - 0.5) * SMOKE;        // il primo punto a coprirsi vale 0, l'ultimo 1
	COLOR = vec4(shown(fog_color * air_tint * mix(DARK, LIT, smoothstep(0.1, 0.9, smoke.g))), front(place, passage) * (1.0 - front(place, passage - 1.0)));
}
