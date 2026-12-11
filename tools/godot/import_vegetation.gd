@tool
extends EditorScenePostImport
## Script di import per la vegetazione (alberi, cespugli, erba): sostituisce i materiali del .glb
## con game/world/ambience/wind_sway.gdshader (o wind_sway_cutout.gdshader dove c'è il ritaglio alfa), così la pianta si muove col vento.
## Si imposta nell'import del .glb: Import → Import Script = questo file (import_script/path).
## Fronde (nome del materiale con foliage, twigs, branch, leaf, grass) = fremito; il resto (corteccia, legno) si piega e basta.
## Rigidità per scena: instance uniform `wind_weight` sulla MeshInstance3D (1 = normale, 0 = ferma).

const SHADER := preload("res://game/world/ambience/wind_sway.gdshader")
const SHADER_CUTOUT := preload("res://game/world/ambience/wind_sway_cutout.gdshader")   ## solo dove il .glb ritaglia (fronde)
const FRONDS := ["foliage", "twigs", "branch", "leaf", "grass"]
const FLUTTER := 0.05


func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		var aabb := mesh.get_aabb()
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as StandardMaterial3D
			if not src:
				continue
			var mat := ShaderMaterial.new()
			mat.resource_name = src.resource_name
			var cutout := src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.shader = SHADER_CUTOUT if cutout else SHADER
			mat.set_shader_parameter("albedo_tex", src.albedo_texture)
			mat.set_shader_parameter("albedo", src.albedo_color)
			mat.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold)
			mat.set_shader_parameter("roughness_value", src.roughness)
			mat.set_shader_parameter("base_y", aabb.position.y)
			mat.set_shader_parameter("height", maxf(aabb.size.y, 0.1))
			var name := src.resource_name.to_lower()
			mat.set_shader_parameter("flutter", FLUTTER if FRONDS.any(func(w): return name.contains(w)) else 0.0)
			mesh.surface_set_material(s, mat)
	return scene
