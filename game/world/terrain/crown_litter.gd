## Il tappeto sotto gli alberi (tree_node.gd): aghi o foglie dipinti sul terreno fin dove arriva la chioma, col bordo mosso. Una volta
## al caricamento, prima di SnowLay (che manda il terreno alla GPU) e di GroundMaps: il piede dell'albero ne prende il colore.

const NEAR := 0.5                      ## metri dal tronco fin dove è pieno; finisce a `litter_far`
const FULL := 0.95


static func paint(map: Node3D, data: Terrain3DData) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.33
	var drift := GroundCover.DRIFT.get_image()
	for tree: ResourceNode in map.find_children("*", "ResourceNode", true, false):
		if &"litter_id" in tree and not tree.is_queued_for_deletion():
			var at := tree.global_position
			var dune := GroundMaps.dune_at(drift, at.x, at.z)
			_under(at + Vector3(dune.g - 0.5, 0.0, dune.b - 0.5) * GroundCover.EDGE_WOBBLE, tree.get(&"litter_id"), tree.get(&"litter_far"), data, noise)


## `at` = dove lo shader va a leggere quello che c'è sotto il tronco, non il tronco.
## In ogni punto il terreno ha due texture e quanto si vede la seconda: il tappeto prende il posto di quella che si vede meno.
static func _under(at: Vector3, id: int, edge: float, data: Terrain3DData, noise: FastNoiseLite) -> void:
	for x in range(floori(at.x) - 4, floori(at.x) + 6):
		for z in range(floori(at.z) - 4, floori(at.z) + 6):
			var p := Vector3(x, 0.0, z)
			var far := Vector2(x - at.x, z - at.z).length()
			var share := FULL * (1.0 - smoothstep(NEAR, edge, far + noise.get_noise_2d(x * 2.3, z * 2.3) * 1.6 * smoothstep(0.7, 1.9, far)))
			var over := data.get_control_overlay_id(p)
			var blend := data.get_control_blend(p)
			if share < 0.03 or is_nan(blend):
				continue
			if over == id:
				data.set_control_blend(p, maxf(blend, share))
			elif data.get_control_base_id(p) == id:
				data.set_control_blend(p, minf(blend, 1.0 - share))
			else:
				if blend > 0.5:
					data.set_control_base_id(p, over)
				data.set_control_overlay_id(p, id)
				data.set_control_blend(p, share)
