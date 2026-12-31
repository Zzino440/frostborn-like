extends Control
## Fama sull'HUD (docs/progression.md → «Fama»): il livello in un anello accanto alla vita, che si chiude mentre la Fama cresce, e sopra
## la vita «+24» col perché quando ne arriva, sommato finché ne arriva altra. Salendo di livello l'anello si completa e riparte, e
## attorno al PG si accende la luce.

signal celebrated                      ## la luce del livello nuovo si accende adesso (il suono lo mette EventSounds)

const SUM_TIME := 1.6                  ## secondi in cui i punti che arrivano si sommano nello stesso «+N»
const FADE := 0.4
const LEVEL_UP: PackedScene = preload("res://game/systems/progress/level_up_fx.tscn")
const CENTER := Vector2(29.0, 29.0)
const RADIUS := 23.0
const WIDTH := 3.0
const BACK := Color(0.035, 0.055, 0.075, 0.62)
const FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")

var level := 1:                        ## quello scritto nell'anello
	set(value):
		level = value
		queue_redraw()
var share := 0.0:                      ## quanto anello è pieno, 0–1
	set(value):
		share = value
		queue_redraw()

var _player: Node3D
var _gain := 0
var _gain_tween: Tween
var _ring_tween: Tween
var _glow := 0.0:                      ## lampo del livello nuovo
	set(value):
		_glow = value
		queue_redraw()
var _filling := false                  ## livello nuovo: prima l'anello si completa, poi riparte
var _party := false                    ## luce del livello nuovo già in attesa o in corso
var _ink := Ink.new()


func _ready() -> void:
	%Row.modulate.a = 0.0


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
	Progress.fame_gained.connect(_on_fame)
	Progress.level_up.connect(func(_level: int) -> void:
		_filling = true
		_celebrate())
	Progress.changed.connect(_slide)
	level = Progress.level
	share = _share()


func _share() -> float:
	return clampf(float(Progress.fame) / Progress.cost(), 0.0, 1.0)


func _draw() -> void:
	_ink.arc(CENTER, RADIUS * 0.5, RADIUS, 0.0, 1.0, BACK)
	_ink.arc(CENTER, RADIUS, WIDTH, 0.0, 1.0, Color(1.0, 1.0, 1.0, 0.28))
	_ink.arc(CENTER, RADIUS, WIDTH, 0.0, share, Ink.ICE.lerp(Color.WHITE, _glow))
	if _glow > 0.0:
		_ink.arc(CENTER, RADIUS + 6.0 * (1.0 - _glow), WIDTH, 0.0, 1.0, Color(Ink.ICE, _glow * 0.8))
	_ink.draw(self)
	Ink.write(self, FONT, CENTER + Vector2(-RADIUS, 8.5), str(level), 24, Ink.TEXT, HORIZONTAL_ALIGNMENT_CENTER, RADIUS * 2.0)


func _on_fame(amount: int, reason: String) -> void:
	_gain += amount
	%Gain.text = "+%d" % _gain
	%Row.modulate.a = 1.0
	if reason != "":
		%Reason.text = reason
	if _gain_tween:
		_gain_tween.kill()
	_gain_tween = create_tween()
	_gain_tween.tween_interval(SUM_TIME)
	_gain_tween.tween_property(%Row, ^"modulate:a", 0.0, FADE)
	_gain_tween.tween_callback(func() -> void:
		_gain = 0
		%Reason.text = "")
	_slide()


func _slide() -> void:
	if _ring_tween:
		_ring_tween.kill()
	_ring_tween = create_tween()
	if _filling:
		_ring_tween.tween_property(self, ^"share", 1.0, 0.25)
		_ring_tween.tween_callback(_new_level)
	else:
		level = Progress.level
	_ring_tween.tween_property(self, ^"share", _share(), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _new_level() -> void:
	_filling = false
	share = 0.0
	level = Progress.level
	create_tween().tween_property(self, ^"_glow", 0.0, 1.0).from(1.0)


## La luce attorno al PG: una sola per più livelli insieme, quando il mondo si vede (non sotto un pannello o il caricamento).
func _celebrate() -> void:
	if _party:
		return
	_party = true
	var loading := get_tree().current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer
	while get_viewport().disable_3d or (loading and loading.visible) or not is_visible_in_tree():
		await get_tree().create_timer(0.2).timeout
	if _player.health.is_alive():
		_player.add_child(LEVEL_UP.instantiate())
		Haptics.buzz(40)
		celebrated.emit()
	_party = false
