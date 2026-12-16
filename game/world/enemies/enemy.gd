class_name Enemy
extends CharacterBody3D
## Nemico a dati (EnemyData): vede il PG, lo insegue, morde, torna al suo punto se si allontana troppo; morto
## resta a terra come contenitore del bottino (LootContainer) e sparisce quando è vuoto. docs/gameplay.md →
## «Primo mostro: lupo e pressione».
## Movimento: inseguimento diretto con move_and_slide (niente navmesh: bosco aperto, muri costruiti a runtime).
## Stato: enum nello script (5 stati, un tipo di nemico). L'altezza viene dal terreno (Terrain3D), non dalla gravità:
## la collisione del terreno esiste solo attorno al PG. Animazioni: l'AnimationPlayer del modello, una clip per stato.

signal state_changed                   ## morto, bottino preso, sparito: GameMap aggiorna il salvataggio

enum State { IDLE, CHASE, ATTACK, RETURN, DEAD }

@export var data: EnemyData
@export var attack_clip: Animation     ## clip del morso cotta a parte (bake_wolf_bite.gd)
@export var clip_idle := &"wolf_idle"
@export var clip_run := &"wolf_run_fight_forward"
@export var clip_walk := &"wolf_walk_fight_forward"
@export var clip_dead := &"wolf_dead"
@export var wake_range := 40.0         ## oltre questi metri dal PG, da fermo, non fa nulla
@export var return_speed := 0.3        ## frazione di `speed` tornando al suo punto (cammina)
@export var run_clip_speed := 4.4      ## m/s a cui i piedi di `clip_run` non scivolano (misurati sulla clip)
@export var walk_clip_speed := 0.9     ## idem per `clip_walk`: la clip gira a velocità vera ÷ questa
@export var turn_speed := 10.0
@export var flash_strength := 0.22
@export var hit_volume_db := 0.0

const ATTACK_CLIP := &"enemy/attack"
const SINK_DEPTH := 0.7
const SINK_TIME := 1.5
const MAP_CLOSED := preload("res://data/map_icons/map_icon_container.tres")
const MAP_OPENED := preload("res://data/map_icons/map_icon_container_opened.tres")
const REAGGRO_MARGIN := 3.0              ## tornando riattacca solo se il PG è almeno così dentro il territorio (niente avanti e indietro sul bordo)

var state := State.IDLE
var home := Vector3.ZERO               ## punto di partenza (dal salvataggio: la chiave del nemico)
var gone := false                      ## cadavere svuotato: sta sparendo

var _player: Node3D
var _terrain: Terrain3D
var _anim: AnimationPlayer
var _cooldown := 0.0
var _overlay := StandardMaterial3D.new()
var _flash: Tween

@onready var health: Health = $Health
@onready var _model: Node3D = $Model


func _ready() -> void:
	home = global_position
	health.display_name = data.display_name
	health.bar_height = data.bar_height
	health.max_health = data.max_health
	health.health = data.max_health
	add_to_group(Targeting.GROUP)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1.0, 0.95, 0.85, 0.0)
	for mesh in _model.find_children("*", "MeshInstance3D"):
		(mesh as MeshInstance3D).material_overlay = _overlay
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in [clip_idle, clip_run, clip_walk]:   # nel glb le clip non hanno il loop
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if attack_clip and not _anim.has_animation_library(&"enemy"):
		var library := AnimationLibrary.new()
		library.add_animation(&"attack", attack_clip)
		_anim.add_animation_library(&"enemy", library)
	_anim.play(clip_idle)
	_anim.seek(randf() * _anim.current_animation_length, true)   # due lupi vicini non respirano insieme


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not _player:
		_player = get_tree().get_first_node_in_group(&"player")
		var map := get_tree().get_first_node_in_group(&"game_map") as GameMap
		_terrain = map.terrain if map else null
		_snap()   # anche se il PG è lontano: posato sul terreno da subito
		if not _player:
			return
	var to_player := _flat(_player.global_position - global_position)
	var distance := to_player.length()
	if state == State.IDLE and distance > wake_range:
		return
	var prey := _prey_alive()
	var from_home := _flat(global_position - home).length()
	match state:
		State.IDLE:
			if prey and distance <= data.detect_range and _in_territory(0.0):
				_set_state(State.CHASE)
			_move(Vector3.ZERO, 0.0, delta)
		State.CHASE:
			if not prey or from_home > data.leash_range:
				_set_state(State.RETURN)
			elif distance <= _bite_range():
				_bite()
			else:
				_move(to_player.normalized(), data.speed, delta)
		State.ATTACK:
			_cooldown -= delta
			_move(Vector3.ZERO, 0.0, delta)
			_face(to_player, delta)
			if _cooldown <= 0.0:
				if not prey or from_home > data.leash_range:
					_set_state(State.RETURN)
				elif distance <= _bite_range() + 0.3:
					_bite()
				else:
					_set_state(State.CHASE)
		State.RETURN:
			var to_home := _flat(home - global_position)
			if prey and distance <= data.detect_range and _in_territory(REAGGRO_MARGIN):
				_set_state(State.CHASE)   # il PG è tornato nel territorio: lo riattacca
			elif to_home.length() < 0.4:
				health.reset()
				_set_state(State.IDLE)
			else:
				_move(to_home.normalized(), data.speed * return_speed, delta)


func _set_state(value: State) -> void:
	state = value
	match state:
		State.IDLE:
			_anim.play(clip_idle, 0.25)
		State.CHASE:
			_anim.play(clip_run, 0.2)
		State.RETURN:
			_anim.play(clip_walk, 0.25)


## Il morso: clip cotta, danno all'impatto (`windup`) a chi sta nel ventaglio davanti (Melee → Health.damage,
## quindi con difesa e riduzione dei vestiti). Poi aspetta `attack_interval` dall'inizio del morso.
func _bite() -> void:
	state = State.ATTACK
	_cooldown = data.attack_interval
	_anim.play(ATTACK_CLIP, 0.1)
	_anim.queue(clip_idle)
	await get_tree().create_timer(data.windup, false).timeout
	if state == State.ATTACK and is_inside_tree():
		Melee.hit(self, global_basis.z, data.attack)


## Il morso parte da qui: la portata del colpo meno un margine, così il muso arriva davvero.
func _bite_range() -> float:
	return data.attack.reach - 0.4


## Il PG è dentro il territorio (entro `leash_range` dal punto di partenza), con `margin` metri di scarto verso l'interno.
func _in_territory(margin: float) -> bool:
	return _flat(_player.global_position - home).length() < data.leash_range - margin


func _prey_alive() -> bool:
	var prey_health := Health.of(_player)
	return prey_health != null and prey_health.is_alive()


## Passo sul piano verso `dir` (ZERO = fermo), poi posato sul terreno e girato verso dove va.
func _move(dir: Vector3, speed: float, delta: float) -> void:
	velocity = dir * speed
	_anim.speed_scale = 1.0
	if speed > 0.0:
		move_and_slide()
		_face(dir, delta)
		var clip_speed := run_clip_speed if state == State.CHASE else walk_clip_speed
		_anim.speed_scale = clampf(_flat(get_real_velocity()).length() / clip_speed, 0.3, 2.5)   # piedi attaccati a terra
	_snap()


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-turn_speed * delta))   # il modello guarda +Z


func _snap() -> void:
	if not _terrain:
		return
	var height := _terrain.data.get_height(global_position)
	if is_finite(height):
		global_position.y = height


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _on_damaged(amount: float, from: Vector3) -> void:
	DamageNumber.spawn(get_parent(), global_position + Vector3.UP * (health.bar_height + 0.8), amount)
	_play_hit()
	if _flash:
		_flash.kill()
	_overlay.albedo_color.a = flash_strength
	_flash = create_tween()
	_flash.tween_property(_overlay, "albedo_color:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Colpito da fermo, o tornando mentre il PG è ancora nel territorio: insegue. Tornando con il PG fuori no,
	# se no non si scappa.
	if health.is_alive() and _player and (state == State.IDLE or (state == State.RETURN and _in_territory(REAGGRO_MARGIN))):
		_set_state(State.CHASE)


## Player usa e getta nel genitore, come il manichino: il suono finisce anche se il nemico sparisce.
func _play_hit() -> void:
	if data.hit_sound == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = data.hit_sound
	p.bus = &"SFX"
	p.volume_db = hit_volume_db
	p.unit_size = 6.0                      # la camera di gioco sta a ~14 m
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = global_position + Vector3.UP * 0.6
	p.play()


func _on_died() -> void:
	_anim.speed_scale = 1.0
	_anim.play(clip_dead, 0.15)
	_become_corpse(data.drops)
	state_changed.emit()


## Morto: fermo, fuori dai bersagli, attraversabile, contenitore col bottino.
func _become_corpse(items: Dictionary) -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	remove_from_group(Targeting.GROUP)
	add_to_group(LootContainer.GROUP)
	$Shape.set_deferred(&"disabled", true)
	var loot := LootContainer.new()
	add_child(loot)
	loot.fill(items)
	loot.changed.connect(state_changed.emit)
	loot.changed.connect(_show_on_map)
	loot.emptied.connect(_vanish)
	_show_on_map()


## Sulla minimappa il cadavere è un baule: chiuso finché il PG non ci guarda dentro, poi aperto.
func _show_on_map() -> void:
	var marker := get_node_or_null(^"MapMarker") as MapMarker
	if marker:
		marker.icon = MAP_OPENED if LootContainer.of(self).opened else MAP_CLOSED


## Cadavere svuotato: affonda nel terreno e sparisce.
func _vanish() -> void:
	gone = true
	remove_from_group(LootContainer.GROUP)
	if has_node(^"MapMarker"):
		$MapMarker.remove_from_group(MapMarker.GROUP)   # mentre affonda non è più sulla minimappa
	state_changed.emit()
	var tween := create_tween()
	tween.tween_property(self, "global_position:y", global_position.y - SINK_DEPTH, SINK_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


## Stato da salvare: null = vivo; "gone" = sparito; altrimenti il cadavere col bottino rimasto.
func save_state() -> Variant:
	if state != State.DEAD:
		return null
	if gone:
		return "gone"
	var loot := LootContainer.of(self)
	return {"corpse": [global_position.x, global_position.z, rotation.y], "loot": loot.to_save(), "opened": loot.opened}


## Dal salvataggio: già a terra sul fianco (ultimo fotogramma della clip di morte), col bottino rimasto.
func restore_corpse(saved: Dictionary) -> void:
	var corpse: Array = saved.get("corpse", [])
	if corpse.size() == 3:
		global_position = Vector3(corpse[0], global_position.y, corpse[1])
		rotation.y = corpse[2]
	if not _terrain:
		var map := get_tree().get_first_node_in_group(&"game_map") as GameMap
		_terrain = map.terrain if map else null
	_snap()
	health.health = 0.0
	_anim.play(clip_dead)
	_anim.seek(_anim.current_animation_length, true)
	_become_corpse({})
	LootContainer.of(self).opened = saved.get("opened", false) == true
	LootContainer.of(self).load_saved(saved.get("loot", []))
	if LootContainer.of(self).is_empty():
		gone = true
		queue_free()
