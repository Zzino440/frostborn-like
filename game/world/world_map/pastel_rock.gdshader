shader_type spatial;
// cliff.gdshader in versione plastico, per le statue (lo mette world_map.gd): la roccia del terreno stesa sui due piani che guardano
// di più la faccia, nelle misure del modello, così la grana resta quella del gioco anche in miniatura.
#include "res://game/world/ambience/snow.gdshaderinc"
#include "res://game/world/world_map/pastel.gdshaderinc"
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;   // colore e altezza (alfa)
uniform vec3 tint : source_color = vec3(1.0);
uniform float span = 3.6;

varying vec3 at;
varying vec3 n;
varying float up;

void vertex() {
	at = VERTEX;
	n = NORMAL;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec3 w = pow(abs(n), vec3(4.0));
	vec4 rock = mix(texture(rock_tex, (w.x > w.z ? at.zy : at.xy) / span), texture(rock_tex, at.xz / span), w.y / (w.y + max(w.x, w.z)));
	vec3 c = rock.rgb * tint * mix(0.5, 1.2, rock.a) * mix(0.35, 1.0, COLOR.r);   // pieghe scure nel colore dei vertici
	ALBEDO = snow_by(pastel(c), up, rock.a * 0.5, snow_here) * cloud_shade((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
	ROUGHNESS = 1.0;
}
