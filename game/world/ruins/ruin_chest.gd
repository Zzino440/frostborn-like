extends StaticBody3D
## Baule di una rovina delle zone (docs/world.md → «Mappe più vive», contenuto in docs/balance.md → «Bottino delle
## rovine»): il modello del baule della base, ma solo da prendere (`keep` falso, niente deposito: la zona si azzera).
## Lo mette `ZoneProps` e lo riempie con `fill`; svuotato resta lì aperto, fuori dai contenitori, oro spento sulla minimappa.
## Il pannello Bottino chiama `open_lid` all'apertura e alla chiusura.
## Nelle terre ce ne sono di tre tipi, riconoscibili da lontano (`dress`, ChestLoot.Kind): legno grigio il semplice, legno
## scuro il sorvegliato, legno rossiccio con qualche favilla il buono. La prima apertura fa luce e suono secondo la cosa
## più rara che c'è dentro.

const TINTS := {ChestLoot.Kind.SIMPLE: Color(1.7, 1.8, 1.85), ChestLoot.Kind.GUARDED: Color(1.08, 0.86, 0.72),
	ChestLoot.Kind.GOOD: Color(1.9, 1.05, 0.55)}
const GLOWS := {ItemData.Rarity.UNCOMMON: Color("8fd1a6"), ItemData.Rarity.RARE: Color("8cc4f2"), ItemData.Rarity.EPIC: Color("b892f2")}
const COINS := preload("res://game/ui/sounds/coin_silver.tres")
const BOWL := preload("res://assets/third_party/freesound/combat/song_learned.ogg")   ## CC0, licenza accanto; da ascoltare
const WORK := {ChestLoot.Kind.SIMPLE: 1.2, ChestLoot.Kind.GUARDED: 2.0, ChestLoot.Kind.GOOD: 2.0}   ## secondi per aprirlo la prima volta
const SACK_WORK := 0.8
const SHOW_TIME := 0.75                ## secondi in cui si vede aprirsi prima del pannello Bottino, che ferma il 3D (Hud._open_loot)
const GLOW_TIME := 1.8                 ## secondi di luce alla prima apertura
const MAP_CLOSED := preload("res://data/map_icons/map_icon_container.tres")
const MAP_OPENED := preload("res://data/map_icons/map_icon_container_opened.tres")

@export var title := "Baule"            ## nome in testa al pannello Bottino
@export var announced := true          ## un baule vero: la prima apertura si annuncia (Fama, richieste); falso = un sacco
@export var lid: Node3D                ## perno del coperchio, sul bordo posteriore
@export var lid_open_deg := 100.0
@export var lid_time := 0.35
@export var open_sound: AudioStream
@export var close_sound: AudioStream

static var _woods := {}                ## [materiale, tipo] → il suo legno tinto: uno per tutti i bauli uguali

var kind := -1                         ## ChestLoot.Kind; -1 = baule di un tumulo o di un assalto, col legno di sempre

var _lid_tween: Tween
var _lid_up := false
var _shown_at := -1.0                  ## quando (s) è cominciata la luce della prima apertura
var _told := false                     ## la prima apertura è già stata annunciata (GameEvents.chest_opened)


func _init() -> void:
	add_child(LootContainer.new())


func _ready() -> void:
	var loot := LootContainer.of(self)
	loot.low = lid == null                 # un sacco: ci si fruga in ginocchio
	loot.work = WORK.get(kind, WORK[ChestLoot.Kind.SIMPLE]) if lid else SACK_WORK


## Mette dentro il bottino (oggetto → quantità): da chiamare dopo l'ingresso nell'albero.
## `worn`: attrezzo, arma o vestito → quota già consumata (0–1).
func fill(items: Dictionary, worn := {}) -> void:
	add_to_group(LootContainer.GROUP)
	var loot := LootContainer.of(self)
	loot.fill(items)
	for slot in loot.inventory.slots:
		if worn.has(slot.item):
			slot.wear = slot.item.durability * float(worn[slot.item])
	loot.changed.connect(_show_on_map)
	loot.emptied.connect(remove_from_group.bind(LootContainer.GROUP))
	_show_on_map()


## Il legno del suo tipo.
func dress(as_kind: ChestLoot.Kind) -> void:
	kind = as_kind
	LootContainer.of(self).work = WORK[kind]
	for part: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var wood := part.mesh.surface_get_material(i)   # dopo la prima terra è già quello con la neve (SnowSkin)
			if not wood or not SnowSkin.albedo_of(wood):   # l'interno resta scuro
				continue
			if not _woods.has([wood, kind]):
				var tinted := wood.duplicate() as Material
				if tinted is ShaderMaterial:
					tinted.set_shader_parameter(&"albedo", TINTS[kind])
				else:
					tinted.albedo_color = TINTS[kind]
				_woods[[wood, kind]] = tinted
			part.set_surface_override_material(i, _woods[[wood, kind]])
	if kind == ChestLoot.Kind.GOOD:
		_add_motes()


## Poche faville lente sopra il baule buono: un invito che si nota passando, non un faro.
func _add_motes() -> void:
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 9
	motes.lifetime = 2.6
	motes.preprocess = 2.6
	motes.mesh = Burst._quad(true)
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(0.5, 0.1, 0.3)
	motes.direction = Vector3.UP
	motes.spread = 12.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.18
	motes.initial_velocity_max = 0.45
	motes.scale_amount_min = 0.09
	motes.scale_amount_max = 0.18
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1.0, 0.75, 0.35, 0.0), Color(1.0, 0.8, 0.45, 0.9), Color(1.0, 0.7, 0.3, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	motes.color_ramp = ramp
	add_child(motes)
	motes.position = Vector3.UP * 0.75


## La cosa più rara che c'è dentro (il baule buono è almeno non comune).
func rarity() -> ItemData.Rarity:
	var top := ItemData.Rarity.UNCOMMON if kind == ChestLoot.Kind.GOOD else ItemData.Rarity.COMMON
	for slot in LootContainer.of(self).inventory.slots:
		if slot.item:
			top = maxi(top, slot.item.rarity) as ItemData.Rarity
	return top


## Luce che sale dal baule, faville e una nota: più è raro, più dura. Un baule di roba comune si apre e basta.
func _reveal() -> void:
	var top := rarity()
	if top == ItemData.Rarity.COMMON:
		return
	_shown_at = Time.get_ticks_msec() / 1000.0
	var color: Color = GLOWS[top]
	var at := global_position + Vector3.UP * 0.6
	Burst.spawn(get_parent(), at, {count = 8 + 8 * top, color = color, size = 0.16 + 0.02 * top, speed = 1.5 + 0.3 * top, seconds = 0.9 + 0.3 * top, fall = -0.6,
			lift = 1.0, spread = 32.0, glow = true})
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 3.0 + 0.7 * top
	light.light_energy = 0.0
	add_child(light)
	light.position = Vector3(0.0, 0.8, 0.1)
	var glow := light.create_tween()
	glow.tween_property(light, ^"light_energy", 2.5 + 1.5 * top, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	glow.tween_property(light, ^"light_energy", 0.0, GLOW_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	glow.tween_callback(light.queue_free)
	if top == ItemData.Rarity.UNCOMMON:
		_play(COINS, -9.0)
	else:
		_play(BOWL, -7.0 if top == ItemData.Rarity.RARE else -4.0, 1.25 if top == ItemData.Rarity.RARE else 1.0)
	if has_node(^"Motes"):                 # il baule buono non chiama più
		$Motes.emitting = false


## Secondi che la prima apertura vuole ancora per sé prima che il pannello la copra; 0 = niente da vedere.
func show_time() -> float:
	return maxf(SHOW_TIME - (Time.get_ticks_msec() / 1000.0 - _shown_at), 0.0) if _shown_at >= 0.0 else 0.0


func _play(sound: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = sound
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 6.0                      # la camera di gioco sta a ~14 m
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = Vector3.UP * 0.5
	p.play()


func open_lid(on: bool) -> void:
	if on == _lid_up:                      # già alzato per la luce della prima apertura
		return
	_lid_up = on
	if on and open_sound or not on and close_sound:
		_play(open_sound if on else close_sound)
	if not lid:
		return
	if _lid_tween:
		_lid_tween.kill()
	_lid_tween = create_tween().set_trans(Tween.TRANS_BACK if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lid_tween.tween_property(lid, ^"rotation:x", deg_to_rad(-lid_open_deg) if on else 0.0, lid_time)


func _show_on_map() -> void:
	var opened := LootContainer.of(self).opened
	if opened and not _told:
		_told = true
		_reveal()
		if announced:
			GameEvents.chest_opened.emit(self)
	($MapMarker as MapMarker).icon = MAP_OPENED if opened else MAP_CLOSED
