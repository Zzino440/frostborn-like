shader_type canvas_item;
// Ritaglio tondo della minimappa (minimap.gd): al posto di clip_children, che sul telefono costava una passata di disegno
// in più fuori schermo (docs/optimization.md → «Pannelli aperti e interfaccia»). Centro e raggio in pixel dello schermo.

uniform vec2 center;
uniform float radius;

void fragment() {
	// COLOR arriva già moltiplicato per la texture: rifarlo qui annerisce il terreno (dal 17 al 24 dicembre 2026 era così).
	COLOR.a *= clamp(radius - distance(FRAGCOORD.xy, center) + 0.5, 0.0, 1.0);   // bordo sfumato di un pixel
}
