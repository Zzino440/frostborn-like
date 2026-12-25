class_name TerrainPlants
extends Node3D
## Le piante messe col pennello di Terrain3D (felci), disegnate a riquadri di CHUNK m. Lui le tiene a blocchi di 32 m e li disegna
## interi appena un angolo entra in vista, per l'immagine e per le ombre: nel bosco cupo 529 felci a fotogramma, per le 57 sullo
## schermo (docs/optimization.md → «60 FPS»). Posizioni e tinte restano nei dati del terreno: pennello e bake non cambiano.

const CHUNK := 8.0


## Da creare quando le piante sono tutte al loro posto (ZoneProps ne aggiunge).
func _init(terrain: Terrain3D) -> void:
	name = "TerrainPlants"
	var chunks := {}   ## [pianta, riquadro x, riquadro z] → [posizioni, tinte]
	for region in terrain.data.get_regions_active():
		var corner := Vector3(region.location.x, 0, region.location.y) * region.region_size * terrain.vertex_spacing
		for id: int in region.instances:
			for cell: Array in region.instances[id].values():
				for i in cell[0].size():
					var at: Transform3D = cell[0][i]
					at.origin += corner
					var chunk: Array = chunks.get_or_add([id, floori(at.origin.x / CHUNK), floori(at.origin.z / CHUNK)], [[], []])
					chunk[0].append(at)
					chunk[1].append(cell[1][i])
	for key: Array in chunks:
		var plant := terrain.assets.get_mesh_asset(key[0])
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = plant.get_mesh(0)
		many.instance_count = chunks[key][0].size()
		for i in many.instance_count:
			many.set_instance_transform(i, chunks[key][0][i])
			many.set_instance_color(i, chunks[key][1][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = plant.material_override
		node.extra_cull_margin = 0.5   # vento e PG le piegano fuori dal loro riquadro
		add_child(node)
	terrain.instancer_mode = Terrain3DInstancer.DISABLED
