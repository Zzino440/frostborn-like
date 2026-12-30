class_name GroundMaps
## Quello che lo shader del terreno legge a ogni punto (terrain_light.gdshader), messo in ordine una volta al caricamento: altezze,
## tinta e quanto pesa ognuna delle 5 texture, un punto per metro attorno all'origine. Terrain3D li tiene spezzati in regioni e
## impacchettati in bit: scompattarli per ogni pixel sul telefono costava più delle texture (docs/optimization.md → «60 FPS»).

const SIDE := 128        ## punti per lato (GROUND_SIDE nello shader): oltre i 64 m dal centro c'è solo nebbia


## Da chiamare quando altezze e neve attorno agli oggetti (SnowLay) sono al loro posto.
static func give(terrain: Terrain3D) -> void:
	var heights := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	var tint := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var control := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	for region in terrain.data.get_regions_active():
		var at: Vector2i = region.location * region.region_size + Vector2i.ONE * SIDE / 2
		var all := Rect2i(Vector2i.ZERO, Vector2i.ONE * region.region_size)
		for pair: Array in [[heights, region.height_map], [tint, region.color_map], [control, region.control_map]]:
			var from: Image = pair[1]
			if from.get_format() != pair[0].get_format():
				from = from.duplicate()
				from.convert(pair[0].get_format())
			pair[0].blit_rect(from, all, at)
	var material: Terrain3DMaterial = terrain.material
	material.set_shader_param(&"ground_height", ImageTexture.create_from_image(heights))
	material.set_shader_param(&"ground_tint", ImageTexture.create_from_image(tint))
	var weights := _weights(control)
	weights.generate_mipmaps()      # lo shader legge il primo livello: un punto ogni 2 m, i bordi si sciolgono senza letture in più
	material.set_shader_param(&"ground_weights", ImageTexture.create_from_image(weights))


## Pesi di erba, terra, sottobosco e ghiaia nei quattro canali; quello che manca a 1 è roccia. In ogni punto Terrain3D ha due texture
## (5 bit l'una) e quanto si vede la seconda (8 bit).
static func _weights(control: Image) -> Image:
	var out := PackedByteArray()
	out.resize(SIDE * SIDE * 4)
	var i := 0
	for word in control.get_data().to_int32_array():
		var base := word >> 27 & 0x1F
		var over := word >> 22 & 0x1F
		var blend := word >> 14 & 0xFF
		if base < 4:
			out[i + base] = 255 - blend
		if over < 4:
			out[i + over] += blend
		i += 4
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, out)
