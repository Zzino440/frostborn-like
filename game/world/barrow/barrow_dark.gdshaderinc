// Il buio dei tumuli (docs/dungeon.md → «Oltre i muri»), uguale per la pietra delle stanze e per la roccia della spaccatura: dove i fuochi
// non arrivano la pietra non è nera, e quello che non si conosce ancora sta dietro un banco di nebbia.
const float BANK = 2.4;                // a che altezza sta il banco: la cima dei muri

uniform vec3 deep_color : source_color = vec3(0.10, 0.14, 0.17);       // la nebbia laggiù, e un po' della roccia attorno
uniform float king_from = -100000.0;                                   // z da cui comincia la sala del re, verso nord…
uniform vec2 king_at = vec2(0.0, 100000.0);                            // …e dov'è: il suo x, e metri per parte (attorno alla sala di mezzo ci sono le ali)
uniform float king_dark = 1.0;                                         // quanto si vede la roccia attorno a lui: poco finché dorme

// Quello che non si è ancora visto: di là dalle porte chiuse c'è solo nebbia (BarrowRift.shut). Quattro riquadri, uno per
// componente: il centro e quanto sono larghi per parte. Meno di zero = non copre niente.
uniform vec4 unseen_x = vec4(0.0);
uniform vec4 unseen_z = vec4(0.0);
uniform vec4 unseen_wide = vec4(-100000.0);
uniform vec4 unseen_long = vec4(-100000.0);

// Quanti metri dentro uno di quei riquadri (meno di zero = fuori).
float unknown_in(vec2 at) {
	vec4 deep = min(unseen_wide - abs(at.x - unseen_x), unseen_long - abs(at.y - unseen_z));
	return max(max(deep.x, deep.y), max(deep.z, deep.w));
}

// 1 nella sala del re, 0 nelle altre stanze.
float in_his_hall(vec2 at) {
	return (1.0 - smoothstep(-3.0, 0.0, at.y - king_from)) * smoothstep(-2.0, 0.0, king_at.y - abs(at.x - king_at.x));
}

// Roccia che nessun fuoco raggiunge: il freddo dell'aria, più chiaro di sopra che di fianco.
vec3 unlit_rock(vec4 stone, vec3 normal, vec3 cold, vec2 at) {
	float gloom = mix(1.0, king_dark, in_his_hall(at));
	return stone.rgb * (0.35 + 1.1 * stone.a) * mix(cold, deep_color, 0.55) * (gloom * (0.34 + 0.5 * max(dot(normal, vec3(-0.32, 0.86, 0.4)), 0.0)));
}

// Dove lo sguardo che finisce in `world` passa il banco (XZ): conta solo quello, così muri, pavimenti e roccia dietro combaciano.
vec2 bank_point(vec3 world, vec3 view) {
	return world.xz + view.xz * ((BANK - world.y) / view.y);
}

vec3 fog_bank(sampler2D clouds, vec2 at, vec3 color) {
	float a = textureLod(clouds, at * 0.041 + TIME * vec2(0.006, 0.0035), 0.0).r;
	float b = textureLod(clouds, at * 0.073 - TIME * vec2(0.0075, -0.004), 0.0).g;
	return color * (0.16 + 1.5 * a * b);
}
