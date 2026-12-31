class_name BarrowDay
extends MeshInstance3D
## Il giorno oltre la porta di un tumulo (docs/dungeon.md → «Entrare e uscire»): un lembo del terreno di fuori che si perde nella foschia
## chiara. Un foglio solo, senza luci vere. Oltre la porta d'uscita sale come un fondale, dietro la sagoma delle pietre; davanti a quella
## da cui si è scesi, che sta fra la camera e il PG, resta a terra e non copre nessuno.

const SHADER := preload("res://game/world/barrow/barrow_day.gdshader")
const GROUND := preload("res://assets/environment/barrow/barrow_ground_base_albedo_height_v03.png")
const COLS := 10
const ROWS := 9
## Dalla soglia in fuori: metri, quota, mezza larghezza, quanta luce.
const RISING: Array[Vector4] = [Vector4(0.2, 0.06, 2.2, 1.25), Vector4(1.5, 0.06, 3.8, 1.25), Vector4(2.4, 0.4, 5.0, 0.9), Vector4(3.0, 1.5, 5.6, 0.52), Vector4(3.3, 3.0, 5.8, 0.3), Vector4(3.5, 5.0, 5.8, 0.15)]
const LYING: Array[Vector4] = [Vector4(0.1, 0.06, 2.4, 0.8), Vector4(1.2, 0.06, 3.3, 0.62), Vector4(2.4, 0.08, 4.4, 0.46), Vector4(3.8, 0.16, 5.4, 0.34), Vector4(5.2, 0.3, 6.1, 0.26), Vector4(6.6, 0.45, 6.4, 0.2)]

static var material: ShaderMaterial


static func dress() -> ShaderMaterial:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"mist_tex", BarrowKit.MIST)
		material.set_shader_parameter(&"ground_tex", GROUND)
	return material


## Di che colore è il giorno sopra questo tumulo.
static func color(data: BarrowData) -> Color:
	return data.shaft_color.lerp(Color.WHITE, 0.6)


## `north`: la porta sta in cima alla scala d'uscita, e il giorno arriva solo quando la via si apre (`rise`).
func _init(north: bool) -> void:
	name = "Day"
	mesh = _sheet(RISING if north else LYING, -1.0 if north else 1.0)
	material_override = dress()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	visible = not north


## La via si apre: la luce cresce.
func rise(seconds: float) -> void:
	show()
	create_tween().tween_method(func(level: float) -> void: set_instance_shader_parameter(&"level", level), 0.0, 1.0, seconds)


static func _sheet(line: Array[Vector4], out: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ROWS + 1:
		var v := float(j) / ROWS
		var part := v * (line.size() - 1)
		var i := mini(int(part), line.size() - 2)
		var here := line[i].lerp(line[i + 1], part - i)
		for k in COLS + 1:
			var u := k * 2.0 / COLS - 1.0
			tool.set_normal(Vector3.UP)
			tool.set_color(Color(here.w, 0.0, 0.0))
			tool.set_uv(Vector2(u, v))
			tool.add_vertex(Vector3(u * here.z, here.y, out * here.x))
	for j in ROWS:
		for k in COLS:
			var a := j * (COLS + 1) + k
			for corner: int in [a, a + 1, a + COLS + 2, a, a + COLS + 2, a + COLS + 1]:
				tool.add_index(corner)
	return tool.commit()
