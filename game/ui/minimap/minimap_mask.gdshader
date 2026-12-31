shader_type canvas_item;
// La pianta della base e delle stanze ritagliata nel cerchio della minimappa (minimap.gd). `center` e `radius` nelle misure del disegno.

uniform vec2 center;
uniform float radius = 100.0;

varying vec2 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	COLOR.a *= 1.0 - smoothstep(radius * 0.94, radius, distance(spot, center));
}
