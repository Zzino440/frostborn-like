shader_type spatial;
// Crepe nella terra (GroundCrack): nastri sottili, scuri, accesi un attimo dal colpo che le ha aperte. UV.x da un bordo all'altro
// (-1…1), UV.y quanto è lontano il punto da dove è partito il colpo (0…1): le crepe corrono da lì verso fuori.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 hot : source_color = vec4(0.95, 0.42, 0.28, 1.0);
uniform float age = 0.0;               // secondi dal colpo
uniform float lasts = 3.5;             // dopo tanti la terra si è richiusa
uniform float cool = 4.5;              // quanto in fretta si spengono
uniform float depth_bias = 0.25;       // come l'anello del bersaglio: i piccoli rilievi non le tagliano

const vec3 DEEP = vec3(0.013, 0.01, 0.008);
const float RUN = 0.12;                // secondi per arrivare in fondo

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_bias;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float since = age - UV.y * RUN;
	float inside = 1.0 - abs(UV.x);
	float heat = exp(-max(since, 0.0) * cool);
	ALBEDO = mix(DEEP, hot.rgb * (1.0 + 1.2 * inside), heat * smoothstep(0.0, 0.7, inside));
	ALPHA = smoothstep(0.0, 0.45, inside) * step(0.0, since) * mix(0.8, 1.0, heat) * (1.0 - smoothstep(lasts * 0.6, lasts, age + UV.y * lasts * 0.2));
}
