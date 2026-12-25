shader_type canvas_item;
// Un filo attorno alla sagoma delle icone sull'HUD. Oggetti (slot rapidi, pulsante Attacco; icon_rim.tres): filo chiaro e metallo un
// po' più luminoso, se no una lama scura sparisce nel vetro scuro dello slot. Icone bianche del menu (icon_edge.tres): filo scuro,
// se no sulla neve di giorno non si leggono. Il fondo del pulsante, disegnato senza texture, resta com'è.

uniform vec4 rim : source_color = vec4(0.8, 0.9, 0.96, 0.62);
uniform float reach = 4.5;     // texel dell'icona: circa un pixel e mezzo di schermo (256 px disegnati a ~76; le bianche 56 a ~52)
uniform float lift = 1.3;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	if (TEXTURE_PIXEL_SIZE.x < 0.02) {
		vec4 icon = texture(TEXTURE, UV);
		float around = icon.a;
		for (int i = 0; i < 8; i++) {
			float turn = float(i) * PI * 0.25;
			around = max(around, texture(TEXTURE, UV + vec2(cos(turn), sin(turn)) * reach * TEXTURE_PIXEL_SIZE).a);
		}
		float edge = around * rim.a * (1.0 - icon.a);
		float shown = icon.a + edge;
		COLOR = tint * vec4((icon.rgb * lift * icon.a + rim.rgb * edge) / max(shown, 0.001), shown);
	}
}
