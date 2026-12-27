class_name FogVeil
extends CanvasLayer
## Il banco di nebbia che si attraversa uscendo da una mappa (MapEdge; da un tumulo, la luce di fuori: Barrow): si chiude sullo schermo dal lato verso cui si va, copre
## il cambio di scena e poi passa oltre, scoprendo la mappa del mondo; tornando si ritira da dov'era venuto.

const COVER := 0.25          ## s per coprire tutto da sé (tornando dalla mappa del mondo)
const CLEAR := 0.9           ## s per scoprire quello che c'è sotto

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
var _tween: Tween


func _init(color: Color, noise: Texture2D) -> void:
	layer = 88                             # sopra HUD e mappa del mondo, sotto la schermata di caricamento
	process_mode = PROCESS_MODE_ALWAYS     # sulla mappa del mondo la mappa lasciata è ferma
	_mat.shader = preload("res://game/world/map_edge/fog_veil.gdshader")
	_mat.set_shader_parameter(&"fog_color", Vector3(color.r, color.g, color.b))
	_mat.set_shader_parameter(&"noise", noise)
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	hide()


## La nebbia che arriva dal lato `from` dello schermo, da 0 (niente) a 1 (copre tutto).
func close(amount: float, from: Vector2) -> void:
	_mat.set_shader_parameter(&"from", from)
	_set_passage(amount)


## Copre tutto da sola, dal lato dell'ultima volta.
func cover(seconds := COVER) -> void:
	await _slide(0.0, 1.0, seconds)


## È passata oltre: scopre dal lato da cui era venuta.
func pass_over() -> void:
	if visible:
		_reveal(2.0)


## Si ritira da dov'era venuta.
func draw_back() -> void:
	_reveal(0.0)


## Prima si aspetta che la scena nuova si disegni: il suo primo fotogramma è lungo, e si mangerebbe la dissolvenza.
func _reveal(to: float) -> void:
	_set_passage(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _slide(1.0, to, CLEAR)
	hide()


func _slide(from: float, to: float, seconds: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_passage, from, to, seconds).set_trans(Tween.TRANS_SINE)
	await _tween.finished


func _set_passage(value: float) -> void:
	_mat.set_shader_parameter(&"passage", value)
	visible = value > 0.0
