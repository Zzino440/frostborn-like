shader_type spatial;
// Roccia delle rupi (Cliffs; docs/world.md → «Ambientazione»). La stessa roccia del terreno, stesa nel mondo sui due piani che guardano
// di più la faccia: non si stira e continua da un masso all'altro. Facce scheggiate, buchi e piede più scuri, venature orizzontali;
// la neve si ferma solo sui ripiani e lascia nude le pareti. Tre letture, quante ne faceva il materiale di prima.
#include "res://game/world/ambience/snow.gdshaderinc"
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;   // colore e altezza (alfa)
uniform sampler2D drift_map : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float span = 3.6;        // metri di una ripetizione
uniform float chips = 0.6;       // quanto si vedono le facce (0 = lisce)

varying vec3 at;
varying vec3 up_normal;
varying float rise;              // 0 al piede, 1 in cima al masso

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	rise = at.y - MODEL_MATRIX[3].y;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(at), dFdy(at)));
	face *= sign(dot(face, up_normal) + 1e-4);
	vec3 n = normalize(mix(up_normal, face, chips));
	vec3 w = pow(abs(n), vec3(4.0));
	// i due piani più forti dei tre: il più debole si butta
	vec3 p = at / span;
	vec2 side_uv = abs(n.x) > abs(n.z) ? p.zy : p.xy;
	float side_w = max(w.x, w.z);
	vec4 side = texture(rock_tex, side_uv);
	vec4 top = texture(rock_tex, p.xz);
	vec4 rock = mix(side, top, w.y / (w.y + side_w));
	float layers = texture(drift_map, vec2((at.x + at.z) * 0.02, at.y * 0.21)).r;
	vec3 c = rock.rgb * tint * mix(0.5, 1.2, rock.a) * mix(0.72, 1.22, smoothstep(0.35, 0.65, layers));
	c *= mix(0.45, 1.0, smoothstep(0.0, 1.6, rise));
	c *= mix(0.35, 1.0, COLOR.r);      // pieghe scure delle statue; le rupi non hanno colori ai vertici = 1
	c *= 1.0 - 0.32 * rain_amount;
	// la neve segue la forma morbida del masso, non i triangoli, e il suo bordo lo mordono sassi e venature; le fessure
	// contano come buche basse e basta, se no si riempiono di bianco anche senza neve
	float lie = mix(up_normal.y, n.y, 0.22);
	float k = smoothstep(0.0, 0.35, snow_amount * 1.75 - 0.5 - (1.0 - lie) * 2.1 - (max(rock.a, 0.55) - 0.4) * 1.1 - (layers - 0.5) * 1.3);
	ALBEDO = mix(c, SNOW_COLOR * mix(vec3(0.66, 0.77, 0.93), vec3(1.0), clamp(n.y, 0.0, 1.0)) * (0.92 + 0.2 * rock.a), k);
	n = normalize(mix(n, up_normal, k * 0.8));      // sotto la neve gli spigoli si arrotondano
	ROUGHNESS = slick(0.95);
	SPECULAR = 0.25 + 0.25 * rain_amount;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
