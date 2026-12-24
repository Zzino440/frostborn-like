shader_type canvas_item;
render_mode unshaded;
// Un segno inciso che brucia al suo posto sopra un cartello della storia (StorySign): si accende dal centro con l'orlo di brace,
// poi si raffredda nel colore della pergamena.

uniform sampler2D rough : repeat_enable, filter_linear;
uniform float burn = 1.0;             // quanto se ne vede, 0–1
uniform float heat = 0.0;             // quanto brucia ancora
uniform vec3 hot : source_color = vec3(1.0, 0.62, 0.28);
uniform vec3 cold : source_color = vec3(0.86, 0.82, 0.73);

void fragment() {
	float shape = texture(TEXTURE, UV).a;
	float blur = textureLod(TEXTURE, UV, 4.0).a;

	float front = burn * 1.35 - length(UV - 0.5) * 1.35 - texture(rough, UV * 0.9).r * 0.42;
	float on = smoothstep(0.0, 0.05, front);
	float rim = on * (1.0 - smoothstep(0.03, 0.26, front));
	float fire = clamp(max(rim, heat), 0.0, 1.0);
	vec3 color = mix(cold, hot * 1.15, fire);
	float glow = blur * fire * 0.45 * on;
	COLOR = vec4(color, max(shape * on, glow) * COLOR.a);
}
