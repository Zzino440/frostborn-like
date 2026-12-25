class_name TargetBar
extends VBoxContainer
## Barra della vita del bersaglio agganciato, sopra la sua testa: nome a sinistra, «vita / massimo» a destra,
## sotto la barra rossa del PG (variante `HealthBar`), più piccola. Una sola per tutto il gioco: segue
## il bersaglio del Player (`enemy_target_changed`) e si aggiorna con `Health.health_changed`.

const FONT_SIZE := 19
const WIDTH := 150.0                   ## al minimo: con un nome lungo («Guardiano caduto») la barra si allarga
const NAMED := Color("8fd6f2")         ## un draugr che si ricorda come si chiama (Fifty): il colore di Ásta
const TWEEN_TIME := 0.25               ## la barra scende e si riempie (manichino che si rialza) senza scatti

var _target: Health
var _name := Label.new()
var _value := Label.new()
var _bar := ProgressBar.new()
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 3)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label in [_name, _value]:
		label.theme_type_variation = &"NameLabel"
		label.add_theme_font_size_override(&"font_size", FONT_SIZE)
		label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
		row.add_child(label)
	row.add_theme_constant_override(&"separation", 10)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.theme_type_variation = &"HealthBar"
	_bar.custom_minimum_size = Vector2(WIDTH, 9)
	_bar.show_percentage = false
	_bar.step = 0.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	add_child(_bar)
	hide()


func show_target(health: Health) -> void:
	if is_instance_valid(_target):
		_target.health_changed.disconnect(_on_health_changed)
	_target = health
	if not health:
		hide()
		return
	health.health_changed.connect(_on_health_changed)
	_name.text = health.display_name
	_name.self_modulate = NAMED if Saga.fifty.has_name(health.get_parent()) else Color.WHITE
	_name.custom_minimum_size.x = _name.get_theme_font(&"font").get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x   # un nome lungo allarga la barra, non si taglia
	if _tween:
		_tween.kill()
	_bar.max_value = health.max_health
	_bar.value = health.health
	_show_value(health.health, health.max_health)
	_process(0.0)


func _on_health_changed(health: float, max_health: float) -> void:
	_bar.max_value = max_health
	_show_value(health, max_health)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_bar, "value", health, TWEEN_TIME)


func _show_value(health: float, max_health: float) -> void:
	_value.text = "%d / %d" % [ceili(health), ceili(max_health)]


## Segue la testa del bersaglio sullo schermo; sparisce se è dietro la camera.
func _process(_delta: float) -> void:
	if not is_instance_valid(_target):
		if visible:
			show_target(null)
		return
	var camera := get_viewport().get_camera_3d()
	var head := (_target.get_parent() as Node3D).global_position + Vector3.UP * _target.bar_height
	visible = camera != null and not camera.is_position_behind(head) and not _target.has_meta(&"boss_bar")   # un re ha la sua barra in alto
	if visible:
		size = get_combined_minimum_size()
		position = (camera.unproject_position(head) - Vector2(size.x * 0.5, size.y)).round()
