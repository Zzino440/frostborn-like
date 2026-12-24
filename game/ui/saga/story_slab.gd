class_name StorySlab
extends Control
## Una pietra di Ásta a tutto schermo: la lastra scolpita col fregio, il titolo, le righe che si scavano una lettera alla volta e
## in fondo la mano di chi scrive. Le parole vivono in un riquadro a parte (`%Carving`) che fa da maschera: lo shader ne ricava il
## solco, la tinta e la brace delle lettere fresche. Una torcia segue lo scalpello e poi torna in alto; dalle parole cade polvere.

signal word_lit
signal signed                          ## la mano in fondo si accende: la pietra è finita

const TORCH_REST := Vector2(0.17, 0.02)      ## parte della lastra
const TORCH_SPEED := 4.0
const FLICKER := 0.07
const WRITING := 3.0                   ## secondi al massimo per scolpire tutto

var _torch := Vector2.ZERO
var _aim := Vector2.ZERO
var _clock := 0.0
var _unsigned := false                 ## la mano manca ancora

@onready var words: StoryWords = %Words
@onready var _look := (%Stone as TextureRect).material as ShaderMaterial


func _ready() -> void:
	words.letters.carving = true
	words.word_lit.connect(_on_word)
	_look.set_shader_parameter(&"carving", %Carving.get_texture())
	resized.connect(_fit)
	get_tree().root.size_changed.connect(_fit)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


## `caption` sopra, `text` sotto; `letters` = quanto sono grandi, `by_blows` = una lettera per colpo.
func carve(caption: String, text: String, letters: int, by_blows := false) -> void:
	%Title.text = caption
	words.add_theme_font_size_override(&"normal_font_size", letters)
	words.write(text, WRITING, by_blows)
	_aim = size * TORCH_REST
	_torch = _aim
	_unsigned = true
	%Hand.modulate = Color(0.8, 0.0, 0.0, 0.0)


func _process(delta: float) -> void:
	_clock += delta
	if not words.is_writing():
		_aim = size * TORCH_REST
		%Dust.emitting = false
		if _unsigned:
			_sign()
	_torch = _torch.lerp(_aim, 1.0 - exp(-TORCH_SPEED * delta))
	_look.set_shader_parameter(&"torch", _torch)
	_look.set_shader_parameter(&"flame", 1.0 + FLICKER * (sin(_clock * 9.1) * sin(_clock * 5.3) + 0.6 * sin(_clock * 17.0)))


func _sign() -> void:
	_unsigned = false
	var tween := create_tween()
	tween.tween_property(%Hand, ^"modulate", Color(0.8, 1.0, 0.0, 1.0), 0.25)
	tween.tween_property(%Hand, ^"modulate", Color(0.8, 0.0, 0.0, 1.0), 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	signed.emit()


func _on_word(at: Vector2) -> void:
	var here := words.get_global_transform() * at    # nel riquadro della maschera, grande come la lastra
	_aim = here + Vector2(-40.0, -90.0)
	%Dust.position = here
	%Dust.emitting = true
	word_lit.emit()


## La maschera ai pixel veri dello schermo, con le misure della UI.
func _fit() -> void:
	if not is_inside_tree() or size.x < 1.0:
		return
	var px: Vector2 = size * get_viewport().get_final_transform().get_scale()
	%Carving.size = Vector2i(px.round())
	%Carving.size_2d_override = Vector2i(size.round())
	_look.set_shader_parameter(&"size", size)


func _on_visibility_changed() -> void:
	var seen := is_visible_in_tree()
	set_process(seen)
	%Carving.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
	if seen:
		_fit.call_deferred()
