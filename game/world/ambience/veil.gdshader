shader_type spatial;
// Velo d'aria steso in orizzontale: banchi di nebbia bassa e folate di neve (wind.gd). Una delle quattro forme di `puff`, allungata nel
// verso del vento, col colore dell'aria. Niente lettura della profondità (cara sul telefono): il suolo lo conosce dalla mappa delle
// altezze, letta nei vertici. Il banco sta in piano e svanisce dove il terreno sale; la folata lo segue.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
global uniform vec2 wind_dir;
global uniform vec3 air_tint;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 stretch = vec2(1.0);        // lungo il vento, di traverso
uniform sampler2D puff : hint_default_white, filter_linear_mipmap, repeat_disable;

uniform sampler2D ground : hint_default_black, filter_linear, repeat_disable;   // altezza del terreno (Wind.read_ground)
uniform sampler2D clear : hint_default_white, filter_linear, repeat_disable;    // si dirada davanti ai tronchi (Wind._part)
uniform float follow = 0.0;              // 1 = segue il terreno
uniform vec2 edge = vec2(1000.0, 1001.0);   // la nebbia ai bordi (MapEdge): dove comincia e dove è piena. Lì il suolo è lei
const float BANK = 2.2;                  // m, quanto è alta al massimo (fog_bank.gdshaderinc)
const float SPAN = 96.0;                 // m di lato della mappa delle altezze
// Ogni forma di `puff` riempie meno di metà del suo riquadro: la mesh si stringe nell'ovale che la contiene (centro e raggi, riquadro da
// -1 a 1), così il telefono non mescola angoli vuoti. Cambiata la texture, si rimisurano.
const vec4 OVALS[4] = vec4[4](vec4(0.12, 0.02, 0.85, 0.83), vec4(-0.12, 0.09, 0.97, 0.83), vec4(-0.10, -0.01, 0.97, 1.0), vec4(0.0, 0.10, 0.81, 1.02));

varying vec2 v_spot;

void vertex() {
	vec2 q = VERTEX.xz * 2.0;
	vec4 oval = OVALS[INSTANCE_ID % 4];
	q = clamp(oval.xy + q * sqrt(1.0 - 0.5 * q.yx * q.yx) * oval.zw, vec2(-1.0), vec2(1.0));
	VERTEX.xz = q * 0.5;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	at.xz += wind_dir * size * stretch.x * VERTEX.x
			+ vec2(-wind_dir.y, wind_dir.x) * size * stretch.y * (INSTANCE_ID % 3 == 0 ? -1.0 : 1.0) * VERTEX.z;
	float soil = textureLod(ground, at.xz / SPAN + 0.5, 0.0).r + BANK * smoothstep(edge.x, edge.y, max(abs(at.x), abs(at.z)));
	at.y += follow * soil;
	float above = at.y - soil;
	at.y = max(at.y, soil + 0.05);
	VERTEX = at;
	v_spot = at.xz / SPAN + 0.5;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	UV = q * 0.25 + 0.25 + vec2(float(INSTANCE_ID % 2), float((INSTANCE_ID / 2) % 2)) * 0.5;
	COLOR.a *= strength * tint.a * smoothstep(0.02, 0.75, above);      // a riva niente: mai un taglio netto
}

void fragment() {
	ALBEDO = tint.rgb * air_tint;
	ALPHA = COLOR.a * texture(puff, UV).r * texture(clear, v_spot).r;
}
