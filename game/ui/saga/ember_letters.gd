class_name EmberLetters
extends RichTextEffect
## Le lettere della storia si accendono una dopo l'altra, salgono al loro posto e si raffreddano nel colore del testo.
## Lo usa StoryWords, che dice a che punto si è (`now`) e quando tocca a ogni lettera (`starts`).
## In `carving` disegna la maschera di StorySlab invece di una scritta: rosso = quanto è scavata, verde = quanto brucia ancora.

const APPEAR := 0.14                   ## secondi perché una lettera si veda tutta
const COOL := 0.5                      ## secondi perché il calore scenda a un terzo
const RISE := 6.0

var bbcode := "ember"
var now := 0.0
var starts := PackedFloat32Array()
var hot := Color("ffb25e")
var halo := true                       ## il contorno è la brace attorno alla lettera (falso = è il bordo scuro che la fa leggere)
var carving := false
var pen := Vector2.ZERO                ## dove sta l'ultima lettera accesa


func _process_custom_fx(letter: CharFXTransform) -> bool:
	var index := letter.relative_index
	var age := now - (starts[index] if index < starts.size() else 0.0)
	if age <= 0.0:
		letter.visible = false
		return true
	var shown := minf(age / APPEAR, 1.0)
	var heat := exp(-age / COOL)
	if carving:
		letter.color = Color(1.0, heat, 0.0, shown)
	elif not letter.outline:
		letter.color = Color(letter.color.lerp(hot, heat), letter.color.a * shown)
		letter.offset.y += RISE * (1.0 - shown) * (1.0 - shown)
	elif halo:
		letter.color = Color(hot, 0.42 * heat * shown)
	else:
		letter.color.a *= shown
	if age < APPEAR:
		pen = letter.transform.origin
	return true
