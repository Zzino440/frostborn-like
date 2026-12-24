class_name StorySign
extends TextureRect
## Il segno inciso sopra un cartello della storia: `burn_in` lo fa bruciare al suo posto, poi si raffredda.

const BURN := 1.1                      ## secondi per vederlo intero
const COOL := 1.6

var _tween: Tween


func burn_in(mark: Texture2D, hot := Color("ffa24a")) -> void:
	visible = mark != null
	if not mark:
		return
	texture = mark
	var look := material as ShaderMaterial
	look.set_shader_parameter(&"hot", hot)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(at: float) -> void: look.set_shader_parameter(&"burn", at), 0.0, 1.0, BURN).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_method(func(at: float) -> void: look.set_shader_parameter(&"heat", at), 1.0, 0.0, BURN + COOL).set_ease(Tween.EASE_OUT)
