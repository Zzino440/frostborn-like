class_name CryptFigure
extends Enemy
## Un morto delle cripte col corpo tutto suo (docs/dungeon.md → «Le figure delle cripte»; modello e clip da script, tools/sculpt).
## Qui quello che hanno in comune: i segni della terra in cui è sepolto, la luce che li tiene in piedi, polvere e faville dei gesti.

enum Look { MOSS, ASH, FROST }         ## la terra in cui è sepolto: radici e muschio, cenere e braci, ghiaccio

const GLOW := {Look.MOSS: Color(0.42, 1.0, 0.38), Look.ASH: Color(1.0, 0.42, 0.1), Look.FROST: Color(0.3, 0.68, 1.0)}
const TINT := {Look.MOSS: Color(1.42, 1.55, 1.28), Look.ASH: Color(1.95, 1.66, 1.5), Look.FROST: Color(1.35, 1.52, 1.75)}     ## sopra 1: laggiù c'è poca luce, come per i guardiani
const GROWS := {"Roots": Look.MOSS, "Ice": Look.FROST}      ## parti del modello che si vedono solo in una terra
const EYES := 2.6                      ## quanto sono accesi gli occhi

@export var look := Look.MOSS
@export var size := 1.0                ## quanto è più grosso degli altri morti col nome (`CryptDead.SIZE`)
@export var pale := Vector3.ONE        ## quanta di quella luce prende la sua pelle, terra per terra (`Look`): una pelle chiara vicino ai fuochi si brucia

var _lit: Dictionary[StringName, StandardMaterial3D] = {}   ## quello che si accende: atlante del modello (`body`) → materiale, una copia solo sua
var _laid: Array[MeshInstance3D] = []  ## le sue cose posate accanto alla bara, finché non le prende


func _ready() -> void:
	super()
	_wear_land()
	spark = Color(light(), 0.5)


## Quello che cambia da un morto all'altro: lo chiama CryptDead prima di metterlo nella scena. `i` = quale dei due, se sono gemelli.
func dress(_who: CryptDeadData, _i := 0) -> void:
	pass


## Ognuna ha la sua clip per frenare (`end_dash`).
func _brake() -> void:
	pass


## Il colore degli occhi e di tutto quello che in lui si accende.
func light() -> Color:
	return GLOW[look]


## Ha ripreso vita da una ferita del PG, che sta in `from` (CryptDeadData.Attitude.DRINKS).
func drank(_from: Vector3) -> void:
	pass


## I colori della terra in cui è sepolto, su copie dei materiali del modello, e quello che gli è cresciuto addosso.
func _wear_land() -> void:
	var made := {}
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for kind: String in GROWS:
			if mesh.name.begins_with(kind):
				mesh.visible = GROWS[kind] == look
		for i in mesh.mesh.get_surface_count():
			var was := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not made.has(was):
				var now := was.duplicate() as StandardMaterial3D
				var atlas := StringName(was.resource_name.get_slice("_", 1))
				if atlas != &"growth":
					now.albedo_color = Color(TINT[look] * pale[look], 1.0)
				if now.emission_enabled:
					now.emission = light()
					now.emission_energy_multiplier = EYES
					_lit[atlas] = now
				made[was] = now
			mesh.set_surface_override_material(i, made[was])


## Dove sta davvero una mesh che segue un osso solo.
func _where(mesh: MeshInstance3D, bone: StringName) -> Transform3D:
	var skeleton := _bones()
	var skin := mesh.skin
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone:
			return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * skin.get_bind_pose(i)
	push_error("%s non segue l'osso %s" % [mesh.name, bone])
	return mesh.global_transform


## Dorme senza le sue cose (mesh → osso che la porta): stanno dove `clip` va a prenderle al secondo `at`.
func _lay_down(things: Dictionary[MeshInstance3D, StringName], clip: StringName, at: float) -> void:
	_anim.play(clip, 0.0)
	_anim.seek(at, true)
	for mesh in things:
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.layers = mesh.layers
		for i in mesh.mesh.get_surface_count():
			copy.set_surface_override_material(i, mesh.get_active_material(i))
		get_parent().add_child(copy)
		copy.add_to_group(&"unlit")          # BarrowRoom: compare quando la sala si accende
		copy.global_transform = _where(mesh, things[mesh])
		_laid.append(copy)
		mesh.hide()
	_anim.play(clip_idle, 0.0)
	_anim.seek(0.0, true)


func _clear_laid() -> void:
	for thing in _laid:
		thing.queue_free()
	_laid.clear()


## Una clip per intero, fermo e scoperto finché dura.
func _play_through(clip: StringName) -> void:
	hold(_anim.get_animation(clip).length - 0.05)
	_anim.speed_scale = 1.0
	_anim.play(clip, 0.1)
	_anim.queue(clip_idle)


func _ahead() -> Vector3:
	return _flat(global_basis.z).normalized()


func _dust_at(at: Vector3, many: int, push: Vector3) -> void:
	Flurry.puff(at + Vector3.UP * 0.08, many, {color = BarrowKit.DUST, ahead = push, speed = 1.5, lift = 0.45, size = 0.42, life = 1.0, fall = 1.2, spread = Vector3(0.35, 0.05, 0.35), bits = 0.35})


func _motes(many: int, speed: float, off := Vector3.ZERO) -> void:
	Burst.spawn(get_parent(), global_position + off + Vector3.UP * (0.3 if off else 1.4), {count = many, color = Color(light(), 0.9), size = 0.06, speed = speed, seconds = 1.3, fall = 0.4, radius = 0.5, lift = 0.8, drag = 0.8, glow = true})


## Quello che si accende (`atlas`) avvampa a `peak` e torna a `rest` in `seconds`.
func _flare(atlas: StringName, peak: float, rest: float, seconds: float) -> void:
	_lit[atlas].emission_energy_multiplier = peak
	create_tween().tween_property(_lit[atlas], ^"emission_energy_multiplier", rest, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
