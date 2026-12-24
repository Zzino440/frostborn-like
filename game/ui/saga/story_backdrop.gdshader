shader_type canvas_item;
render_mode unshaded;
// Dietro i cartelli neri della storia: fumo lento, rischiarato dal basso da una brace o dall'alto da una luce fredda (`cold`).

uniform sampler2D rough : repeat_enable, filter_linear;
uniform float cold = 0.0;
uniform vec2 ratio = vec2(2.2, 1.0);

void fragment() {
	vec2 at = UV * ratio;
	float smoke = texture(rough, at * 0.55 + vec2(0.006, 0.020) * TIME).r * texture(rough, at * 1.25 + vec2(-0.010, 0.034) * TIME).g;
	float beat = 0.88 + 0.12 * sin(TIME * 1.7) * sin(TIME * 0.61);
	float low = smoothstep(0.42, 1.08, UV.y);
	float high = smoothstep(0.75, -0.10, UV.y);
	vec3 ember = vec3(0.56, 0.215, 0.06) * low * low * (0.22 + smoke * 1.7) * beat;
	vec3 moon = vec3(0.13, 0.19, 0.25) * high * (0.16 + smoke * 1.5);
	COLOR = vec4(COLOR.rgb + mix(ember, moon, cold), COLOR.a);
}
