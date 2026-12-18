// Braci della fucina (docs/gameplay.md → «Stazioni e metallo»): il carbone resta nero e dentro si accendono crepe e
// macchie di calore che si spostano lente, dal rosso scuro all'arancio al giallo. La cenere chiara non si accende; a terra
// (oltre `mouth_front`, carbone sparso davanti alla bocca) solo qualche puntino. `heat` 0–1 per istanza dalla fucina.
shader_type spatial;

instance uniform float heat = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float energy = 4.0;
uniform float crack_scale = 14.0;
uniform float spot_scale = 3.5;
uniform float mouth_front = 0.2;   // z (m, sul pezzo, avanti = +Z) oltre il quale il carbone è fuori dalla bocca
uniform vec3 deep : source_color = vec3(0.45, 0.02, 0.0);
uniform vec3 mid : source_color = vec3(1.0, 0.28, 0.03);
uniform vec3 hot : source_color = vec3(1.0, 0.78, 0.35);

varying vec3 local_pos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), u.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), u.x), u.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), u.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1)), u.x), u.y), u.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float dark = 1.0 - smoothstep(0.12, 0.32, dot(base, vec3(0.3, 0.6, 0.1)));   // carbone sì, cenere no
	float t = TIME;
	// Crepe: linee sottili di rumore «a cresta» che scorrono piano.
	float c = 1.0 - abs(2.0 * noise(local_pos * crack_scale + vec3(0.0, t * 0.08, 0.0)) - 1.0);
	float cracks = pow(c, 7.0);
	// Macchie di calore lente: ogni zona respira per conto suo.
	float spots = smoothstep(0.35, 0.85, noise(local_pos * spot_scale + vec3(t * 0.12, -t * 0.07, t * 0.05)));
	float glow = (cracks * 0.9 + spots * cracks * 1.2 + spots * 0.25) * dark;
	// A terra solo puntini sparsi.
	float on_floor = smoothstep(mouth_front - 0.04, mouth_front + 0.04, local_pos.z);
	float dots = step(0.82, noise(local_pos * 22.0)) * (0.5 + 0.5 * sin(t * 1.3 + hash(floor(local_pos * 22.0)) * 6.28));
	glow = mix(glow, dots * 0.6, on_floor) * heat;
	vec3 col = glow < 0.5 ? mix(deep, mid, glow * 2.0) : mix(mid, hot, glow * 2.0 - 1.0);
	ALBEDO = base * (1.0 - clamp(glow, 0.0, 1.0) * 0.6);
	ROUGHNESS = 0.95;
	EMISSION = col * glow * energy;
}
