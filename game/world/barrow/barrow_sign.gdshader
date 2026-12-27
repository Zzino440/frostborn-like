shader_type spatial;
// Incisione sulla pietra dei tumuli (segni, fasce a catena, cerchio della sala): un piano appena sopra la pietra che ne disegna
// solo il solco, scuro dentro e chiaro sul bordo in basso. `glow` per istanza: il segno si accende (soluzione, porta aperta), tanto quanto
// dice il rosso della texture (bianca, tranne lo stampo del Fabbro che ha la crosta).
render_mode depth_draw_never, specular_disabled, shadows_disabled;

uniform sampler2D sign_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 groove : source_color = vec3(0.035, 0.034, 0.04);
uniform vec3 edge : source_color = vec3(0.62, 0.60, 0.56);
uniform float depth = 0.85;
uniform vec2 repeat = vec2(1.0);
instance uniform vec4 glow : source_color = vec4(1.0, 0.62, 0.25, 0.0);   // colore e forza
instance uniform float light = 0.5;                                       // quanta luce arriva lì (0–1)

instance uniform float stays = 0.0;                                       // 1 = sta su un pezzo che non si abbassa davanti al PG (lastre)
instance uniform float fill = 2.0;                                        // fin dove si è acceso, dall'alto del disegno (0–1): lo stampo che si riempie

uniform vec4 wake = vec4(0.0, 0.0, 100.0, -100000.0);                     // come barrow_stone.gdshader: i segni di là aspettano la luce
uniform vec2 aside = vec2(0.0);

global uniform vec3 player_pos;
varying float v_hide;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hold = INSTANCE_CUSTOM.x;                                         // le fasce se ne vanno col loro muro (BarrowRoom.hold)
	v_hide = hold < 1500.0 ? smoothstep(0.25, 0.7, world.z - hold - player_pos.z) : step(abs(world.z - aside.x), 12.0) * smoothstep(0.1, 0.9, aside.y * (hold < 2500.0 ? -1.0 : 1.0));
	v_hide *= smoothstep(0.3, 0.6, world.y) * (1.0 - stays);
	v_hide = max(v_hide, world.z > wake.w ? 0.0 : 1.0 - smoothstep(0.0, 4.0, wake.z - distance(world.xz, wake.xy)));
}

void fragment() {
	vec2 uv = UV * repeat;
	vec4 sign = texture(sign_tex, uv);
	float cut = sign.a;
	float lip = clamp(texture(sign_tex, uv - vec2(0.0, 0.012)).a - cut, 0.0, 1.0);
	float halo = textureLod(sign_tex, uv, 3.5).a;
	float come = smoothstep(0.0, 0.08, fill - UV.y);
	vec3 lit = glow.rgb * glow.a * come * (1.0 + 2.0 * exp(-pow((fill - UV.y) * 9.0, 2.0)));
	ALBEDO = mix(groove, edge, lip) * light;
	EMISSION = edge * lip * light * 0.5 + lit * (cut * 1.5 * sign.r + halo * 0.35);
	ALPHA = clamp(max(max(cut * depth, lip * 0.55), halo * glow.a * come * 0.5), 0.0, 1.0) * (1.0 - v_hide);
	ROUGHNESS = 1.0;
}
