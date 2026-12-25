extends StaticBody3D
## Manichino di prova per il combattimento: si colpisce con le armi (Health + Melee), mostra il danno,
## si illumina appena e oscilla; a vita zero si piega e dopo un attimo torna su con la vita piena.
## Nel modello si muove solo `Body` (con la paglia, `Straw`, come figlia): i sassi di rincalzo (`Stones`) restano a terra.

@export var sway_deg := 4.0            ## inclinazione a ogni colpo, lontano da chi colpisce
@export var flash_strength := 0.22     ## quanto si schiarisce al colpo (0–1)
@export var knock_deg := 28.0          ## inclinazione a vita zero
@export var respawn_delay := 1.5       ## secondi prima di tornare su
@export var hit_sound: AudioStream     ## suono di ogni colpo, dal sacco, bus SFX (null = niente)
@export var hit_volume_db := 0.0
@export var hit_height := 1.15         ## altezza del suono (centro del sacco)

@onready var _health: Health = $Health
@onready var _model: MeshInstance3D = $Model/Body

var _overlay := StandardMaterial3D.new()
var _motion: Tween
var _flash: Tween
var _last_from := Vector3.ZERO         ## da dove è arrivato l'ultimo colpo


func _ready() -> void:
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1.0, 0.95, 0.85, 0.0)
	_model.material_overlay = _overlay     # non sulla paglia: l'overlay ignora il ritaglio e mostrerebbe i rettangoli
	_health.damaged.connect(_on_damaged)
	_health.died.connect(_on_died)


func _on_damaged(amount: float, from: Vector3) -> void:
	_last_from = from
	DamageNumber.spawn(get_parent(), global_position + Vector3.UP * (_health.bar_height + 0.8), amount)  # sopra la barra della vita
	_play_hit()
	HitSpark.spawn(get_parent(), global_position + (from - global_position).slide(Vector3.UP).limit_length(0.3) + Vector3.UP * hit_height, from,
			HitSpark.GOLD if DamageNumber.strong else HitSpark.STEEL, 1.9 if DamageNumber.strong else 1.3)
	if _flash:
		_flash.kill()
	_overlay.albedo_color.a = flash_strength
	_flash = create_tween()
	_flash.tween_property(_overlay, "albedo_color:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _health.is_alive():
		_sway(from)


## Player usa e getta nel genitore, come ResourceNode._play: il suono finisce anche se il manichino si piega.
func _play_hit() -> void:
	if hit_sound == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = hit_sound
	p.bus = &"SFX"
	p.volume_db = hit_volume_db
	p.unit_size = 6.0                      # la camera di gioco sta a ~14 m: senza, il colpo arriva troppo basso
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = global_position + Vector3.UP * hit_height
	p.play()
	p.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)   # subito, insieme agli altri suoni del colpo (Player._play_at)


## Oscillazione smorzata attorno alla base, come i pini (ResourceNode._sway_from).
func _sway(from: Vector3) -> void:
	var axis := _away_axis(from)
	if axis == Vector3.ZERO:
		return
	if _motion:
		_motion.kill()
	var amp := deg_to_rad(sway_deg)
	_motion = create_tween()
	_motion.tween_method(func(t: float) -> void:
		_model.basis = Basis(axis, amp * exp(-5.0 * t) * sin(t * TAU * 2.2)), 0.0, 0.55, 0.55)
	_motion.tween_callback(func() -> void: _model.basis = Basis())


func _on_died() -> void:
	var axis := _away_axis(_last_from)
	if axis == Vector3.ZERO:
		axis = Vector3.RIGHT
	var down := Basis(axis, deg_to_rad(knock_deg))
	var start := _model.basis
	if _motion:
		_motion.kill()
	_motion = create_tween()
	_motion.tween_method(func(t: float) -> void: _model.basis = start.slerp(down, t), 0.0, 1.0, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.tween_interval(respawn_delay)
	_motion.tween_method(func(t: float) -> void: _model.basis = down.slerp(Basis(), t), 0.0, 1.0, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_callback(_health.reset)


## Asse locale attorno a cui ruotare perché la cima vada lontano da `from` (ZERO = da sopra).
func _away_axis(from: Vector3) -> Vector3:
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		return Vector3.ZERO
	return (global_basis.inverse() * Vector3.UP.cross(away.normalized())).normalized()
