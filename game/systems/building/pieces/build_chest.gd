extends StaticBody3D
## Baule della base (docs/gameplay.md → «Bauli»): un LootContainer da SIZE caselle che resta anche vuoto (`keep`),
## nel gruppo dei contenitori così il PG lo apre col pulsante contestuale come un cadavere. Il pannello chiama
## `open_lid` all'apertura e alla chiusura; senza `lid` (segnaposto) non si muove niente.

const SIZE := 20
const ON_MAP := preload("res://data/map_icons/map_icon_container_opened.tres")   ## oro spento: è roba già sua

@export var lid: Node3D                ## perno del coperchio, sul bordo posteriore
@export var lid_open_deg := 100.0      ## rotazione attorno a X del perno, coperchio aperto
@export var lid_time := 0.35
@export var open_sound: AudioStream    ## scatto + cigolio (tools/audio/build_chest_sounds.py)
@export var close_sound: AudioStream   ## tonfo del coperchio
@export var sound_volume_db := 0.0

var _lid_tween: Tween


func _init() -> void:
	var loot := LootContainer.new()
	loot.inventory.size = SIZE
	loot.keep = true
	loot.map_icon = ON_MAP
	add_child(loot)


func _ready() -> void:
	if collision_layer != 0:           # il fantasma della Costruzione ha layer 0: non si apre
		add_to_group(LootContainer.GROUP)


func open_lid(on: bool) -> void:
	if not lid:
		return
	_play(open_sound if on else close_sound)
	if _lid_tween:
		_lid_tween.kill()
	_lid_tween = create_tween().set_trans(Tween.TRANS_BACK if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lid_tween.tween_property(lid, ^"rotation:x", deg_to_rad(-lid_open_deg) if on else 0.0, lid_time)


## Player usa e getta all'altezza del coperchio, sul bus SFX come gli altri suoni del mondo.
func _play(stream: AudioStream) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = sound_volume_db
	p.unit_size = 6.0                      # la camera di gioco sta a ~14 m
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = Vector3.UP * 0.5
	p.play()
