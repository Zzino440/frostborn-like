class_name BarrowStele
extends StaticBody3D
## Lastra con uno dei tre segni della porta ad anelli: il segno al centro, e sotto tre cerchi col suo anello acceso.
## Letta una volta, il segno resta annotato davanti alla porta.

signal read(ring: int)

const READ_ICON := preload("res://assets/third_party/game_icons/rune_stone.svg")
const NAMES: Array[String] = ["lupo", "corvo", "serpente"]
const RINGS: Array[String] = ["di fuori", "di mezzo", "di dentro"]

var ring := 0                          ## 0 = anello di fuori
var shown := 0                         ## segno, indice in BarrowKit.SIGNS

var _use := Interactable.new()
var _sign: MeshInstance3D


func _ready() -> void:
	set_meta(&"surface", &"stone")
	var model := BarrowKit.piece("stele")
	model.layers = 2
	add_child(model)
	_sign = BarrowKit.carving(BarrowKit.SIGNS[shown], Vector2(0.66, 0.66))
	_sign.position = Vector3(0.0, 1.22, 0.165)
	_sign.set_instance_shader_parameter(&"light", 0.9)
	_sign.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.25))
	_sign.set_instance_shader_parameter(&"stays", 1.0)
	add_child(_sign)
	for i in 3:                        # tre tacche: quella accesa dice l'anello
		var notch := BarrowKit.carving(BarrowKit.CIRCLE, Vector2(0.2, 0.2))
		notch.position = Vector3(-0.24 + 0.24 * i, 0.66, 0.165)
		notch.set_instance_shader_parameter(&"light", 0.9)
		notch.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 1.2 if i == ring else 0.0))
		notch.set_instance_shader_parameter(&"stays", 1.0)
		add_child(notch)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.8, 0.5)
	shape.shape = box
	shape.position.y = 0.9
	add_child(shape)
	_use.icon = READ_ICON
	add_child(_use)
	_use.used.connect(_on_used)


func _on_used(_player: Node3D) -> void:
	_use.active = false
	BarrowKit.glow(_sign, 1.5, 0.6)
	read.emit(ring)
	GameEvents.notice.emit(BarrowKit.SIGNS[shown], "Una lastra della porta", "Anello %s: il %s." % [RINGS[ring], NAMES[shown]])
