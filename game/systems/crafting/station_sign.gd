extends Node3D
## Segno sopra una stazione della base: icona del prodotto e «×N», finché c'è qualcosa da ritirare. Lo aggiunge
## CraftingStation. Si aggiorna quando lei cambia, mai a ogni fotogramma. Le stazioni senza un fuoco loro (banco, conceria,
## telaio) hanno qui anche il suono di quando finiscono: fucina e paiolo tintinnano già (forge_fire.gd).

const ABOVE := 0.62                    ## sopra la cima della stazione (m)
const HOPS := 4

var _shown: ItemData
var _quantity := 0
var _height := 0.0
var _tween: Tween

@onready var _station: CraftingStation = get_parent()


func _ready() -> void:
	var top := 0.0
	for shape in _station.find_children("*", "CollisionShape3D", false):
		var box := (shape as CollisionShape3D).shape as BoxShape3D
		if box:
			top = maxf(top, shape.position.y + box.size.y * 0.5)
	_height = top + ABOVE
	position.y = _height
	hide()
	_station.changed.connect(_show)
	if not _station.has_node(^"Fire"):
		_station.finished.connect($Done.play)
	_show.call_deferred()


func _show() -> void:
	var slot := _station.ready_slot()
	var item := slot.item if slot else null
	var quantity := slot.quantity if slot else 0
	if item == _shown and quantity == _quantity:
		return
	var more := quantity > _quantity
	_shown = item
	_quantity = quantity
	visible = item != null
	if item:
		$Icon.texture = item.icon
		$Icon.pixel_size = 0.46 / item.icon.get_width() if item.icon else 0.002
		$Count.text = "×%d" % quantity
		if more:
			_pop()


func _pop() -> void:
	_restart()
	_tween.tween_property(self, ^"scale", Vector3.ONE, 0.35).from(Vector3.ONE * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## «È questa»: qualche salto, per chi l'ha toccata nella scheda del ritorno.
func hop() -> void:
	_restart()
	for i in HOPS:
		_tween.tween_property(self, ^"position:y", _height + 0.45, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, ^"position:y", _height, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _restart() -> void:
	if _tween:
		_tween.kill()
	position.y = _height                   # un salto lasciato a metà
	scale = Vector3.ONE
	_tween = create_tween()
