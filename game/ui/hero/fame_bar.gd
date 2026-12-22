extends Control
## Fama sull'HUD (docs/progression.md → «Fama»): in basso al centro il livello, un filo che si riempie e «+24» quando ne
## arriva, sommato finché ne arriva altra. Salendo di livello il filo si completa e riparte, e attorno al PG si accende la luce.

signal celebrated                      ## la luce del livello nuovo si accende adesso (il suono lo mette EventSounds)

const SUM_TIME := 1.6                  ## secondi in cui i punti che arrivano si sommano nello stesso «+N»
const FADE := 0.4
const LEVEL_UP: PackedScene = preload("res://game/systems/progress/level_up_fx.tscn")

var _player: Node3D
var _gain := 0
var _gain_tween: Tween
var _bar_tween: Tween
var _filling := false                  ## livello nuovo: prima il filo si completa, poi riparte
var _party := false                    ## luce del livello nuovo già in attesa o in corso


func _ready() -> void:
	%Gain.modulate.a = 0.0
	%Reason.modulate.a = 0.0


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
	Progress.fame_gained.connect(_on_fame)
	Progress.level_up.connect(func(_level: int) -> void:
		_filling = true
		_celebrate())
	Progress.changed.connect(_slide)
	%Level.text = "Liv. %d" % Progress.level
	%Bar.value = _share()


func _share() -> float:
	return clampf(float(Progress.fame) / Progress.cost(), 0.0, 1.0)


func _on_fame(amount: int, reason: String) -> void:
	_gain += amount
	%Gain.text = "+%d" % _gain
	%Gain.modulate.a = 1.0
	if reason != "":
		%Reason.text = reason
		%Reason.modulate.a = 1.0
	if _gain_tween:
		_gain_tween.kill()
	_gain_tween = create_tween()
	_gain_tween.tween_interval(SUM_TIME)
	_gain_tween.tween_property(%Gain, ^"modulate:a", 0.0, FADE)
	_gain_tween.parallel().tween_property(%Reason, ^"modulate:a", 0.0, FADE)
	_gain_tween.tween_callback(func() -> void: _gain = 0)
	_slide()


func _slide() -> void:
	if _bar_tween:
		_bar_tween.kill()
	_bar_tween = create_tween()
	if _filling:
		_bar_tween.tween_property(%Bar, ^"value", 1.0, 0.25)
		_bar_tween.tween_callback(_new_level)
	else:
		%Level.text = "Liv. %d" % Progress.level
	_bar_tween.tween_property(%Bar, ^"value", _share(), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _new_level() -> void:
	_filling = false
	%Bar.value = 0.0
	%Level.text = "Liv. %d" % Progress.level
	for part: Control in [%Level, %Bar]:
		create_tween().tween_property(part, ^"modulate", Color.WHITE, 1.0).from(Color(2.2, 2.0, 1.6))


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
