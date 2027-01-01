// Le altezze di un tumulo viste dall'alto, per i due passi che ne ricavano ombre e luce (BarrowBake).
uniform sampler2D tall_map : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);              // angolo e 1/misura della mappa (mondo XZ), come nella pietra
uniform float metre = 0.125;                                   // quanto è largo un punto della mappa (m)

// Metri dal pavimento di quello che c'è in quel punto.
float tall(vec2 at) {
	return textureLod(tall_map, (at - map_rect.xy) * map_rect.zw, 0.0).r * 4.0;
}
