class_name Fire
extends BarrowAir
## Un fuoco fuori dai tumuli (docs/world.md → «Il fuoco»): focolare, fucina, paiolo, bivacchi, fiaccole. È lo stesso dei tumuli
## (barrow_air.gdshader): fiamma simulata, scintille e fumo a sbuffi in una draw call, mossi dallo shader. Chi lo usa ne cambia solo la
## forza con `burn`; la luce è sua.

const SPARK := 1.6

@export var wide := true                       ## lingue larghe da falò, o la fiamma stretta di una torcia
@export var size := Vector2(1.0, 1.1)          ## metri, a forza 1
@export var color := Color(1.0, 0.57, 0.16)
@export var halo := 0.35                       ## alone attorno alla fiamma
@export var sparks := 5
@export var smoke := 0                         ## sbuffi in aria insieme
@export var smoke_height := 2.6                ## metri
@export var smoke_size := 0.7                  ## metri
@export var smoke_at := Vector3(0.0, 0.5, 0.0)                 ## da dove parte
@export var smoke_color := Color(0.27, 0.255, 0.25, 0.5)       ## alfa = quanto copre

static var _open_air: ShaderMaterial

var _flame := -1
var _drift := 0.0                              ## secondi della fiamma in più o in meno del tempo vero (`keep_time`)
var _own_time := false
var _sparks: Array[int] = []
var _puffs: Array[int] = []


static func open_air() -> ShaderMaterial:
	if _open_air == null:
		_open_air = _made()
		_open_air.set_shader_parameter(&"open_air", true)
	return _open_air


func _init() -> void:
	super()
	material_override = open_air()


func _ready() -> void:
	margin = maxf(margin, smoke_height + smoke_size * 2.0)
	for i in smoke:                            # prima il fumo: la fiamma gli sta davanti
		_puffs.append(put(Kind.PUFF, smoke_at, Vector2.ONE * smoke_size, smoke_color, smoke_color.a, smoke_height, (i + randf() * 0.4) / smoke))
	_flame = put(Kind.PYRE if wide else Kind.FLAME, Vector3.ZERO, size, color, 1.0, halo)
	for i in sparks:
		_sparks.append(put(Kind.EMBER, Vector3.UP * size.y * 0.25, Vector2.ONE * randf_range(0.04, 0.075), color, SPARK, size.x * 0.4))


## Per chi cambia la scala del fuoco mentre arde: da chiamare a ogni fotogramma, dopo averla cambiata. La velocità della fiamma segue la
## grandezza, e contata qui un poco alla volta non salta; contata dallo shader da TIME, i fotogrammi correrebbero finché la scala cambia.
## Si conta solo lo scarto da TIME: col gioco in pausa (le scene della storia) la fiamma continua a muoversi.
func keep_time(delta: float) -> void:
	if not _own_time:
		_own_time = true
		material_override = material_override.duplicate()          # il suo tempo è solo suo
		material_override.set_shader_parameter(&"resized", true)
	_drift += delta * (clampf(sqrt(1.2 / maxf(size.y * global_basis.y.length(), 0.01)), 0.8, 1.6) - 1.0)
	material_override.set_shader_parameter(&"drift", _drift)


## Quanto arde: 0 spento, 1 acceso, di più quando divampa. `sparking` e `smoking` sono quanta parte di scintille e di fumo c'è.
func burn(level: float, sparking := 1.0, smoking := 1.0) -> void:
	visible = level > 0.01
	set_level(_flame, level)
	for i in _sparks:
		set_level(i, SPARK * level * sparking)
	for i in _puffs:
		set_level(i, smoke_color.a * minf(level, 1.0) * smoking)
