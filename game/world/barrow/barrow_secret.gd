class_name BarrowSecret
extends StaticBody3D
## Muro crepato (docs/dungeon.md → «Stanza nascosta»): un tocco e il PG lo sfonda in tre colpi. Dietro, al buio, un braciere che si
## accende da solo e un baule che nessuno ha toccato.

signal found

const HITS := 3
const ICON := preload("res://assets/items/tools/pickaxe/tool_pickaxe_base_icon_v01.png")

var pin := 0.0                         ## il perno dei muri accanto (BarrowRoom.ASIDE), da dire prima di metterlo nella scena

var _wall: MeshInstance3D
var _use := Interactable.new()
var _broken := false


func _ready() -> void:
	set_meta(&"surface", &"stone")
	_wall = BarrowKit.piece("wall_cracked")
	_wall.mesh = BarrowRoom.pinned(_wall.mesh, Vector2(0.001, pin))       # davanti al PG sparisce tutto insieme, come i muri accanto
	_wall.layers = 2
	add_child(_wall)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 3.0, 0.5)
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, -0.25)
	add_child(shape)
	_use.icon = ICON
	_use.on_map = false                    # da trovare guardando il muro
	add_child(_use)
	_use.used.connect(func(_player: Node3D) -> void: smash())


func smash() -> void:
	if _broken:
		return
	_broken = true
	_use.active = false
	var out := global_basis.z
	for i in HITS:
		BarrowKit.sound(self, BarrowKit.STONE_HIT, global_position + Vector3.UP, -2.0 + 2.0 * i, 1.0 - 0.1 * i)
		BarrowKit.dust(global_position + out * 0.2 + Vector3.UP * 1.0, Vector3(0.6, 0.6, 0.1), 10)
		var shake := create_tween()
		shake.tween_property(_wall, ^"position", Vector3(randf_range(-0.05, 0.05), 0.0, -0.08 * (i + 1)), 0.07)
		await get_tree().create_timer(0.42, false).timeout
	BarrowKit.sound(self, BarrowKit.SLAB, global_position, 0.0, 1.15)
	BarrowKit.dust(global_position + Vector3.UP * 0.3, Vector3(0.9, 0.3, 0.5), 26)
	var fall := create_tween()
	fall.tween_property(_wall, ^"position:y", -2.4, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(_wall, ^"rotation:x", 0.22, 0.55)
	fall.tween_callback(_wall.queue_free)
	collision_layer = 0
	found.emit()
