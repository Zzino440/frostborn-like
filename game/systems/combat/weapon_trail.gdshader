shader_type spatial;
// Scia di un'arma (WeaponTrail): un nastro solo, senza luci né texture. Colore e quota lungo la scia nei vertici.
// UV.x = 0 ventaglio (UV.y da impugnatura a punta), 1 striscia (UV.y da un bordo all'altro), 2 tre graffi affiancati.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float blade = pow(UV.y, 2.2) * (1.0 - smoothstep(0.94, 1.0, UV.y) * 0.7);
	float streak = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = COLOR.rgb;
	float nails = 1.0 - smoothstep(0.1, 0.75, abs(fract(UV.y * 3.0) * 2.0 - 1.0));
	ALPHA = COLOR.a * (UV.x < 0.5 ? blade : (UV.x < 1.5 ? streak : nails));
}
