class_name StoryWords
extends RichTextLabel
## Righe della storia che si scrivono da sole, una lettera alla volta, col respiro della punteggiatura (EmberLetters). RichTextLabel
## e non Label: solo lì un effetto tocca le lettere una per una.
## `write` comincia, `finish` le accende tutte; `word_lit` a ogni parola, per il suono, la polvere e la luce che la seguono.

signal word_lit(at: Vector2)           ## comincia una parola: dove sta (in questo nodo)

const LETTER := 0.021                  ## secondi fra una lettera e la dopo
const PAUSES := {".": 0.3, "?": 0.3, "!": 0.3, ":": 0.18, ";": 0.18, ",": 0.12}
const LINE := 0.1                      ## fra una riga e la dopo
const BLOW := 0.17                     ## a colpi di scalpello, una lettera ogni tanto
const COLD := 3.0                      ## secondi dopo l'ultima lettera: niente più effetto, il testo torna fermo e non costa nulla

var letters := EmberLetters.new()
var centered := true
var _ends := 0.0                       ## quando si accende l'ultima lettera
var _marks := PackedFloat32Array()     ## quando comincia ogni parola
var _next := 0
var _plain := ""


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_effects = [letters]
	set_process(false)


## Scrive `words` in non più di `most` secondi. `by_blows` = lenta, un colpo (e un `word_lit`) per lettera: il nome scelto.
func write(words: String, most := 2.6, by_blows := false) -> void:
	var starts := PackedFloat32Array()
	var marks := PackedFloat32Array()
	var at := 0.0
	var fresh := true
	for i in words.length():
		var letter := words[i]
		starts.append(at)
		if letter in [" ", "\n"]:
			fresh = true
		elif fresh or by_blows:
			marks.append(at)
			fresh = false
		at += (BLOW if by_blows else LETTER) + (LINE if letter == "\n" else PAUSES.get(letter, 0.0) if i < words.length() - 1 else 0.0)
	var pace := minf(most / maxf(at, 0.01), 1.0)
	for i in starts.size():
		starts[i] *= pace
	for i in marks.size():
		marks[i] *= pace
	_ends = at * pace
	_marks = marks
	_next = 0
	letters.starts = starts
	letters.now = 0.0
	_plain = words.replace("[", "[lb]")
	text = _placed("[ember]%s[/ember]" % _plain)
	set_process(true)


func is_writing() -> bool:
	return letters.now < _ends


## Quanti secondi ci mette a scriversi.
func lasts() -> float:
	return _ends


## Tutto acceso subito, già freddo.
func finish() -> void:
	letters.now = _ends + 10.0
	_next = _marks.size()


func _process(delta: float) -> void:
	letters.now += delta
	while _next < _marks.size() and letters.now >= _marks[_next]:
		_next += 1
		word_lit.emit(letters.pen)
	if letters.now > _ends + COLD:
		text = _placed(_plain)
		set_process(false)


## Una riga più larga di `most` si spezza a metà, sullo spazio più vicino: mai una parola sola a capo.
func balanced(words: String, letters_px: int, most: float) -> String:
	var font := get_theme_font(&"normal_font")
	var out := PackedStringArray()
	for line in words.split("\n"):
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, letters_px).x > most:
			var middle := line.length() / 2
			var before := line.rfind(" ", middle)
			var after := line.find(" ", middle)
			var cut := after if before < 0 or (after >= 0 and after - middle < middle - before) else before
			if cut > 0:
				line = line.left(cut) + "\n" + line.substr(cut + 1)
		out.append(line)
	return "\n".join(out)


func _placed(words: String) -> String:
	return "[center]%s[/center]" % words if centered else words
