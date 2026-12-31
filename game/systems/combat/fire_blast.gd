class_name FireBlast
extends MultiMeshInstance3D
## Un dardo di fuoco che scoppia (docs/combat.md → «Il Veggente»): lampo, fiammata a fotogrammi, scintille che cadono, onda a terra, un po'
## di fumo e braci che salgono. Tutto in una draw call (fire_blast.gdshader) e una luce sola, senza ombre. Quello forte è lo stesso, più
## grande quanto lo è la scintilla d'oro degli altri colpi forti (HitSpark). Finito, si toglie da sé. È solo come si vede: danni e suoni stanno in Player.
##   FireBlast.spawn(map, at, terra, false)       terra = quota del terreno lì sotto

enum Kind { FLASH, BALL, BACK, SPARK, WAVE, SMOKE, EMBER }

const SHADER := preload("res://game/systems/combat/fire_blast.gdshader")
const BLAST := preload("res://assets/environment/fire/fire_blast_sheet_v01.png")          ## tools/flame/sim_torch_flame.py --shape blast
const PUFFS := preload("res://assets/environment/ground/puff_v01.png")
const LASTS := 1.25                    ## secondi: l'ultima brace
const BURNS := 0.48                    ## quanto dura la fiammata
const FLASH := 0.08
const BIG := 1.45                      ## quanto è più grande quello forte: come HitSpark (1,9 contro 1,3), se no sembra un'altra arma
const WAVE := 1.45                     ## metri: fin dove si scotta chi sta accanto (StaffData.singe)…
const WAVE_BIG := 2.4                  ## …e col colpo forte fin dove prende lo scoppio (blast)
const LIGHT := 2.4
const LIGHT_REACH := 3.5
const LIGHT_FADES := 0.34
const HIGH := 2.4                      ## scoppiato più in alto di così, a terra non arriva niente

static var _material: ShaderMaterial

var _items: Array[Array] = []          ## [Transform3D, Color(velocità, metri da terra), Color(tipo, seme, ritardo, durata)]
var _light := OmniLight3D.new()
var _bright := 0.0
var _age := 0.0


## `strong` = il colpo forte. `normal` = come pende la terra lì sotto.
static func spawn(parent: Node3D, at: Vector3, ground: float, strong := false, normal := Vector3.UP) -> FireBlast:
	var me := FireBlast.new()
	var big := BIG if strong else 1.0
	me._fill(maxf(at.y - ground, 0.0), big, WAVE_BIG if strong else WAVE, normal)
	me._bright = LIGHT
	me._light.omni_range = LIGHT_REACH * big
	me.position = parent.to_local(at)      # prima di add_child: il primo fotogramma è già al suo posto
	parent.add_child(me)
	return me


func _init() -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"blast_tex", BLAST)
		_material.set_shader_parameter(&"puff_tex", PUFFS)
		_material.render_priority = 1
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.light_color = Staff.WARM
	_light.shadow_enabled = false
	_light.position = Vector3.UP * 0.3
	add_child(_light)


func _ready() -> void:
	_show()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LASTS:
		queue_free()
		return
	_show()


func _show() -> void:
	set_instance_shader_parameter(&"age", _age)
	var left := 1.0 - _age / LIGHT_FADES
	_light.visible = left > 0.0
	_light.light_energy = _bright * maxf(left, 0.0) * (1.0 + 0.5 * maxf(1.0 - _age / FLASH, 0.0))


## In ordine: prima chi sta sotto. Il numero di scintille e braci cresce poco col colpo forte: a crescere è la misura.
func _fill(high: float, big: float, wave: float, normal: Vector3) -> void:
	var more := sqrt(big)
	if high < HIGH:
		var side := normal.cross(Vector3.BACK).normalized()
		_put(Kind.WAVE, Vector3(0.0, 0.05 - high, 0.0), Vector2.ONE * wave * 2.0, Vector3.ZERO, high, 0.0, 0.42, Basis(side, side.cross(normal), normal))
	for i in 3:
		_put(Kind.SMOKE, _around(0.22 * big), Vector2.ONE * randf_range(0.8, 1.1) * big, Vector3(randf_range(-0.25, 0.25), randf_range(0.5, 0.95), randf_range(-0.25, 0.25)) * big, high, 0.08 + 0.05 * i, randf_range(0.9, 1.1))
	var heart := Vector3.UP * maxf(0.4 * big - high, 0.0)              # preso a terra: la fiammata sta sopra
	_put(Kind.BACK, heart, Vector2.ONE * 2.3 * big, Vector3.ZERO, high + heart.y, 0.0, BURNS)
	_put(Kind.BALL, heart, Vector2.ONE * 1.3 * big, Vector3.ZERO, high + heart.y, 0.0, BURNS * 0.75)
	for i in roundi(16 * more):
		var way := Vector3.UP.rotated(Vector3.RIGHT, acos(randf_range(-0.25, 0.95))).rotated(Vector3.UP, randf() * TAU)
		_put(Kind.SPARK, way * 0.12 * big, Vector2.ONE * lerpf(0.024, 0.05, pow(randf(), 2.0)) * more, way * randf_range(3.5, 9.5) * more, high, 0.0, randf_range(0.35, 0.75))
	for i in roundi(10 * more):
		var out := _around(1.0)
		_put(Kind.EMBER, out * 0.35 * big, Vector2.ONE * randf_range(0.05, 0.09) * more, out * randf_range(1.0, 3.0) * big, high, randf_range(0.08, 0.2), randf_range(0.8, 1.05))
	_put(Kind.FLASH, Vector3.ZERO, Vector2.ONE * 2.1 * big, Vector3.ZERO, high, 0.0, FLASH)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	multimesh.instance_count = _items.size()
	for i in _items.size():
		multimesh.set_instance_transform(i, _items[i][0])
		multimesh.set_instance_color(i, _items[i][1])
		multimesh.set_instance_custom_data(i, _items[i][2])
	custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).grow(3.0 * big)     # lo shader sposta i piani: la scatola la diamo noi


func _put(kind: Kind, where: Vector3, size: Vector2, speed: Vector3, high: float, waits: float, lasts: float, turned := Basis.IDENTITY) -> void:
	_items.append([Transform3D(turned * Basis.from_scale(Vector3(size.x, size.y, 1.0)), where), Color(speed.x, speed.y, speed.z, high), Color(kind, randf(), waits, lasts)])


static func _around(radius: float) -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)) * radius
