class_name BuffChip
extends Control
## Un effetto a tempo nella BuffStrip: icona nel tondo scuro, anello che si consuma, secondi (minuti sopra il minuto e mezzo).
## Se cresce (Furia, Isa) porta sopra quanto dà adesso («+12%»), e a ogni aumento sobbalza.

const SIDE := 42.0
const BACK := Color(0.11, 0.141, 0.169, 0.82)
const LAST := 5.0                      ## negli ultimi secondi l'anello diventa ambra
const AMBER := Color(0.93, 0.7, 0.35)
const GOLD := Color(1.0, 0.8, 0.45)

var _buff: PlayerStats.Buff
var _icon := TextureRect.new()
var _time := Label.new()
var _badge := Label.new()


func _init() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE + 14.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_icon.position = Vector2.ONE * 9.0
	_icon.size = Vector2.ONE * (SIDE - 18.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_write(_time, SIDE - 7.0)
	_write(_badge, -13.0)
	_badge.add_theme_color_override(&"font_color", GOLD)
	pivot_offset = Vector2.ONE * SIDE * 0.5


func _write(label: Label, top: float) -> void:
	label.position = Vector2(-8.0, top)
	label.size = Vector2(SIDE + 16.0, 20.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", preload("res://assets/fonts/barlow/Barlow-SemiBold.ttf"))
	label.add_theme_font_size_override(&"font_size", 19)
	label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.07, 0.9))
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)


func put(buff: PlayerStats.Buff) -> void:
	_buff = buff
	visible = buff != null
	if not buff:
		_badge.text = ""
		return
	_icon.texture = buff.icon
	if buff.badge != _badge.text:
		_badge.text = buff.badge
		if buff.badge != "":
			create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tick()


func tick() -> void:
	if not visible or not _buff:
		return
	_time.text = "%d m" % ceili(_buff.time_left / 60.0) if _buff.time_left > 90.0 else str(ceili(_buff.time_left))
	queue_redraw()


func _draw() -> void:
	var center := Vector2.ONE * SIDE * 0.5
	draw_circle(center, SIDE * 0.5, BACK, true, -1.0, true)
	if not _buff:
		return
	var left := clampf(_buff.time_left / maxf(_buff.duration, 0.01), 0.0, 1.0)
	draw_arc(center, SIDE * 0.5 - 1.5, 0.0, TAU, 32, SkillButton.TRACK, 3.0, true)
	draw_arc(center, SIDE * 0.5 - 1.5, -PI * 0.5, -PI * 0.5 + TAU * left, 32, AMBER if _buff.time_left <= LAST else SkillButton.ICE, 3.0, true)
