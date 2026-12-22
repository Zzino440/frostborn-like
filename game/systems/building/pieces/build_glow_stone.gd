extends Node3D
## Accende le rune di una pietra runica (snow_glow.gdshader) col suo colore: la pietra delle rune della base e le pietre dei
## re portate a casa. Il materiale con un colore suo si copia una volta sola per scena.

@export var glow := 1.2
@export var glow_color := Color(0.561, 0.839, 0.949)   ## quello del materiale: non serve una copia

const PLAIN := Color(0.561, 0.839, 0.949)


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not glow_color.is_equal_approx(PLAIN):
			var tinted: ShaderMaterial = mesh.get_active_material(0).duplicate()
			tinted.set_shader_parameter(&"glow_color", glow_color)
			mesh.set_surface_override_material(0, tinted)
		mesh.set_instance_shader_parameter(&"glow", glow)
