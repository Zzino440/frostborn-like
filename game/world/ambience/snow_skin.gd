class_name SnowSkin
## Una volta per mesh: i suoi StandardMaterial3D diventano snow_prop.gdshader. La mesh è condivisa, quindi vale per tutte le istanze, anche future.
const SHADER := preload("res://game/world/ambience/snow_prop.gdshader")
static var _meshes := {}
static var _mats := {}

static func apply(root: Node) -> int:
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		if mesh == null or _meshes.has(mesh) or not mesh.resource_path.begins_with("res://assets/environment/"):
			continue
		_meshes[mesh] = true
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				mesh.surface_set_material(s, _skin(m))
				n += 1
	return n

static func _skin(m: StandardMaterial3D) -> ShaderMaterial:
	if not _mats.has(m):
		var p := ShaderMaterial.new()
		p.shader = SHADER
		p.resource_name = m.resource_name
		p.set_shader_parameter(&"bend", 0.0)
		p.set_shader_parameter(&"albedo_tex", m.albedo_texture)
		p.set_shader_parameter(&"albedo", m.albedo_color)
		p.set_shader_parameter(&"vertex_tint", m.vertex_color_use_as_albedo)
		p.set_shader_parameter(&"rough_tex", m.roughness_texture)
		p.set_shader_parameter(&"rough_channel", Vector4(1, 0, 0, 0) if m.roughness_texture_channel == 0 else Vector4(0, 1, 0, 0))
		p.set_shader_parameter(&"roughness_value", m.roughness)
		p.set_shader_parameter(&"metallic", m.metallic if m.metallic_texture else 0.0)
		if m.normal_enabled:
			p.set_shader_parameter(&"normal_tex", m.normal_texture)
		_mats[m] = p
	return _mats[m]


## La texture del colore di un materiale, che sia già passato alla neve o no (braci di fucina, paiolo e focolare).
static func albedo_of(m: Material) -> Texture2D:
	return (m as BaseMaterial3D).albedo_texture if m is BaseMaterial3D else (m as ShaderMaterial).get_shader_parameter(&"albedo_tex")
