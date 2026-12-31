shader_type spatial;
render_mode cull_disabled;
// Fronde: niente alpha-to-coverage, la sagoma del PG dietro la chioma sparirebbe (docs/optimization.md → «Alberi nuovi»).
// Vertici: COLOR r = luce del cielo, g = tono, b = quanto flette, a = colmo della neve; UV2.x = fase del ramo.
#include "res://game/world/ambience/tree_sway.gdshaderinc"
uniform float dust_at = 0.12;                 // quanto è chiaro quello che la prima neve imbianca del tutto: foglie chiare, più alto, o ingrigiscono tutte (betulla)
varying vec4 look;            // il verde di quest'albero, luce del cielo
varying vec4 laden;           // tono del ramo; neve che porta, 0..1; dove ce n'è un po' di più o di meno, nessun ramo uguale all'altro; quanto è steso l'albero

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float a = wood_noise(floor(origin.xz * 7.0));
	float b = wood_noise(floor(origin.zx * 5.0) + 3.0);
	look = vec4(mix(vec3(0.90, 0.98, 1.02), vec3(1.07, 1.02, 0.90), a) * mix(0.88, 1.08, b), COLOR.r);
	vec3 v = VERTEX;
	VERTEX += sway(v, COLOR.b, UV2.x, MODEL_MATRIX, TIME);
	float up_w = normalize(NORMAL).y;                                                           // com'era in piedi: cadendo la neve non cambia lato
	float load = (1.0 - (1.0 - snow_amount) * (1.0 - crust)) * smoothstep(snow_shed - 0.08, snow_shed + 0.02, UV2.x + 0.02);      // i rami si liberano uno alla volta
	load *= mix(0.45, 1.0, smoothstep(0.34, 0.80, COLOR.r));                               // cade dal cielo: poca sui rami coperti da quelli sopra
	load *= mix(0.60, 1.0, clamp(up_w * 1.6, 0.0, 1.0)) * mix(0.78, 1.08, fract(UV2.x * 7.31));
	laden = vec4(COLOR.g - 0.5, load, 0.11 * sin(dot(origin.xz + v.xz, vec2(5.1, 3.7)) + v.y * 2.3 + UV2.x * 19.0), 0.0);
	VERTEX.y += load * (COLOR.a * 0.060 - 0.012);                                           // il cuscino gonfia il dorso del ramo
	if (felled > 0.0) {
		vec3 n = NORMAL;
		VERTEX = settle(VERTEX, COLOR.b, UV2.x, MODEL_MATRIX, n);
		vec3 sky = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));                // steso, il cielo è da un'altra parte: prende luce dov'era il fianco
		laden.w = 1.0 - clamp(sky.y, 0.0, 1.0);
		NORMAL = normalize(mix(n, sky, 0.75 * laden.w));
		look.a = mix(look.a, 1.0, 0.55 * laden.w);
	}
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float load = clamp(laden.y, 0.0, 1.0);
	c.rgb *= look.rgb * albedo.rgb * (1.0 + clamp(laden.x, -0.5, 0.5) * vec3(0.34, 0.24, 0.06));        // ogni ramo il suo verde: chiaro e caldo o scuro e freddo
	float a = c.a * (1.0 + max(textureQueryLod(albedo_tex, UV).x, 0.0) * 0.12);
	if (load > 0.01 && !IN_SHADOW_PASS) {
		vec2 at = UV + vec2(0.5, 0.0);                                         // rgb = colmi e pieghe, a = spessore
		vec4 s = texture(albedo_tex, at);
		float px = 0.040 * VIEWPORT_SIZE.y / -VERTEX.z;                        // tre centimetri verso la luce, in alto a sinistra
		float up_light = texture(albedo_tex, at + (-0.7 * dFdx(UV) + -0.7 * dFdy(UV)) * px).a;
		float need = dot(c.rgb, vec3(0.4, 0.5, 0.1));
		float over = s.a - 1.06 + 0.92 * pow(smoothstep(0.12, 1.0, load), 0.8) + laden.z - (need - 0.06) * 0.22;
		float k = smoothstep(-0.03, 0.13, over);
		float dust = smoothstep(0.0, 0.32, load) * mix(0.40, 1.0, smoothstep(0.02, 0.40, s.a)) * smoothstep(0.012, dust_at, need);
		c.rgb *= 1.0 - 0.42 * smoothstep(-0.30, 0.02, over) * (1.0 - k);      // ombra sotto il bordo
		c.rgb = mix(c.rgb, SNOW_COLOR * 0.66, 0.62 * dust);                    // spolverata: imbianca gli aghi che sporgono
		float body = clamp(0.10 + 0.62 * s.r + 0.42 * clamp((s.a - up_light) * 3.2, -1.0, 1.0) + 0.18 * smoothstep(0.0, 0.30, over), 0.0, 1.0);
		c.rgb = mix(c.rgb, SNOW_COLOR * mix(vec3(0.42, 0.54, 0.78), vec3(1.34, 1.30, 1.24), body), k);
		a = max(a, k);
	}
	ALBEDO = c.rgb * mix(0.42, 1.12, clamp(look.a, 0.0, 1.0)) * (1.0 - 0.32 * rain_amount);
	if (!FRONT_FACING && laden.w < 0.5) NORMAL = -NORMAL;                      // di un albero steso si vede il rovescio delle fronde: guarda in su lo stesso
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
