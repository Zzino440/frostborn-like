shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Qualcosa che si disfa in polvere: un non morto che si sgretola, un corpo svuotato (passing.gd). Prende il posto del materiale vero
// solo per quel secondo: stessi colori, che ingrigiscono e se ne vanno a scaglie, dall'alto verso il basso, mentre il corpo si affloscia.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float metal = 0.0;
uniform float rough = 1.0;
uniform float tinted = 0.0;                        // 1 = il modello ha i colori nei vertici
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;   // scaglie: valori tutti ugualmente frequenti
uniform float flakes = 4.0;                        // ripetizioni della grana sulla texture del modello

instance uniform float gone = 0.0;                 // 0 intero, 1 sparito
instance uniform float ground = 0.0;               // altezza del suolo (mondo): fin lì si affloscia
instance uniform vec3 ash = vec3(0.3, 0.27, 0.23); // colore della polvere (lineare)
instance uniform vec3 spark = vec3(0.0);           // luce sul filo che si consuma

varying float high;

void vertex() {
	high = VERTEX.y - ground;
	VERTEX.y -= max(high, 0.0) * smoothstep(0.15, 1.0, gone) * 0.75;
}

void fragment() {
	float left = texture(grain, UV * flakes).r * 0.72 + 0.28 * (1.0 - clamp(high / 1.7, 0.0, 1.0));
	vec4 tex = texture(albedo_map, UV) * albedo * mix(vec4(1.0), COLOR, tinted);
	if (left < gone || tex.a < 0.4) {
		discard;
	}
	tex.rgb = min(tex.rgb, 0.8);                   // un capo tinto oltre il bianco non si accende mentre se ne va (CharacterModel._tint)
	vec3 orm = texture(orm_map, UV).rgb;
	float rim = 1.0 - smoothstep(0.0, 0.16, left - gone);
	float dusty = clamp(gone * 1.4 + rim * 0.6, 0.0, 1.0) * step(0.001, gone);
	ALBEDO = mix(tex.rgb, ash, dusty * 0.85) * (FRONT_FACING ? 1.0 : 0.45);
	EMISSION = spark * (1.0 - smoothstep(0.0, 0.05, left - gone)) * step(0.001, gone);
	METALLIC = orm.b * metal * (1.0 - dusty);
	ROUGHNESS = mix(orm.g * rough, 1.0, dusty);
	SPECULAR = 0.3;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
