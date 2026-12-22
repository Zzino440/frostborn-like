extends StaticBody3D
## Baule di una rovina delle zone (docs/world.md → «Mappe più vive», contenuto in docs/balance.md → «Bottino delle
## rovine»): il modello del baule della base, ma solo da prendere (`keep` falso, niente deposito: la zona si azzera).
## Lo mette `ZoneProps` e lo riempie con `fill`; svuotato resta lì aperto, fuori dai contenitori, oro spento sulla minimappa.
## Il pannello Bottino chiama `open_lid` all'apertura e alla chiusura.

const MAP_CLOSED := preload("res://data/map_icons/map_icon_container.tres")
const MAP_OPENED := preload("res://data/map_icons/map_icon_container_opened.tres")

@export var lid: Node3D                ## perno del coperchio, sul bordo posteriore
@export var lid_open_deg := 100.0
@export var lid_time := 0.35
@export var open_sound: AudioStream
@export var close_sound: AudioStream

var _lid_tween: Tween
var _told := false                     ## la prima apertura è già stata annunciata (GameEvents.chest_opened)


func _init() -> void:
	add_child(LootContainer.new())


## Mette dentro il bottino (oggetto → quantità): da chiamare dopo l'ingresso nell'albero.
func fill(items: Dictionary) -> void:
	add_to_group(LootContainer.GROUP)
	var loot := LootContainer.of(self)
	loot.fill(items)
	loot.changed.connect(_show_on_map)
	loot.emptied.connect(remove_from_group.bind(LootContainer.GROUP))
	_show_on_map()


func open_lid(on: bool) -> void:
	if not lid:
		return
	if on and open_sound or not on and close_sound:
		var p := AudioStreamPlayer3D.new()
		p.stream = open_sound if on else close_sound
		p.bus = &"SFX"
		p.unit_size = 6.0                  # la camera di gioco sta a ~14 m
		p.finished.connect(p.queue_free)
		add_child(p)
		p.position = Vector3.UP * 0.5
		p.play()
	if _lid_tween:
		_lid_tween.kill()
	_lid_tween = create_tween().set_trans(Tween.TRANS_BACK if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lid_tween.tween_property(lid, ^"rotation:x", deg_to_rad(-lid_open_deg) if on else 0.0, lid_time)


func _show_on_map() -> void:
	var opened := LootContainer.of(self).opened
	if opened and not _told:
		_told = true
		GameEvents.chest_opened.emit(self)
	($MapMarker as MapMarker).icon = MAP_OPENED if opened else MAP_CLOSED
