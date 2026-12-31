class_name Draugr
extends Enemy
## Un draugr con quello che si è portato nella tomba: il lenzuolo, l'elmo e mezzo scudo, le radici che l'hanno preso. Fanno le mesh
## tools/sculpt/draugr_kin.py e tools/godot/bake_guises.gd, cucite sul suo stesso scheletro: si muovono, lampeggiano e si disfano con lui.

static var _turn := 0                  ## a chi tocca: a giro, così due vicini non sono mai uguali

@export var guises: Array[Mesh] = []   ## i corredi fra cui si gira; un posto vuoto = niente addosso


func _ready() -> void:
	if not guises.is_empty():
		_turn += 1
		_put_on(guises[_turn % guises.size()])
	super()                            # dopo: chi conta le mesh del modello trova anche questa


func _put_on(guise: Mesh) -> void:
	if guise == null:
		return
	var body: MeshInstance3D = $Model/Armature/GeneralSkeleton.find_children("*", "MeshInstance3D", false, false)[0]
	var worn := MeshInstance3D.new()
	worn.name = &"Guise"
	worn.mesh = guise
	worn.skin = body.skin
	worn.layers = body.layers
	worn.cast_shadow = body.cast_shadow
	body.add_sibling(worn)
	worn.skeleton = worn.get_path_to(body.get_parent())
