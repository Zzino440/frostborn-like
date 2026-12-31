class_name AttentionDot
extends Control
## Losanga ghiaccio col numero sull'angolo in alto a destra di un pulsante: c'è qualcosa da scegliere (rune da incidere, la
## forza di un re). Si aggiunge come figlio del pulsante; 0 = non si vede. Non prende tocchi.

const RADIUS := 14.0
const INK := Color("0b1820")
const FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const FONT_SIZE := 18

var count := 0:
	set(value):
		if value == count:
			return
		var grown := value > count
		count = value
		visible = count > 0
		queue_redraw()
		if grown and is_inside_tree():
			create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.4).from(Vector2.ONE * 1.7) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

var _ink := Ink.new()


## `inset` = quanto rientra dall'angolo del pulsante (le icone dell'HUD hanno un margine attorno).
func _init(inset := 0.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -RADIUS * 2.0 - inset
	offset_right = -inset
	offset_top = inset
	offset_bottom = RADIUS * 2.0 + inset
	pivot_offset = Vector2.ONE * RADIUS


func _draw() -> void:
	_ink.gem(Vector2.ONE * RADIUS, RADIUS + 2.0, Color(Ink.NIGHT, 0.7))
	_ink.gem(Vector2.ONE * RADIUS, RADIUS, Ink.ICE)
	_ink.draw(self)
	draw_string(FONT, Vector2(0.0, RADIUS + 6.2), str(count), HORIZONTAL_ALIGNMENT_CENTER, RADIUS * 2.0, FONT_SIZE, INK)
