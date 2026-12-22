class_name Cliffs
extends StaticBody3D
## Rupi di una zona rocciosa (Gola delle rocce, Picchi di ferro; docs/world.md → «Le quattro terre nuove»): tante rocce
## grandi lungo il bordo dei rialzi del terreno, che chiudono i passaggi. Posti e misure li cuoce tools/godot/bake_zone_lands.gd
## insieme al terreno, sempre gli stessi: alte sul lato che la camera vede, basse su quello che darebbe le spalle alla camera,
## così il personaggio non finisce mai nascosto dietro una parete. Si disegnano a blocchi (MultiMesh, uno per CHUNK m), la
## collisione è un cilindro a roccia: fermano anche i nemici, che non salgono sui tetti.

const MODEL := preload("res://assets/environment/rocks/limestone/rock_limestone_cliff_model_v01.glb")
const CHUNK := 16.0            ## lato del blocco disegnato insieme (m): fuori vista non costa

@export var rocks: Array[Transform3D] = []
@export var material: Material          ## la roccia di questa terra


func _ready() -> void:
	var source := MODEL.instantiate()
	var mesh := (source.get_node(^"Boulder") as MeshInstance3D).mesh
	source.free()
	var chunks: Dictionary[Vector2i, Array] = {}
	for t in rocks:
		var key := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(t)
		_add_shape(t)
	for key in chunks:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = chunks[key].size()
		for i in chunks[key].size():
			mm.set_instance_transform(i, chunks[key][i])
		var view := MultiMeshInstance3D.new()
		view.multimesh = mm
		view.material_override = material
		add_child(view)


## Cilindro dritto, un po' più stretto della roccia e più alto di quanto un corpo possa scavalcare.
func _add_shape(t: Transform3D) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius(t)
	shape.height = maxf(Boulder.HEIGHT * t.basis.get_scale().y, 3.0)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = t.origin + Vector3.UP * shape.height * 0.5
	add_child(node)


static func radius(rock: Transform3D) -> float:
	var size := rock.basis.get_scale()
	return Boulder.RADIUS * minf(size.x, size.z) * 0.92
