extends CharacterBody3D
## Personaggio giocante: si muove sul piano rispetto alla camera e si gira verso la direzione di marcia.
## Input: azioni move_left/right/up/down (WASD/frecce su PC, VirtualJoystick su touch). Da tastiera si cammina, con Maiusc tenuto si corre.

@export var speed := 3.2               ## metri al secondo: uguale a BodyProfile.jog_speed, così a velocità piena si vede la corsa pura e il piede non scivola
@export var acceleration := 30.0
@export var turn_speed := 12.0         ## quanto in fretta si gira verso la direzione di marcia
@export var reach := 1.2               ## raggio in cui un nodo risorsa è a portata del pulsante contestuale
@export var target_range := 7.0        ## nemico più vicino entro questi metri = bersaglio agganciato da solo
@export var lose_range := 14.0         ## un bersaglio scelto col tocco si perde oltre questi metri
@export var container_reach := 1.8     ## raggio in cui un contenitore (cadavere) si apre col pulsante contestuale
@export var shield_time := 5.0         ## secondi senza danni entrando in una zona (guscio azzurro attorno al PG)

## Raccolta a mano a strati (docs/gameplay.md → "Raccolta a mano"): il materiale lo suona il nodo (`hit_sound`
## di ramo, sasso…), qui gli strati uguali per tutto e per ogni mappa.
@export_group("Suoni della raccolta a mano")
@export var pickup_body_sound: AudioStream        ## vestiti che si piegano: parte col gesto
@export var pickup_body_volume_db := -12.0
@export var pickup_ground_volume_db := -3.0       ## terreno sotto l'oggetto (suoni dei passi lì), rispetto ai passi
@export var pickup_bag_sound: AudioStream         ## l'oggetto che entra nello zaino, poco dopo la presa
@export var pickup_bag_volume_db := -4.0
@export var pickup_bag_delay := 0.25
@export_group("")

## Raccolta a mano da terra (rami, sassi): con la destra a mani vuote, con la sinistra se la destra porta qualcosa.
## impact_time = la mano tocca terra, target_offset = dove tocca rispetto al personaggio.
const PICKUP_RIGHT: ActionData = preload("res://data/actions/action_pickup_right.tres")
const PICKUP_LEFT: ActionData = preload("res://data/actions/action_pickup_left.tres")
const PALM := Vector3(0.0, 0.09, 0.0)              ## dal polso sinistro al palmo: la destra ha già il suo punto di presa
const STATION_USE: ActionData = preload("res://data/actions/action_station_use.tres")   ## banco e fucina: mani avanti sul piano
const DOOR_PUSH: ActionData = preload("res://data/actions/action_door_push.tres")   ## porte: le mani sul legno, finché non cede (Interactable.DOOR_WORK)
const WORK_HIGH: ActionData = preload("res://data/actions/action_work_high.tres")   ## bauli chiusi: in piedi, mani sul fermo
const WORK_LOW: ActionData = preload("res://data/actions/action_work_low.tres")   ## sacchi: in ginocchio
const LOCKED: Texture2D = preload("res://assets/ui/icons/ui_lock.tres")
const HANDS_ON := 0.4        ## secondi in cui chi tocca il pulsante camminando può ancora tenere il joystick (_work_on)
const STATION_GAP := 0.3     ## dal bordo della stazione al PG quando la apre: le mani (0,4–0,6 m avanti) arrivano sul piano
const TARGET_SWITCH_GAP := 0.5         ## metri: di quanto un altro nemico (o nodo risorsa) dev'essere più vicino per prendere il bersaglio
const TARGET_KEEP_MARGIN := 0.4        ## metri oltre `reach` entro cui il nodo risorsa attuale resta bersaglio
const SHIELD_SHADER := preload("res://game/player/entry_shield.gdshader")
const AIM_TIME := 0.12                 ## secondi per girarsi verso chi riceve un urlo (`face`)
const AIM_TURN := 16.0                 ## rad/s con cui segue il bersaglio mentre il colpo parte (mezzo giro in 0,2 s)
const LUNGE_SPEED := 4.5               ## m/s al massimo del passo verso il bersaglio (AttackData.lunge = quanti metri)
const START_SHARE := 0.6               ## il colpo parte da fuori portata di questa quota del passo: il resto è per chi si sposta
const SECOND_THOUGHTS := 0.15          ## secondi dall'inizio in cui il joystick, mosso adesso, annulla ancora il colpo
const PRESS_MEMORY := 0.5              ## secondi fermo contro qualcosa, andando dal bersaglio, prima di dimenticare il tocco
const PRESS_LASTS := 4.0               ## secondi al massimo di avvicinamento per un tocco solo (chi scappa più svelto non si insegue all'infinito)
const TOWARDS := 0.35                  ## joystick e bersaglio nello stesso verso (coseno): il tocco lo porta fino a lui
const SAME_WAY := 0.7                  ## joystick ancora com'era al tocco (coseno, ~45°): non è un ripensamento
const SIGHT := 10.0                    ## toccando Attacco senza nessuno a tiro si cerca fin qui, solo chi si vede
const LANDS_SOON := 0.12              ## secondi all'impatto sotto i quali una mossa lascia arrivare il colpo in corso invece di tagliarlo
const SETTLE := 0.08                   ## secondi dopo l'impatto prima che una mossa prenda il posto della posa
const HOP_LEAST := 2.5                 ## metri: il Balzo indietro più corto, da chi è già lontano
const WHIRL_LEAD := 0.7                ## radianti: quanto prima di dove guarda comincia il giro della lama (_whirl)
const WHIRL_STOP := 0.03               ## secondi di fermo immagine per ognuno che il Giro prende
const GLANCE := Vector2(0.1, 0.55)     ## quota di joystick lungo il muro: sotto la prima è dritto contro e si ferma, sopra la seconda tiene il passo pieno (_along)
const ROUND: Array[float] = [0.45, 0.9, 1.3]   ## metri di lato in cui cerca da dove passare attorno a un ingombro…
const ROUND_EVERY := 0.12              ## …ogni tanti secondi: nel mezzo tiene la parte scelta
const UNPIN := 0.01                    ## metri: a filo di un muro Godot a volte sente solo il pavimento e lascia il PG fermo lì. Staccato da terra per un tick, riparte
const PUSH_OFF := 0.6                  ## quota del passo con cui riparte chi lascia un gesto: niente avvio da fermo
const DODGE: ActionData = preload("res://data/actions/action_dodge.tres")
const DODGE_SPEED := 6.6               ## m/s mentre rotola
const DODGE_TIME := 0.5                ## secondi di spostamento (3,3 m)
const DODGE_SAFE := 0.35               ## secondi senza danni dall'inizio
const DODGE_EVERY := 1.2               ## secondi da una schivata alla prossima
const VIGOR := 3                       ## tacche di vigore: una a schivata; chi rotola a vuoto resta senza, chi schiva davvero un colpo la riprende
const VIGOR_BACK := 3.0                ## secondi perché ne torni una
const DODGE_MEMORY := 0.25             ## secondi in cui una schivata chiesta troppo presto resta in attesa e parte appena può
const DODGE_COUNTS := 0.65             ## secondi dalla partenza in cui un colpo che arriva dov'era prima vale come schivato: chi è svelto non ci perde
const DODGE_SLOW := Vector2(0.14, 0.35)   ## schivato davvero: secondi veri di rallentatore, e quanto
const SWING_VOLUME := -8.0             ## dB del fruscio dell'arma (ActionData.swing_sound): sotto il colpo che va a segno…
const SWING_GOLD := 2.0                ## …e più forte nel terzo colpo e nelle mosse
## Il colpo che entra (docs/combat.md → «Come suona un colpo»): per genere d'arma (_family), e sotto il corpo di chi lo prende.
const IMPACTS := {
	&"sword": preload("res://game/systems/combat/sounds/hit_sword.tres"), &"seax": preload("res://game/systems/combat/sounds/hit_seax.tres"),
	&"spear": preload("res://game/systems/combat/sounds/hit_spear.tres"), &"axe": preload("res://game/systems/combat/sounds/hit_axe.tres"),
	&"hammer": preload("res://game/systems/combat/sounds/hit_hammer.tres"), &"staff": preload("res://game/systems/combat/sounds/hit_staff.tres"),
}
const IMPACT_VOLUME := -1.5            ## dB
const BODY_VOLUME := -8.5              ## dB (EnemyData.body_sound)
const CRIT := preload("res://game/systems/combat/sounds/crit.tres")   ## sopra l'impatto: terzo colpo, mosse, colpi speciali, un nemico forte che cade
const CRIT_DRY := preload("res://game/systems/combat/sounds/crit_dry.tres")   ## senza carne: il colpo pieno su alberi e rocce
const DODGE_SOUND := preload("res://game/systems/combat/sounds/dodge.tres")
const STRUCK_HARD := preload("res://game/systems/combat/sounds/struck_heavy.tres")   ## sotto l'impatto di chi colpisce, quando il colpo lo sposta
const EAT: ActionData = preload("res://data/actions/action_eat.tres")   ## mano alla bocca: anche unguento e bende
const EAT_SOUND := preload("res://assets/third_party/freesound/combat/eat_bite.ogg")
const DRINK_SOUND := preload("res://game/player/drink.tres")
const SALVE_SOUND := preload("res://game/player/bandage.tres")
const HEALING := Color("9cc27a")       ## faville mentre la cura arriva: verdi come il suo tratto sulla barra
const EMBER := Color("ffb25e")         ## e calde col cibo
const FIRE_BLAST := preload("res://game/systems/combat/sounds/staff_blast.tres")   ## il terzo colpo del bastone, e quello che il Passo di cenere si lascia dietro
const FIRE_RING := preload("res://game/systems/combat/sounds/staff_ring.tres")
const ASH_STEP := preload("res://game/systems/combat/sounds/staff_ash.tres")
const ASH := Color(0.2, 0.185, 0.175, 0.75)
const BURNS_SLOW := Vector2(0.55, 0.9)   ## chi sta nel Cerchio di braci: quanto va piano, e per quanto da quando ne esce
const SOIL := Color(0.3, 0.24, 0.18, 0.9)   ## briciole di terra attaccate a quello che si strappa
const GOLD := Color(1.0, 0.76, 0.34)   ## le mosse: runa, polvere, anello di chi è stordito
const MOVE_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const WALKING_PACE := 0.6              ## frazione del passo mentre grida o mangia: il gesto muove solo busto e braccia
const RECOVER := 0.12                  ## secondi dall'impatto di un gesto fatto camminando a quando si torna liberi
const WEAR_WARNING := 0.2              ## sotto questa quota attrezzi e armi avvisano che stanno per rompersi (docs/balance.md)
const GATHER_WALK := 6.0               ## tenendo premuto Raccogli va da solo al prossimo nodo uguale entro tanti metri (0 = mai)
const GATHER_DANGER := 10.0            ## con un nemico che dà la caccia o colpisce entro tanti metri non ci va
const GATHER_STUCK := 0.5              ## secondi senza avvicinarsi al nodo: rinuncia
const EDGE_MARGIN := 2.0               ## metri dentro l'uscita della mappa oltre i quali non va da solo a raccogliere
const FULL_NOTICE := 3.0               ## secondi tra un avviso «Zaino pieno» e l'altro, tenendo premuto Raccogli
const FULL_BLOW := Vector2i(14, 26)    ## colpo pieno: uno ogni tanti alberi (o giacimenti) ancora intatti…
const FULL_BLOW_GOLD := Vector2i(4, 8) ## …e con l'oro dell'impresa di quell'attrezzo
const FULL_BLOW_FEATS := {ItemData.ToolFamily.AXE: &"feat_wood", ItemData.ToolFamily.PICKAXE: &"feat_ore"}
const WEAPON_FEATS := {&"sword": &"feat_sword", &"seax": &"feat_sword", &"axe": &"feat_axe", &"hammer": &"feat_axe", &"spear": &"feat_spear"}   ## l'oro dimezza l'usura di quell'arma
const DODGE_HEAL := 4.0                ## vita resa da ogni colpo schivato, con l'oro delle schivate
const SHOVE_FAR := Vector2(0.9, 1.4)   ## metri di cui lo sposta un colpo pesante (Health.heavy): dal più leggero a uno che toglie un quarto della vita
const SHOVE_TIME := 0.28               ## secondi in cui scivola: non cammina e non colpisce
const SHOVE_HOLDS := 0.14              ## secondi in cui non può fare niente: poi schivata, mosse, urli e cure lo rimettono in piedi prima
const HURT_STOP := Vector3(0.03, 0.06, 0.11)   ## secondi veri di fermo immagine quando lo prendono: colpo leggero, forte, pesante
const HURT_FELT := 0.04                ## parte della vita sotto cui il tempo non si ferma: braci, trappole di poco conto
const CURE_EVERY := 6.0                ## secondi fra una cura e la prossima finché qualcuno gli dà la caccia: conta quale si usa, non quante se ne hanno

signal held_changed(item: ItemData)
signal target_changed(node: ResourceNode)  ## nodo risorsa più vicino a portata (null = nessuno)
signal gathered(item: ItemData, quantity: int)  ## raccolta (attrezzo o a mano): quanti ne sono entrati nello zaino
signal enemy_target_changed(health: Health)     ## bersaglio agganciato (null = nessuno): barra sopra di lui e anello a terra
signal tool_too_weak(tool: ItemData)  ## Raccogli toccato su un nodo troppo duro per l'attrezzo che si ha (il migliore della famiglia)
signal container_opened(loot: LootContainer)    ## il PG si è chinato sul contenitore: si apre il pannello Bottino
signal work_started(loot: LootContainer, seconds: float)   ## prima ci si lavora un po': l'anello lì accanto (WorkRing)
signal work_ended(done: bool)                   ## si apre, o l'ha lasciato a metà
signal wear_changed(item: ItemData, left: float)  ## attrezzo o arma usati: quota di vita rimasta (0–1) quando passa un segno che si vede
signal item_broken(item: ItemData)              ## consumato del tutto: è sparito
signal blow_done(hits: int)                     ## un colpo dell'arma è arrivato all'impatto: quanti ne ha presi (0 = a vuoto)
signal dodged(wait: float)                      ## è rotolato: la prossima fra `wait` secondi (DodgeButton)
signal dodge_back                               ## la schivata è tornata prima del tempo (ArmorSet, Passo di lupo)
signal out_of_vigor                             ## Schivata toccata senza più vigore: non parte (DodgeButton)
signal cured(wait: float)                       ## usata una cura nello scontro: la prossima fra `wait` secondi (0 = può di nuovo)

@onready var visual: Node3D = $Visual  ## tutto ciò che si vede (ruota da solo, la collisione resta ferma)
@onready var model: CharacterModel = $Visual/CharacterModel
@onready var inventory: Inventory = $Inventory
@onready var _pockets: int = inventory.size   ## caselle senza niente sulla schiena
@onready var equipment: Equipment = $Equipment
@onready var stats: PlayerStats = $Stats
@onready var health: Health = $Health
@onready var runes: BattleRunes = $Runes
var armor := ArmorSet.new()
@onready var galdr: GaldrCaster = $Galdr
@onready var moves: WeaponMoves = $Moves
@onready var base_health: float = health.max_health   ## senza livelli, rune e vestiti

var held: ItemData                     ## oggetto in mano (null = mani vuote)
var held_wear := 0.0                   ## usi già consumati dell'oggetto in mano (fuori dallo zaino non ha una casella)
## Nodo risorsa più vicino a portata, e contenitore (cadavere, baule) se non c'è un nodo che adesso dà qualcosa. Possono sparire
## da soli mentre sono il bersaglio (stagioni, eventi, una mappa che cambia): da lì in poi sono null.
var target: ResourceNode:
	get:
		return target if is_instance_valid(target) else null
var container: LootContainer:
	get:
		return container if is_instance_valid(container) else null
var _lead_to := Vector3.INF            ## dove una scena lo porta da sola (`lead`)…
var _lead_pace := 0.0                  ## …e a quanti m/s
var _offered := false                  ## l'ultimo target_changed offriva qualcosa: se poi sparisce da solo si avvisa lo stesso
var _chosen_container: LootContainer   ## toccato: vince sui nodi risorsa quando è a portata, finché non si apre o ci si allontana oltre `lose_range`
## Pulsanti tenuti premuti: colpi di fila. Col joystick mosso i colpi non ripartono da soli (si cammina),
## ma una pressione nuova colpisce lo stesso, anche se arriva a metà colpo (resta in attesa: `_pressed`).
var gathering := false:
	set(value):
		if value and not gathering:
			_gather_pressed = true
			_link_over = false
		if value != gathering:
			_linked = false
			_set_next(null)
		gathering = value
var attacking := false:
	set(value):
		if value and not attacking:
			_press()
		attacking = value
var _gather_pressed := false
## Raccogli tenuto premuto dopo la prima raccolta: si va avanti da soli (docs/gameplay.md → «Tenere premuto Raccogli»).
var _linked := false                   ## in questa pressione ha già raccolto qualcosa
var _link_over := false                ## si è fermato (joystick, pericolo, zaino pieno…): per camminare ancora serve una pressione nuova
var _link_drop: ItemData               ## cosa dà il nodo da cui è partito, e se si prende a mano: cerca solo quelli uguali
var _link_by_hand := false
var _link_node := 0                    ## id dell'ultimo nodo raccolto: quello si finisce sempre
var _next: ResourceNode:               ## nodo verso cui sta camminando da solo (null = nessuno)
	get:
		return _next if is_instance_valid(_next) else null
var _next_near := INF                  ## la distanza più corta raggiunta finora, e da quanti secondi non scende
var _next_stall := 0.0
var _attack_pressed := false:
	set(value):
		_attack_pressed = value
		if not value:
			_asked = null                  # la mossa chiesta vive quanto il tocco
var _asked: WeaponMoveData             ## mossa toccata: parte al posto del prossimo colpo, appena può
var _move: WeaponMoveData              ## mossa in corso (null = un colpo della catena)
var _fight := 0                        ## `_swing` della serie di colpi in corso (attack)
var _glide_speed := 0.0                ## m/s mentre si avvicina al bersaglio: le gambe camminano invece di scivolare
var _broken: ItemData                  ## arma appena rotta in mano: _replace_broken ne cerca un'altra
var _busy := false                     ## a metà raccolta: niente movimento né cambio di bersaglio (gather e attack lo tolgono sempre)
var dead := false                      ## vita a zero: niente comandi finché la vita non torna (Health.reset)
var fasting := false                   ## prova «Digiuno» dei tumuli: quello che cura non si può usare
var frozen := false                    ## modalità costruzione aperta: fermo, niente colpi né raccolta
var _step := Vector3.ZERO              ## spostamento dell'ultimo tick di fisica (per il movimento fluido del modello)
var _reach_query :=PhysicsShapeQueryParameters3D.new()
var _pace := 0.0                       ## m/s con cui è arrivato contro il muro (_along)
var _round := 0.0                      ## da che parte gira attorno a quello che ha davanti (±1 lungo il muro, 0 = di lì non si passa)…
var _round_left := 0.0                 ## …e per quanti secondi vale ancora la scelta
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## Bersaglio agganciato (docs/gameplay.md → "Bersaglio agganciato"): il nemico più vicino, oppure quello toccato
## (`_target_chosen`: resta finché è entro `lose_range`). Resta anche a vita zero, così la barra si vede vuota.
var enemy_target: Health
var _target_chosen := false
var _press_age := 0.0                  ## secondi dall'ultimo tocco su Attacco (fermi mentre un gesto è in corso)
var _press_stick := Vector3.ZERO       ## dov'era il joystick a quel tocco (ZERO = fermo, o lasciato dopo)
var _blow_wait := 0.0                  ## secondi al prossimo colpo possibile: lasciarne uno col joystick non fa picchiare più in fretta
var _aim: AttackData                   ## colpo che sta partendo: si gira verso il bersaglio e gli va incontro (null = no)
var _aim_left := 0.0                   ## secondi che mancano all'impatto…
var _aim_time := 0.0                   ## …e passati dalla partenza
var _step_left := 0.0                  ## metri di passo che può ancora fare
var _aimed := false                    ## il bersaglio era a portata quando il colpo è partito
var _turning_back := false             ## il joystick era fermo alla partenza: se si muove subito, il colpo si annulla
## Da quanti secondi, andandogli incontro, non avanza.
var _chase_stall := 0.0
var _was_busy := false                 ## al tick prima era in un gesto: se il joystick è mosso riparte già lanciato
var _chasing := false                  ## sta camminando verso il bersaglio scelto per colpirlo (_chase_dir)
var _strike_after_chase := false       ## arrivato: colpisce anche se il pulsante è già stato lasciato (un tocco solo)
var _ring := TargetRing.new()
var _loot_ring := TargetRing.new()    ## sotto il contenitore a portata (cadavere): si può aprire
var _gather_ring := TargetRing.new()  ## attorno al nodo da raccogliere a portata (albero, giacimento, ramo, sasso)
var _since_full := INF                 ## secondi dall'ultimo avviso «Zaino pieno»
var _ashes := Vector3.ZERO             ## dov'era prima del Passo di cenere
var _shield_left := 0.0                ## secondi di scudo rimasti (Health.invulnerable)
var _shield := MeshInstance3D.new()
var _swing := 0                        ## numero del gesto in corso: cambia quando una schivata lo interrompe
var _looping := false                  ## dentro _strike_loop: la schivata lo può interrompere (le raccolte da terra no)
var _dodge_left := 0.0
var _dodge_counts := 0.0               ## secondi in cui un colpo che arriva in `_dodge_from` vale ancora come schivato
var _dodge_from := Vector3.ZERO
var _dodge_wait := 0.0
var _vigor := float(VIGOR)             ## tacche di vigore, compreso il pezzo di quella che sta tornando
var _cure_wait := 0.0                  ## secondi alla prossima cura
var _struck := false                   ## un colpo preso: chi stava aprendo qualcosa lascia (_work_on)
var _dodge_asked := 0.0                ## secondi in cui una schivata chiesta troppo presto è ancora valida
var _dodge_dir := Vector3.ZERO
var _slipped := false                  ## questa schivata ha già evitato un colpo
var _shove := Vector3.ZERO             ## velocità di partenza della spinta di un colpo pesante…
var _shove_left := 0.0                 ## …e secondi in cui scivola ancora (_reel)
var _to_full := {}                     ## famiglia di attrezzi → nodi intatti che mancano al prossimo colpo pieno
var _blow_rng := RandomNumberGenerator.new()   ## suo: le prove dei nemici contano sulla sequenza globale
var _striking: ItemData                ## l'arma del colpo che sta arrivando: chi cade adesso l'ha abbattuto lei, anche se si è appena rotta
var _rang := false                     ## in questo colpo l'arma si è già sentita
var _stopped := 0                      ## quanti, di quelli che ha preso, l'hanno fermato con lo scudo
var _walking := false                  ## il gesto in corso si fa camminando (urlo, boccone)
var _glide: Tween                      ## scivolata o passo in corso verso il punto del gesto
var _trail := WeaponTrail.new()
var _whoosh: AudioStreamPlayer3D       ## fruscio del colpo in corso: tace se il colpo si annulla
var _gesture: ActionData               ## gesto di `play_action` in corso (o l'ultimo)
var _blow: ActionData                  ## colpo della catena in corso (o l'ultimo)
var _hop_way := Vector3.ZERO           ## m/s del Balzo indietro
var _leapt_at: Health                  ## su chi si è saltati (Balzo): fino a terra resta lui, anche se intanto se ne aggancia un altro


func _ready() -> void:
	add_to_group(&"player")
	add_child(_ring)
	add_child(_loot_ring)
	_loot_ring.scale = Vector3(1.4, 1.0, 1.4)   # il cadavere è lungo: anello più largo di quello del bersaglio
	_loot_ring.set_color(Color("9cc27a"))      # verde: si può aprire (l'ambra resta del nemico), art/style-guide.md
	add_child(_trail)
	add_child(_gather_ring)
	_gather_ring.set_color(Ink.TEXT)           # chiaro, come la mano del pulsante Raccogli; tenue senza l'attrezzo giusto
	var bubble := SphereMesh.new()
	bubble.radius = 0.85
	bubble.height = 2.3
	bubble.radial_segments = 24
	bubble.rings = 12
	bubble.material = ShaderMaterial.new()
	bubble.material.shader = SHIELD_SHADER
	_shield.mesh = bubble
	_shield.position.y = 0.95
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.visible = false
	add_child(_shield)
	add_child(armor)
	stats.add_source(&"equipment", equipment.get_stat)
	stats.add_source(&"armor", armor.give)
	equipment.changed.connect(stats.refresh)
	stats.changed.connect(_on_stats_changed)
	SaveGame.register_part(&"effects", stats.state, stats.restore)
	tree_exiting.connect(SaveGame.unregister_part.bind(&"effects"))
	health.guard = func(amount: float) -> float: return armor.parry(amount) if armor.can_parry() else runes.guard(amount)
	health.last_stand = runes.last_stand
	health.damaged.connect(_on_hurt)
	health.avoided.connect(_on_avoided)
	health.mended.connect(_show_healed)
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	health.died.connect(_set_dead.bind(true))
	health.health_changed.connect(func(_health: float, _max: float) -> void:
		if dead and health.is_alive():
			_set_dead(false))


## Colpo subito: numero rosso, sussulto, un attimo di fermo immagine, camera spinta dalla parte opposta, vibrazione, rune che
## rispondono. Uno pesante (Health.heavy) lo sposta e gli spezza la catena; dentro Pelle di pietra li regge tutti.
func _on_hurt(amount: float, from: Vector3) -> void:
	var share := clampf(amount / health.max_health * 4.0, 0.25, 1.0)
	var stony := stats.has_buff(&"galdr_stoneskin")
	var heavy := health.heavy and not stony
	DamageNumber.hurt(self, global_position + Vector3.UP * 1.95, amount, heavy)
	if amount >= health.max_health * HURT_FELT:
		Melee.hitstop(get_tree(), HURT_STOP.z if heavy else lerpf(HURT_STOP.x, HURT_STOP.y, share))
	if heavy:
		sound_at(STRUCK_HARD, global_position + Vector3.UP, -2.0)
		_reel(from, share)
		share = 1.0
	if stony:
		share *= 0.3
	else:
		model.hit()
		HitSpark.spawn(get_parent(), global_position + ((from - global_position) * Vector3(1, 0, 1)).limit_length(0.35) + Vector3.UP * 1.1, from,
				HitSpark.PAIN, 1.2 + share)
	_struck = true
	nudge_camera(global_position - from, share)
	Haptics.tap(share)
	_wear_down()
	if health.is_alive():
		runes.hurt(from)


## Un colpo pesante lo fa scivolare via da `from`: il colpo d'arma o d'attrezzo in corso si perde e la catena riparte dal primo. Urli e
## cure se li porta dietro, una mossa dell'arma non la ferma niente; a terra per raccogliere, in volo o mentre rotola resta dov'è.
func _reel(from: Vector3, share: float) -> void:
	if not health.is_alive() or frozen or _lead_to.is_finite() or _dodge_left > 0.0 or _leaping() or (_busy and not _looping) \
			or (_busy and _swing == _fight and _move):
		return
	var way := (global_position - from) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length() > 0.05 else visual.global_basis.z
	_shove = way * lerpf(SHOVE_FAR.x, SHOVE_FAR.y, share) * 2.0 / SHOVE_TIME
	_shove_left = SHOVE_TIME
	if not $Footsteps.in_snow:
		Burst.spawn(get_parent(), global_position + Vector3.UP * 0.1, {count = 10, color = Color(0.55, 0.52, 0.45, 0.4), size = 0.55,
				speed = 1.6, seconds = 0.5, fall = 0.25, radius = 0.25, lift = 0.35, way = way + Vector3.UP * 0.3, spread = 50.0})
	if _walking:
		return
	break_off(null)
	runes.streak = 0
	_swing += 1
	_busy = true
	var mine := _swing
	var backwards := way.dot(-visual.global_basis.z) < 0.0     # preso da davanti va indietro, da dietro inciampa in avanti
	face_way(-way if backwards else way)
	model.reel(backwards)
	await get_tree().create_timer(SHOVE_HOLDS, false, true).timeout
	if mine != _swing:
		return
	_looping = true
	while _shove_left > 0.0:
		await get_tree().physics_frame
		if mine != _swing:
			return
	_looping = false
	_busy = false


## Un colpo arrivato mentre si rotola, o dov'era prima di farlo: schivato davvero (una volta a schivata, lo scudo d'ingresso non
## conta). Un attimo di rallentatore, chi l'ha dato resta scoperto (`overreach`) e il prossimo colpo fa di più.
func _on_avoided() -> void:
	if _slipped or maxf(_dodge_left, _dodge_counts) <= 0.0 or _shield_left > 0.0:
		return
	_slipped = true
	var word := "Schivato!"
	if Saga.feats.golden(&"feat_dodges"):
		health.heal(DODGE_HEAL)
		word += " +%d" % DODGE_HEAL
	DamageNumber.word(get_parent(), global_position + Vector3.UP * 2.3, word, GOLD)
	_vigor = minf(_vigor + 1.0, VIGOR)
	runes.slipped()
	if armor.slipped():
		_dodge_wait = 0.0
		dodge_back.emit()
	Melee.hitstop(get_tree(), DODGE_SLOW.x, DODGE_SLOW.y)
	if is_instance_valid(health.attacker) and health.attacker.has_method(&"overreach"):
		health.attacker.overreach()
	GameEvents.happened.emit(&"dodged", &"")


## Da dove è rotolato via, finché un colpo che arriva lì vale come schivato (INF = no).
func rolled_from() -> Vector3:
	return _dodge_from if _dodge_counts > 0.0 else Vector3.INF


## Il genere di un'arma: weapon_axe_war → axe.
func _family(weapon: ItemData) -> StringName:
	return StringName(String(weapon.id).get_slice("_", 1))


## Un nemico forte o un re che cade: un attimo di rallentatore, tonfo, scossa. L'arma che l'ha abbattuto si conta (imprese).
func _on_enemy_killed(data: EnemyData, enemy: Node3D) -> void:
	if _striking:
		GameEvents.happened.emit(&"felled", _family(_striking))
	if data.rank == EnemyData.Rank.COMMON or dead:
		return
	Melee.hitstop(get_tree(), 0.45 if data.rank == EnemyData.Rank.BOSS else 0.28, 0.22)
	_play_at(CRIT, enemy.global_position, 0.0).pitch_scale = 0.8   # più grosso di quello che l'ha ucciso, e insieme
	nudge_camera(enemy.global_position - global_position, 1.0)
	Haptics.tap(1.0)


## Spinta breve della camera lungo `direction` (Impostazioni → scosse della camera).
func nudge_camera(direction: Vector3, strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method(&"nudge"):
		cam.nudge(direction, strength)


## Morte e ritorno: il corpo cade (o si rialza) e i comandi si spengono (o tornano). Dopo la morte main svuota
## lo zaino e fa rinascere il PG alla base (docs/gameplay.md → «Primo mostro: lupo e pressione»).
func _set_dead(value: bool) -> void:
	dead = value
	if dead:
		release_buttons()
		model.stop_strike()
		_trail.stop()
		_drop_blow()
	model.set_dead(dead)


## Come se Attacco e Raccogli fossero stati lasciati adesso, comprese le pressioni in attesa: a comandi fermi o coperti il
## rilascio non arriva più (Hud.release_controls) e il PG continuerebbe da solo.
func release_buttons() -> void:
	gathering = false
	attacking = false
	_gather_pressed = false
	_attack_pressed = false
	_strike_after_chase = false
	_dodge_asked = 0.0


## Mette in mano un oggetto dello zaino (null = mani vuote). Non a metà colpo.
## L'oggetto esce dallo zaino; quello che era in mano ci torna. Zaino pieno = resta tutto com'era.
func hold_item(item: ItemData) -> void:
	if model.is_striking() or (item and not item.can_hold()) or item == held:
		return
	var wear := maxf(inventory.take_worn(item), 0.0) if item else 0.0
	if held and not inventory.add_worn(held, held_wear):
		if item:
			inventory.add_worn(item, wear)
		return
	held = item
	held_wear = wear
	model.equip(held)
	held_changed.emit(held)


## Consuma `uses` colpi dell'attrezzo o dell'arma (docs/balance.md → «Durabilità»): in mano o, per gli attrezzi, il più
## consumato dello zaino. Avvisa quando scende sotto WEAR_WARNING; a zero l'oggetto sparisce (item_broken).
func use_up(item: ItemData, uses := 1.0) -> void:
	if not item or not item.wears_out():
		return
	uses *= maxf(1.0 - stats.value(StatModifier.Stat.WEAR_SAVING), 0.1)
	if item.kind == ItemData.Kind.WEAPON:
		if Saga.feats.golden(&"feat_raids") and Raid.running(get_tree()):
			return
		if Saga.feats.golden(WEAPON_FEATS.get(_family(item), &"")):
			uses *= 0.5
	var slot := inventory.most_worn(item) if item != held else null
	if item != held and not slot:
		return
	var before := 1.0 - (held_wear if item == held else slot.wear) / item.durability
	var after := before - uses / item.durability
	if after <= 0.0001:
		if item == held:
			held = null
			held_wear = 0.0
			_broken = item if item.can_equip() else null
			held_changed.emit(null)
		else:
			slot.quantity -= 1
			if slot.quantity == 0:
				slot.clear()
			inventory.changed.emit()
		item_broken.emit(item)
		GameEvents.broken.emit(item)
		return
	if item == held:
		held_wear = (1.0 - after) * item.durability
	else:
		slot.wear = (1.0 - after) * item.durability
	# La barra dello slot è lunga ~60 px: si ridisegna solo quando la quota cambia di un punto percentuale.
	if ceili(before * 100.0) != ceili(after * 100.0):
		wear_changed.emit(item, after)
		if item != held:
			inventory.changed.emit()


## Un colpo preso consuma uno dei vestiti addosso (Equipment.next_hit). Non sparisce mai: a zero è logoro, dà la metà e si ripara
## a casa (Mending). Chi schiva li salva.
func _wear_down() -> void:
	var slot := equipment.next_hit()
	var item := equipment.get_item(slot)
	if not item or not item.wears_out() or equipment.is_worn_out(slot):
		return
	var before := equipment.condition(slot)
	equipment.use_up(slot, maxf(1.0 - stats.value(StatModifier.Stat.WEAR_SAVING), 0.1))
	if ceili(before * 100.0) != ceili(equipment.condition(slot) * 100.0):
		wear_changed.emit(item, equipment.condition(slot))


## Quota di vita rimasta dell'oggetto in mano (1 = nuovo, o non si consuma).
func held_condition() -> float:
	return 1.0 - held_wear / held.durability if held and held.wears_out() else 1.0


## Quota di vita rimasta di un'arma o di un attrezzo: quella in mano, o del pezzo più consumato dello zaino (è quello che si usa).
func condition_of(item: ItemData) -> float:
	if item and item == held:
		return held_condition()
	var slot := inventory.most_worn(item) if item and item.wears_out() else null
	return slot.condition() if slot else 1.0


## Arma rotta a metà scontro: appena il colpo finisce o si interrompe (schivata, urlo, boccone) in mano ne va un'altra, uguale se
## c'è, altrimenti la prima dello zaino.
func _replace_broken() -> void:
	if _broken == null or held != null:
		_broken = null
		return
	var next: ItemData = _broken if inventory.has_item(_broken) else null
	_broken = null
	for slot in inventory.slots:
		if next:
			break
		if not slot.is_empty() and slot.item.can_equip():
			next = slot.item
	if next:
		hold_item(next)
	else:
		model.equip(null)


## Indossa un vestito dello zaino nel suo slot. Esce dallo zaino; quello che era nello slot ci torna, con la sua usura
## (c'è sempre posto: il pezzo nuovo ha appena liberato il suo). `from` = la casella scelta: due pezzi uguali possono essere
## consumati in modo diverso; senza, il più intero. Uno zaino cambia le caselle: se le cose non ci starebbero resta tutto com'è, con l'avviso.
func wear_item(item: ItemData, from: Inventory.Slot = null) -> void:
	if not item or not item.can_wear() or (equipment.get_item(item.slot) == item and not from):
		return
	var previous := equipment.get_item(item.slot)
	var previous_wear: float = equipment.wear.get(item.slot, 0.0)
	var cell := from if from else inventory.least_worn(item)
	var wear := cell.wear if cell else 0.0
	if item.slot == ItemData.Slot.BACK and _short_of_room(item, int(previous != null) - int(cell != null)):
		return
	if cell:
		inventory.remove_from(inventory.slots.find(cell), 1)
	if previous and not inventory.add_worn(previous, previous_wear):
		inventory.add_worn(item, wear)
		return
	_set_wear(item.slot, item, wear)


## Toglie il pezzo dello slot e lo rimette nello zaino. Zaino pieno = resta indossato; uno zaino si toglie solo se le cose, e lui
## stesso, stanno nelle caselle che restano.
func unwear(slot: ItemData.Slot) -> void:
	var item := equipment.get_item(slot)
	if item and slot == ItemData.Slot.BACK and _short_of_room(null, 1):
		return
	if not item or not inventory.add_worn(item, equipment.wear[slot]):
		return
	_set_wear(slot, null)


## Ripristino dal salvataggio (SaveGame): vestiti (slot → oggetto, e in `worn_wear` slot → usura) e oggetto in mano con la sua
## usura, senza passare dallo zaino.
func restore(worn: Dictionary, item: ItemData, wear := 0.0, worn_wear := {}) -> void:
	for slot: ItemData.Slot in worn:
		_set_wear(slot, worn[slot], worn_wear.get(slot, 0.0))
	held = item
	held_wear = wear if item else 0.0
	model.equip(held)
	held_changed.emit(held)


## Le caselle dello Zaino con `bag` sulla schiena (null = niente).
func room_with(bag: ItemData) -> int:
	return bag.bag_size if bag else _pockets


## Con `bag` sulla schiena, e `more` caselle occupate in più, le cose non ci starebbero: un avviso dice quante caselle liberare.
func _short_of_room(bag: ItemData, more: int) -> bool:
	var over := inventory.used() + more - room_with(bag)
	if over > 0:
		var shown := bag if bag else equipment.get_item(ItemData.Slot.BACK)
		GameEvents.notice.emit(shown.icon, shown.display_name, "Troppe cose: libera prima %s" % ("una casella" if over == 1 else "%d caselle" % over))
	return over > 0


## Equipaggiamento, modello e protezione insieme; con uno zaino anche le caselle.
func _set_wear(slot: ItemData.Slot, item: ItemData, wear := 0.0) -> void:
	if slot == ItemData.Slot.BACK:
		inventory.resize(room_with(item))
	equipment.set_item(slot, item, wear)
	model.set_wear(slot, item)


## Vestiti, livello, rune o effetti a tempo cambiati (PlayerStats): quello che sta sulla vita si copia lì, il resto si legge quando serve.
func _on_stats_changed() -> void:
	health.defense = stats.value(StatModifier.Stat.DEFENSE)
	health.damage_reduction = stats.value(StatModifier.Stat.DAMAGE_REDUCTION)
	update_max_health()


## `grown` = un livello nuovo (main): i suoi punti arrivano pieni. Con un vestito no, o toglierlo e rimetterlo curerebbe.
func update_max_health(grown := false) -> void:
	health.set_max(base_health + stats.value(StatModifier.Stat.MAX_HEALTH), grown)


## La Forza: livello più quello che danno vestiti e arma in mano (`ItemData.power`; un vestito logoro la metà). Un numero solo da
## confrontare con quella consigliata per un luogo (`PlaceData.power`, docs/progression.md → «Equipaggiamento»); non entra nei colpi.
func power() -> int:
	return Progress.level + (held.power if held else 0) + equipment.power()


## Pulsante Attacco: colpisce solo con un'arma in mano. Gli attrezzi colpiscono dal pulsante contestuale.
func can_attack() -> bool:
	return held != null and held.kind == ItemData.Kind.WEAPON and held.action != null


## Un gesto una volta sola, fuori dalla raccolta e dai colpi (galdr, corno, accendere un fuoco): a mani vuote se `bare`,
## `on_impact` arriva a `action.impact_time`. Falso = adesso non può (morto, fermo, a metà di un altro gesto), o una schivata
## l'ha interrotto. `walking` = la clip muove solo busto e braccia: intanto si cammina piano, e dopo l'impatto si è subito liberi.
## `more` (le parole di un urlo) = da `impact_time` in poi, finché risponde vero, l'impatto aspetta.
func play_action(action: ActionData, on_impact: Callable, bare := false, walking := false, more := Callable()) -> bool:
	if _busy or dead or frozen or model.is_striking():
		return false
	_busy = true
	_swing += 1
	_walking = walking
	_looping = walking
	_gesture = action
	var mine := _swing
	if bare:
		model.take(null)
	model.set_action(action)
	model.strike()
	await get_tree().create_timer(action.impact_time).timeout
	while mine == _swing and not dead and more.is_valid() and more.call():
		await get_tree().process_frame
	if mine != _swing:
		return false
	if not dead and on_impact.is_valid():   # chi l'ha chiesto può essere sparito: l'errore lascerebbe il PG bloccato
		on_impact.call()
	if walking:
		await get_tree().create_timer(RECOVER).timeout
		if mine != _swing:
			return false
		model.ease_off()                      # la posa sfuma mentre si è già liberi: attack rimette il gesto dell'arma
	while model.is_striking():
		await get_tree().process_frame
	if bare:
		model.equip(held)
	elif held and held.action and not walking:
		model.set_action(held.action)
	_walking = false
	_looping = false
	_busy = false
	return true


## Lascia a metà il colpo in corso (d'arma o d'attrezzo) o un urlo, per fare `gesture` (un urlo, una cura). Vero = adesso è
## libero di farlo. Lo stesso gesto non si interrompe da sé e una cura si finisce sempre: chi picchietta sul pulsante, magari
## con poca vita, altrimenti la farebbe ricominciare da capo ogni volta.
func break_off(gesture: ActionData) -> bool:
	if dead or frozen or _leaping() or (_busy and not _looping) or (_busy and _walking and _gesture in [gesture, EAT]):
		return false
	if _busy:
		_swing += 1
		_looping = false
		_walking = false
		_busy = false
		model.stop_strike()
		_trail.stop()
		_drop_blow()
		_replace_broken()
		model.equip(held)                     # se aveva un attrezzo in mano torna l'arma
	return true


## Il colpo d'arma in corso non c'è più: niente mira. Se non era ancora arrivato, il prossimo può partire subito.
func _drop_blow() -> void:
	if _aim and (model.held_model() is Bow or model.held_model() is Staff):
		model.held_model().let_down()
	_vanish(false)
	if _aim:
		_blow_wait = 0.0
		if is_instance_valid(_whoosh):
			_whoosh.queue_free()
	_aim = null


## Si gira verso `body` in AIM_TIME.
func face(body: Node3D) -> void:
	face_way(body.global_position - global_position)


func face_way(to: Vector3) -> void:
	if Vector2(to.x, to.z).length_squared() > 0.0001:
		create_tween().tween_property(visual, "rotation:y",
				visual.rotation.y + wrapf(atan2(-to.x, -to.z) - visual.rotation.y, -PI, PI), AIM_TIME)


## Cammina da solo fino ad `at`, anche fermo (`frozen`): le scale di cripte e tumuli. Finisce quando arriva, o dopo `most` secondi.
func lead(at: Vector3, pace := 1.9, most := 3.0) -> void:
	_lead_to = at
	_lead_pace = pace
	var left := most
	while left > 0.0 and _lead_to == at and Vector2(at.x - global_position.x, at.z - global_position.z).length() > 0.12:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	if _lead_to == at:
		_lead_to = Vector3.INF


## Aspetta che abbia finito di camminare da solo.
func led() -> void:
	while _lead_to.is_finite():
		await get_tree().physics_frame


## Il gioco si interrompe (mappa del mondo, un'altra app): via i pulsanti tenuti, che nessuno rilascerà, lo slancio della schivata
## e il gesto a metà (un urlo tenuto uscirebbe nella terra già ferma, spendendo la ricarica).
func halt() -> void:
	release_buttons()
	break_off(null)
	_dodge_left = 0.0
	_shove_left = 0.0
	velocity = Vector3.ZERO


## Libero di cominciare un gesto (galdr, schivata, uso di un oggetto).
func is_free() -> bool:
	return not (_busy or dead or frozen or model.is_striking())


## Colpi d'arma finché `attacking` resta vero (o arriva un altro tocco), il joystick è fermo e il bersaglio resta a tiro. Regola
## unica (docs/gameplay.md → "Bersaglio agganciato"): si attacca sempre il bersaglio agganciato (_attack_target). Dalla partenza
## all'impatto lo segue girandosi e andandogli incontro (_follow_target); se esce di portata la serie si ferma subito e il PG lo
## raggiunge (_chase_dir). All'impatto colpisce tutto il ventaglio davanti (Melee). docs/combat.md → «Colpire senza sprechi».
## Una mossa chiesta (use_move) è il colpo dopo, senza aspettare il ritmo dell'arma; poi la catena riprende da dov'era.
func attack() -> void:
	_strike_after_chase = false
	if not can_attack():
		_attack_pressed = false
	if not can_attack() or _busy or (not _asked and (model.is_striking() or _blow_wait > 0.0)):
		return
	_busy = true
	var weapon := held
	model.set_action(weapon.action)        # un urlo o un boccone appena finito ha lasciato il suo gesto
	var next := func() -> ActionData:      # la catena riprende da dov'era, anche se intanto si è schivato o cambiato nemico
		var links := weapon.action.links()
		_move = _asked
		_blow = _move.action if _move else links[runes.streak % links.size()]
		_attack_pressed = false
		return _blow
	var again := func() -> bool:
		return (attacking or _attack_pressed) and held == weapon and (_asked or not _move_input()) and _worth_a_blow(_wanted(weapon))
	var first: ActionData = next.call()
	_fight = _swing + 1
	if not await _strike_loop(first, _melee_hit.bind(weapon), again, _start_swing.bind(weapon), first.chain_from, _out_of_reach.bind(weapon.attack), next):
		return                                    # interrotto da una schivata: _busy è suo
	_aim = null
	_busy = false
	if _aimed and not _attack_target():
		_attack_pressed = false            # era l'ultimo: un tocco di troppo non dà un colpo all'aria
	_replace_broken()


## Una mossa dell'arma in mano (Giro, Balzo; con l'arco Ventaglio e Balzo indietro): un colpo come gli altri, al posto del prossimo della catena e con la stessa regola
## (si va dal bersaglio, poi si colpisce). A colpo in corso gli prende il posto: subito, o appena arrivato se manca poco
## all'impatto. Un attrezzo si lascia; una schivata, un urlo, un boccone e l'altra mossa si finiscono.
func use_move(move: WeaponMoveData) -> void:
	var fighting := _busy and _swing == _fight
	if moves.fits(move):
		move = moves.now(move)
	if dead or frozen or moves.left(move) > 0.0 or (fighting and _move == move):
		return
	if not moves.fits(move):
		GameEvents.notice.emit(move.icon, move.title, "Serve un'arma in mano")
		return
	_press()
	_asked = move
	if _attack_target():
		_pick_target(_wanted(held))
	if not fighting:
		if _looping and not _walking:
			break_off(move.action)
		return
	if _move or not _aim or _aim_left < LANDS_SOON:
		return                             # ci arriva _strike_loop
	_swing += 1
	_looping = false
	_busy = false
	_trail.stop()
	_drop_blow()
	if _can_strike(_wanted(held)):
		attack()
	else:
		model.stop_strike()


## Il colpo che sta per partire con `weapon`: la mossa chiesta, o quello dell'arma.
func _wanted(weapon: ItemData) -> AttackData:
	return weapon.attack.shaped(_asked.action) if _asked and weapon.attack else weapon.attack


## Un tocco su Attacco o su una mossa: aspetta il momento in cui il colpo può partire.
func _press() -> void:
	_attack_pressed = true
	_press_age = 0.0
	_press_stick = _stick_dir().normalized() if is_inside_tree() else Vector3.ZERO


## A mezz'aria nel Balzo, avanti o indietro: niente lo interrompe finché non atterra.
func _leaping() -> bool:
	return _aim != null and _blow.leap != 0.0


## Parte un colpo dell'arma (`_blow`) dal secondo `from` della clip: mira, scia e fruscio. Il fruscio culmina appena prima
## dell'impatto (ActionData.swing_at); è il movimento, non il colpo: quello lo suona chi lo prende. Una schivata prima lo annulla.
func _start_swing(from: float, weapon: ItemData) -> void:
	var action := _blow
	var foe := _attack_target()
	_aim = weapon.attack.shaped(action) if weapon.attack else null
	_aim_left = action.seconds(from, action.impact_time)
	_aim_time = 0.0
	_step_left = _aim.lunge if _aim else 0.0
	_aimed = foe != null and _can_strike(_aim)
	_leapt_at = foe
	_turning_back = not _move_input() and not _move
	_blow_wait = action.cycle()
	runes.keep_streak()
	if action.leap != 0.0:
		runes.pass_through(_aim_left)
	if action.leap < 0.0:
		_hop(action, from)
	if weapon.bow:
		(model.held_model() as Bow).draw(_aim_left, action.arrows)
		return
	if weapon.staff:
		(model.held_model() as Staff).charge(_aim_left, action.golden)
	_trail.sweep(model, weapon, action, from)
	if action.swing_sound == null:
		return
	var mine := _swing
	await get_tree().create_timer(action.seconds(from, action.swing_at)).timeout
	if mine == _swing and not dead:
		_whoosh = _play_at(action.swing_sound, global_position + Vector3.UP - visual.global_basis.z * 0.6, SWING_VOLUME + (SWING_GOLD if action.golden else 0.0))


## Mentre il colpo parte: si gira verso il bersaglio e gli va incontro fino a `stop_distance` dal suo bordo, al massimo `lunge`
## metri, arrivando all'impatto. Restituisce la velocità sul piano: la muove move_and_slide, quindi corpi e muri lo fermano.
## Nel Balzo è lo stesso passo, lungo e senza limite di velocità; se chi doveva prendere cade prima, scende dov'è.
func _follow_target(delta: float) -> Vector3:
	_aim_left -= delta
	_aim_time += delta
	if _aim_left <= -delta and not _leaping():   # a pochi fps l'impatto arriva dopo: in volo si aspetta
		_aim = null
		return Vector3.ZERO
	var prey := _prey()
	if not prey:
		return _backing()
	var foe := prey.get_parent() as Node3D
	var to := foe.global_position - global_position
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return Vector3.ZERO
	visual.rotation.y = rotate_toward(visual.rotation.y, atan2(-to.x, -to.z), AIM_TURN * delta)
	if _blow.leap < 0.0:
		return _backing()
	var missing := minf(Melee.gap(foe, global_position) - _aim.stop_distance, _step_left)
	if missing <= 0.01:
		return Vector3.ZERO
	var pace := minf(missing / maxf(_aim_left, delta), INF if _leaping() else LUNGE_SPEED)
	_step_left -= pace * delta
	return to.normalized() * pace


## Il Balzo indietro: da che parte si salta via (_hop), finché i piedi sono staccati da terra.
func _backing() -> Vector3:
	return _hop_way if _leaping() and _aim_time > _blow.seconds(0.0, _blow.airborne.x) and _aim_time <= _blow.seconds(0.0, _blow.airborne.y) else Vector3.ZERO


## Parte il Balzo indietro: via dal bersaglio, o più di lato se dietro c'è qualcosa. Più è già lontano meno si salta: atterrando
## deve restare a tiro. Polvere e fruscio quando stacca, polvere quando tocca terra. Col bastone non salta: si fa cenere, e lì ricompare.
func _hop(action: ActionData, from: float) -> void:
	var away := visual.global_basis.z
	var far := -action.leap
	if _leapt_at:
		var foe := _leapt_at.get_parent() as Node3D
		away = ((global_position - foe.global_position) * Vector3(1, 0, 1)).normalized()
		far = clampf(held.attack.reach - Melee.gap(foe, global_position), HOP_LEAST, far)
	var best := -1.0
	for side: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var way := away.rotated(Vector3.UP, side)
		var hit := KinematicCollision3D.new()
		var free := far
		if test_move(global_transform.translated(Vector3.UP * 0.4), way * far, hit) and not Health.of(hit.get_collider()):
			free = hit.get_travel().length()
		if free > best + 0.5:
			best = free
			_hop_way = way * far / action.seconds(action.airborne.x, action.airborne.y)
	var mine := _swing
	for at: float in [action.airborne.x, action.airborne.y]:
		await get_tree().create_timer(action.seconds(from, at)).timeout
		if mine != _swing or dead:
			return
		from = at
		if held.staff:
			_vanish(at == action.airborne.x)
			continue
		if at == action.airborne.x:
			sound_at(DODGE_SOUND, global_position + Vector3.UP * 0.5, -3.0)
		Burst.spawn(get_parent(), global_position + Vector3.UP * 0.12, {count = 12, color = Color(0.55, 0.52, 0.45, 0.45), size = 0.65,
				speed = 2.2, seconds = 0.55, fall = 0.25, radius = 0.25, lift = 0.3})


## Passo di cenere: finché non è in nessun posto non lo si vede e niente lo prende.
func _vanish(gone: bool) -> void:
	if gone == not visual.visible:
		return
	visual.visible = not gone
	health.invulnerable = gone or _shield_left > 0.0
	var at := global_position + Vector3.UP * 0.9
	if gone:
		_ashes = global_position
		sound_at(ASH_STEP, at)
	Burst.spawn(get_parent(), at, {count = 26, color = ASH, end = Color(ASH, 0.01), size = 0.5, speed = 2.4 if gone else 1.5, seconds = 0.75, fall = 0.6,
			radius = 0.5, lift = 0.5, drag = 3.0})
	Burst.spawn(get_parent(), at, {count = 16, color = Color(1.0, 0.6, 0.22), end = Color(0.9, 0.2, 0.05, 0.01), size = 0.09, speed = 3.2, seconds = 0.6,
			fall = 0.8, radius = 0.45, lift = 0.8, drag = 2.5, glow = true})


## Contro chi va il colpo in corso (null = nessuno, o è caduto): il bersaglio agganciato; nel Balzo quello su cui è saltato.
func _prey() -> Health:
	var foe: Variant = _leapt_at if _leaping() else enemy_target   # Variant: può essere appena sparito
	return foe if _aimed and is_instance_valid(foe) and foe.is_alive() else null


## Chi si attacca: il bersaglio agganciato se è vivo; altrimenti il nemico vivo più vicino entro `target_range`,
## che diventa il bersaglio (barra e anello lo seguono). null = nessuno: si colpisce dove si guarda.
func _attack_target() -> Health:
	if is_instance_valid(enemy_target) and enemy_target.is_alive():
		return enemy_target
	var near := _nearest_enemy()
	if near:
		set_enemy_target(near)
	return near


## Il colpo, partendo adesso, arriva al bersaglio agganciato.
func _can_strike(data: AttackData) -> bool:
	var foe := _attack_target()
	if not data or not foe:
		return false
	return _reaches(foe.get_parent() as Node3D, data)


## Il bordo di quel corpo è entro la portata, o ci arriva con una parte del passo se non c'è un muro in mezzo. Chi gli sta
## passando accanto di slancio no: all'impatto sarebbe tre metri più in là. Si aspetta che si fermi, e gli si va dietro.
func _reaches(body: Node3D, data: AttackData) -> bool:
	var far := Melee.gap(body, global_position)
	if held and held.from_afar():
		return far <= data.reach and Bow.clear(self, body)
	if body is Enemy and (body as Enemy).runs_past(global_position):
		return false
	return far <= data.reach or (far <= data.reach + data.lunge * START_SHARE and not Melee.walled(self, body))


## Il bersaglio agganciato è vivo ma il colpo non ci arriva: niente colpi all'aria, ci si va.
func _out_of_reach(data: AttackData) -> bool:
	return data != null and _attack_target() != null and not _can_strike(data)


## Il prossimo colpo di fila ha qualcosa da prendere: il bersaglio a tiro, o senza nemici vicino qualcosa di vivo lì davanti.
func _worth_a_blow(data: AttackData) -> bool:
	return data == null or (_can_strike(data) if _attack_target() else Melee.anything(self, data.reach))


## Impatto dell'arma: danno a chi sta nel ventaglio davanti, poi _landed. Nel Giro ognuno è preso a suo tempo (_whirl).
func _melee_hit(weapon: ItemData) -> void:
	if not weapon.attack:
		return
	var ahead := -visual.global_basis.z
	var locked := _prey()
	if _leaping():
		velocity = Vector3(0.0, velocity.y, 0.0)   # a terra è fermo
	_aim = null                            # il passo finisce qui: se il bersaglio cade non si va verso un altro
	runes.strong = false
	runes.in_move = _move != null
	if weapon.bow:
		_loose(weapon, ahead, locked)
		return
	if weapon.staff:
		if _move:
			_fire_move(weapon, ahead)
		else:
			_cast(weapon, ahead, locked)
		return
	if _blow.whirl > 0.0:
		_whirl(weapon, ahead, locked)
		return
	var hits := _strike(weapon, ahead, locked)
	if locked and Melee.gap(locked.get_parent() as Node3D, global_position) > weapon.attack.shaped(_blow).reach + Melee.SLACK:
		locked = null                      # si è tolto: se ne ha presi, sono altri
	_landed(weapon, hits, ahead, locked)


## La freccia parte: verso il bersaglio, un po' avanti se si muove, o dove guarda; nel Ventaglio con le altre ai lati (Bow.fan). Il
## colpo è di quando arriva (_arrow_hit); arrivate tutte, si conta come uno solo.
func _loose(weapon: ItemData, ahead: Vector3, locked: Health) -> void:
	var bow := model.held_model() as Bow
	var blow := _blow
	var move := _move
	var aims := Bow.fan(self, ahead, locked.get_parent() if locked else null, blow.arrows, weapon.attack.reach)
	sound_at(Bow.LOOSE_SOUND, global_position + Vector3.UP)
	nudge_camera(-ahead, 0.3 if move else 0.12)
	Haptics.tap(0.4 if move else 0.2)
	var shot := {flying = aims.size(), hits = 0}
	for aim: Array in aims:
		var prey: Node3D = aim[0]
		var at: Vector3 = aim[1]
		if prey is CharacterBody3D:
			at += Vector3(prey.velocity.x, 0.0, prey.velocity.z) * global_position.distance_to(at) / weapon.bow.speed
		var share := 1.0 if aim == aims[0] else blow.crowd
		var arrow := bow.loose(self, at, prey, func(foe: Health) -> void:
			shot.hits += 1
			_arrow_hit(foe, weapon, blow, move, share, shot.hits == 1))
		arrow.spare(aims.filter(func(other: Array) -> bool: return other[0] and other != aim).map(func(other: Array) -> Node3D: return other[0]))
		if blow.golden:
			arrow.gild()
		arrow.landed.connect(func(_on_prey: bool) -> void:
			shot.flying -= 1
			if shot.flying == 0:
				var was := runes.in_move
				runes.in_move = move != null
				runes.swung(shot.hits)
				runes.in_move = was
				blow_done.emit(shot.hits))


## Una freccia del PG ha preso `foe`: le stesse rune, spinta, usura e feste di un colpo in mischia. Non ferma l'immagine: chi ha
## tirato è lontano. `share` = quanto del danno; `first` = la prima del tiro ad arrivare: lì la mossa si spende e si vede la runa.
func _arrow_hit(foe: Health, weapon: ItemData, blow: ActionData, move: WeaponMoveData, share: float, first: bool) -> void:
	var was := runes.in_move
	runes.strong = false
	runes.in_move = move != null
	var more := runes.against(foe)
	runes.in_move = was
	var body := foe.get_parent() as Node3D
	var to := body.global_position - global_position
	_striking = weapon
	DamageNumber.strong = runes.strong or blow.golden
	foe.damage(weapon.attack.damage * blow.power * share * runes.weapon_factor() * more, global_position, self)
	DamageNumber.strong = false
	_striking = null
	Melee.stagger(body, Vector3(to.x, 0.0, to.z), blow.weight)
	if runes.strong or (blow.golden and first):
		sound_at(CRIT, body.global_position)
	if move and first:
		moves.spend(move)
		RuneFlash.spawn(get_parent(), body.global_position, move.rune, 1.4)
	if blow.stun > 0.0 and body.has_method(&"daze"):
		body.daze(blow.stun, GOLD)
	use_up(weapon)


## Il fuoco parte dalla brace del bastone: verso il bersaglio, un po' avanti se si muove, o dove guarda. Come per la freccia il colpo è
## di quando arriva; la catena invece va avanti adesso, o il colpo dopo sarebbe ancora lo stesso.
func _cast(weapon: ItemData, ahead: Vector3, locked: Health) -> void:
	var blow := _blow
	var link := runes.streak
	var prey := locked.get_parent() as Node3D if locked else null
	var at := global_position + ahead * weapon.attack.reach
	if prey:
		at = Bow.heart(prey) - Vector3.UP
	if prey is CharacterBody3D:
		at += Vector3(prey.velocity.x, 0.0, prey.velocity.z) * global_position.distance_to(at) / weapon.staff.speed
	var staff := model.held_model() as Staff
	var bolt := staff.cast(blow.golden)
	bolt.prey = prey
	bolt.spare(get_tree().get_nodes_in_group(Targeting.STRANGERS).filter(func(one: Node) -> bool: return one != prey))
	bolt.strike = func(foe: Health) -> void: _as_was(link, _arrow_hit.bind(foe, weapon, blow, null, 1.0, true))
	bolt.popped.connect(func(where: Vector3, caught: Health) -> void: _as_was(link, _scorch.bind(where, caught, weapon, blow)))
	if is_instance_valid(_whoosh):         # se il gioco è andato a scatti il suono è già finito: il fuoco parte lo stesso
		bolt.whoosh = _whoosh
	bolt.launch(self, staff.ember.global_position, at, weapon.staff.speed)
	runes.swung(0)
	nudge_camera(-ahead, 0.3 if blow.golden else 0.1)
	Haptics.tap(0.4 if blow.golden else 0.2)


## Un colpo che arriva da lontano vale com'era la catena quando è partito: intanto è già al prossimo.
func _as_was(link: int, what: Callable) -> void:
	var now := [runes.streak, runes.in_move]
	runes.streak = link
	runes.in_move = false
	what.call()
	runes.streak = now[0]
	runes.in_move = now[1]


## Il dardo è scoppiato in `at`. Chi ha preso in pieno (`caught`) arde, chi gli sta addosso si scotta; quello forte scoppia largo, resta a
## terra un momento e fa ardere tutti.
func _scorch(at: Vector3, caught: Health, weapon: ItemData, blow: ActionData) -> void:
	var fire := weapon.staff
	var strong := blow.golden
	if caught:
		_sound_body(caught)
		_set_alight(caught, weapon)
	sound_at(FIRE_BLAST if strong else IMPACTS[&"staff"], at, IMPACT_VOLUME)
	var near := _fire_wave(at, fire.blast if strong else fire.singe, blow.power * (fire.blast_share if strong else fire.singe_share), weapon, caught, strong)
	if strong:                             # il fuoco che si vede è tutto in FireBlast, grande quanto prende
		nudge_camera(at - global_position, 0.5)
		Melee.hitstop(get_tree(), weapon.attack.hitstop if near > 0 or caught else 0.0)
	if not caught and near > 0:
		use_up(weapon)
	runes.swung(near + (1 if caught else 0))
	blow_done.emit(near + (1 if caught else 0))


## Il fuoco prende chi sta entro `radius` da `at`, tranne `but`: `share` del danno dell'arma, e se `alight` arde. Restituisce quanti.
func _fire_wave(at: Vector3, radius: float, share: float, weapon: ItemData, but: Health, alight: bool) -> int:
	var hits := 0
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		var foe := Health.of(body)
		if foe == null or foe == but or not foe.is_alive() or Targeting.is_stranger(foe) or Melee.gap(body, at) > radius:
			continue
		hits += 1
		_striking = weapon
		DamageNumber.strong = alight
		foe.damage(weapon.attack.damage * share * runes.weapon_factor(), at, self)
		DamageNumber.strong = false
		_striking = null
		if alight:
			_sound_body(foe)
			Melee.stagger(body, (body.global_position - at) * Vector3(1, 0, 1), 0.6)
			_set_alight(foe, weapon)
	return hits


func _set_alight(foe: Health, weapon: ItemData) -> void:
	var fire := weapon.staff
	Burning.light(foe, fire.burns, fire.every, func(who: Health) -> void:
		_striking = weapon
		who.damage(weapon.attack.damage * fire.burn * runes.weapon_factor(), global_position, self)
		_striking = null)


func _blaze(at: Vector3, radius: float) -> void:
	var fire := Blaze.new()
	get_parent().add_child(fire)
	fire.global_position = Vector3(at.x, global_position.y, at.z)
	fire.spread(Vector3.BACK, radius, 360.0, 0.16)


## Le due mosse del bastone (docs/combat.md → «Il Veggente»). Valgono anche senza nessuno davanti: si spendono sempre.
func _fire_move(weapon: ItemData, ahead: Vector3) -> void:
	var blow := _blow
	var move := _move
	(model.held_model() as Staff).flare()
	var hits := 0
	if blow.ring > 0.0:                    # Cerchio di braci
		sound_at(FIRE_RING, global_position)
		RuneFlash.spawn(get_parent(), global_position, move.rune, 1.6)
		hits = _fire_wave(global_position, EmberRing.RADIUS, blow.power, weapon, null, true)
		EmberRing.light(self, ahead, blow.ring, func(foe: Health) -> void:
			_set_alight(foe, weapon)
			if foe.get_parent().has_method(&"slow"):
				foe.get_parent().slow(BURNS_SLOW.x, BURNS_SLOW.y))
	else:                                  # Passo di cenere: scoppia dov'era
		sound_at(FIRE_BLAST, _ashes, IMPACT_VOLUME)
		RuneFlash.spawn(get_parent(), _ashes, move.rune, 1.4)
		hits = _fire_wave(_ashes, weapon.staff.blast, blow.power, weapon, null, true)
		_blaze(_ashes, weapon.staff.blast)
	nudge_camera(ahead, 0.5)
	Haptics.tap(0.6)
	moves.spend(move)
	if hits > 0:
		use_up(weapon)
	runes.swung(hits)
	blow_done.emit(hits)


## Il danno di `_blow` a chi prende, `only` = a quello solo. Restituisce quanti.
func _strike(weapon: ItemData, ahead: Vector3, locked: Health, only: Node = null) -> int:
	_striking = weapon
	_rang = false
	_stopped = 0
	var hits := Melee.hit(self, ahead, runes.sweep(weapon.attack.shaped(_blow)), only, runes.weapon_factor() * (1.0 if _move else _blow.power),
			_share.bind(locked.get_instance_id() if locked else 0), _blow.weight, locked, _blow.golden)
	_striking = null
	return hits


## Il colpo entra in `foe`: si sente adesso. Restituisce quanto fa in più: le rune; una mossa anche il suo danno (così il numero è
## quello dei colpi speciali), e meno a chi non è il bersaglio.
func _share(foe: Health, locked: int) -> float:
	_sound_blow(foe)
	var out := runes.against(foe)
	return out * _blow.power * (1.0 if foe.get_instance_id() == locked else _blow.crowd) if _move else out


## L'arma si sente una volta a fendente, quanti che ne prenda; sotto, di che cosa è fatto ognuno. Se il colpo lo ferma uno scudo
## suona solo quello (Enemy); manichini e vasi hanno il loro suono.
func _sound_blow(foe: Health) -> void:
	var enemy := foe.get_parent() as Enemy
	if enemy == null:
		return
	if enemy.shielded():
		_stopped += 1
		return
	var at := enemy.global_position + Vector3.UP
	if not _rang:
		_rang = true
		sound_at(IMPACTS.get(_family(_striking)), at, IMPACT_VOLUME)
	_sound_body(foe)


## Di che cosa è fatto chi prende il colpo. Se lo ferma uno scudo, suona lo scudo.
func _sound_body(foe: Health) -> void:
	var enemy := foe.get_parent() as Enemy
	if enemy and not enemy.shielded():
		sound_at(enemy.data.body_sound, enemy.global_position + Vector3.UP, BODY_VOLUME)


## Il Giro: da adesso la lama gira in senso orario per `whirl` e prende ognuno quando gli arriva addosso, con un fermo immagine
## breve a testa. Conta da WHIRL_LEAD prima di dove guarda: il bersaglio, davanti, è fra i primi. Una schivata lo lascia lì.
func _whirl(weapon: ItemData, ahead: Vector3, locked: Health) -> void:
	var mine := _swing
	var lasts := _blow.seconds(0.0, _blow.whirl)
	var passed := 0.0
	var caught: Array[Health] = []
	while passed < lasts:
		passed += get_process_delta_time()
		for foe in Melee.around(self, weapon.attack.shaped(_blow).reach):
			var body := foe.get_parent() as Node3D
			var to := body.global_position - global_position
			to.y = 0.0
			if foe in caught or fposmod(WHIRL_LEAD - ahead.signed_angle_to(to, Vector3.UP), TAU) > TAU * passed / lasts:
				continue
			caught.append(foe)
			_strike(weapon, ahead, locked if is_instance_valid(locked) else null, body)
			if caught.size() == 1:
				_landed(weapon, 1, ahead, foe)
			else:
				Melee.hitstop(get_tree(), WHIRL_STOP)
				Haptics.tap(0.4)
		await get_tree().process_frame
		if mine != _swing or dead:
			return
	runes.swung(caught.size())             # a giro finito: il colpo dopo la schivata (Laguz) vale per tutti
	if caught.is_empty():
		_landed(weapon, 0, ahead, null)


## Il colpo è arrivato e ne ha presi `hits`: fermo immagine, suono, spinta della camera, usura. Il peso (ActionData.weight) spinge
## chi lo prende e la camera; il terzo colpo della catena suona e si ferma di più, una mossa e un colpo speciale delle rune ancora
## di più. Una mossa a vuoto non si ricarica.
func _landed(weapon: ItemData, hits: int, ahead: Vector3, foe: Health) -> void:
	var strong := runes.strong or _move != null
	_trail.strong = _blow.golden or (strong and hits > 0)
	if _blow.whirl == 0.0:
		runes.swung(hits)
	blow_done.emit(hits)
	if hits == 0:
		return
	var weight := _blow.weight
	if _blow.whirl > 0.0:
		Melee.hitstop(get_tree(), WHIRL_STOP)
	else:
		Melee.hitstop(get_tree(), weapon.attack.hitstop * (1.8 if strong else (1.4 if _blow.golden else 1.0)))
	if (strong or _blow.golden) and hits > _stopped:
		sound_at(CRIT, global_position + ahead)
	nudge_camera(ahead, maxf(weight * 0.7, 0.8 if strong else 0.0))
	Haptics.tap(maxf(weight * 0.6, 0.7 if strong else 0.15))
	if _blow.golden:
		_show_gold(weapon, foe.get_parent() as Node3D if foe else null, ahead)
		if weapon.attack.embers > 0.0 and not _move:
			EmberPatch.light(self, (foe.get_parent() as Node3D).global_position if foe else global_position + ahead, _burn.bind(weapon))
	if _move:
		moves.spend(_move)
	use_up(weapon)


## Una bruciatura delle braci lasciate da `weapon`: chi ci cade l'ha abbattuto lei.
func _burn(foe: Health, weapon: ItemData) -> void:
	_striking = weapon
	foe.damage(weapon.attack.embers * runes.weapon_factor(), global_position, self)
	_striking = null


## Quello che si vede di un colpo forte: il terzo della catena scintille d'oro da chi lo prende, e con l'ascia la terra spaccata. Le
## mosse la runa a terra, la stessa del pulsante: nel Giro sotto il PG, con l'anello che si apre; nel Balzo sotto il bersaglio, con
## la polvere e le crepe, e lui stordito.
func _show_gold(weapon: ItemData, body: Node3D, ahead: Vector3) -> void:
	var at := body.global_position if body and _blow.whirl == 0.0 else global_position + (ahead if _blow.whirl == 0.0 else Vector3.ZERO)
	if not _move:
		Burst.spawn(get_parent(), at + Vector3.UP * 1.1, {count = 14, color = GOLD, size = 0.13, speed = 5.5, seconds = 0.4, fall = -7.0,
				radius = 0.12, spread = 100.0, drag = 4.0, glow = true})
		if _blow.weight >= 0.8:                # l'ascia arriva fino a terra
			GroundCrack.split(get_parent(), at, ahead, 1.6, 360.0, GOLD)
		return
	RuneFlash.spawn(get_parent(), at, _move.rune, 1.4)
	if _blow.whirl > 0.0:
		SweepRing.spawn(self, weapon.attack.shaped(_blow).reach)
	if _blow.leap > 0.0:
		Burst.spawn(get_parent(), at + Vector3.UP * 0.15, {count = 18, color = Color(0.62, 0.58, 0.5, 0.5), size = 0.75, speed = 5.0,
				seconds = 0.6, fall = 0.2, lift = 0.12, spread = 180.0, drag = 6.0})
		GroundCrack.split(get_parent(), at, ahead, 2.6, 360.0, GOLD)
	if _blow.stun > 0.0 and body and body.has_method(&"daze"):
		body.daze(_blow.stun, GOLD)


func _move_input() -> bool:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down").length_squared() > 0.01


## Tastiera senza Maiusc: si cammina. Il joystick del telefono non passa di qui, lì il passo lo dà quanto lo si spinge.
func _strolling() -> bool:
	return not Input.is_key_pressed(KEY_SHIFT) and MOVE_KEYS.any(Input.is_physical_key_pressed)


## Attrezzo dello zaino (o in mano) per il nodo: della famiglia di `node.tool` e di livello almeno `node.tier`.
## Regola unica: si usa sempre il migliore che si ha, perché sulla roba facile fa prima (ResourceNode.blows,
## docs/balance.md → «Attrezzi»); la durata si paga a colpo del nodo, quindi non si spreca (null = non c'è o manca l'attrezzo).
func tool_for(node: ResourceNode) -> ItemData:
	if not node or not node.tool:
		return null
	var best: ItemData
	for item in _owned_items():
		if item.tool_family == node.tool.tool_family and item.tool_tier >= node.tier \
				and (best == null or item.tool_tier > best.tool_tier):
			best = item
	return best


## Impatto dell'attrezzo sul nodo: un gesto vale uno o più colpi (ResourceNode.blows). Col secondo passo della via di Freyr il
## primo gesto su un nodo intatto ne vale uno in più, se il nodo ne chiede più di ResourceNode.FEWEST; ogni tanto è un colpo
## pieno e li vale tutti.
## Si sente nel telefono; l'ultimo colpo (cade, si spacca) di più, con un fermo immagine e una spinta leggera della camera.
func _use_tool(node, tool: ItemData) -> void:
	if not is_instance_valid(node):
		return
	var blows: int = node.blows(tool) + int(node.whole and node.hits > ResourceNode.FEWEST and Progress.has_step(&"freyr_notch"))
	var full: bool = node.whole and node.hits > blows and _full_blow_due(tool.tool_family)
	var landed := false
	for i in (node.hits if full else blows):
		landed = _harvest(node, tool) or landed
	if not landed:
		return
	if not node.is_queued_for_deletion():
		Haptics.tap(0.2)
		return
	Haptics.tap(0.6)
	nudge_camera(node.global_position - global_position, 0.6 if full else 0.3)
	Melee.hitstop(get_tree(), 0.06 if full else 0.03)
	if full:
		sound_at(CRIT_DRY, node.global_position)
		GameEvents.notice.emit(tool.icon, "Colpo pieno", "Giù in un colpo solo")


## Tocca a un colpo pieno? Stesso materiale e stessa usura dei colpi che risparmia: si guadagna solo tempo, la resa non cambia
## (docs/balance.md → «Attrezzi»). Si contano i nodi intatti, non si tira a sorte: né due di fila né mai.
func _full_blow_due(family: ItemData.ToolFamily) -> bool:
	var every := FULL_BLOW_GOLD if Saga.feats.golden(FULL_BLOW_FEATS[family]) else FULL_BLOW
	var left := mini(_to_full.get(family, _blow_rng.randi_range(every.x, every.y)), every.y) - 1
	_to_full[family] = left if left > 0 else _blow_rng.randi_range(every.x, every.y)
	return left <= 0


## Si ha un attrezzo della famiglia giusta ma di livello troppo basso (es. piccone di pietra sul rame): il migliore
## che si ha (null = il nodo si raccoglie, o non si ha nessun attrezzo di quella famiglia).
func weak_tool_for(node: ResourceNode) -> ItemData:
	if not node or not node.tool or tool_for(node):
		return null
	var best: ItemData
	for item in _owned_items():
		if item.tool_family == node.tool.tool_family and (best == null or item.tool_tier > best.tool_tier):
			best = item
	return best


## Il nodo si può raccogliere adesso: a mano (nessun attrezzo richiesto) o con un attrezzo adatto nello zaino o in mano.
func can_gather(node: ResourceNode) -> bool:
	return node != null and (node.tool == null or tool_for(node) != null)


## Oggetti dello zaino più quello in mano (in mano non è più nello zaino).
func _owned_items() -> Array[ItemData]:
	var out: Array[ItemData] = []
	if held:
		out.append(held)
	for slot in inventory.slots:
		if not slot.is_empty() and slot.item not in out:
			out.append(slot.item)
	return out


## Pulsante contestuale: prende l'attrezzo dallo zaino solo per il gesto, senza toccare `held`
## (l'arma resta quella sul pulsante Attacco), si mette alla distanza su cui il colpo è cotto e colpisce.
## Il materiale entra nello zaino all'impatto; finito il colpo torna in mano l'arma.
func gather() -> void:
	var node := target
	var tool := tool_for(node)
	if _busy or model.is_striking():
		return
	var pressed := _gather_pressed
	_gather_pressed = false
	if not _may_go_on(node) or (not node and _linked):   # tenendo premuto: mai da solo su un altro genere, né su un contenitore
		return
	_set_next(null)
	if node and not node.tool:
		if _has_room(node):
			await _pick_up(node)
			_busy = false   # anche se il gesto si è interrotto per un errore: mai bloccati
		return
	if not node and container:
		await _open_container(container)
		_busy = false
		return
	if not tool:
		var weak := weak_tool_for(node)
		if weak and pressed:     # solo al tocco: tenendo premuto non si ripete
			tool_too_weak.emit(weak)
		return
	if not _has_room(node):
		return
	_busy = true
	_stand_at(node, tool.action.target_offset)    # senza attendere: il gesto parte mentre si gira, senza fermarsi prima

	model.equip(tool)                             # lo scudo si toglie il tempo del gesto: l'attrezzo è a due mani
	var alive: WeakRef = weakref(node)            # la lambda non deve tenere il nodo: sparisce all'ultimo colpo
	# Il primo colpo salta la carica come quelli di fila (chain_from); un tocco a colpo in corso vale come tenere
	# premuto: aggancia il colpo dopo invece di aspettare la fine della clip e ripartire da capo.
	var again := func() -> bool:
		var go: bool = (gathering or _gather_pressed) and not _move_input() and tool in _owned_items() \
				and alive.get_ref() != null and not alive.get_ref().is_queued_for_deletion() and _has_room(alive.get_ref())
		if go:
			_gather_pressed = false
		return go
	if not await _strike_loop(tool.action, _use_tool.bind(node, tool), again, Callable(), tool.action.chain_from):
		return                                    # la schivata ha già rimesso in mano l'arma
	model.equip(held)
	_busy = false


## Raccolta a mano: si china mentre si gira (senza aspettare di essere in posizione, come gli attrezzi)
## e l'oggetto entra nello zaino quando la mano tocca terra. Da lì il joystick o una schivata lasciano il gesto.
func _pick_up(node: ResourceNode) -> void:
	_busy = true
	_swing += 1
	var left := held != null
	var shield := held != null and held.off_hand_scene != null   # la sinistra raccoglie: lo scudo sparisce il tempo del gesto
	var pickup := PICKUP_LEFT if left else PICKUP_RIGHT
	_stand_at(node, pickup.target_offset)
	if shield:
		model.hold_off_hand(null)
	model.set_action(pickup)
	model.set_outline_gap(1.0)
	model.strike()
	_play_at(pickup_body_sound, global_position + Vector3.UP, pickup_body_volume_db)
	node.rustle(pickup.impact_time)
	await get_tree().create_timer(pickup.impact_time).timeout
	if is_instance_valid(node) and not dead:
		var ground: Vector3 = node.global_position
		_play_at($Footsteps.ground_sound(ground), ground, $Footsteps.volume_db + pickup_ground_volume_db)
		_play_at(pickup_bag_sound, global_position + Vector3.UP, pickup_bag_volume_db, pickup_bag_delay)
		if _harvest(node):
			Haptics.tap(0.08)
			_grab(node, left)
	var left_early := await _end_gesture()
	model.set_outline_gap()
	if shield and held and held.off_hand_scene:
		model.hold_off_hand(held.off_hand_scene.instantiate())
	_ready_weapon(left_early)
	_busy = false


## Quello che ha appena preso va in mano e nella borsa; dal punto in cui l'ha strappato volano foglie, erba, terra o neve.
func _grab(node: ResourceNode, left: bool) -> void:
	if not node.is_queued_for_deletion():
		return
	var at := node.global_position
	Handful.take(node, model.hand_l if left else model.hand_r, PALM if left else Vector3.ZERO)
	if Seasons.snow_shown >= Flurry.KICK_FROM:
		Flurry.puff(at + Vector3.UP * 0.05, 9, {speed = 0.9, lift = 1.2, size = 0.18, life = 0.6, spread = 0.18, bits = 0.6})
	else:
		Flurry.puff(at + Vector3.UP * 0.05, 7, {color = SOIL, speed = 0.7, lift = 1.3, size = 0.13, life = 0.5, spread = 0.12, fall = 6.0, bits = 1.0})
	Litter.toss(Litter.Kind.LEAF if node.stump else Litter.Kind.BLADE, at + Vector3.UP * 0.25, 9 if node.stump or node.drop.id == &"res_fiber_base" else 4,
			at.y, {spread = Vector3(0.3, 0.2, 0.3) if node.stump else 0.15})


## Aspetta la fine del gesto in corso, dopo il suo impatto. `leavable` = il joystick o una schivata in attesa lo lasciano prima:
## la posa sfuma mentre si è già liberi (vero = è andata così).
func _end_gesture(leavable := true) -> bool:
	while model.is_striking():
		if leavable and (_move_input() or (_dodge_asked > 0.0 and _dodge_asked >= dodge_left())):
			model.stop_strike()
			_stop_glide()
			return true
		await get_tree().process_frame
	return false


## Rimette il gesto dell'arma in mano. Dopo un gesto lasciato prima (`fading`) aspetta che la posa sia sfumata: cambiarlo
## subito farebbe saltare la dissolvenza sulla clip dell'arma. Chi colpisce intanto non aspetta: attack lo rimette da sé.
func _ready_weapon(fading: bool) -> void:
	if fading:
		var mine := _swing
		await get_tree().create_timer(model.strike_fadeout()).timeout
		if mine != _swing or _busy:
			return
	if held and held.action:
		model.set_action(held.action)


## Contenitore: si gira verso di lui, si china (gesto di raccolta) e quando la mano arriva a terra si apre il pannello. Un baule
## ancora chiuso, un sacco o una porta prima vogliono un po' di lavoro (`_work_on`).
## Da lì, su un cadavere, un baule o una porta, il joystick lascia il gesto; una stazione lo finisce.
func _open_container(loot: LootContainer) -> void:
	if loot.locked:
		_chosen_container = null
		gathering = false
		_gather_pressed = false
		loot.refused.emit()
		GameEvents.notice.emit(LOCKED, "Chiuso a chiave", loot.locked)
		return
	var work := loot.work_left()
	var direct := loot is Interactable and (loot as Interactable).direct   # sgabello, scala: niente gesto, il movimento lo fa chi risponde
	if direct and work <= 0.0:
		_chosen_container = null
		container_opened.emit(loot)
		return
	_busy = true
	_swing += 1
	velocity = Vector3.ZERO
	gathering = false
	_gather_pressed = false
	var to: Vector3 = (loot.get_parent() as Node3D).global_position - global_position
	to.y = 0.0
	if to.length_squared() > 0.0001:
		create_tween().tween_property(visual, "rotation:y",
				visual.rotation.y + wrapf(atan2(-to.x, -to.z) - visual.rotation.y, -PI, PI), 0.2)
	# Stazione (banco, fucina): mani avanti all'altezza del piano, a mani vuote (l'oggetto in mano torna dopo);
	# cadaveri, bauli e orto: si china come per raccogliere.
	var station := loot.get_parent() is CraftingStation and not (loot.get_parent() as CraftingStation).kneel
	var pickup := STATION_USE if station else (PICKUP_LEFT if held else PICKUP_RIGHT)
	if work > 0.0:
		pickup = loot.gesture if loot.gesture else DOOR_PUSH if loot is Interactable else (WORK_LOW if loot.low else WORK_HIGH)
	if direct:
		_chosen_container = null
		if await _work_on(loot, work, null):
			container_opened.emit(loot)
		_busy = false
		return
	if station or work > 0.0:
		model.take(null)
	if station or (work > 0.0 and not loot is Interactable):
		_step_to_station(loot.get_parent())
	model.set_action(pickup)
	model.strike()
	_play_at(pickup_body_sound, global_position + Vector3.UP, pickup_body_volume_db)
	var open := true
	if work > 0.0:
		open = await _work_on(loot, work, pickup)
	else:
		await get_tree().create_timer(pickup.impact_time).timeout
	# Fermo = intanto si è aperta la mappa del mondo: il pannello uscirebbe lì sopra e spegnerebbe il 3D del plastico.
	if open and is_instance_valid(loot) and not dead and can_process():
		_dodge_asked = 0.0         # chiesta prima che si aprisse il pannello: non parte lì sotto
		loot.open()
		container_opened.emit(loot)
	_chosen_container = null   # scelta usata: poi tornano i nodi vicini (per riaprirlo, un altro tocco)
	var left_early := not open or await _end_gesture(not station)
	if station:
		model.equip(held)
	else:
		if work > 0.0:
			model.take(held)
		_ready_weapon(left_early)
	_busy = false


## Armeggia finché l'anello non è pieno (vero). Il joystick, una schivata, Attacco, un pannello aperto o un colpo preso glielo
## fanno lasciare, e la volta dopo si ricomincia da capo.
func _work_on(loot: LootContainer, seconds: float, gesture: ActionData) -> bool:
	_struck = false
	work_started.emit(loot, seconds)
	loot.strained.emit(seconds)
	var loops := gesture != null and gesture.chain_at > 0.0   # senza, la clip va avanti da sola (porta)
	var spent := 0.0
	var clip := 0.0
	while spent < seconds:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		spent += delta
		clip += delta * (gesture.speed if gesture else 1.0)
		if loops and clip >= gesture.chain_at:
			clip = gesture.chain_from
			model.chain_strike(clip)
		if _struck or dead or frozen or not can_process() or get_viewport().disable_3d or not is_instance_valid(loot) \
				or (spent > HANDS_ON and (_move_input() or attacking or _attack_pressed)) or (_dodge_asked > 0.0 and _dodge_asked >= dodge_left()):
			if gesture:
				model.stop_strike()
				_stop_glide()
			work_ended.emit(false)
			return false
	if loops:
		model.chain_strike(gesture.chain_at)              # fatto: da qui la clip torna in piedi
	work_ended.emit(true)
	return true


## Stazione aperta da lontano: il PG va (scivolando, mentre il gesto parte) a STATION_GAP dal bordo della sua
## collisione, lungo la linea verso il centro, così le mani arrivano sul piano. Già più vicino: resta dov'è.
## Se la stazione ha `Reach` (box spento con la misura del modello: la collisione è più piccola, docs/gameplay.md →
## «Mai bloccati nella base») si misura da quello.
func _step_to_station(station: Node3D) -> void:
	var shape := station.get_node_or_null(^"Reach") as CollisionShape3D
	for child in station.get_children() if not shape else []:
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			shape = child
			break
	if not shape:
		return
	var half: Vector3 = (shape.shape as BoxShape3D).size / 2.0
	var center := shape.global_transform.origin
	var local := shape.global_transform.affine_inverse() * global_position
	var flat := Vector2(local.x, local.z)
	if flat.length_squared() < 0.0001:
		return
	var dir := flat.normalized()
	var edge := minf(half.x / maxf(absf(dir.x), 0.001), half.z / maxf(absf(dir.y), 0.001))   # dal centro al bordo
	var far := flat.length() - (edge + STATION_GAP)
	if far <= 0.02:
		return
	var to := center - global_position
	to.y = 0.0
	var stand := global_position + to.normalized() * far
	var duration := clampf(far / 2.5, 0.15, 0.35)
	_stop_glide()
	_glide_speed = far / duration * 0.5
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glide = tween
	tween.tween_property(self, "global_position", stand, duration)
	tween.tween_callback(func(): _glide_speed = 0.0)


## Usarlo adesso serve a qualcosa: una cura quando manca vita, un cibo caldo col gelo
## addosso, un cibo con un effetto a tempo (sempre).
func can_use_now(item: ItemData) -> bool:
	if not item or not item.can_use() or dead or not inventory.has_item(item):
		return false
	if item.heal > 0.0 and (_cure_wait > 0.0 or fasting or Hearth.oaths.forbids(&"heal")):
		return false
	return (item.heal > 0.0 and health.health + health.mending() < health.limit()) or (item.thaw > 0.0 and health.frost > 0.0) or not item.buffs.is_empty()


## Perché adesso non si può usare, per chi ha toccato lo slot (vuota = si può).
func why_not(item: ItemData) -> String:
	if can_use_now(item):
		return ""
	if not inventory.has_item(item):
		return "Non ne hai più"
	if item.heal > 0.0 and Hearth.oaths.forbids(&"heal"):
		return "Hai giurato di non curarti finché non torni"
	if item.heal > 0.0 and fasting:
		return "Col braciere del digiuno acceso non cura"
	if item.heal > 0.0 and _cure_wait > 0.0:
		return "Un'altra cura fra %d s" % ceili(_cure_wait)
	return "La vita è già piena" if health.health >= health.limit() else "Ti stai già curando: la vita sta tornando"


## Usa dallo Zaino o dagli slot rapidi. Cibo, unguenti e bende vogliono un attimo (EAT, mezzo secondo
## camminando piano): il pezzo si toglie e cura quando il gesto arriva, una schivata prima lo annulla. Falso = non si può, e un
## avviso dice perché.
func use_item(item: ItemData) -> bool:
	var refusal := why_not(item)
	if refusal != "":
		if not dead:
			GameEvents.notice.emit(item.icon, item.display_name, refusal)
		return false
	if not break_off(EAT):
		return false
	play_action(EAT, _consume.bind(item), false, true)
	return true


## Il gesto è arrivato: il gelo si scioglie prima della cura, così la vita risale anche nella parte liberata.
func _consume(item: ItemData) -> void:
	if not can_use_now(item):
		return
	inventory.remove_item(item)
	health.frost -= item.thaw
	sound_at(DRINK_SOUND if item.is_drink else EAT_SOUND if item.is_food else SALVE_SOUND, global_position + Vector3.UP, -4.0)
	if item.heal > 0.0:
		if _hunted(INF):
			_cure_wait = CURE_EVERY
			cured.emit(_cure_wait)
		health.mend(_healing(item.heal), item.heal_time)
		Motes.over(self, HEALING if not item.is_food else EMBER, Vector3.UP * 0.8, Vector3(0.28, 0.6, 0.28), maxf(item.heal_time, 0.8))
	if not item.buffs.is_empty():
		stats.add_buff(&"food", item.display_name, item.icon, item.buffs, Saga.feats.buff_time(item))
	GameEvents.used.emit(item)


## Secondi che mancano alla prossima cura (0 = può adesso).
func cure_left() -> float:
	return _cure_wait


## Vita resa subito (rune), col numero verde sopra la testa. Cibo e cure la rendono man mano (`Health.mend`, scelta dell'utente
## del 2026-12-24); da sola non torna mai (sua, del 2026-12-22).
func cure(amount: float) -> void:
	var before := health.health
	health.heal(_healing(amount))
	if health.health - before >= 1.0:
		_show_healed(health.health - before)


func _healing(amount: float) -> float:
	return runes.healing(amount * stats.factor(StatModifier.Stat.HEALING))


func _show_healed(amount: float) -> void:
	DamageNumber.heal(get_parent(), global_position + Vector3.UP * 2.3, amount)


## Suono usa e getta nel mondo, bus SFX (galdr, rune, colpi pesanti).
func sound_at(stream: AudioStream, at: Vector3, volume_db := 0.0) -> void:
	_play_at(stream, at, volume_db)


## Suono usa e getta in un punto del mondo, bus SFX (come i colpi di ResourceNode).
func _play_at(stream: AudioStream, at: Vector3, volume_db: float, delay := 0.0) -> AudioStreamPlayer3D:
	if stream == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.unit_size = 6.0                      # la camera sta a ~14 m
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = at
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(p.play)
	else:
		p.play()
		p.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)   # parte adesso: da solo aspetterebbe il prossimo passo di fisica (33 ms a 30 FPS)
	return p


## Si mette in 0,2–0,45 s (in proporzione alla distanza, con uscita dolce) dove il gesto è cotto: il nodo finisce in `offset` (x, z) rispetto al personaggio.
func _stand_at(node: ResourceNode, target_offset: Vector2) -> void:
	velocity = Vector3.ZERO
	var to := node.global_position - global_position
	var offset := Vector3(target_offset.x, 0.0, target_offset.y)
	# Distanza tollerante: se è già quasi alla distanza giusta non si sposta (5 cm più vicino, 12 più lontano),
	# altrimenti va solo fino al bordo della fascia
	var reach := offset.length()
	var current := Vector2(to.x, to.z).length()
	offset *= clampf(current, reach - 0.05, reach + 0.12) / reach
	var yaw := atan2(-to.x, -to.z) - atan2(-offset.x, -offset.z)
	var stand := node.global_position - offset.rotated(Vector3.UP, yaw)
	stand.y = global_position.y
	var turn := visual.rotation.y + wrapf(yaw - visual.rotation.y, -PI, PI)
	var distance := global_position.distance_to(stand)
	var duration := clampf(distance / 2.5, 0.2, 0.45)
	_stop_glide()
	_glide_speed = distance / duration * 0.5
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glide = tween
	tween.tween_property(self, "global_position", stand, duration)
	tween.tween_property(visual, "rotation:y", turn, duration)
	tween.chain().tween_callback(func() -> void: _glide_speed = 0.0)


## Il gesto è stato lasciato: la scivolata verso il suo punto non deve più tirare il PG indietro.
func _stop_glide() -> void:
	if _glide:
		_glide.kill()
		_glide = null
	_glide_speed = 0.0


## Colpi di fila: a ogni colpo chiama on_swing(secondo della clip da cui parte), se c'è, alla partenza e on_impact all'impatto;
## se again() è ancora vero, a `chain_at` il colpo riparte da `chain_from` sfumando (ActionData), così il gesto è continuo e non
## torna in posa. Dopo l'impatto il joystick interrompe subito: il colpo sfuma e si cammina.
## `start` = secondo della clip da cui parte il primo colpo (0 = da capo). `leave` (armi) = dopo l'impatto lascia subito il gesto,
## es. il bersaglio è uscito di portata; con un'arma lo lascia anche chi preme ancora Attacco a serie finita.
## `next` (armi) = che colpo della catena viene dopo; senza, si ripete `item`.
func _strike_loop(item: ActionData, on_impact: Callable, again: Callable, on_swing := Callable(), start := 0.0, leave := Callable(), next := Callable()) -> bool:
	_swing += 1
	_looping = true
	var mine := _swing
	var time := start
	if on_swing.is_valid():
		on_swing.call(start)
	if model.is_striking():          # una mossa al posto del colpo in corso: riparte dalla sua posa
		model.chain_strike(start, item)
	else:
		model.strike(start, item)
	while true:
		var chained := item.chain_at > 0.0   # senza punto di ripresa il colpo finisce e riparte da capo
		var restart_at := maxf(item.chain_at if chained else item.clip.length, item.impact_time)
		await get_tree().create_timer(item.seconds(time, item.impact_time)).timeout
		if mine != _swing:
			return false
		if dead:                     # caduto prima dell'impatto: il colpo non arriva
			break
		on_impact.call()
		if item.whirl > 0.0:         # il giro si finisce
			await get_tree().create_timer(item.seconds(0.0, item.whirl)).timeout
			if mine != _swing:
				return false
		var stop := await _wait_unless_moving(item.seconds(maxf(item.impact_time + item.whirl, time), restart_at), leave)
		if mine != _swing:
			return false
		var go: bool = not stop and not dead and again.call()
		# Arma: un tocco nella coda del gesto continua la catena da lì, invece di scattare alla posa di partenza e rientrare.
		var tail := item.seconds(restart_at, item.clip.length) - item.fade_out if next.is_valid() and not stop else 0.0
		while tail > 0.0 and not go:
			await get_tree().process_frame
			if mine != _swing:
				return false
			go = not dead and again.call()
			if not go and (dead or _asked or _move_input() or leave.call()):
				break
			tail -= get_process_delta_time()
		if not go:
			break
		if next.is_valid():
			item = next.call()
		if on_swing.is_valid():
			on_swing.call(item.chain_from if chained else 0.0)
		if chained:
			time = item.chain_from
			model.chain_strike(time, item)
		else:
			while model.is_striking():
				await get_tree().process_frame
				if mine != _swing:
					return false
			time = 0.0
			model.strike(0.0, item)
	while model.is_striking():
		if _move_input() or (leave.is_valid() and (leave.call() or attacking or _attack_pressed)):
			model.stop_strike()      # si muove mentre ripone l'attrezzo: la posa sfuma e riparte subito
			break
		await get_tree().process_frame
		if mine != _swing:
			return false
	_looping = false
	return true


func _can_dodge() -> bool:
	return not dead and not frozen and _dodge_wait <= 0.0 and _vigor >= 1.0 and (not _busy or _looping) and not _leaping()


## Serve adesso: può partire subito.
func can_dodge() -> bool:
	return _can_dodge() and not get_viewport().disable_3d


## Secondi che mancano alla prossima schivata.
func dodge_left() -> float:
	return maxf(_dodge_wait, (1.0 - _vigor) * _vigor_back())


## Tacche di vigore che restano (0–VIGOR), compreso il pezzo di quella che sta tornando.
func vigor() -> float:
	return _vigor


func _vigor_back() -> float:
	return runes.dodge_wait(VIGOR_BACK)


## Schivata: capriola verso il joystick (fermo = dove si esce dal colpo in arrivo, se no via dal bersaglio agganciato o dove
## guarda), DODGE_SAFE secondi senza danni.
## Interrompe un colpo d'arma o d'attrezzo (il suo impatto non arriva più), un urlo o un boccone; una raccolta da terra solo
## dopo la presa. Chiesta quando non si può resta in attesa DODGE_MEMORY secondi (_physics_process).
## Costa una tacca di vigore: chi rotola di continuo resta senza e deve aspettare; un colpo schivato davvero la rende (_on_avoided).
func dodge() -> void:
	if dead or frozen:
		return
	if not _can_dodge():
		_dodge_asked = DODGE_MEMORY
		if (1.0 - _vigor) * _vigor_back() > DODGE_MEMORY:
			out_of_vigor.emit()
		return
	_dodge_asked = 0.0
	_shove_left = 0.0
	_stop_glide()
	_trail.stop()
	_drop_blow()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cam := get_viewport().get_camera_3d()
	_dodge_dir = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, cam.global_rotation.y if cam else 0.0).normalized()
	var striker := Enemy.next_striker()
	if _dodge_dir == Vector3.ZERO and striker:
		_dodge_dir = striker.way_out()
	if _dodge_dir == Vector3.ZERO and is_instance_valid(enemy_target) and enemy_target.is_alive():
		_dodge_dir = global_position - (enemy_target.get_parent() as Node3D).global_position
		_dodge_dir.y = 0.0
		_dodge_dir = _dodge_dir.normalized()
	if _dodge_dir == Vector3.ZERO:
		_dodge_dir = -visual.global_basis.z
	_swing += 1
	_looping = false
	_walking = false
	var mine := _swing
	_busy = true
	_dodge_left = DODGE_TIME
	_dodge_counts = DODGE_COUNTS
	_dodge_from = global_position
	_slipped = false
	_dodge_wait = runes.dodge_wait(DODGE_EVERY)
	_vigor -= 1.0
	runes.dodged()
	dodged.emit(_dodge_wait)
	visual.rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	sound_at(DODGE_SOUND, global_position + Vector3.UP * 0.5, -3.0)
	if not $Footsteps.in_snow:         # nella neve la alza il solco (Footsteps)
		Burst.spawn(get_parent(), global_position + Vector3.UP * 0.12, {count = 10, color = Color(0.55, 0.52, 0.45, 0.4), size = 0.6,
				speed = 1.3, seconds = 0.55, fall = 0.25, radius = 0.3, lift = 0.4})
	if model.is_striking():
		model.stop_strike()
	_replace_broken()
	model.equip(held)                 # se aveva un attrezzo in mano torna l'arma
	model.set_action(DODGE)
	model.strike()
	var left_early := false
	while model.is_striking():         # finito lo spostamento la coda della clip si lascia, se il giocatore vuole già altro
		if mine == _swing and _dodge_left <= 0.001 and (_move_input() or attacking or _attack_pressed):
			model.stop_strike()
			left_early = true
			break
		await get_tree().process_frame
	if mine == _swing:
		_ready_weapon(left_early)
		_busy = false


## Attende `seconds` (tempo di gioco); true se nel frattempo il joystick si è mosso o `leave` dice di lasciar perdere. Una mossa
## chiesta non aspetta la fine: dopo SETTLE tocca a lei.
func _wait_unless_moving(seconds: float, leave := Callable()) -> bool:
	var passed := 0.0
	while passed < seconds and not (_asked and passed >= SETTLE):
		if not _asked and (_move_input() or (leave.is_valid() and leave.call())):
			return true
		await get_tree().process_frame
		passed += get_process_delta_time()
	return false


## Impatto dell'attrezzo (`tool` null = a mano): il materiale entra nello zaino, l'attrezzo si consuma; all'ultimo colpo
## il nodo non è più il bersaglio. Un pezzo in più a caso con la statistica GATHER_BONUS (solo con l'attrezzo, e se ci sta).
## Zaino riempito mentre il gesto partiva: il colpo non conta e il nodo resta com'è, così non si perde niente.
## `node` senza tipo: può essere sparito prima dell'impatto, e un parametro ResourceNode rifiuta un oggetto già tolto.
## Vero = il colpo ha dato qualcosa.
func _harvest(node, tool: ItemData = null) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not _has_room(node):
		return false
	if gathering:
		if not _linked:
			_linked = true
			_link_drop = node.drop
			_link_by_hand = node.tool == null
		_link_node = node.get_instance_id()
	var given: Dictionary[ItemData, int] = node.yield_per_hit()
	if tool and randf() < stats.value(StatModifier.Stat.GATHER_BONUS):
		var more := given.duplicate()
		more[node.drop] += 1
		if inventory.can_add_all(more):
			given = more
	node.hit(global_position)
	for item in given:
		gather_item(item, given[item])
	Homestead.on_plant_picked(node, self)
	use_up(tool)
	if node.is_queued_for_deletion():
		if node.tool:
			target = null
			target_changed.emit(null)
		else:
			_update_target()  # a mano: passa subito al prossimo a portata, così il pulsante resta premuto e si continua
	return true


## Raccogli tenuto premuto: dopo la prima raccolta continua da solo su quello che si prende a mano e sui nodi uguali a quello
## da cui è partito. Un albero o una roccia nuovi mai nella base, dove niente ricresce: lì serve un'altra pressione.
func _may_go_on(node: ResourceNode) -> bool:
	return not node or not _linked or not node.tool or node.get_instance_id() == _link_node or (_same_kind(node) and not _in_base())


func _same_kind(node: ResourceNode) -> bool:
	return node.drop == _link_drop and (node.tool == null) == _link_by_hand


func _in_base() -> bool:
	var map := get_tree().get_first_node_in_group(&"game_map") as GameMap
	return map != null and map.persistent


## Raccogli tenuto premuto, joystick fermo e niente a portata: direzione verso il prossimo nodo uguale (ZERO = sta fermo),
## come _chase_dir verso un nemico. Quando arriva a portata lo raccoglie gather(). Appena qualcosa lo ferma serve
## una pressione nuova.
func _gather_dir(delta: float) -> Vector3:
	if not gathering or not _linked or _link_over:
		return Vector3.ZERO
	if _move_input():
		_end_link()
		return Vector3.ZERO
	if target and _may_go_on(target):
		if not inventory.can_add_all(target.yield_per_hit()) or not can_gather(target):
			_end_link()
		return Vector3.ZERO
	if not _next or _next.is_queued_for_deletion():
		_set_next(_find_next())
	if not _next or not can_gather(_next) or _hunted() or not _has_room(_next):
		_end_link()
		return Vector3.ZERO
	var distance := _flat_distance(_next)
	if distance < _next_near - 0.05:
		_next_near = distance
		_next_stall = 0.0
	else:
		_next_stall += delta
		if _next_stall >= GATHER_STUCK:
			_end_link()
			return Vector3.ZERO
	var to := _next.global_position - global_position
	to.y = 0.0
	return to.normalized()


func _end_link() -> void:
	_link_over = true
	_set_next(null)


## Il nodo uguale più vicino entro GATHER_WALK che si può raccogliere adesso (null = nessuno), mai verso l'uscita della mappa.
func _find_next() -> ResourceNode:
	var map := get_tree().get_first_node_in_group(&"game_map") as GameMap
	if GATHER_WALK <= 0.0 or (not _link_by_hand and map and map.persistent):
		return null
	var edge := map.get_node_or_null(^"MapEdge") as MapEdge if map else null
	var best: ResourceNode
	var best_distance := GATHER_WALK
	for node in _nodes_in(GATHER_WALK, 128):
		var at := node.global_position
		if not _same_kind(node) or not can_gather(node) or (edge and maxf(absf(at.x), absf(at.z)) > edge.exit_at - EDGE_MARGIN):
			continue
		var distance := _flat_distance(node)
		if distance <= best_distance:
			best = node
			best_distance = distance
	return best


func _set_next(node: ResourceNode) -> void:
	if node == null and _next == null:
		return
	_next = node
	_next_near = INF
	_next_stall = 0.0
	_show_gather_ring()


## L'anello chiaro: sul nodo verso cui cammina da solo, altrimenti su quello a portata.
func _show_gather_ring() -> void:
	var node := _next if _next else target
	var by_hand := node != null and node.tool == null
	_gather_ring.follow_body(node, 0.0 if not node else TargetRing.diameter_of_model(node) if by_hand else TargetRing.diameter_around(node))


## Un nemico dà la caccia, colpisce o marcia entro tanti metri (INF = è ancora in uno scontro).
func _hunted(within := GATHER_DANGER) -> bool:
	for body in get_tree().get_nodes_in_group(Targeting.GROUP):
		var enemy := body as Enemy
		if enemy and enemy.after_player() and _flat_distance(enemy) <= within:
			return true
	return false


## Mette nello zaino e avvisa la notifica «Raccolto». Quello che non ci sta non si perde: finisce in un sacchetto ai piedi
## (DeathSacks.spill), con l'avviso; restituisce quanti pezzi.
func gather_item(item: ItemData, quantity: int) -> int:
	var leftover := inventory.add_item(item, quantity)
	if quantity > leftover:
		gathered.emit(item, quantity - leftover)
		GameEvents.gathered.emit(item, quantity - leftover)
	if leftover > 0:
		DeathSacks.spill(self, item, leftover)
		GameEvents.notice.emit(item.icon, "Zaino pieno", "%d %s a terra, accanto a te" % [leftover, item.display_name])
	return leftover


## Quello che dà un colpo entra tutto nello zaino. No = avviso «Zaino pieno» (uno ogni FULL_NOTICE secondi) e niente colpo:
## dato a metà, il resto andrebbe perso.
func _has_room(node: ResourceNode) -> bool:
	if inventory.can_add_all(node.yield_per_hit()):
		return true
	if _since_full >= FULL_NOTICE:
		_since_full = 0.0
		GameEvents.notice.emit(null, "Zaino pieno", "")
	return false


## Aggancia un bersaglio: `chosen` = scelto col tocco (non lo cambia la vicinanza). null = torna alla vicinanza.
func set_enemy_target(health: Health, chosen := false) -> void:
	_target_chosen = chosen and health != null
	if health == enemy_target:
		return
	enemy_target = health
	_ring.follow(health)
	enemy_target_changed.emit(health)


## Scelto col tocco: resta finché è entro `lose_range`. Altrimenti il nemico vivo più vicino entro `target_range`;
## si cambia solo se l'altro è più vicino di TARGET_SWITCH_GAP (niente sfarfallio tra due vicini), e quello attuale
## resta anche a vita zero finché nessun altro è più vicino. Mentre si attacca un bersaglio vivo la vicinanza
## non lo cambia (il passo dell'auto-mira lo farebbe saltare tra due vicini).
func _update_enemy_target() -> void:
	if not is_instance_valid(enemy_target):
		enemy_target = null            # sparito senza passare da cadavere: chi lo legge non deve trovare un nodo già tolto
	var stranger := enemy_target != null and Targeting.is_stranger(enemy_target)   # un viandante: si tiene solo se scelto col tocco…
	if enemy_target and (not is_instance_valid(enemy_target) or enemy_target.is_queued_for_deletion() \
			or not (enemy_target.get_parent().is_in_group(Targeting.GROUP) or (stranger and _target_chosen))):   # cadavere di un nemico: non è più un bersaglio
		set_enemy_target(null)
	if enemy_target and _target_chosen:
		if _distance_to(enemy_target) <= lose_range and not (stranger and _nearest_enemy()):   # …e lascia il posto a un nemico vero
			return
		set_enemy_target(null)
	var near := _nearest_enemy()
	if enemy_target and enemy_target.harmless and (not near or not near.harmless):
		set_enemy_target(near)         # il manichino lascia il posto a un nemico vero, e a mani nude non si aggancia
		return
	if enemy_target and enemy_target.is_alive() and (attacking or _busy or _chasing) \
			and _distance_to(enemy_target) <= (SIGHT + 1.0 if _chasing else _aim_range()):   # visto da lontano: ci sta andando
		return
	if enemy_target and near != enemy_target and _distance_to(enemy_target) <= _aim_range() \
			and (not near or _distance_to(near) > _distance_to(enemy_target) - TARGET_SWITCH_GAP):
		return
	set_enemy_target(near)


## Entro quanti metri un nemico si aggancia da solo: con un'arma che arriva più lontano, fin dove arriva.
func _aim_range() -> float:
	return maxf(target_range, held.attack.reach) if can_attack() and held.attack else target_range


## Il nemico vivo più vicino entro `_aim_range` (gruppo `targets`: niente query fisiche, che a 7 m
## si riempirebbero di alberi e sassi). Un manichino (`Health.harmless`) viene dopo qualunque nemico, e solo con un'arma in mano.
func _nearest_enemy() -> Health:
	var best: Health
	var within := _aim_range()
	var best_distance := within
	for body in get_tree().get_nodes_in_group(Targeting.GROUP):
		var health := Health.of(body)
		if not health or not health.is_alive() or (health.harmless and (not can_attack() or (best and not best.harmless))):
			continue
		var distance := _distance_to(health)
		if distance <= best_distance or (distance <= within and best and best.harmless and not health.harmless):
			best = health
			best_distance = distance
	return best


## Avvicinamento: con il bersaglio (_attack_target) fuori tiro, Attacco (anche una pressione sola) fa camminare il PG verso di
## lui; appena è a tiro il colpo parte, nello stesso tick. Il tocco vince sul joystick com'era in quel momento: correndogli incontro o
## di lato ci va lo stesso. Lo annulla solo un movimento fatto dopo, che non va verso il bersaglio. Direzione sul piano (ZERO =
## niente avvicinamento).
func _chase_dir() -> Vector3:
	var was_chasing := _chasing
	_chasing = false
	if not was_chasing:
		_chase_stall = 0.0
	if not can_attack():
		_attack_pressed = false            # un tocco a mani vuote non resta in attesa di un'arma
		return Vector3.ZERO
	if not (attacking or _attack_pressed) or held.attack == null:
		return Vector3.ZERO
	if not _attack_target() and _attack_pressed:
		set_enemy_target(_seen_enemy())
	var blow := _wanted(held)
	if not _attack_target():
		if _asked and not Melee.anything(self, blow.reach):
			GameEvents.notice.emit(_asked.icon, _asked.title, "Nessun nemico a tiro")
			_attack_pressed = false
		return Vector3.ZERO
	_pick_target(blow)
	if _can_strike(blow):
		_strike_after_chase = _strike_after_chase or (was_chasing and _attack_pressed)
		return Vector3.ZERO
	var to := (enemy_target.get_parent() as Node3D).global_position - global_position
	to.y = 0.0
	to = to.normalized()
	var stick := _stick_dir().normalized()
	if stick == Vector3.ZERO:
		_press_stick = Vector3.ZERO        # lasciato: se torna a muoversi altrove è un ripensamento
	elif not _attack_pressed or (stick.dot(to) < TOWARDS and stick.dot(_press_stick) < SAME_WAY):
		_attack_pressed = false
		return Vector3.ZERO
	if was_chasing and Vector2(_step.x, _step.z).length() < 0.3 * get_physics_process_delta_time():
		_chase_stall += get_physics_process_delta_time()
	else:
		_chase_stall = 0.0
	if _chase_stall > PRESS_MEMORY or _press_age > PRESS_LASTS:   # un muro in mezzo: il tocco si dimentica, tenendo premuto insiste
		_attack_pressed = false
		if not attacking or stick != Vector3.ZERO:
			return Vector3.ZERO
	_chasing = true
	return to


## Il nemico vivo più vicino fra `target_range` e SIGHT che il giocatore vede: dentro lo schermo, non dietro un muro, non uno che
## dorme (sembra morto) né un manichino. null = nessuno.
func _seen_enemy() -> Health:
	var cam := get_viewport().get_camera_3d()
	var best: Health
	var best_distance := SIGHT
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		var foe := Health.of(body)
		if not foe or not foe.is_alive() or foe.harmless or body.get(&"asleep") == true or _distance_to(foe) > best_distance:
			continue
		if (cam and not cam.is_position_in_frustum(body.global_position + Vector3.UP * 0.5)) or Melee.walled(self, body):
			continue
		best = foe
		best_distance = _distance_to(foe)
	return best


## Quale nemico prende questo colpo, se nessuno è stato scelto col tocco: quello verso cui punta il joystick, fra chi è a tiro; a
## joystick fermo resta quello agganciato, tranne se è lontano e un altro è già addosso. L'anello lo segue sempre.
func _pick_target(data: AttackData) -> void:
	if _target_chosen:
		return
	var stick := _stick_dir().normalized()
	if stick == Vector3.ZERO and _can_strike(data):
		return
	var best: Health
	var best_score := 0.5 if stick != Vector3.ZERO else -INF
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		var foe := Health.of(body)
		if not foe or not foe.is_alive() or (foe.harmless and not enemy_target.harmless):
			continue
		if not _reaches(body, data):
			continue
		var to := body.global_position - global_position
		to.y = 0.0
		var score := stick.dot(to.normalized()) + (0.05 if foe == enemy_target else 0.0) if stick != Vector3.ZERO else -Melee.gap(body, global_position)
		if score > best_score:
			best = foe
			best_score = score
	if best:
		set_enemy_target(best)


## Il colpo appena partito si annulla: il joystick, prima fermo, si è mosso entro SECOND_THOUGHTS.
func _think_again() -> void:
	_swing += 1
	_looping = false
	_busy = false
	model.stop_strike()
	_trail.stop()
	_drop_blow()
	_replace_broken()


## Il joystick nel mondo, girato con la camera (ZERO = fermo).
func _stick_dir() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cam := get_viewport().get_camera_3d()
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, cam.global_rotation.y if cam else 0.0)


## Il colpo può partire adesso: bersaglio a tiro, oppure nessuno vicino e un tocco (uno solo, dove guarda) o qualcosa da rompere.
func _may_strike() -> bool:
	if not can_attack() or (_blow_wait > 0.0 and not _asked):
		return false
	var blow := _wanted(held)
	if _attack_target():
		return blow == null or _can_strike(blow)
	return (_attack_pressed and not _asked) or _worth_a_blow(blow)


func _distance_to(health: Health) -> float:
	var to := (health.get_parent() as Node3D).global_position - global_position
	to.y = 0.0
	return to.length()


## Scudo d'ingresso: `seconds` senza danni, con il guscio che sfuma nell'ultimo secondo. Il tempo scorre solo col PG
## attivo: durante la schermata di caricamento resta fermo. Senza fine (`INF`) è una scena che lo tiene al sicuro: il guscio non si vede.
func shield(seconds := shield_time) -> void:
	_shield_left = seconds
	health.invulnerable = seconds > 0.0
	_shield.visible = seconds > 0.0 and is_finite(seconds)


func _physics_process(delta: float) -> void:
	_update_enemy_target()
	if _shield_left > 0.0:
		_shield_left -= delta
		(_shield.mesh.material as ShaderMaterial).set_shader_parameter(&"fade", clampf(_shield_left, 0.0, 1.0))
		if _shield_left <= 0.0:
			shield(0.0)
	_dodge_wait = maxf(_dodge_wait - delta, 0.0)
	if _dodge_left <= 0.0:
		_vigor = minf(_vigor + delta / _vigor_back(), VIGOR)
	if _cure_wait > 0.0:               # finito lo scontro non c'è più niente da aspettare
		_cure_wait = maxf(_cure_wait - delta, 0.0) if _hunted(INF) else 0.0
		if _cure_wait <= 0.0:
			cured.emit(0.0)
	_dodge_counts -= delta
	if _dodge_left > 0.0:
		_dodge_left -= delta
		health.invulnerable = _shield_left > 0.0 or _dodge_left > DODGE_TIME - DODGE_SAFE
	if _dodge_asked > 0.0:
		_dodge_asked = 0.0 if frozen or get_viewport().disable_3d else _dodge_asked - (0.0 if _leaping() else delta)   # con un pannello davanti si dimentica, in volo aspetta
		if _dodge_asked > 0.0 and _can_dodge():
			dodge()
	_since_full += delta
	var chase := Vector3.ZERO
	_blow_wait = maxf(_blow_wait - delta, 0.0)
	if not _busy:
		_press_age += delta
	if not _busy and not dead and not frozen:
		_update_target()
		chase = _chase_dir()
		if gathering and not _asked and (_gather_pressed or not _move_input()):
			gather()
		elif chase == Vector3.ZERO and (attacking or _attack_pressed or _strike_after_chase) and (_attack_pressed or not _move_input()) \
				and _may_strike():
			attack()
		if not _busy and chase == Vector3.ZERO:
			chase = _gather_dir(delta)
	if _aim and _turning_back and _aim_time < SECOND_THOUGHTS and _move_input():
		_think_again()
	var follow := _follow_target(delta) if _aim else Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0.0, input.y)
	if not _walking and _strolling():
		dir *= model.body.walk_speed / speed
	var stuck: bool = model.is_striking() or _busy
	var on_lead := _lead_to.is_finite() and not dead
	if ((model.is_striking() or _busy) and not _walking) or dead or frozen:
		dir = Vector3.ZERO
		if dead or (frozen and not on_lead):
			velocity.x = 0
			velocity.z = 0
	var cam := get_viewport().get_camera_3d()
	if cam:
		dir = dir.rotated(Vector3.UP, cam.global_rotation.y)
	if chase != Vector3.ZERO and not model.is_striking():
		dir = chase
	if on_lead:
		dir = ((_lead_to - global_position) * Vector3(1.0, 0.0, 1.0)).normalized() * _lead_pace / (speed * stats.factor(StatModifier.Stat.MOVE_SPEED))
	else:
		dir = _along(dir, delta)

	var target := dir * speed * stats.factor(StatModifier.Stat.MOVE_SPEED) * (WALKING_PACE if _walking else 1.0)
	if _shove_left > 0.0 and not dead:
		_shove_left = maxf(_shove_left - delta, 0.0)
		target = _shove * _shove_left / SHOVE_TIME
		velocity.x = target.x
		velocity.z = target.z
		dir = Vector3.ZERO
	elif _dodge_left > 0.0 and not dead:
		target = _dodge_dir * DODGE_SPEED
		velocity.x = target.x
		velocity.z = target.z
	elif follow != Vector3.ZERO or _leaping():
		target = follow
		velocity.x = target.x
		velocity.z = target.z
	elif _was_busy and not stuck and target.length() * PUSH_OFF > Vector2(velocity.x, velocity.z).length():
		velocity.x = target.x * PUSH_OFF
		velocity.z = target.z * PUSH_OFF
	_was_busy = stuck
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var before := global_position
	_pace = Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	_step = global_position - before
	if is_on_floor_only() and _pace > 0.5 and _step.length() < _pace * delta * 0.05:
		position.y += UNPIN
	model.set_move_speed(0.0 if _shove_left > 0.0 else maxf(Vector2(velocity.x, velocity.z).length(), _glide_speed))

	if dir.length_squared() > 0.01:
		var yaw := atan2(-dir.x, -dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


## Joystick contro la roccia: si va lungo il muro tenendo il passo, invece di strisciare piano dove piega, e attorno a un ingombro piccolo
## (pilastro, masso, stipite, tronco) dal lato più corto. Dritto contro un muro, o in un angolo, ci si ferma.
func _along(dir: Vector3, delta: float) -> Vector3:
	_round_left -= delta
	if dir == Vector3.ZERO or not is_on_wall():
		return dir
	var faces: Array[Vector3] = []
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		for k in hit.get_collision_count():
			var face := hit.get_normal(k) * Vector3(1.0, 0.0, 1.0)
			if face.length() > 0.7 and face.dot(dir) < 0.0 and not faces.any(face.normalized().is_equal_approx):
				faces.append(face.normalized())
	if faces.is_empty():
		return dir
	var push := dir.length()
	var way := dir
	var out := Vector3.ZERO
	for face in faces:
		way -= face * minf(way.dot(face), 0.0)
		out += face
	out = out.normalized()
	if faces.any(func(face: Vector3) -> bool: return way.dot(face) < -0.01):
		way = Vector3.ZERO                 # un angolo: da nessuna delle due parti
	var share := way.length() / push
	var hold := out * push * (0.1 if faces.size() == 1 else -0.05)     # resta appoggiato (se no un tick sì e uno no ripartirebbe contro il muro); fra due pareti si stacca
	if share > GLANCE.y:
		velocity.x = way.x / (share * push) * _pace        # il muro lo gira, non lo frena: dove due pareti si toccano Godot azzera la velocità
		velocity.z = way.z / (share * push) * _pace
		return way / share - hold
	var side := Vector3(-out.z, 0.0, out.x)
	if _round_left <= 0.0:
		_round_left = ROUND_EVERY
		_round = _way_round(dir / push, side, _round if _round else (1.0 if side.dot(way) > 0.0 else -1.0))
	if _round:
		return side * _round * push - hold
	return way / share * smoothstep(GLANCE.x, GLANCE.y, share) - hold if share > GLANCE.x else dir


## Da che parte, lungo il muro `side`, si torna ad andare verso `ahead`: la più vicina, a pari distanza `first`. 0 = da nessuna.
func _way_round(ahead: Vector3, side: Vector3, first: float) -> float:
	for far in ROUND:
		for hand: float in [first, -first]:
			var aside := side * hand * far
			if not test_move(global_transform, aside) and not test_move(global_transform.translated(aside), ahead * 0.7):
				return hand
	return 0.0


## La fisica muove il corpo 60 volte al secondo: sopra i 60 fps il modello resterebbe fermo un fotogramma su due
## mentre la camera scorre (PG che vibra, poco nitido). Tra un tick e l'altro il modello percorre l'ultimo passo.
func _process(_delta: float) -> void:
	visual.position = -_step * (1.0 - Engine.get_physics_interpolation_fraction())
	RenderingServer.global_shader_parameter_set(&"player_pos", visual.global_position)   # erba e felci si scostano


## Il più vicino a portata. Quello attuale resta finché non si allontana di TARGET_KEEP_MARGIN oltre `reach` e
## nessun altro è più vicino di TARGET_SWITCH_GAP: al bordo della portata il pulsante Raccogli non sfarfalla
## (nascondendosi perdeva il tocco).
func _update_target() -> void:
	var best: ResourceNode
	var best_distance := INF
	for node in _nodes_in(reach):
		var distance := global_position.distance_squared_to(node.global_position)
		if not can_gather(node):
			distance += 10000.0      # troppo duro: bersaglio (per l'avviso) solo se non c'è niente da raccogliere
		elif not _may_go_on(node):
			distance += 5000.0       # tenendo premuto non lo tocca: prima quello che può continuare a raccogliere
		if distance < best_distance:
			best = node
			best_distance = distance
	if best != target and target != null and is_instance_valid(target) and not target.is_queued_for_deletion() \
			and can_gather(target) and _may_go_on(target) and sqrt(best_distance) > global_position.distance_to(target.global_position) - TARGET_SWITCH_GAP \
			and target in _nodes_in(reach + TARGET_KEEP_MARGIN):
		best = target
	var loot := _nearest_container()
	if best and loot:   # tutti e due a portata: vince il nodo, ma solo se adesso dà qualcosa (zaino pieno, attrezzo debole)
		if can_gather(best) and inventory.can_add_all(best.yield_per_hit()):
			loot = null
		else:
			best = null
	if _chosen_container and (not is_instance_valid(_chosen_container) \
			or not _chosen_container.get_parent().is_in_group(LootContainer.GROUP) \
			or _flat_distance(_chosen_container.get_parent()) > lose_range):
		_chosen_container = null    # svuotato, sparito o lasciato indietro
	if _chosen_container and _flat_distance(_chosen_container.get_parent()) <= container_reach:
		best = null
		loot = _chosen_container
	var offered := best != null or loot != null
	if best != target or loot != container or offered != _offered:
		_offered = offered
		target = best
		container = loot
		_loot_ring.follow_body(loot.get_parent() as Node3D if loot else null)
		_show_gather_ring()
		target_changed.emit(target)
	_gather_ring.dimmed = _next == null and target != null and not can_gather(target)


## Contenitore toccato o cliccato: da ora il pulsante contestuale apre lui, anche con oggetti più vicini.
func choose_container(loot: LootContainer) -> void:
	_chosen_container = loot
	_update_target()


func _flat_distance(body: Node3D) -> float:
	var to := body.global_position - global_position
	return Vector2(to.x, to.z).length()


## Il contenitore più vicino entro `container_reach` (gruppo `containers`: pochi, niente query fisiche).
func _nearest_container() -> LootContainer:
	var best: LootContainer
	var best_distance := container_reach
	for body: Node3D in get_tree().get_nodes_in_group(LootContainer.GROUP):
		var to := body.global_position - global_position
		var distance := Vector2(to.x, to.z).length()
		if distance <= best_distance:
			best = LootContainer.of(body)
			best_distance = distance
	return best


## Nodi risorsa raccoglibili entro `radius` dal personaggio. Interroga la fisica invece di usare un Area3D:
## con Jolt le aree non vedono i corpi statici (alberi, rocce).
func _nodes_in(radius: float, most := 16) -> Array[ResourceNode]:
	if not _reach_query.shape:
		_reach_query.shape = SphereShape3D.new()
		_reach_query.exclude = [get_rid()]
	(_reach_query.shape as SphereShape3D).radius = radius
	_reach_query.transform = Transform3D(Basis(), global_position + Vector3(0.0, 0.9, 0.0))
	var nodes: Array[ResourceNode] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(_reach_query, most):
		var node := hit.collider as ResourceNode
		if node and not node.is_queued_for_deletion() and (can_gather(node) or weak_tool_for(node)):
			nodes.append(node)
	return nodes
