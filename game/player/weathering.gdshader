shader_type spatial;
// Quello che il PG si porta addosso, sopra qualunque capo (docs/world.md → «Segni addosso»): neve posata dall'alto, neve presa
// camminandoci, fango e fuliggine dopo gli scontri, l'acqua della pioggia. È la seconda passata dei suoi materiali (CharacterModel._add_xray → Weathering.layer):
// i capi restano com'erano. Quanto ce n'è lo scrive Weathering nel parametro globale `worn`.
render_mode blend_mix, depth_draw_never, cull_back;
#include "res://game/world/ambience/snow.gdshaderinc"

global uniform vec4 worn;                 // x neve posata, y neve sulle gambe, z sporco, w bagnato (0..1)
global uniform vec3 player_pos;           // i piedi: l'altezza si misura da lì
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;   // macchie: la mappa dei cumuli del terreno
uniform sampler2D cut_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // capelli e barba: dove sono ritagliati
uniform float cut = 0.0;                  // soglia del ritaglio (0 = mesh piena)
uniform float share = 1.0;                // quanta neve tiene: poca la pelle, che è calda
const vec3 DIRT = vec3(0.035, 0.026, 0.018);   // lineare: fango scuro

varying float high;                       // metri sopra i piedi
varying float up;

void vertex() {
	if (worn.x + worn.y + worn.z + worn.w < 0.01) {
		VERTEX = vec3(0.0);               // pulito: triangoli vuoti, nessun pixel
	}
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - player_pos.y;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	if (cut > 0.0 && texture(cut_tex, UV).a < cut) {
		discard;
	}
	float g = texture(grain, UV * 6.0).r;
	float spots = texture(grain, UV * 2.3 + 0.37).r;
	// prima cappello e spalle, poi le braccia; il davanti resta scoperto: il PG si deve sempre leggere
	float top = smoothstep(0.0, 0.35, worn.x * 0.75 + min(worn.x * 4.0, 1.0) * 0.4 - (1.0 - up) * 1.1 - g * 0.4);
	float legs = worn.y * (1.0 - smoothstep(0.05, 0.6, high + (g - 0.5) * 0.35)) * 0.85;
	float snow = max(top * share, legs);
	float mud = (1.0 - smoothstep(0.1, 0.9, high + (g - 0.5) * 0.5)) * 0.8;
	float stain = smoothstep(0.52, 0.8, spots) * (0.45 + 0.4 * g);
	float dirt = pow(worn.z, 0.7) * max(mud, stain);
	float a = snow + dirt * (1.0 - snow);
	// bagnato: la stoffa si scurisce, prima testa e spalle, e prende un filo di luce
	float soaked = worn.w * mix(0.16, 0.42, smoothstep(-0.2, 0.7, up + (g - 0.5) * 0.5)) * (1.0 - a);
	ALBEDO = mix(vec3(0.0), mix(DIRT, SNOW_COLOR * (0.9 + 0.2 * g), snow / max(a, 0.001)), a / max(a + soaked, 0.001));
	ALPHA = a + soaked;
	ROUGHNESS = mix(1.0, 0.3, soaked / max(a + soaked, 0.001));
	SPECULAR = mix(0.1, 0.6, soaked / max(a + soaked, 0.001));
}
