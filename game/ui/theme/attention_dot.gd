class_name AttentionDot
extends Control
## Pallino ghiaccio col numero sull'angolo in alto a destra di un pulsante: c'è qualcosa da scegliere (rune da incidere, la
## forza di un re). Si aggiunge come figlio del pulsante; 0 = non si vede. Non prende tocchi.

const RADIUS := 12.0
const ICE := Color(0.561, 0.839, 0.949)
const INK := Color(0.043, 0.094, 0.125)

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
	var font := get_theme_font(&"font", &"NameLabel")
	draw_circle(Vector2.ONE * RADIUS, RADIUS + 1.5, Color(INK, 0.55), true, -1.0, true)
	draw_circle(Vector2.ONE * RADIUS, RADIUS, ICE, true, -1.0, true)
	var text := str(count)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(RADIUS - width * 0.5, RADIUS + 6.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
