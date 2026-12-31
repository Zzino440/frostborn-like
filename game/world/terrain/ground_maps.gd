class_name GroundMaps
## Quello che lo shader del terreno legge a ogni punto (terrain_light.gdshader), messo in ordine una volta al caricamento: altezze,
## tinta e quanto pesa ognuna delle 5 texture, un punto per metro attorno all'origine. Terrain3D li tiene spezzati in regioni e
## impacchettati in bit: scompattarli per ogni pixel sul telefono costava più delle texture (docs/optimization.md → «60 FPS»).

const SIDE := 128        ## punti per lato (GROUND_SIDE nello shader): oltre i 64 m dal centro c'è solo nebbia

static var _floor: Array[Texture2D]    ## altezze, aspetto e pendenza del suolo per il piede degli alberi: chi le legge non le tiene in vita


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
	var weights := _weights(control)
	var height := ImageTexture.create_from_image(heights)
	material.set_shader_param(&"ground_height", height)
	material.set_shader_param(&"ground_tint", ImageTexture.create_from_image(tint))
	material.set_shader_param(&"ground_weights", ImageTexture.create_from_image(weights))
	var look := _look(heights, tint, weights, terrain.assets.get_texture_colors())
	_floor = [height, ImageTexture.create_from_image(look[0]), ImageTexture.create_from_image(look[1])]
	RenderingServer.global_shader_parameter_set(&"floor_height", _floor[0])
	RenderingServer.global_shader_parameter_set(&"floor_look", _floor[1])
	RenderingServer.global_shader_parameter_set(&"floor_lean", _floor[2])
	RenderingServer.global_shader_parameter_set(&"floor_drift", GroundCover.DRIFT)


## Le dune (`drift`, da GroundCover.DRIFT) in quel punto della mappa: r = altezza, gb = pendenza. La pendenza meno mezzo, per
## GroundCover.EDGE_WOBBLE, è di quanti metri più in là lo shader legge che texture c'è.
static func dune_at(drift: Image, x: float, z: float) -> Color:
	return drift.get_pixel(posmod(floori(x / GroundCover.DRIFT_PERIOD * drift.get_width()), drift.get_width()),
			posmod(floori(z / GroundCover.DRIFT_PERIOD * drift.get_height()), drift.get_height()))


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


## Com'è il suolo in ogni punto, per chi ci affonda il piede (tree_wood.gdshader): colore medio, lineare, e quanta neve ci si posa;
## poi da che parte pende. Le stesse formule di terrain_light.gdshader, tolte le dune, che lo shader legge da sé.
static func _look(heights: Image, tint: Image, weights: Image, tints: PackedColorArray) -> Array[Image]:
	var bases: Array[Color] = []
	for i in GroundCover.GROUND_MEAN.size():
		var mean := GroundCover.GROUND_MEAN[i]
		var grey := mean.r * 0.3 + mean.g * 0.59 + mean.b * 0.11
		bases.append(Color(grey, grey, grey).lerp(mean, GroundCover.GROUND_SAT) * tints[i])
	var drift := GroundCover.DRIFT.get_image()
	var high := heights.get_data().to_float32_array()
	var painted := tint.get_data()
	var share := weights.get_data()
	var out := PackedFloat32Array()
	out.resize(SIDE * SIDE * 4)
	var lean := PackedFloat32Array()
	lean.resize(SIDE * SIDE * 2)
	for z in SIDE:
		for x in SIDE:
			var i := z * SIDE + x
			var o := i * 4
			var dune := dune_at(drift, x - SIDE / 2, z - SIDE / 2)
			var off := Vector2i((Vector2(dune.g - 0.5, dune.b - 0.5) * GroundCover.EDGE_WOBBLE).round())
			var there := (clampi(z + off.y, 0, SIDE - 1) * SIDE + clampi(x + off.x, 0, SIDE - 1)) * 4
			var left := 1.0
			var c := Color(0.0, 0.0, 0.0)
			for k in 4:
				var w := share[there + k] / 255.0
				left -= w
				c += bases[k] * w
			c += bases[4] * maxf(left, 0.0)
			c *= Color8(painted[o], painted[o + 1], painted[o + 2]).srgb_to_linear()
			var dx := high[mini(x + 1, SIDE - 1) + z * SIDE] - high[i]
			var dz := high[x + mini(z + 1, SIDE - 1) * SIDE] - high[i]
			out[o] = c.r
			out[o + 1] = c.g
			out[o + 2] = c.b
			out[o + 3] = -(1.0 - 1.0 / sqrt(1.0 + dx * dx + dz * dz)) * 1.6 + (painted[o + 3] / 255.0 - 0.5) * 2.0
			lean[i * 2] = -dx
			lean[i * 2 + 1] = -dz
	var look := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBAF, out.to_byte_array())
	look.convert(Image.FORMAT_RGBAH)
	var slope := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGF, lean.to_byte_array())
	slope.convert(Image.FORMAT_RGH)
	return [look, slope]
