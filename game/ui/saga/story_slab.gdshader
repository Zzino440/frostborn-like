shader_type canvas_item;
render_mode unshaded;
// La lastra di una pietra di Ásta (StorySlab): la pietra dei tumuli coi bordi scheggiati, le parole scavate davvero (la
// maschera dà un solco con la sua ombra) e tinte, una torcia che segue lo scalpello. Le lettere appena scritte ardono d'azzurro.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;      // colore, altezza nell'alfa
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D rough : repeat_enable, filter_linear;             // macchie morbide: il profilo irregolare
uniform sampler2D carving : repeat_disable, filter_linear;          // rosso = solco, verde = calore, blu = solo pietra mossa (fregi)
uniform vec2 size = vec2(960.0, 420.0);
uniform vec2 torch = vec2(200.0, 60.0);
uniform float flame = 1.0;
uniform vec3 paint : source_color = vec3(0.925, 0.894, 0.824);
uniform vec3 ice : source_color = vec3(0.561, 0.839, 0.949);

const float GRAIN = 460.0;            // pixel per ripetizione della pietra

varying float shown;                  // la dissolvenza del cartello: in fragment COLOR ha già dentro l'alfa della pietra, che è un'altezza

float groove(vec2 uv) {
	vec4 c = texture(carving, uv);
	return c.r + c.b * 0.55;
}

void vertex() {
	shown = COLOR.a;
}

void fragment() {
	vec2 px = UV * size;
	vec2 step_px = 1.4 / size;
	vec2 near = min(px, size - px);
	float edge = min(min(near.x, near.y), (near.x + near.y) * 0.707 - 17.0);
	vec2 wave = texture(rough, px / 520.0).rg + texture(rough, px.yx / 150.0 + 0.37).gr * 0.35;
	edge -= 5.0 + wave.x * 13.0;

	// dove si scrive la pietra è stata spianata: le crepe restano ai bordi e non tagliano le lettere
	float flat_face = smoothstep(26.0, 92.0, edge) * 0.8;
	vec4 rock = mix(texture(stone, px / GRAIN), vec4(0.5), flat_face * 0.75);
	vec3 n = vec3((texture(relief, px / GRAIN).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.1 * (1.0 - flat_face), 1.0);
	// il bordo scende verso fuori
	vec2 out_dir = near.x < near.y ? vec2(sign(px.x - size.x * 0.5), 0.0) : vec2(0.0, sign(px.y - size.y * 0.5));
	n.xy += out_dir * (1.0 - smoothstep(0.0, 11.0, edge)) * 1.5;
	// il solco: dove la maschera cresce la pietra scende
	float cut = groove(UV);
	float left = groove(UV - vec2(step_px.x, 0.0));
	float right = groove(UV + vec2(step_px.x, 0.0));
	float up = groove(UV - vec2(0.0, step_px.y));
	float down = groove(UV + vec2(0.0, step_px.y));
	n.xy += vec2(right - left, down - up) * 1.6;
	n = normalize(n);

	vec3 ray = vec3(torch - px, 190.0);
	float far = length(ray);
	float lit = max(dot(n, ray / far), 0.0) / (1.0 + far * far / 330000.0) * flame;
	vec3 light = vec3(0.30, 0.36, 0.43) + vec3(1.0, 0.77, 0.52) * lit * 1.15;
	vec3 color = rock.rgb * vec3(0.76, 0.82, 0.88) * light * (0.72 + 0.56 * rock.a);

	// l'orlo del solco è in ombra, dentro c'è la tinta: chiara anche lontano dalla torcia, se no non si legge
	vec4 mask = texture(carving, UV);
	color *= 1.0 - 0.42 * max(cut, max(max(left, right), max(up, down)));
	color = mix(color, paint * (0.80 + 0.22 * lit), mask.r * 0.96);

	// la brace delle lettere fresche, con l'alone nella pietra attorno
	float glow = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = 0.785 * float(i);
		glow += texture(carving, UV + vec2(cos(a), sin(a)) * (i % 2 == 0 ? 6.0 : 13.0) / size).g;
	}
	color = mix(color, ice * 1.25, mask.g * mask.r);
	color += ice * glow * 0.075;

	COLOR = vec4(color, smoothstep(0.0, 1.6, edge) * shown);
}
