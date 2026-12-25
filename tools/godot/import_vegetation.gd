@tool
extends EditorScenePostImport
## Script di import per la vegetazione (alberi, cespugli, erba): sostituisce i materiali del .glb
## con game/world/ambience/wind_sway.gdshader (o wind_sway_cutout.gdshader dove c'è il ritaglio alfa), così la pianta si muove col vento.
## Si imposta nell'import del .glb: Import → Import Script = questo file (import_script/path).
## Fronde (nome del materiale con foliage, twigs, branch, leaf, grass) = fremito; il resto (corteccia, legno) si piega e basta.
## Rigidità per scena: instance uniform `wind_weight` sulla MeshInstance3D (1 = normale, 0 = ferma).

const SHADER := preload("res://game/world/ambience/wind_sway.gdshader")
const SHADER_CUTOUT := preload("res://game/world/ambience/wind_sway_cutout.gdshader")   ## solo dove il .glb ritaglia (fronde)
const FRONDS := ["foliage", "twigs", "branch", "leaf", "grass", "fern", "frond"]
const FLUTTER := 0.05
## Piante basse (erba, felci): la piegatura scala con l'altezza, quindi a 0,5 m servirebbe un vento enorme;
## sotto LOW_HEIGHT si piegano di più e si scostano al passaggio del PG.
const LOW_HEIGHT := 1.5
const LOW_BEND := 0.25
const LOW_FLUTTER := 0.015
const LOW_PUSH := 0.25
## Carnosi (funghi): il vento non li muove, il PG non li scosta e non li schiaccia; l'ombra al piede è bassa come loro.
const STIFF := ["plant_mushroom"]
const STIFF_FOOT := 0.1

## Tinta sopra la texture di ogni modello, perché piante fatte in momenti diversi stiano nella stessa terra (art/style-guide.md →
## «Direzione»): verdi spenti e scuri, legno morto grigio e non bianco. Dopo un cambio va reimportato il .glb.
const TINTS := {
	"tree_pine_base": Color(0.72, 0.74, 0.7),
	"tree_pine_dead": Color(0.66, 0.65, 0.66),
	"tree_pine_broken": Color(0.7, 0.68, 0.68),
	"tree_oak_base": Color(0.6, 0.55, 0.52),
	"plant_bush": Color(0.6, 0.64, 0.56),
	"plant_berry_bush": Color(0.72, 0.74, 0.68),
	"plant_fiber_tuft": Color(0.68, 0.66, 0.54),
}


func _post_import(scene: Node) -> Object:
	var tint := Color.WHITE
	for start: String in TINTS:
		if get_source_file().get_file().begins_with(start):
			tint = TINTS[start]
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	var aabb: AABB = meshes[0].mesh.get_aabb()   # della pianta intera: le bacche, mesh a parte, si piegano come le foglie che hanno sotto
	for mi: MeshInstance3D in meshes:
		aabb = aabb.merge(mi.mesh.get_aabb())
	for mi: MeshInstance3D in meshes:
		var mesh := mi.mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as StandardMaterial3D
			if not src:
				continue
			var mat := ShaderMaterial.new()
			mat.resource_name = src.resource_name
			var cutout := src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.shader = SHADER_CUTOUT if cutout else SHADER
			mat.set_shader_parameter("albedo_tex", src.albedo_texture)
			mat.set_shader_parameter("albedo", src.albedo_color * tint)
			mat.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold)
			mat.set_shader_parameter("roughness_value", src.roughness)
			mat.set_shader_parameter("base_y", aabb.position.y)
			mat.set_shader_parameter("height", maxf(aabb.size.y, 0.1))
			var name := src.resource_name.to_lower()
			var low := aabb.size.y < LOW_HEIGHT
			var frond := FRONDS.any(func(w): return name.contains(w))
			mat.set_shader_parameter("flutter", (LOW_FLUTTER if low else FLUTTER) if frond else 0.0)
			if low:
				mat.set_shader_parameter("bend", LOW_BEND)
				mat.set_shader_parameter("push", LOW_PUSH)
			if STIFF.any(func(w: String) -> bool: return get_source_file().get_file().begins_with(w)):
				mat.set_shader_parameter("bend", 0.0)
				mat.set_shader_parameter("push", 0.0)
				mat.set_shader_parameter("foot", STIFF_FOOT)
			mesh.surface_set_material(s, mat)
	return scene
