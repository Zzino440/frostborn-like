class_name Enemy
extends CharacterBody3D
## Nemico a dati (EnemyData): vede il PG, lo insegue, morde, torna al suo punto se si allontana troppo; morto
## resta a terra come contenitore del bottino (LootContainer) e sparisce quando è vuoto. docs/gameplay.md →
## «Primo mostro: lupo e pressione».
## Movimento: inseguimento diretto con move_and_slide (niente navmesh: bosco aperto, muri costruiti a runtime);
## se urta qualcosa e resta fermo (masso, sperone, tronco) lo aggira lungo il bordo, sempre dallo stesso lato (`_detour`).
## Stato: enum nello script (7 stati; WANDER solo con `wander_radius` > 0, MARCH solo dopo `march_to`). L'altezza viene dal terreno (Terrain3D), non dalla gravità:
## la collisione del terreno esiste solo attorno al PG. Animazioni: l'AnimationPlayer del modello, una clip per stato.
## Più di un attacco (forti, umani, re): `EnemyData.moves`, portate avanti da EnemyMoves; senza mosse resta il morso di sempre.

signal state_changed                   ## morto, bottino preso, sparito: GameMap aggiorna il salvataggio
signal struck(what: Node3D, damage: float)   ## in marcia (`march_to`): un suo colpo è arrivato sulla meta o su chi gli sbarra la strada

enum State { IDLE, CHASE, ATTACK, RETURN, DEAD, WANDER, MARCH }   # i nuovi in fondo: le prove usano gli int

@export var data: EnemyData
@export var attack_clip: Animation     ## clip del morso cotta a parte (bake_wolf_bite.gd)
@export var clips: AnimationLibrary    ## clip per un modello che non ne ha (draugr: pacchetti Human sul profilo umanoide)
@export var clip_idle := &"wolf_idle"
@export var clip_run := &"wolf_run_fight_forward"
@export var clip_walk := &"wolf_walk_fight_forward"
@export var clip_dead := &"wolf_dead"
@export var clip_dash := &""           ## carica (EnemyMoveData.Shape.CHARGE); vuoto = `clip_run`
@export var dash_clip_speed := 0.0     ## m/s a cui i piedi di `clip_dash` non scivolano; 0 = va a occhio, come la corsa
@export var fury: Animation            ## gesto con cui passa di fase (EnemyData.phases); vuoto = solo il verso
@export var dead_drop := 0.1            ## la clip di morte (Meshy) lascia il fianco 10–14 cm sopra il terreno: il modello scende di tanto
@export var claws := false             ## colpisce a mano aperta: dietro le dita restano tre graffi, non il soffio di un pugno (BlowTrail)
@export var clip_idle_call := &"wolf_idle1"   ## da fermo ogni tanto, col suono `EnemyData.idle_sound` (ululato)
@export var hit_fx: PackedScene        ## particelle a ogni colpo (ciuffo di pelo), nel genitore verso chi colpisce
@export var wake_range := 40.0         ## oltre questi metri dal PG, da fermo, non fa nulla
@export var return_speed := 0.3        ## frazione di `speed` tornando al suo punto (cammina)
@export var run_clip_speed := 4.4      ## m/s a cui i piedi di `clip_run` non scivolano (misurati sulla clip)
@export var walk_clip_speed := 0.9     ## idem per `clip_walk`: la clip gira a velocità vera ÷ questa
## Secondi delle clip in cui le zampe toccano terra (`EnemyData.step_sound`), misurati sull'altezza delle dita.
## Corsa al galoppo: un colpo per coppia di zampe, non uno per zampa (sarebbe un rullo).
@export var run_step_times: PackedFloat32Array = [0.0, 0.27]
@export var walk_step_times: PackedFloat32Array = [0.22, 0.52, 0.87, 1.1]
@export var step_volume_db := -14.0
@export var turn_speed := 10.0
@export var flash_strength := 0.8
@export var hit_volume_db := 0.0
## Vagare a riposo (draugr): cammina piano verso punti a caso entro tanti metri dal suo punto, con pause in `clip_idle`.
## 0 = resta fermo (lupo).
@export var wander_radius := 0.0
@export var wander_pause := Vector2(3.0, 7.0)   ## secondi di pausa tra un tratto e l'altro (a caso nell'intervallo)
@export var wander_speed := 0.25               ## frazione di `speed` vagando
@export var asleep := false                    ## non vede niente finché non lo si sveglia (`wake`) o colpisce: morti nelle nicchie, re nel sarcofago
@export var might := 1.0                       ## moltiplica vita e danni (piani del tumulo senza fondo, prove): da dare prima di metterlo nella scena
@export var spoils := true                     ## morto lascia il bottino; falso = cade e sparisce da sé (assalto: paga il baule)
## Come finisce (Passing). `remains` = si sgretola e lascia questo mucchietto (non morti); vuoto = resta il corpo.
@export var remains: PackedScene
@export var ash := Color(0.21, 0.19, 0.165)     ## colore della polvere in cui si disfa (lineare)
@export var spark := Color(0.25, 0.6, 1.0, 0.0)  ## la luce che lo teneva in piedi, sul filo che si consuma (alfa = quanta)

const ATTACK_CLIP := &"enemy/attack"
const MAP_CLOSED := preload("res://data/map_icons/map_icon_corpse.tres")
const MAP_OPENED := preload("res://data/map_icons/map_icon_corpse_opened.tres")
const STRONG_ON_MAP := 1.25            ## la sagoma dei forti sulla minimappa, più grande
const ARROW := preload("res://game/systems/combat/projectile.gd")
const EDGE_PROBE := 0.5                ## quanto avanti prova la strada seguendo un bordo (m)
const EDGE_RADIUS := 0.5               ## raggio con cui piega verso il bordo quando lo perde: gira gli spigoli (m)
const EDGE_MAX := 20.0                 ## metri lungo un bordo, poi riparte dritto e al prossimo urto prova dall'altro lato
const EDGE_EVERY := 4                  ## passi fra una prova della strada e l'altra: in mezzo tiene la direzione (a 3 m/s sono 20 cm)
const FLOOR_Y := 0.6                   ## normale più verticale di così = suolo, non un ostacolo
const LIFTED := 0.3                    ## un passo lungo si prova alzati di tanto (m): da terra ci si fermerebbe alla prima gobba, e il muro dietro non si vedrebbe
const WANDER_GIVE_UP := 8.0              ## secondi massimi per un tratto: se non arriva (ostacolo) si ferma lì
const PUSH_SNAP := 1.35                ## la spinta parte più svelta e si spegne prima, stessa strada: uno strattone, non una scivolata
const PUSH_STOP := 26.0                ## quanto in fretta si ferma chi è stato spinto (m/s ogni secondo)
const FLEE_FOR := 1.6                    ## secondi in cui indietreggia al massimo: poi si pianta e tira, anche col PG addosso…
const STAND_FOR := 4.0                   ## …per tanto, prima di potersi allontanare ancora (senza, correva via per sempre)
const FLEE_MARGIN := 1.5                 ## chi tiene la distanza smette di scappare solo quando è tanto oltre il suo minimo (m)
const MIST := Color(0.7, 0.88, 0.96, 0.5)   ## la nebbia da cui salta fuori una bestia chiamata (`come_when_called`)…
const MIST_HIDES := 0.22                 ## …e secondi in cui la copre
const RISE_DEPTH := 1.9                  ## metri sotto terra da cui si alza chi esce dal suolo (`rise`)
const AURA_SEEN := 18.0                  ## metri dal PG entro cui si disegna il cerchio di freddo
const AURA_TICK := 0.5
const RING_RIM := 0.86                   ## il filo di TargetRing sta a questa quota del raggio
const CROWD := 2                         ## quanti colpiscono il PG insieme: chi arriva dopo aspetta il suo turno (`_waits_turn`)
const WAIT_AT := 3.0                     ## metri dal PG a cui gli gira attorno chi aspetta
const WAIT_FAR := 3.8                    ## più lontano di così si avvicina e basta
const WAIT_PACE := 0.45                  ## a che passo (frazione di `speed`)
const REAGGRO_MARGIN := 3.0              ## tornando riattacca solo se il PG è almeno così dentro il territorio (niente avanti e indietro sul bordo)
const SIEGE := &"siege"                  ## corpi che chi marcia può abbattere: muri e porte della base durante un assalto
const MARCH_SIGHT := 6.0                 ## in marcia si gira contro il PG se gli arriva così vicino (m)…
const MARCH_LOSE := 1.5                  ## …e riprende la strada quando è tante volte più lontano
const MARCH_GRUDGE := 4.0                ## secondi in cui cerca chi l'ha colpito, anche da più lontano
const MARCH_REACH := 1.9                 ## metri dalla meta a cui si ferma e la prende a colpi
const MARCH_SHOT := 8.0                  ## idem chi tira, se la vede
const MARCH_BARRED := 0.4                ## secondi fermo contro un pezzo prima di colpirlo
## Contraccolpo del modello, via da chi colpisce (docs/combat.md → «Chi prende il colpo»): gradi per `EnemyData.Rank`. È solo
## disegno: non ferma, non ritarda e non annulla niente.
const RECOIL_DEG: PackedFloat32Array = [12.0, 6.0, 4.0, 2.0]
const RECOIL_OUT := 0.04
const RECOIL_BACK := 0.16
const FLASH_HOLD := 0.05                 ## secondi in cui il lampo resta pieno (due fotogrammi scarsi a 30 FPS)…
const FLASH_FADE := 0.16                 ## …e in cui si spegne
const HIT_FX := &"enemy_hit_fx"          ## gruppo degli effetti di colpo vivi: al massimo MAX_HIT_FX insieme
const MAX_HIT_FX := 4
const KILL_STOP := 0.03                  ## fermo immagine quando il PG abbatte un nemico comune (s)
## I colpi in mischia (docs/combat.md → «I colpi dei nemici»): portata = fin dove arriva davvero la punta (`AttackData.reach`),
## più un passo avanti (`AttackData.lunge`) che chiude lo spazio prima dell'impatto.
const PREY_BODY := 0.3                   ## raggio del PG: chi è colpito si misura dal bordo, chi colpisce dal centro
const LOCK := 0.16                       ## negli ultimi secondi prima dell'impatto non si gira più: chi si sposta adesso è fuori
const SNAP := 0.2                        ## un gesto più svelto del tempo che ha si carica piano, ma gli ultimi secondi vanno come sono: il colpo resta secco
const WINDOW := 2.4                      ## schivato un suo colpo, secondi in cui non ne può cominciare un altro (l'anello d'oro ai piedi). Un re no
const OPEN := Color(1.0, 0.76, 0.34)
## Non si impara a memoria (docs/combat.md → «Nemici meno a memoria»): si guarda il lampo, non si conta.
const PACE := Vector2(0.5, 1.4)          ## la pausa fra un attacco e l'altro, ogni volta diversa: fra tanto e tanto della sua
const HELD_ODDS := 0.3                   ## quante volte un colpo in mischia resta trattenuto…
const HELD_FOR := Vector2(0.25, 0.5)     ## …e di quanti secondi
const POUNCE := 0.15                     ## un re che ti vede curarti non aspetta la sua pausa: attacca fra tanto (s)
const LUNGE_FROM := 0.35                 ## da quanto prima dell'impatto fa il passo avanti
const LUNGE_SPEED := 4.5
const GRAZE := 0.15                      ## il passo si ferma quando la punta entra di tanto nel PG
const TURN_MAX := 8.5                    ## rad/s: più svelto di così il giro è uno scatto
const FACING := 1.0                      ## rad: più storto di così prima si gira, poi colpisce
const FOLLOW_AFTER := 0.3                ## secondi dopo l'ultimo impatto in cui, se il PG se n'è andato, riparte
const BESIDE := 0.45                     ## metri oltre la distanza del colpo entro cui resta addosso: entra a una misura, esce a un'altra
const SETTLE := 0.3                      ## secondi prima del colpo dopo in cui smette di girare attorno e si volta verso il PG
const PERSONAL := 0.55                   ## metri di aria fra un nemico e l'altro (oltre i due corpi)
const SLIP := 0.7                        ## secondi in cui, prima di colpire, si scosta dal compagno che ha addosso
const SQUEEZED := 0.35                   ## da quanta poca aria (`_elbow_room`) si scosta
const CROWD_EVERY := 6                   ## passi per cui vale l'ultimo conto dei vicini (`_elbow_room`): dieci volte al secondo
const GLANCE_EVERY := 10                 ## passi fra uno scatto e l'altro della clip di chi non è inquadrato (`_animate`)…
const UNSEEN := 5.0                      ## …cioè è oltre il bordo dello schermo di tanti metri: l'ombra col sole basso è lunga
const BODY_STAYS := 2.6                  ## secondi in cui resta a terra chi non lascia bottino
const LYING := 0.8                       ## mezza lunghezza di un corpo disteso (m)
const LANDS := 0.53                      ## parte della clip di morte a cui il fianco tocca terra
const SLIDE := 1.25                      ## metri di cui il colpo mortale lo fa scivolare sulla neve (la metà sul resto, meno se è grosso)…
const SLIDE_ON := 0.55                   ## …e secondi in cui scivola ancora dopo aver toccato terra
const FURROW_EVERY := 0.28               ## metri fra un pezzo e l'altro del solco che lascia
const BIG_GIRTH := 0.6                   ## corpo più largo di così (m): orme da orso
const SHOUTS := 0.38                   ## secondo in cui esplode un gesto di furia che non lo dice da sé (l'urlo degli umani)
const BACK := 0.3                      ## secondi di sfumatura da un gesto finito al fermo
const ROLL_LASTS := 0.5                ## secondi della capriola in cui si sposta: gli stessi del PG (Player.DODGE_TIME)
const ON_FROM_BLOW := 0.26               ## secondi di sfumatura da un gesto all'altro: dal pugno a terra non si torna dritti di scatto
const TREMBLES := 1.1                    ## quanto trema la camera a un suo colpo che spacca la terra, per metro di corpo
const SHAKEN := 16.0

static var _striking: Dictionary[int, bool] = {}   ## chi sta colpendo il PG (id dell'istanza)
static var _view: Array[Plane] = []    ## i lati dell'inquadratura, letti una volta per tutti…
static var _view_at := -1              ## …a questo passo

var state := State.IDLE
var home := Vector3.ZERO               ## punto di partenza (dal salvataggio: la chiave del nemico)
var gone := false                      ## cadavere svuotato: sta sparendo
var truce := false                     ## non se la prende più col PG (assalto finito: se ne va)
var ford := Callable()                 ## (da, a) → fin dove si va dritti senza finire in un canale, INF = fino alla meta (BarrowRoom.way)
var march_sight := MARCH_SIGHT         ## in marcia: quanto vicino deve arrivargli il PG perché lasci la strada (m)
var hurt_by_player := false            ## il PG l'ha colpito almeno una volta: abbatterlo è anche merito suo

var _player: Node3D                    ## la sua preda: il PG, o un viandante (`turn_on`)
var _rival := false                    ## la preda non è il PG
var _terrain: Terrain3D
var _anim: AnimationPlayer
var _cooldown := 0.0
var _bite_time := -1.0                 ## secondi dall'inizio del morso in corso (sotto zero = nessuno)
var _impacts: Array[float] = []        ## impatti del morso che devono ancora arrivare
var _last_impact := 0.0
var _loading := 1.0                    ## velocità della clip mentre carica…
var _crisp := SNAP                     ## …fino a tanti secondi dal colpo
var _sign: BlowSign                    ## il lampo di chi sta per colpire
var _trail: BlowTrail                  ## la scia dell'arma, del pugno o della zampa
var _gestures: Dictionary[EnemyMoveData, Array] = {}   ## mossa → i suoi gesti, da fare a turno: [clip dell'AnimationPlayer, secondo dell'impatto]
var _turns: Dictionary[EnemyMoveData, int] = {}        ## a che gesto è arrivata ognuna
var _fury_due := false                 ## ha passato una soglia: s'infuria appena ha le mani libere (`_hunt`)
var _step_left := 0.0                  ## metri di passo avanti rimasti a questo colpo
var _beside := false                   ## è alla distanza del colpo
var _slip_left := SLIP
var _elbows := Vector3.ZERO            ## l'ultimo `_elbow_room`…
var _elbows_at := -CROWD_EVERY         ## …e il passo in cui l'ha contato
var _jerky := false                    ## fuori dallo schermo e senza niente da fare: la clip va a scatti (`_animate`)…
var _glance_in := 0                    ## …passi al prossimo…
var _unshown := 0.0                    ## …e secondi di clip che deve ancora fare
var _girth := 0.35                     ## raggio del corpo (collisione)
var _call_in := 0.0                    ## secondi al prossimo verso da fermo
var shade: Material:                   ## quello che porta addosso anche senza lampo: nei tumuli la sua ombra stesa a terra (BarrowLight)
	set(value):
		if value == shade:
			return
		var worn := shade
		shade = value
		_overlay.next_pass = value
		for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if mesh.material_overlay == worn:       # chi porta altro, un lampo o la terra del sarcofago, la prende quando finisce
				mesh.material_overlay = value
var _overlay := ShaderMaterial.new()
var _flash: Tween
var _recoil := Quaternion.IDENTITY     ## contraccolpo del modello, nello spazio del corpo
var _recoiling: Tween
var _steps: AudioStreamPlayer3D
var _step_clip := &""                  ## clip e posizione al tick prima, per vedere quando passa un appoggio
var _step_pos := 0.0
var _skeleton: Skeleton3D
var _soles := PackedInt32Array()       ## ossa delle dita: dove lascia le orme
var _cues: Array = []                  ## gli istanti segnati nella clip che sta suonando (`_play_cues`)
var _cue_clip := ""
var _cue_pos := 0.0
var _ending: Tween                     ## si sta sgretolando
var _lies := Vector3.ZERO              ## da morto: quanto più in là del nodo sta il corpo (è lì che si posa sul terreno)
var _rest_basis: Basis                 ## rotazione del modello in piano (com'è nella scena)
var _tilt := Quaternion.IDENTITY       ## inclinazione del corpo sul pendio, seguita con morbidezza
var _half_len := 0.5                   ## mezza lunghezza e mezza larghezza dell'appoggio delle zampe (dal modello)
var _half_wid := 0.2
var _detour := Vector3.ZERO            ## direzione lungo il bordo dell'ostacolo urtato (ZERO = va dritto alla meta)
var _detour_side := 0.0                ## lato da cui gira (+1/−1), 0 = da scegliere
var _detour_len := 0.0                 ## metri fatti lungo il bordo
var _edge_in := 0                      ## passi alla prossima prova della strada…
var _edge_len := 0.0                   ## …e metri fatti dall'ultima
var _bump := KinematicCollision3D.new()   ## l'urto dell'ultima prova (`_hits`)
var _lump: Object                      ## cosa bassa e inclinata che lo ferma (focolare spento, legna): la sua normale sembra terreno, ma non lo è
var _mark := Vector3.ZERO              ## dov'era all'ultimo controllo di `_stuck`
var _mark_in := 0.0
var _mark_far := 0.0                   ## quanto avrebbe dovuto fare da allora (m)
var _detour_from := INF                ## distanza dalla meta quando ha urtato: si stacca solo da più vicino
var _ford_in := 0.0
var _ford_by := Vector3.INF
var _wander_in := 0.0                  ## secondi di pausa rimasti prima del prossimo tratto
var _wander_to := Vector3.ZERO         ## meta del tratto
var _wander_left := 0.0                ## secondi rimasti al tratto prima di rinunciare
var _held := 0.0                       ## secondi in cui non si muove e non colpisce (`hold`)
var _open_left := 0.0                  ## secondi in cui, schivato, non colpisce e tiene giù lo scudo (`overreach`)
var _slow_left := 0.0                  ## secondi in cui va piano (`slow`)
var _slow_factor := 1.0
var _push := Vector3.ZERO              ## spinta che si spegne (`push`)
var _haste_left := 0.0                 ## secondi in cui va più svelto (`rally`)
var _haste := 1.0
var _moves: EnemyMoves                 ## null = solo il morso di EnemyData.attack
var _voice := EnemyVoice.new(self)
var _fled := 0.0                       ## da quanto indietreggia (s); sotto zero = piantato, finché non torna a zero
var _fleeing := false                  ## chi tiene la distanza sta scappando dal PG troppo vicino
var _aura: TargetRing                  ## cerchio di freddo (EnemyData.aura_radius)
var _aura_in := 0.0
var _fighting := false                 ## re o nemico col nome: lo scontro è cominciato (barra grande)
var _goal: Node3D                      ## meta della marcia (null = nemico di sempre)
var _road := Callable()                ## func(chi: Enemy) -> Vector3: il prossimo punto verso la meta
var _barrier: Node3D                   ## pezzo del gruppo SIEGE che lo ferma
var _barred := 0.0                     ## da quanto (s)
var _grudge := 0.0                     ## secondi in cui cerca chi l'ha colpito

@onready var health: Health = $Health
@onready var _model: Node3D = $Model


func _ready() -> void:
	home = global_position
	health.display_name = data.display_name
	health.bar_height = data.bar_height
	be_worth(might)
	if data.rank == EnemyData.Rank.ELITE and has_node(^"MapMarker"):
		$MapMarker.grow = STRONG_ON_MAP
	add_to_group(Targeting.GROUP)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_overlay.shader = preload("res://game/world/enemies/hit_glow.gdshader")
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():   # modello senza clip (draugr): le tracce `%GeneralSkeleton:` partono dalla radice del modello
		_anim = AnimationPlayer.new()
		_model.add_child(_anim)
		_anim.root_node = _anim.get_path_to(_model)
	else:
		_anim = players[0]
	if clips and not _anim.has_animation_library(&""):
		_anim.add_animation_library(&"", clips)
	_rest_basis = _model.basis
	var box := Ground.model_box(_model, _model.transform)   # nello spazio del corpo: il modello guarda +Z
	_half_len = maxf(absf(box.position.z), absf(box.end.z)) * 0.7
	_half_wid = box.size.x * 0.3
	for clip in [clip_idle, clip_run, clip_walk]:   # nel glb le clip non hanno il loop
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if attack_clip and not _anim.has_animation_library(&"enemy"):
		var library := AnimationLibrary.new()
		library.add_animation(&"attack", attack_clip)
		_anim.add_animation_library(&"enemy", library)
	if not data.moves.is_empty():
		_prepare_moves()
	if data.aura_radius > 0.0:
		_aura = TargetRing.new()
		_aura.set_color(Telegraph.FROST)
		add_child(_aura)
	_anim.playback_default_blend_time = 0.15   # anche per le clip in coda: dal colpo al fermo senza scatti
	_girth = TargetRing.diameter_around(self) * 0.43 - TargetRing.MARGIN
	_anim.play(clip_idle)
	_anim.seek(randf() * _anim.current_animation_length, true)   # due lupi vicini non respirano insieme
	_call_in = randf_range(data.idle_sound_every.x * 0.3, data.idle_sound_every.y)
	if wander_radius > 0.0:   # solo chi vaga: il lupo tiene la sua sequenza di numeri a caso
		_wander_in = randf_range(0.0, wander_pause.y)   # non partono tutti insieme
	if data.step_sound:
		_steps = AudioStreamPlayer3D.new()
		_steps.stream = data.step_sound
		_steps.bus = &"SFX"
		_steps.volume_db = step_volume_db
		_steps.unit_size = 6.0
		_steps.max_polyphony = 2
		add_child(_steps)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if _push != Vector3.ZERO:
		velocity = _push
		move_and_slide()
		_push = _push.move_toward(Vector3.ZERO, PUSH_STOP * delta)
		_snap()
	_slow_left -= delta
	_haste_left -= delta
	_open_left -= delta
	if _moves:
		_moves.advance(delta)
		_play_cues()
	if _held > 0.0:
		_held -= delta
		_cooldown -= delta
		if _held <= 0.0:
			_anim.speed_scale = 1.0
			if state == State.ATTACK:
				_set_state(State.CHASE)
		return
	if not is_instance_valid(_player):     # la prima volta, o il viandante con cui ce l'aveva non c'è più
		_player = get_tree().get_first_node_in_group(&"player")
		var map := get_tree().get_first_node_in_group(&"game_map") as GameMap
		_terrain = map.terrain if map else null
		_snap(true)   # anche se il PG è lontano: posato sul terreno da subito
		if not _player:
			return
		if _rival:
			turn_on(null)
	var to_player := _flat(_player.global_position - global_position)
	var distance := to_player.length()
	if state in [State.IDLE, State.WANDER]:
		_animate(delta, distance <= wake_range)
		if distance > wake_range:
			return
	elif _jerky:
		_in_full()
	if asleep:
		_move(Vector3.ZERO, 0.0, delta)
		return
	if _rival and (not _prey_alive() or state == State.RETURN):   # è caduto, sparito o l'ha lasciato andare
		turn_on(null)
		return
	if _live(delta):
		return
	if _aura:
		_chill_around(distance, delta)
	if data.guard > 0.0:
		health.damage_reduction = data.guard if _guards_from(_player.global_position) else 0.0
	var prey := _prey_alive()
	if _goal and _march(prey, distance, delta):
		return
	var from_home := _flat(global_position - home).length()
	match state:
		State.IDLE:
			if prey and distance <= data.detect_range and _in_territory(0.0):
				_set_state(State.CHASE)
			_move(Vector3.ZERO, 0.0, delta)
			_idle_call(delta)
			_wander_in -= delta
			if wander_radius > 0.0 and _wander_in <= 0.0:
				_start_wander()
		State.WANDER:
			var to_goal := _flat(_wander_to - global_position)
			_wander_left -= delta
			if prey and distance <= data.detect_range and _in_territory(0.0):
				_set_state(State.CHASE)
			elif to_goal.length() < 0.4 or _wander_left <= 0.0:
				_wander_in = randf_range(wander_pause.x, wander_pause.y)
				_set_state(State.IDLE)
			else:
				_move(to_goal, data.speed * wander_speed, delta)
		State.CHASE:
			if not prey or from_home > data.leash_range:
				_set_state(State.RETURN)
			elif distance < WAIT_FAR and _waits_turn():
				_circle(to_player, distance, delta)
			elif _moves:
				_hunt(to_player, distance, delta)
			else:
				_cooldown -= delta
				if _cooldown <= 0.0 and distance <= _bite_range() and _faces(to_player):
					if not _slips(to_player, delta):
						_bite()
				elif not _stay_beside(to_player, distance, _bite_range(), delta):
					_stride(to_player, data.speed, delta)
		State.ATTACK when _moves:
			velocity = Vector3.ZERO
			if not _moves.tick(delta):
				_end_move()
			_snap()
		State.ATTACK:
			_cooldown -= delta
			velocity = Vector3.ZERO
			if not _biting(distance, delta):
				state = State.CHASE        # corsa, attesa o altro morso: lo decide il passo dopo, senza tornare fermo
			_snap()
		State.RETURN:
			var to_home := _flat(home - global_position)
			if prey and distance <= data.detect_range and _in_territory(REAGGRO_MARGIN):
				_set_state(State.CHASE)   # il PG è tornato nel territorio: lo riattacca
			elif to_home.length() < 0.4:
				health.reset()
				if _moves:
					_moves.reset()
					_fury_due = false
				_set_state(State.IDLE)
			else:
				_move(to_home, data.speed * return_speed, delta)


## Chi è fermo o passeggia lontano dallo schermo non si anima a ogni fotogramma: la clip va avanti a scatti, quanto basta perché i passi
## si sentano a tempo; oltre `wake_range` (`near` falso) non va avanti affatto. Chi insegue, colpisce o cade va sempre per intero: mani
## e armi si leggono dalle ossa.
func _animate(delta: float, near: bool) -> void:
	_unshown += delta
	_glance_in -= 1
	if _glance_in > 0:
		return
	_glance_in = GLANCE_EVERY
	if _on_screen():
		if _jerky:
			_in_full()
	elif not _jerky:
		_jerky = true
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	elif near:
		_anim.advance(_unshown)
	_unshown = 0.0


## Di nuovo a ogni fotogramma, da dove sarebbe arrivato.
func _in_full() -> void:
	if not _jerky:
		return
	_jerky = false
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_anim.advance(_unshown)
	_unshown = 0.0


## Nell'inquadratura, o a meno di UNSEEN metri dal suo bordo.
func _on_screen() -> bool:
	var now := Engine.get_physics_frames()
	if _view_at != now:
		_view_at = now
		var camera := get_viewport().get_camera_3d()
		_view = camera.get_frustum() if camera else ([] as Array[Plane])
	for side in _view:
		if side.distance_to(global_position) > UNSEEN:
			return false
	return is_visible_in_tree()


## Chi ha altro da fare che aspettare il PG (Wanderer) lo fa qui; vero = per questo passo basta così.
func _live(_delta: float) -> bool:
	return false


## La mappa cambia a metà scontro (il PG è morto mentre il re colpiva): la barra grande non resta appesa a casa.
func _exit_tree() -> void:
	_end_fight(false)


func _set_state(value: State) -> void:
	if _goal and value in [State.RETURN, State.IDLE]:
		value = State.MARCH                # chi marcia non ha una casa a cui tornare
	if value == State.CHASE and state in [State.IDLE, State.RETURN, State.WANDER]:
		_voice.cry(EnemyVoice.ROAR if data.rank >= EnemyData.Rank.NAMED else EnemyVoice.ALERT, data.alert_sound, data.voice_pitch)   # ti ha visto: ringhia e parte
		_begin_fight()
	elif value == State.RETURN:
		if _moves:
			_moves.cancel()
		_end_fight(false)
	state = value
	if value not in [State.IDLE, State.WANDER]:
		_in_full()
	if has_node(^"MapMarker"):
		$MapMarker.alert = value not in [State.IDLE, State.RETURN, State.WANDER]
	_detour = Vector3.ZERO
	_barrier = null
	_barred = 0.0
	match state:
		State.IDLE:
			_anim.play(clip_idle, 0.25)
		State.CHASE, State.MARCH:
			_anim.play(clip_run, 0.2)
		State.RETURN, State.WANDER:
			_anim.play(clip_walk, 0.25)


## Va dritto dal PG anche se non l'ha visto (i primi lupi della base, che arrivano alla prima arma).
func hunt() -> void:
	if state != State.DEAD:
		_set_state(State.CHASE)


## Se la prende con `who` (un viandante) al posto del PG, finché quello è vivo o il PG non lo colpisce; null = torna a guardare il
## PG. Quando si battono fra loro niente lampi, e non contano fra quelli che il PG ha addosso.
func turn_on(who: Node3D) -> void:
	if state == State.DEAD:
		return
	_rival = who != null
	_player = who if who else get_tree().get_first_node_in_group(&"player")
	_striking.erase(get_instance_id())
	if not who:
		_set_state(State.RETURN)           # e da lì, se vede il PG, gli va addosso
	elif not is_fighting():
		asleep = false
		_set_state(State.CHASE)


## È il PG che cerca, insegue o colpisce.
func after_player() -> bool:
	return not _rival and state in [State.CHASE, State.ATTACK, State.MARCH]


## Assalto alla base (docs/gameplay.md → «Assalto»): da qui va verso `goal` seguendo `road` (func(chi) -> Vector3, il prossimo
## punto; senza, va dritto) e quando ci arriva lo prende a colpi. Si gira contro il PG solo se gli viene vicino o lo colpisce, poi
## riprende la strada; un corpo del gruppo SIEGE che lo ferma lo abbatte. Quanto vale ogni colpo lo decide chi ascolta `struck`.
func march_to(goal: Node3D, road := Callable()) -> void:
	if state == State.DEAD:
		return
	_goal = goal
	_road = road
	asleep = false
	if _moves:
		_moves.cancel()
	_set_state(State.MARCH)


## Un passo di chi marcia; falso = sta dando la caccia al PG o finendo un colpo, fanno gli stati di sempre.
func _march(prey: bool, distance: float, delta: float) -> bool:
	home = global_position                 # niente territorio: ovunque arrivi può andare avanti
	_grudge -= delta
	if state == State.ATTACK:
		return false
	var hunting := prey and (_grudge > 0.0 or distance < march_sight * (MARCH_LOSE if state == State.CHASE else 1.0))
	if hunting != (state == State.CHASE):
		_set_state(State.CHASE if hunting else State.MARCH)
	if _barrier and (not is_instance_valid(_barrier) or not _barrier.is_in_group(SIEGE)):
		_barrier = null
		_barred = 0.0
	if _barrier:
		_barred += delta
		if _barred >= MARCH_BARRED and not (hunting and distance < _reach_of_prey()):
			_batter(_barrier, delta)
			return true
	if hunting:
		return false
	var to_goal := _flat(_goal.global_position - global_position)
	if to_goal.length() < MARCH_REACH or (data.keep.y > 0.0 and to_goal.length() < MARCH_SHOT and _sees(_goal)):
		_batter(_goal, delta)
	else:
		_stride(_flat(_road.call(self) - global_position) if _road.is_valid() else to_goal, data.speed, delta)
	return true


func _reach_of_prey() -> float:
	return _moves.closest() if _moves else _bite_range()


## Fermo davanti a una cosa, un colpo ogni `attack_interval`.
func _batter(what: Node3D, delta: float) -> void:
	_cooldown -= delta
	if _anim.current_animation == clip_run:
		_pose(clip_idle)
	_move(Vector3.ZERO, 0.0, delta)
	_face(_flat(what.global_position - global_position), delta)
	if _cooldown <= 0.0:
		_cooldown = data.attack_interval
		_blow(what)


## Il gesto è quello che fa contro il PG, coi suoi tempi; vale tutti insieme i colpi che ci stanno dentro.
func _blow(what: Node3D) -> void:
	var damage := data.attack.damage * (1 + data.more_impacts.size())
	var lead := data.windup
	var move := _moves.plain() if _moves else null
	if move:
		damage = move.damage * move.count
		lead = move.windup
		gesture(move, lead)
	else:
		_anim.play(ATTACK_CLIP, 0.1)
	_anim.queue(clip_idle)
	growl(move.sound if move else data.attack_sound, lead)
	await get_tree().create_timer(lead, false).timeout
	if not state in [State.MARCH, State.CHASE] or _held > 0.0 or not is_inside_tree() or not is_instance_valid(what):
		return
	if not move or not move.projectile or what != _goal:
		struck.emit(what, damage * might)
		return
	var arrow := ARROW.shoot(move.projectile, self, what.global_position + Vector3.DOWN * 0.7, data.attack, _player, might, move.speed)
	arrow.landed.connect(func(_on_prey: bool) -> void:
		if is_instance_valid(self) and is_instance_valid(what) and arrow.global_position.distance_to(what.global_position) < MARCH_REACH:
			struck.emit(what, damage * might))


## Tratto di vagare: una meta a caso entro `wander_radius` dal suo punto, camminando.
func _start_wander() -> void:
	var angle := randf() * TAU
	_wander_to = home + Vector3(cos(angle), 0.0, sin(angle)) * sqrt(randf()) * wander_radius
	_wander_left = WANDER_GIVE_UP
	_set_state(State.WANDER)


## Cambia `might` anche a chi è già in scena (i primi lupi della partita): torna a vita piena.
func be_worth(factor: float) -> void:
	might = factor
	health.max_health = data.max_health * might
	health.health = health.max_health


## Il morso: clip cotta, danno all'impatto (`windup`) al PG se la punta ci arriva (`strike_prey`). Il prossimo dopo
## `attack_interval` dall'inizio di questo, più o meno (`PACE`); lo porta avanti `_biting`, a passi di fisica.
## Più impatti nella stessa clip (pugni destro e sinistro): `EnemyData.more_impacts`, ognuno col suo danno.
func _bite() -> void:
	state = State.ATTACK
	_strikes_player()
	_detour = Vector3.ZERO
	_slip_left = SLIP
	_restart(ATTACK_CLIP, 0.1)
	_anim.queue(clip_idle)
	var late := maxf(EnemyMoveData.READ - data.windup, 0.0) + held_back()
	_load(data.windup, data.windup + late)
	_bite_time = 0.0
	_impacts.clear()
	for impact: float in [data.windup] + Array(data.more_impacts):
		_impacts.append(impact + late)
	_last_impact = _impacts[-1]
	var over := _last_impact + FOLLOW_AFTER
	_cooldown = over + maxf(data.attack_interval - over, 0.0) * randf_range(PACE.x, PACE.y)
	growl(data.attack_sound, _last_impact, late)   # ringhio + schiocco, già a tempo con l'impatto
	_step_left = data.attack.lunge


## Secondi in più per cui tiene il colpo caricato, a volte: chi si toglie appena vede partire il gesto lo prende lo stesso.
## Chi vale meno degli altri (le prime uscite) non lo fa: lì si impara a schivare.
func held_back() -> float:
	return randf_range(HELD_FOR.x, HELD_FOR.y) if might >= 1.0 and randf() < HELD_ODDS else 0.0


func _strikes_player() -> void:
	if not _rival:
		_striking[get_instance_id()] = true


## Un passo del morso in corso; falso = finito (o il PG se n'è andato dopo l'ultimo impatto).
func _biting(distance: float, delta: float) -> bool:
	_bite_time += delta
	if not _impacts.is_empty():
		wind_up(_impacts[0] - _bite_time, data.attack, delta)
		if _bite_time < _impacts[0]:
			return true
		_impacts.pop_front()
		_loading = 1.0
		_step_left = data.attack.lunge
		if data.ranged:
			ARROW.shoot(data.projectile, self, _player.global_position, data.attack, _player, might)
		elif strike_prey(data.attack):
			sound(data.bite_hit_sound, _player)   # carne: solo se il colpo prende
		return true
	var after := _bite_time - _last_impact
	if after < FOLLOW_AFTER or (_anim.current_animation.ends_with("attack") and distance <= _bite_range() + BESIDE):
		return true
	_bite_time = -1.0
	return false


## Il caricamento di un colpo in mischia, `left` secondi all'impatto: segue il PG, fa il passo avanti che gli manca per
## arrivarci con la punta, e negli ultimi LOCK secondi non cambia più direzione.
func wind_up(left: float, attack: AttackData, delta: float) -> void:
	load_up(left)
	if left > LOCK:
		_face(to_prey(), delta)
	step_in(left, attack.reach, delta)


## Il passo avanti di un colpo che da fermo arriva a `tip` metri: quanto manca al PG, e non più di quello che la mossa concede.
func step_in(left: float, tip: float, delta: float) -> void:
	var gap := to_prey().length() - PREY_BODY - (tip - GRAZE)
	if left > LUNGE_FROM or gap <= 0.0 or _step_left <= 0.0 or left <= 0.0:
		return
	var step := minf(minf(gap, _step_left), minf(gap / maxf(left, delta), LUNGE_SPEED) * delta)
	_step_left -= step
	slide(_flat(global_basis.z).normalized() * step / delta)


## Il gesto arriva all'impatto, `at` secondi della clip, in `lead`: il tempo in più (o in meno) va tutto nella carica, gli ultimi `snap`
## secondi vanno com'è la clip (load_up).
func _load(at: float, lead: float, snap := SNAP) -> void:
	_crisp = minf(snap, at)
	_loading = (at - _crisp) / maxf(lead - _crisp, 0.001)
	load_up(lead)
	if not _sign:
		_sign = BlowSign.new(self)
		_trail = BlowTrail.new(self)
	if not _rival:
		_sign.watch()
	_trail.watch()


func load_up(left: float) -> void:
	_anim.speed_scale = _loading if left > _crisp else 1.0


## Secondi al prossimo colpo che sta per dare (INF = nessuno). `on_prey` = solo se adesso prenderebbe il PG.
func blow_left(on_prey := false) -> float:
	if state != State.ATTACK or _held > 0.0:
		return INF
	if _moves:
		return _moves.blow_left(on_prey)
	if _impacts.is_empty() or (on_prey and not near_prey(data.attack, _step_left)):
		return INF
	return _impacts[0] - _bite_time


## La mossa in corso (null = il colpo semplice, o niente).
func move_now() -> EnemyMoveData:
	return _moves.current if _moves else null


## Chi dà il primo colpo che adesso prenderebbe il PG (null = nessuno): il momento di schivare è il suo `blow_left(true)`.
static func next_striker() -> Enemy:
	var out: Enemy = null
	var soonest := INF
	for id: int in _striking:
		var enemy := instance_from_id(id) as Enemy
		if enemy and enemy.is_inside_tree() and enemy.blow_left(true) < soonest:
			out = enemy
			soonest = enemy.blow_left(true)
	return out


## Da che parte ci si toglie dal colpo che sta dando: di lato se corre lungo una linea, se no lontano da lui.
func way_out() -> Vector3:
	var along := _moves.line() if _moves else Vector3.ZERO
	if along == Vector3.ZERO:
		return to_prey().normalized()
	var side := along.cross(Vector3.UP).normalized()
	return side if to_prey().dot(side) >= 0.0 else -side


## Con `more` metri di passo avanti la punta arriva dove sta il PG (`at` = dove stava)?
func near_prey(attack: AttackData, more: float, at := prey_position()) -> bool:
	return at.is_finite() and _flat(at - global_position).length() - PREY_BODY <= attack.reach + more


## Nuovo colpo: di nuovo tutto il passo avanti.
func ready_step(attack: AttackData) -> void:
	_step_left = attack.lunge


func step_left() -> float:
	return _step_left


## La punta arriva al PG adesso? Dal centro di chi colpisce al bordo del PG; il ventaglio si allarga di quanto il suo corpo ne copre.
func reaches(attack: AttackData) -> bool:
	var to := to_prey()
	var far := to.length()
	if far - PREY_BODY > attack.reach:
		return false
	return far <= PREY_BODY or _flat(global_basis.z).angle_to(to) <= deg_to_rad(attack.arc_deg * 0.5) + asin(PREY_BODY / far)


## Il colpo arriva: danno al PG se la punta lo prende. Vero = è passato (non in schivata né sotto lo scudo).
func strike_prey(attack: AttackData) -> bool:
	var target := Health.of(_player)
	if not target or not target.is_alive():
		return false
	if not reaches(attack):
		if near_prey(attack, attack.lunge, prey_was()):
			slipped()
		return false
	var before := target.health
	target.damage(attack.damage * might, global_position, self)
	return target.health < before


## Un colpo annunciato ha preso il PG: per chi gli lascia addosso qualcosa.
func got_prey(_move: EnemyMoveData) -> void:
	pass


## Da dove il PG è appena rotolato via (INF = non ha schivato).
func prey_was() -> Vector3:
	return _player.rolled_from() if _player.has_method(&"rolled_from") else Vector3.INF


## Il colpo arriva dove il PG era prima di rotolare: schivato, come se lo avesse attraversato.
func slipped() -> void:
	var target := Health.of(_player)
	target.attacker = self
	target.avoided.emit()


## Il PG ha schivato il suo colpo (Player), o l'ha parato (ArmorSet): va a vuoto lungo, il resto del gesto non arriva, e per
## `window` secondi non ne comincia un altro e lo scudo gli resta giù.
func overreach(window := WINDOW) -> void:
	if data.rank == EnemyData.Rank.BOSS or state != State.ATTACK or _held > 0.0:   # tenuto fermo: scoperto lo è già, e la mossa non c'è più
		return
	if _moves:
		_open_left = _moves.overreach(window)
		_anim.queue(clip_idle)
	else:
		_impacts.clear()
		_cooldown = maxf(_cooldown, window)
		_open_left = _cooldown
	HoldMark.put(self, _open_left, OPEN)


## Già alla distanza del colpo ma non è ancora il suo momento: gli gira attorno al passo, poi si ferma e si volta. Falso = è lontano.
## Chi tiene lo scudo non gira: lo terrebbe di lato.
func _stay_beside(to_player: Vector3, distance: float, at: float, delta: float) -> bool:
	_beside = distance <= at + (BESIDE if _beside else 0.0) and (_cooldown > 0.0 or not _faces(to_player) or distance <= at)
	if not _beside:
		return false
	if _cooldown > SETTLE and data.guard <= 0.0:
		_circle(to_player, distance, delta, at)
	else:
		_pose(clip_idle if _faces(to_player, 0.45) else clip_walk)   # si volta coi passi, non sul posto come una statua
		_move(Vector3.ZERO, 0.0, delta)
		_face(to_player, delta)
	return true


func _faces(to: Vector3, within := FACING) -> bool:
	return to.length_squared() < 0.0001 or _flat(global_basis.z).angle_to(to) <= within


## Pronto a colpire ma spalla a spalla con un altro: prima un passo di lato attorno al PG. Falso = c'è posto, o l'ha già fatto.
func _slips(to_player: Vector3, delta: float) -> bool:
	if _slip_left <= 0.0:
		return false
	var room := _elbow_room()
	var side := to_player.normalized().cross(Vector3.UP)
	if room.length() < SQUEEZED:
		return false
	_slip_left -= delta
	_pose(clip_walk)
	_move(side * (signf(room.dot(side)) if room.dot(side) != 0.0 else 1.0), data.speed * 0.6, delta)
	return true


## Quanto e da che parte scostarsi dai compagni troppo vicini, per non finire tutti nello stesso punto. Chi dorme non conta: sta in
## un'altra stanza, o nella terra sopra la cripta.
func _elbow_room() -> Vector3:
	var now := Engine.get_physics_frames()
	if now - _elbows_at < CROWD_EVERY:
		return _elbows
	_elbows_at = now
	var out := Vector3.ZERO
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		if other == self or not other is Enemy or other.state == State.DEAD or not other.can_process():
			continue
		var away := _flat(global_position - other.global_position)
		var near: float = _girth + other._girth + PERSONAL
		var far := away.length()
		if far < near and far > 0.01:
			out += away / far * (1.0 - far / near)
	_elbows = out * 1.6
	return _elbows


## In gruppo si colpisce a turno: al più CROWD addosso al PG insieme, gli altri gli girano attorno finché uno cade o si
## stacca. Così tre nemici si leggono, su uno schermo piccolo, e non tolgono il triplo di uno. Forti, re e chi tira da
## lontano non aspettano (ma contano).
func _waits_turn() -> bool:
	if _rival or data.rank != EnemyData.Rank.COMMON or data.ranged or data.keep.y > 0.0:
		return false
	var others := 0
	for id: int in _striking.keys():
		var other := instance_from_id(id) as Enemy
		if other == null or not (other.state == State.ATTACK or (other.state == State.CHASE and other._beside and other._moves == null)):
			_striking.erase(id)
		elif other != self:
			others += 1
	return others >= CROWD


func _circle(to_player: Vector3, distance: float, delta: float, at := WAIT_AT) -> void:
	var around := to_player.normalized().cross(Vector3.UP) * _way_round(to_player)
	_pose(clip_walk)
	_move(around + to_player.normalized() * clampf(distance - at, -0.8, 0.8) + _elbow_room(), data.speed * WAIT_PACE, delta)


## Da che parte gli gira attorno.
func _way_round(_to_player: Vector3) -> float:
	return 1.0 if get_instance_id() % 2 == 0 else -1.0


# --- mosse (EnemyData.moves) ----------------------------------------------

## Le clip delle mosse entrano nell'AnimationPlayer col nome della mossa (`_b`, `_c` se ne ha più d'una). Un modello che adatta le clip
## al suo corpo (dita chiuse sull'arma, HumanoidModel) le prepara lui, e i gesti dell'arma che ha in mano li sa lui.
func _prepare_moves() -> void:
	_moves = EnemyMoves.new(self)
	_moves.phase_changed.connect(_on_phase)
	var library := AnimationLibrary.new()
	for move in data.moves:
		var ways: Array[Array] = []
		var snap := EnemyMoves.FLIGHT if move.shape == EnemyMoveData.Shape.LEAP else SNAP      # il volo dura quello, comunque si carichi
		if move.blow != EnemyMoveData.Blow.OWN:
			ways = _model.blows(move.blow)
		elif move.clip:
			ways = [[move.clip, move.windup, snap]]
			if move.clip_b:
				ways.append([move.clip_b, move.windup, snap])
		else:
			ways = [[null, _model.impact_time() if move.clip_name == ATTACK_CLIP and _model is HumanoidModel else move.windup, snap]]
		_gestures[move] = []
		for i in ways.size():
			var clip := move.clip_name
			if ways[i][0]:
				clip = StringName("moves/" + move.id + ["", "_b", "_c"][i])
				library.add_animation(clip.trim_prefix("moves/"), _fitted(ways[i][0]))
			_gestures[move].append([clip, ways[i][1], ways[i][2]])
	if fury:
		var clip := _fitted(fury)
		if not clip.has_meta(&"cues"):
			clip = clip.duplicate()
			clip.set_meta(&"cues", [[SHOUTS, &"burst", &"Head"]])
		library.add_animation(&"fury", clip)
	_anim.add_animation_library(&"moves", library)
	for clip in library.get_animation_list():
		_anim.set_blend_time("moves/" + clip, clip_idle, BACK)      # finito il gesto respira (`queue`), senza scatti


func _fitted(clip: Animation) -> Animation:
	return _model.fit_clip(clip) if _model.has_method(&"fit_clip") else clip


## In caccia, tra una mossa e l'altra: sceglie quella buona a questa distanza; altrimenti si avvicina, o tiene la sua
## distanza (`EnemyData.keep`), o aspetta fermo e girato verso il PG.
func _hunt(to_player: Vector3, distance: float, delta: float) -> void:
	if _fury_due:
		_rage()
		return
	_cooldown -= delta
	if not _fleeing:
		var threatened: bool = distance < 3.0 and _player.get(&"attacking") and _player.model.is_striking()
		var move := _moves.choose(distance, threatened) if _cooldown <= 0.0 or threatened else null
		if move and (move.on_threat or (_cooldown <= 0.0 and (move.shape != EnemyMoveData.Shape.MELEE or _faces(to_player)))):
			if move.shape == EnemyMoveData.Shape.MELEE and _slips(to_player, delta):
				return
			_slip_left = SLIP
			state = State.ATTACK
			_strikes_player()
			_detour = Vector3.ZERO
			_moves.start(move)
			return
	if _takes_place(delta):
		return
	var near := data.keep.x + (FLEE_MARGIN if _fleeing else 0.0)
	_fleeing = distance < near and _fled >= 0.0
	if _fleeing:
		_fled += delta
		if _fled > FLEE_FOR:
			_fleeing = false
			_fled = -STAND_FOR
	else:
		_fled = minf(_fled + delta, 0.0)
	var far := data.keep.y if data.keep.y > 0.0 else _moves.closest() - 0.2
	if _fleeing:
		_stride(-to_player.normalized() * 4.0, data.speed, delta)
	elif distance > far + (BESIDE if _beside and data.keep.y <= 0.0 and _cooldown > 0.0 else 0.0) or (data.keep.y > 0.0 and not sees_prey()):
		_beside = false
		_stride(_approach(to_player), data.speed, delta)
	elif data.keep.y > 0.0 or not _stay_beside(to_player, distance, far, delta):
		_pose(clip_idle if _faces(to_player, 0.45) else clip_walk)
		_move(Vector3.ZERO, 0.0, delta)
		turn_to_prey(delta)


## Prima di colpire ha un posto suo dove andare, e ci va lui (i Legati). Di solito no.
func _takes_place(_delta: float) -> bool:
	return false


## Verso dove corre per arrivargli addosso: di solito dritto.
func _approach(to_player: Vector3) -> Vector3:
	return to_player


func _stride(to_goal: Vector3, speed: float, delta: float) -> void:
	_pose(clip_run)
	var room := _elbow_room() if _detour == Vector3.ZERO else Vector3.ZERO
	_move(to_goal + room * to_goal.length() if room != Vector3.ZERO else to_goal, speed, delta)


func _pose(clip: StringName) -> void:
	if _anim.current_animation != clip:
		_anim.play(clip, 0.2)


func _end_move() -> void:
	var move := _moves.current
	_moves.cancel()
	_anim.speed_scale = 1.0
	if move == null:                   # annullata a metà del colpo: chi l'ha annullata di solito ha già deciso cosa fa adesso
		if state == State.ATTACK:
			state = State.CHASE
		return
	_cooldown = maxf(_pause_after(move) * randf_range(PACE.x, PACE.y), _open_left)   # schivato: mai prima che si chiuda l'anello d'oro
	state = State.CHASE                # cosa fa adesso lo dice il passo dopo: il fermo in mezzo era uno scatto


## Secondi dalla fine di una mossa alla prossima.
func _pause_after(move: EnemyMoveData) -> float:
	return maxf(data.attack_interval * pow(data.phase_pace, _moves.phase - 1) - move.recover - move.lead(), 0.15)


## Passa di fase: s'infuria (`fury`), o fa solo il suo verso, poi la mossa nuova (EnemyMoves.choose). Quella annunciata prima la finisce.
func _on_phase(_phase: int) -> void:
	if fury:
		_fury_due = true
		return
	_voice.cry(EnemyVoice.ROAR, data.phase_sound)
	if state != State.ATTACK or not _moves.current:
		_cooldown = minf(_cooldown, 0.4)


## Il gesto con cui cambia fase: si raccoglie, poi esplode (`cue` «burst»).
func _rage() -> void:
	_fury_due = false
	var clip := _anim.get_animation(&"moves/fury")
	hold(clip.length - 0.05)
	_cooldown = 0.0
	_anim.speed_scale = 1.0
	_anim.play(&"moves/fury", 0.15)
	_anim.queue(clip_idle)


## Il momento in cui s'infuria: il grido, l'aria che scappa, la polvere attorno. Un non morto ha il colore dei suoi occhi.
func _burst_out() -> void:
	_voice.cry(EnemyVoice.ROAR, data.phase_sound if data.phase_sound else data.alert_sound)
	var eyes: Color = _model.eye_glow if _model is HumanoidModel else Color(0, 0, 0, 0)
	if eyes.a > 0.0:
		SweepRing.spawn(self, 5.0, Color(eyes, 0.7), eyes.lerp(Color.WHITE, 0.5), 0.5)
	pound(global_position, 2.4)
	shake(0.6)


## Lo scudo è alzato verso chi sta in `from`: non mentre colpisce o è scoperto dopo il colpo, né se è tenuto fermo.
func _guards_from(from: Vector3) -> bool:
	if maxf(_held, _open_left) > 0.0 or state == State.DEAD or (_moves and _moves.current):
		return false
	var to := _flat(from - global_position)
	return to.length_squared() < 0.01 or global_basis.z.angle_to(to) <= deg_to_rad(data.guard_arc * 0.5)


## Il freddo che si porta addosso: cerchio a terra quando il PG è vicino, e dentro si va piano.
func _chill_around(distance: float, delta: float) -> void:
	var seen := distance < AURA_SEEN
	if seen != _aura.visible:
		_aura.follow_body(self if seen else null, data.aura_radius * 2.0 / RING_RIM)
		_aura.set_process(seen)
	_aura_in -= delta
	if _aura_in <= 0.0 and distance < data.aura_radius:
		_aura_in = AURA_TICK
		EnemyMoves.chill(_player, data.aura_slow, AURA_TICK + 0.3)


## Per EnemyMoves: può farla adesso? Chi combatte insieme a un altro guarda dov'è (Bound).
func can_make(_move: EnemyMoveData) -> bool:
	return true


## Per EnemyMoves: il colpo sta per essere annunciato, ancora in tempo per cambiarne origine, verso e misure.
func aim(_move: EnemyMoveData, _strike: EnemyMoves.Strike) -> void:
	pass


## EnemyMoveData.Shape.SWEEP: un passo di quello che spazza; vero = in questo passo il PG ci sta in mezzo.
func sweep(_move: EnemyMoveData, _delta: float) -> bool:
	return false


## …fra quanti secondi arriva sul PG, da quando parte o da adesso se è già partito (INF = non gli passa sopra)…
func sweep_in() -> float:
	return INF


## …ed è finito.
func sweep_over(_move: EnemyMoveData) -> void:
	pass


## Per EnemyMoves: il gesto (arriva all'impatto in `lead` secondi), i suoni, il PG, i passi della carica.
func gesture(move: EnemyMoveData, lead: float) -> void:
	var turn: int = _turns.get(move, 0)
	_turns[move] = turn + 1
	var way: Array = _gestures[move][turn % _gestures[move].size()]
	if not _anim.has_animation(way[0]):
		return
	var at: float = way[1]
	var snap: float = way[2]
	var blend := 0.12 if _anim.current_animation in [clip_idle, clip_walk, clip_run] else ON_FROM_BLOW
	if move.blow == EnemyMoveData.Blow.LEAP:
		blend = maxf((lead - snap) * 0.7, blend)        # si accuccia piano: è l'avviso
		if move.shape == EnemyMoveData.Shape.CHARGE:    # il salto è la corsa (dash_pose): qui si carica e basta
			at -= snap
	_restart(way[0], blend)
	_anim.queue(clip_idle)
	_load(at, lead, snap)


## Fa partire una clip da capo sfumando da quella di prima. La stessa due volte di fila non può sfumare in sé stessa: suona la
## sua gemella (stesso contenuto, altro nome).
func _restart(clip: StringName, blend: float) -> void:
	if _anim.current_animation == clip:
		var twin := StringName(String(clip).replace("/", "_"))
		if not _anim.has_animation_library(&"twins"):
			_anim.add_animation_library(&"twins", AnimationLibrary.new())
		var twins := _anim.get_animation_library(&"twins")
		if not twins.has_animation(twin):
			twins.add_animation(twin, _anim.get_animation(clip))
		clip = StringName("twins/" + twin)
	_anim.play(clip, blend)


## Il colpo arriva adesso (`EnemyMoves.current`): il gesto torna alla sua velocità, e se spacca la terra la camera trema quanto è
## grosso chi lo dà. Chi ha effetti suoi li mette qui.
func speed_up_gesture() -> void:
	_loading = 1.0
	_anim.speed_scale = 1.0
	var move := _moves.current if _moves else null
	if move and move.fx and not move.at_player:
		shake(_girth * TREMBLES)


## Una botta sua a terra: la polvere corre via tutto attorno, fino a circa `reach` metri.
func pound(at: Vector3, reach: float) -> void:
	Passing.ring(self, at, reach)


## La camera trema per una cosa che ha fatto lui: piena da vicino, niente oltre SHAKEN metri.
func shake(strength: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method(&"nudge") and _player:
		camera.nudge(Vector3(0.3, 0.0, 1.0), strength * clampf(2.0 - 2.0 * to_prey().length() / SHAKEN, 0.0, 1.0))


func voice(stream: AudioStream) -> void:
	sound(stream, self)


## Il verso di un attacco che parte, l'ultimo colpo fra `lands` secondi; si sente fra `wait`. Lo zittisce chi lo ferma.
func growl(stream: AudioStream, lands: float, wait := 0.0) -> void:
	_voice.cry(EnemyVoice.ATTACK, stream, 1.0, lands, wait)


func prey() -> Node3D:
	return _player


func prey_position() -> Vector3:
	return _player.global_position if _player else global_position


func to_prey() -> Vector3:
	return _flat(prey_position() - global_position)


func turn_to(dir: Vector3, delta: float) -> void:
	_face(dir, delta)


func turn_to_prey(delta: float) -> void:
	_face(to_prey(), delta)


## Niente alberi, massi o muri tra lui e quella cosa.
func _sees(what: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * ARROW.HEIGHT, what.global_position + Vector3.UP * 0.3, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == what or hit.collider is Enemy


## Niente alberi, massi o muri tra lui e il PG, all'altezza da cui tira.
func sees_prey() -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * ARROW.HEIGHT, prey_position() + Vector3.UP, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == _player or hit.collider is Enemy


func slide(at_speed: Vector3) -> void:
	velocity = at_speed
	move_and_slide()


func blocked(motion: Vector3) -> bool:
	return _hits(motion, LIFTED)


## Parte la carica. Il Balzo ce l'ha già nel gesto: da qui è in aria, e l'arma cade dove finisce la corsa.
func dash_pose(at_speed: float) -> void:
	var move := _moves.current
	if move.blow != EnemyMoveData.Blow.OWN:
		var seconds := (move.reach - EnemyMoves.DASH_BODY) / at_speed
		_anim.speed_scale = _gestures[move][0][2] / seconds
		_trail.strike(seconds)
		return
	_anim.play(clip_dash if clip_dash else clip_run, 0.08)
	_anim.speed_scale = at_speed / dash_clip_speed if dash_clip_speed > 0.0 else clampf(at_speed / run_clip_speed, 1.0, 2.6)


## Parte lo scarto verso `way`: chi rotola ci si gira, e la capriola dura quanto la strada.
func step_pose(way: Vector3, seconds: float) -> void:
	if _moves.current.blow == EnemyMoveData.Blow.ROLL:
		rotation.y = atan2(way.x, way.z)
		_anim.speed_scale = ROLL_LASTS / seconds
		Passing.stir(self, global_position, 5)


## Ha un muro (non il PG) a mezzo metro dal naso: la carica è finita lì.
func _against_wall() -> bool:
	var hit := KinematicCollision3D.new()
	return test_move(global_transform, _flat(global_basis.z).normalized() * 0.5, hit) and hit.get_collider() != _player and hit.get_normal().y < FLOOR_Y


func end_dash() -> void:
	velocity = Vector3.ZERO
	_anim.speed_scale = 1.0
	var move := _moves.current if _moves else null
	if move and move.blow == EnemyMoveData.Blow.LEAP:      # l'arma cade: il gesto va avanti da solo
		var at := global_position + _flat(global_basis.z).normalized() * 1.1
		pound(at, 1.5)
		shake(_girth * TREMBLES)
		voice(move.impact_sound)
		return
	_anim.play(clip_idle, 0.2)


## In aria (EnemyMoveData.Shape.LEAP): sul piano dove dice la mossa, alto `height`.
func fly(at: Vector3, height: float) -> void:
	global_position = on_ground(at)
	_model.position.y = height


## Di nuovo coi piedi a terra; anche se il salto è finito a metà.
func touch_down() -> void:
	if health.is_alive():
		create_tween().tween_property(_model, ^"position:y", 0.0, 0.08)


## Posto libero per chi arriva: niente corpi in mezzo metro, senza contare `but`.
func free_at(at: Vector3, but: Array[RID] = []) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	query.shape = ball
	query.collision_mask = 1
	query.exclude = but
	query.transform = Transform3D(Basis(), on_ground(at) + Vector3.UP * 1.1)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func on_ground(at: Vector3) -> Vector3:
	var y := Ground.height(_terrain.data, at) if _terrain else global_position.y
	return Vector3(at.x, y if is_finite(y) else global_position.y, at.z)


func is_fighting() -> bool:
	return state in [State.CHASE, State.ATTACK]


## Si sveglia: da qui vede e vaga come gli altri. `hunting` = parte subito all'inseguimento (compagni chiamati, morti disturbati).
func wake(hunting := false) -> void:
	asleep = false
	if hunting and state in [State.IDLE, State.WANDER]:
		_player = get_tree().get_first_node_in_group(&"player")
		_set_state(State.CHASE)


## Esce dal suolo in `seconds`, fermo finché non è fuori (draugr evocati, morti nelle nicchie).
func rise(seconds := 0.9) -> void:
	hold(seconds)
	_anim.speed_scale = 1.0
	_model.position.y = -RISE_DEPTH
	create_tween().tween_property(_model, ^"position:y", 0.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Risponde alla chiamata di un capo: non compare dal niente. Chi è stato sepolto esce da terra, una bestia salta fuori dalla nebbia.
func come_when_called() -> void:
	if remains:
		rise(1.1)
		Passing.stir(self, global_position, 20, Vector3.ZERO, 0.5)
		return
	hold(MIST_HIDES)
	_model.hide()
	get_tree().create_timer(MIST_HIDES, false).timeout.connect(_model.show)
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.5, {count = 22, color = MIST, size = 1.0, speed = 1.7, seconds = 1.1, fall = 0.3, radius = 0.55, lift = 0.3})


## Il fermo di questo corpo, già adattato a quello che ha in mano.
func idle_clip() -> Animation:
	return _anim.get_animation(clip_idle)


## Recita una clip per intero, poi torna nel fermo (CoffinRise). Chi chiama lo tiene senza fisica finché dura.
func act(clip: Animation) -> void:
	if _anim.has_animation_library(&"act"):
		_anim.remove_animation_library(&"act")
	var library := AnimationLibrary.new()
	library.add_animation(&"act", clip)
	_anim.add_animation_library(&"act", library)
	_in_full()
	_anim.speed_scale = 1.0
	_anim.play(&"act/act", 0.0)
	_anim.queue(clip_idle)


## Lo mettono a dormire in una bara (BarrowCoffin.lay), già nel punto in cui si fermerà una volta sceso: chi ha delle cose sue le
## lascia lì accanto (Gatekeeper).
func bury() -> void:
	pass


## È sceso dalla bara: prende le sue cose. Prima di allora non combatte; dura `take_up_lasts()` secondi.
func take_up() -> void:
	pass


func take_up_lasts() -> float:
	return 0.0


## Un capo lo sprona: per `seconds` corre `factor` volte più svelto.
func rally(factor: float, seconds: float) -> void:
	if is_fighting():
		_haste = factor
		_haste_left = seconds


## Re e nemici col nome: l'HUD mostra la barra grande finché dura lo scontro.
func _begin_fight() -> void:
	if data.rank >= EnemyData.Rank.NAMED and not _fighting:
		_fighting = true
		GameEvents.boss_started.emit(self)
		if data.rank == EnemyData.Rank.BOSS and _player and _player.has_signal(&"cured"):
			_player.cured.connect(_on_prey_cured)


func _end_fight(won: bool) -> void:
	if _fighting:
		_fighting = false
		GameEvents.boss_ended.emit(self, won)
		if is_instance_valid(_player) and _player.has_signal(&"cured") and _player.cured.is_connected(_on_prey_cured):
			_player.cured.disconnect(_on_prey_cured)


## Davanti a un re ci si cura quando è scoperto (dopo un suo colpo) o lontano: se è libero, gli va addosso.
func _on_prey_cured(wait: float) -> void:
	if wait > 0.0 and state == State.CHASE:
		_cooldown = minf(_cooldown, POUNCE)


# --- vita da fermo e passi ------------------------------------------------

## Da fermo, ogni tanto, il verso con la sua clip (il lupo ulula). Solo se il PG è entro `wake_range` (IDLE si
## ferma prima, oltre): così non ulula nessuno lontano e fuori schermo. E uno alla volta in tutta la mappa (`AmbiencePlayer.take_call`).
func _idle_call(delta: float) -> void:
	_call_in -= delta
	if _call_in > 0.0 or data.idle_sound == null:
		return
	_call_in = randf_range(data.idle_sound_every.x, data.idle_sound_every.y)
	var ambient := get_tree().get_first_node_in_group(AmbiencePlayer.GROUP) as AmbiencePlayer
	if ambient and not ambient.take_call():
		return
	if _voice.cry(EnemyVoice.IDLE, data.idle_sound, data.voice_pitch) and _anim.has_animation(clip_idle_call):
		_anim.play(clip_idle_call, 0.3)
		_anim.queue(clip_idle)


## Il morso parte da qui: la portata del colpo meno un margine, così il muso arriva davvero.
func _bite_range() -> float:
	return data.attack.reach + data.attack.lunge - 0.4


## Il PG è dentro il territorio (entro `leash_range` dal punto di partenza), con `margin` metri di scarto verso l'interno.
func _in_territory(margin: float) -> bool:
	return _flat(_player.global_position - home).length() < data.leash_range - margin


func _prey_alive() -> bool:
	var prey_health := Health.of(_player)
	return prey_health != null and prey_health.is_alive() and not truce and not (_rival and _player.state == State.DEAD)   # se n'è andato


## Passo sul piano verso la meta (`to_goal`, ZERO = fermo), poi posato sul terreno e girato verso dove va.
func _move(to_goal: Vector3, speed: float, delta: float) -> void:
	if ford.is_valid() and speed > 0.0:
		_ford_in -= delta
		if _ford_in <= 0.0:                # la strada per i ponti si rifà cinque volte al secondo
			_ford_in = 0.2
			_ford_by = ford.call(global_position, global_position + to_goal)
		if _ford_by != Vector3.INF:
			to_goal = _flat(_ford_by - global_position)
	var dir := to_goal.normalized()
	if _slow_left > 0.0:
		speed *= _slow_factor
	if _haste_left > 0.0:
		speed *= _haste
	if speed > 0.0 and _detour != Vector3.ZERO:
		dir = _follow_edge(to_goal, speed, delta)
	velocity = dir * speed
	_anim.speed_scale = 1.0
	if speed > 0.0:
		move_and_slide()
		var stuck := _stuck(speed * delta, delta)
		if _detour != Vector3.ZERO and stuck:      # trema in un angolo: si prova dall'altra parte
			_detour_side = -_detour_side
			_start_detour(to_goal, true)
		elif _detour == Vector3.ZERO and (stuck or _flat(get_real_velocity()).length() < speed * 0.3):
			_start_detour(to_goal, stuck)
		else:
			_barrier = null
			_barred = 0.0
		_face(dir, delta)
		var clip_speed := run_clip_speed if state in [State.CHASE, State.MARCH] and _anim.current_animation != clip_walk else walk_clip_speed
		var real_speed := _flat(get_real_velocity()).length()
		_anim.speed_scale = clampf(real_speed / clip_speed, 0.3, 2.5)   # piedi attaccati a terra
		if real_speed > 0.3:   # bloccato contro un muro: niente passi
			_footsteps()
	_snap()


## Fermo contro qualcosa che non è il PG: comincia a seguirne il bordo, dal lato verso cui punta già la meta (testa a
## testa: a caso; dopo un giro a vuoto di EDGE_MAX metri: dall'altro).
## `stuck` = non fa strada da un po', anche se la velocità dice il contrario: un urto ci dev'essere.
func _start_detour(to_goal: Vector3, stuck := false) -> void:
	var goal := to_goal.normalized()
	var normal := Vector3.ZERO
	_lump = null
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() == _player:
			return                             # è addosso al PG: niente giro
		if _goal and (hit.get_collider() as Node).is_in_group(SIEGE):
			_barrier = hit.get_collider()      # in marcia un muro non si aggira, si abbatte: la strada libera l'ha già scelta `_road`
			return
		if hit.get_normal().y >= FLOOR_Y:
			continue                           # terreno: non è un ostacolo
		var n := _flat(hit.get_normal()).normalized()
		if n.dot(goal) < normal.dot(goal):
			normal = n                         # l'urto più contro la direzione in cui va
	if normal == Vector3.ZERO:                 # solo «terreno», eppure è fermo: lo tiene un oggetto basso coi fianchi inclinati
		for i in get_slide_collision_count():
			var body := get_slide_collision(i).get_collider() as Node3D
			if body and not (body is Terrain3D or _terrain and _terrain.is_ancestor_of(body)):
				normal = _flat(global_position - body.global_position).normalized()
				_lump = body
				break
	if normal == Vector3.ZERO and stuck and get_slide_collision_count() > 0:
		normal = -goal
	if normal == Vector3.ZERO:
		return
	var tangent := Vector3.UP.cross(normal)
	if _detour_side == 0.0:
		var along := tangent.dot(goal)
		_detour_side = signf(along) if absf(along) > 0.1 else (1.0 if randf() < 0.5 else -1.0)
	_detour = tangent * _detour_side
	_detour_from = to_goal.length()
	_detour_len = 0.0
	_edge_len = 0.0
	_edge_in = 0


## Ogni 0,4 s: ha fatto meno di un terzo della strada che doveva? La velocità da sola non basta, contro un fianco inclinato
## sale e scende senza avanzare.
func _stuck(due: float, delta: float) -> bool:
	_mark_in += delta
	_mark_far += due
	if _mark_in < 0.4:
		return false
	var out := _mark_in < 0.5 and _flat(global_position - _mark).length() < _mark_far * 0.33
	_mark = global_position
	_mark_in = 0.0
	_mark_far = 0.0
	return out


## Lungo il bordo, tenendolo sempre dallo stesso lato, finché la strada verso la meta è libera ed è più vicino di quando
## ha urtato: a tempo non bastava, rientrava nelle conche (capanna in rovina) o restava incastrato tra due corpi.
## La strada si prova ogni EDGE_EVERY passi (fino a nove spostamenti per volta): in mezzo va dove ha già visto libero.
func _follow_edge(to_goal: Vector3, speed: float, delta: float) -> Vector3:
	var goal := to_goal.normalized()
	_detour_len += speed * delta
	_edge_len += speed * delta
	if _detour_len > EDGE_MAX:
		_detour = Vector3.ZERO
		_detour_side = -_detour_side
		return goal
	_edge_in -= 1
	if _edge_in > 0:
		return _detour
	_edge_in = EDGE_EVERY
	var walked := _edge_len
	_edge_len = 0.0
	if to_goal.length() < _detour_from - 0.3 and not _hits(goal * clampf(to_goal.length() - 1.0, 0.0, 1.5)):
		_detour = Vector3.ZERO
		_detour_side = 0.0
		return goal
	for i in 8:   # prima un po' verso il bordo, poi dritto, poi sempre più in fuori: la prima direzione libera
		var turn := walked / EDGE_RADIUS if i == 0 else -deg_to_rad(30.0 * (i - 1))
		var d := _detour.rotated(Vector3.UP, turn * _detour_side)
		if not _hits(d * EDGE_PROBE):
			_detour = d
			break
	return _detour


func _hits(motion: Vector3, lift := 0.0) -> bool:
	return test_move(global_transform.translated(Vector3.UP * lift), motion, _bump) and (_bump.get_normal().y < FLOOR_Y or (_lump and _bump.get_collider() == _lump))   # i pendii non contano


## Un passo quando la clip di corsa o camminata supera uno dei suoi appoggi (anche a cavallo del giro).
func _footsteps() -> void:
	if _steps == null:
		return
	var clip := _anim.current_animation
	var pos := _anim.current_animation_position
	if clip != _step_clip:
		_step_clip = clip
		_step_pos = pos
		return
	var times := run_step_times if clip == clip_run else walk_step_times if clip == clip_walk else PackedFloat32Array()
	for t in times:
		if (_step_pos < t and t <= pos) or (pos < _step_pos and (t > _step_pos or t <= pos)):
			_steps.play()
			_leave_prints()
			break
	_step_pos = pos


## Un gesto può avere segnati dentro (meta `cues` della clip: [secondo, cosa, osso]) gli istanti in cui il corpo fa qualcosa che si deve
## vedere: un pugno a terra, un piede che raspa, una mano che lancia. Seguono la clip, anche quando gira più piano.
func _play_cues() -> void:
	var clip := _anim.current_animation
	var pos := _anim.current_animation_position
	if clip != _cue_clip:
		_cue_clip = clip
		_cue_pos = -1.0
		_cues = _anim.get_animation(clip).get_meta(&"cues", []) if clip else []
	for one: Array in _cues:
		if (_cue_pos < one[0] and one[0] <= pos) or (pos < _cue_pos and (one[0] > _cue_pos or one[0] <= pos)):
			cue(one[1], bone_at(one[2]))
	_cue_pos = pos


## Un istante del gesto, con l'osso che lo fa. Qui solo quello che si alza da terra: chi ha effetti suoi li aggiunge (LordKing).
func cue(what: StringName, at: Transform3D) -> void:
	var ahead := _flat(global_basis.z).normalized()
	match what:
		&"burst":
			_burst_out()
		&"knock", &"scoop":
			Passing.stir(self, at.origin, 7)
		&"scrape":
			Passing.stir(self, at.origin, 9, -ahead * 2.2, 0.12)
			sound(data.step_sound, self, 0.8)
		&"skid":
			Passing.stir(self, at.origin, 8, ahead * 1.8, 0.15)
		&"rise":
			for i in 3:
				Passing.stir(self, global_position + ahead.rotated(Vector3.UP, randf() * TAU) * randf_range(0.8, 2.4), 5)


## Dov'è adesso un osso, nel mondo (dov'è lui, se non ce l'ha).
func bone_at(bone: StringName) -> Transform3D:
	var skeleton := _bones()
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i) if i >= 0 else global_transform


func _bones() -> Skeleton3D:
	if _skeleton == null:
		_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	return _skeleton


## Le orme delle zampe (o dei piedi) che in questo istante toccano terra.
func _leave_prints() -> void:
	if _soles.is_empty():
		_bones()
		for bone: StringName in [&"LeftToes", &"RightToes", &"frontToe.L", &"frontToe.R", &"rearToe.L", &"rearToe.R"]:
			if _skeleton.find_bone(bone) >= 0:
				_soles.append(_skeleton.find_bone(bone))
	var kind := GroundMarks.Kind.BOOT if _soles.size() == 2 else GroundMarks.Kind.PAW if _girth < BIG_GIRTH else GroundMarks.Kind.BIG_PAW
	GroundMarks.tread(_skeleton, _soles, kind, rotation.y)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() > 0.0001:
		var turn := angle_difference(rotation.y, atan2(dir.x, dir.z)) * (1.0 - exp(-turn_speed * delta))   # il modello guarda +Z
		rotation.y += clampf(turn, -TURN_MAX * delta, TURN_MAX * delta)


## Posato sul terreno vero (Ground) sotto le quattro zampe: quota media degli appoggi e corpo inclinato come il pendio,
## così sui dislivelli non resta sollevato da un lato né affondato dall'altro.
func _snap(instant := false) -> void:
	if not _terrain:
		return
	var data := _terrain.data
	var p := global_position + _lies
	var f := _flat(global_basis.z).normalized() * _half_len
	var r := _flat(global_basis.x).normalized() * _half_wid
	var front := Ground.height(data, p + f)
	var back := Ground.height(data, p - f)
	var right := Ground.height(data, p + r)
	var left := Ground.height(data, p - r)
	if not (is_finite(front) and is_finite(back) and is_finite(right) and is_finite(left)):
		return
	var up := Vector3(-(right - left) / (2.0 * _half_wid), 1.0, -(front - back) / (2.0 * _half_len)).normalized()
	global_position.y = (front + back + right + left) * 0.25 + (global_basis * up).dot(_lies) / up.y
	_tilt = Quaternion(Vector3.UP, up) if instant else _tilt.slerp(Quaternion(Vector3.UP, up), 1.0 - exp(-12.0 * get_physics_process_delta_time()))
	_pose_model()


## Pendio e contraccolpo insieme: chi cambia uno dei due passa di qui, se no l'altro si perde.
func _pose_model() -> void:
	_model.basis = Basis(_recoil * _tilt) * _rest_basis


## Il modello si piega dalla parte opposta a chi l'ha colpito e torna su. Sotto i piedi (pali) non c'è una parte: resta dritto.
func _recoil_from(from: Vector3) -> void:
	var away := _flat(global_position - from)
	if away.length_squared() < 0.01:
		return
	var axis := (global_basis.inverse() * Vector3.UP.cross(away)).normalized()
	var start := _recoil
	var lean := Quaternion(axis, deg_to_rad(RECOIL_DEG[data.rank]))
	if _recoiling:
		_recoiling.kill()
	_recoiling = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_recoiling.tween_method(_lean.bind(start, lean), 0.0, 1.0, RECOIL_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_recoiling.tween_method(_lean.bind(lean, Quaternion.IDENTITY), 0.0, 1.0, RECOIL_BACK).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _lean(weight: float, start: Quaternion, end: Quaternion) -> void:
	_recoil = end if weight >= 1.0 else start.slerp(end, weight)
	_pose_model()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Sotto la schermata di caricamento (LoadingScreen): come si vedrà colpito e abbattuto, così la GPU ne prepara la grafica prima del primo colpo.
func warm(holder: Node3D, at: Vector3) -> void:
	Passing.warm(self, _model, _overlay, holder, at)


## Il lampo del colpo sta addosso solo mentre si vede: anche trasparente, ridisegnerebbe tutto il nemico a ogni fotogramma.
func _wear_overlay(material: Material) -> void:
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = material if material else shade


func _on_damaged(amount: float, from: Vector3) -> void:
	if not _hit_by_rival():                # i colpi che si danno fra loro non hanno numeri
		DamageNumber.spawn(get_parent(), global_position + Vector3.UP * (health.bar_height + 0.8), amount)
	if is_instance_valid(health.attacker) and health.attacker.is_in_group(&"player"):
		hurt_by_player = true
		if _rival:
			turn_on(null)
	if Burning.ticking:
		pass                               # arde: la fiamma si vede, un verso ogni vampata sembrerebbe un colpo in più
	elif shielded():
		sound(data.guard_sound, self)
	elif health.is_alive():                # il colpo lo suona chi lo dà (Player._sound_blow), da morto `death_sound` (_on_died)
		_voice.cry(EnemyVoice.HURT, data.hit_sound, data.voice_pitch)
	_spawn_hit_fx(from)
	var toward := _flat(from - global_position)
	HitSpark.spawn(get_parent(), global_position + toward.limit_length(0.4) + Vector3.UP * clampf(health.bar_height * 0.5, 0.5, 1.5), from,
			HitSpark.GOLD if DamageNumber.strong else HitSpark.STEEL, 1.9 if DamageNumber.strong else 1.3)
	_recoil_from(from)
	asleep = false
	if _goal and _flat(from - global_position).length() > 0.5:   # più vicino: non è un colpo, sono i pali che ha sotto i piedi
		_grudge = MARCH_GRUDGE
	if _moves:
		_moves.wounded(health.health / health.max_health)
	if _flash:
		_flash.kill()
	_overlay.set_shader_parameter(&"strength", flash_strength)
	_wear_overlay(_overlay)
	_flash = create_tween()
	_flash.tween_interval(FLASH_HOLD)
	_flash.tween_property(_overlay, ^"shader_parameter/strength", 0.0, FLASH_FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_flash.tween_callback(_wear_overlay.bind(null))
	# Colpito da fermo, o tornando mentre il PG è ancora nel territorio: insegue. Tornando con il PG fuori no,
	# se no non si scappa.
	if health.is_alive() and _player and (state in [State.IDLE, State.WANDER] or (state == State.RETURN and _in_territory(REAGGRO_MARGIN))):
		_set_state(State.CHASE)


## Un colpo che arriva adesso lo ferma lo scudo.
func shielded() -> bool:
	return data.guard > 0.0 and health.damage_reduction > 0.0


## Non ti ha ancora visto: fermo o che vaga (runa Dagaz: il primo colpo).
func unaware() -> bool:
	return state in [State.IDLE, State.WANDER]


## Fermo dov'è per `seconds`: non cammina, non colpisce, un colpo già partito va a vuoto (Boato, Radici).
func hold(seconds: float) -> void:
	if state == State.DEAD:
		return
	_held = maxf(_held, seconds)
	if _voice.attacking():
		_voice.cut()                       # il colpo che annunciava non arriva più
	velocity = Vector3.ZERO
	_anim.speed_scale = 0.0
	if data.guard > 0.0:
		health.damage_reduction = 0.0      # lo scudo gli cade
	if _moves and _moves.current:
		# il colpo annunciato non arriva più; se ha già colpito la pausa gli resta, se no fermarlo lo farebbe riattaccare prima
		_cooldown = _moves.current.recover + _pause_after(_moves.current) if _moves.has_hit() else 0.0
		_moves.cancel()


## Stordito (Balzo): fermo per `seconds`, con l'anello ai piedi, e il colpo che dava va a vuoto. Un re la metà, e mai mentre ne
## annuncia uno: quello si schiva. Se ha appena colpito resta scoperto di più.
func daze(seconds: float, color: Color) -> void:
	if state == State.DEAD:
		return
	var busy := data.rank == EnemyData.Rank.BOSS and _moves != null and _moves.current != null
	if data.rank == EnemyData.Rank.BOSS:
		seconds *= 0.5
	if busy and not _moves.is_open():
		return
	if busy:
		_moves.stay_open(seconds)
	else:
		hold(seconds)
	HoldMark.put(self, seconds, color)


## Va piano per `seconds`: `factor` 0,5 = metà velocità. Vale il rallentamento più forte.
func slow(factor: float, seconds: float) -> void:
	_slow_factor = minf(factor, _slow_factor) if _slow_left > 0.0 else factor
	_slow_left = maxf(_slow_left, seconds)


## Spinto via: `speed` m/s lungo `direction`, si ferma in fretta (Vampa).
func push(direction: Vector3, speed: float) -> void:
	if state != State.DEAD:
		_push = _flat(direction).normalized() * speed * PUSH_SNAP


## Pelo, schegge d'osso o faville verso chi colpisce, all'altezza del corpo. Nel genitore: resta anche se il nemico sparisce.
## Un colpo largo in mezzo a un gruppo non ne accende più di MAX_HIT_FX: il più vecchio, già sfumato, lascia il posto.
func _spawn_hit_fx(from: Vector3) -> void:
	if hit_fx == null:
		return
	var toward := _flat(from - global_position)
	toward = toward.normalized() if toward.length_squared() > 0.0001 else global_basis.z
	var live := get_tree().get_nodes_in_group(HIT_FX)
	for old in live.slice(0, maxi(live.size() - MAX_HIT_FX + 1, 0)):
		old.remove_from_group(HIT_FX)      # subito: `queue_free` lo toglie solo a fine fotogramma
		old.queue_free()
	var fx := hit_fx.instantiate() as Node3D
	fx.add_to_group(HIT_FX)
	var parent := get_parent() as Node3D
	var at := Transform3D(Basis.looking_at(toward), global_position + toward * 0.3 + Vector3.UP * 0.55)
	fx.transform = parent.global_transform.affine_inverse() * at   # prima di entrare: le particelle partono subito
	parent.add_child(fx)


## Player usa e getta nel genitore, come il manichino: il suono finisce anche se il nemico sparisce.
## `at` = nodo dove suona (il nemico, o il PG per la carne del morso). La sua voce passa da EnemyVoice.
func sound(stream: AudioStream, at: Node3D, pitch := 1.0, volume_db := 0.0, wait := 0.0) -> AudioStreamPlayer3D:
	if stream == null or at == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = hit_volume_db + volume_db
	p.pitch_scale = pitch
	p.unit_size = 6.0                      # la camera di gioco sta a ~14 m
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = at.global_position + Vector3.UP * 0.6
	var now := p.notification.bind(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)   # parte adesso, non al prossimo passo di fisica (Player._play_at)
	if wait > 0.0:
		var timer := get_tree().create_timer(wait, false)
		timer.timeout.connect(p.play)
		timer.timeout.connect(now)
	else:
		p.play()
		now.call()
	return p


func _on_died() -> void:
	if _moves:
		_moves.cancel()
	if data.death_move:
		_burst(data.death_move)
	if _aura:
		_aura.queue_free()
		_aura = null
	_end_fight(true)
	_in_full()
	_anim.speed_scale = 1.0
	_anim.play(clip_dead, 0.15)
	_voice.cry(EnemyVoice.DEATH, data.death_sound, data.voice_pitch)   # guaito, caduta a 0,68 s, lamento
	if data.rank == EnemyData.Rank.COMMON and is_instance_valid(health.attacker) and health.attacker.is_in_group(&"player"):
		Melee.hitstop(get_tree(), KILL_STOP)   # forti e re hanno già il loro rallentatore (Player)
	create_tween().tween_property(_model, "position:y", -dead_drop, 0.4).set_delay(0.5)   # mentre tocca terra
	_pass_away(_anim.get_animation(clip_dead).length)
	if hurt_by_player or not _hit_by_rival():   # l'ha abbattuto un viandante, da solo: non è merito del PG
		GameEvents.enemy_killed.emit(data, self)


## Quello che resta di lui, mentre cade (la clip dura `falls` secondi): si sgretola o scivola, poi è un contenitore o sparisce.
func _pass_away(falls: float) -> void:
	var away := _flat(global_position - health.attacker.global_position) if is_instance_valid(health.attacker) else -_flat(global_basis.z)
	if remains:
		_ending = Passing.crumble(self, _model, away.normalized(), falls)
	else:
		_slide(away.normalized(), falls * LANDS)
	if spoils:
		var items := data.drops.duplicate()   # la risorsa è condivisa: il tiro va su una copia
		for item in data.chance_drops:
			if randf() < data.chance_drops[item]:
				items[item] = items.get(item, 0) + 1
		_become_corpse(items)
	else:
		_lie_down()
		get_tree().create_timer(BODY_STAYS, false).timeout.connect(_vanish)
	state_changed.emit()


func _hit_by_rival() -> bool:
	return is_instance_valid(health.attacker) and health.attacker is Enemy


## Cerchio che resta dove cade (draugr di brina): annunciato, poi prende chi non si è spostato.
func _burst(move: EnemyMoveData) -> void:
	var warning := Telegraph.circle(get_parent(), global_position, move.reach, move.warning, Telegraph.FROST if move.icy else Telegraph.DANGER)
	var near := _player
	var damage := move.damage * might
	var spot := global_position
	var at := get_parent() as Node3D
	warning.landed.connect(func() -> void:
		EnemyMoves.impact(at, move, spot, Vector3.BACK, warning)
		if is_instance_valid(self) and is_inside_tree():
			sound(move.impact_sound, self)
		if is_instance_valid(near) and warning.covers(near.global_position):
			Health.of(near).damage(damage, spot)
			EnemyMoves.chill(near, move.slow, move.slow_time))


## Il colpo mortale lo fa scivolare via, finché non trova qualcosa: sulla neve di più, e resta il solco. `lands` = secondi in cui cade.
func _slide(away: Vector3, lands: float) -> void:
	var snowy := Passing.on_snow(self)
	var far := SLIDE * (1.0 if snowy else 0.5) * clampf(0.38 / _girth, 0.35, 1.0)
	var hit := KinematicCollision3D.new()
	if test_move(global_transform.translated(Vector3.UP * 0.3), away * far, hit):
		far = maxf(hit.get_travel().length() - 0.1, 0.0)
	var from := global_position
	var mark := {last = Vector3.INF, began = false}   # da quando tocca terra: prima è ancora in piedi
	var move := func(t: float) -> void:
		global_position = Vector3(from.x + away.x * far * t, global_position.y, from.z + away.z * far * t)
		_snap()
		if mark.last.is_finite() and (_flat(global_position - mark.last).length() >= FURROW_EVERY or t == 1.0):
			GroundMarks.drag(GroundMarks.Kind.FURROW, mark.last, global_position, not mark.began, t == 1.0)
			mark.last = global_position
			mark.began = true
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(move, 0.0, 1.0, lands * 0.65 + SLIDE_ON).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(lands * 0.35)
	tween.tween_callback(func() -> void:
		Passing.imprint(self, _model)
		state_changed.emit())              # il salvataggio sa dove si è fermato
	create_tween().tween_callback(func() -> void:
		mark.last = global_position
		_lie_flat()
		Passing.land(self, _model, away, snowy)).set_delay(lands)


## Il corpo disteso segue il terreno che ha sotto davvero: cadendo finisce anche un metro più in là di dov'era in piedi.
func _lie_flat() -> void:
	_lies = _flat(Passing.middle(_model) - global_position)
	_half_len = maxf(_half_len, LYING)


## Morto: fermo, fuori dai bersagli, attraversabile.
func _lie_down() -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	remove_from_group(Targeting.GROUP)
	$Shape.set_deferred(&"disabled", true)


## Il cadavere è un contenitore col bottino.
func _become_corpse(items: Dictionary) -> void:
	_lie_down()
	add_to_group(LootContainer.GROUP)
	var loot := LootContainer.new()
	add_child(loot)
	loot.fill(items)
	loot.changed.connect(state_changed.emit)
	loot.changed.connect(_show_on_map)
	loot.changed.connect(_glitter)
	loot.emptied.connect(_vanish)
	_show_on_map()
	_glitter()


## Sulla minimappa il cadavere è un teschio: oro finché il PG non ci guarda dentro, poi oro spento.
func _show_on_map() -> void:
	var marker := get_node_or_null(^"MapMarker") as MapMarker
	if marker:
		marker.icon = MAP_OPENED if LootContainer.of(self).opened else MAP_CLOSED
		marker.grow = 1.0
		marker.alert = false


## Se ha addosso qualcosa di non comune, faville del suo colore (come i bauli) finché il PG non ci guarda dentro.
func _glitter() -> void:
	var loot := LootContainer.of(self)
	var motes := get_node_or_null(^"Motes") as Motes
	if loot.opened:
		if motes:
			motes.stop()
	elif not motes and loot.rarity() > ItemData.Rarity.COMMON:
		Motes.over(self, Motes.GLOWS[loot.rarity()], Vector3.UP * 0.45, Vector3(0.45, 0.1, 0.45))


## Se ne va senza morire (assalto finito): non è più un bersaglio e si perde nella nebbia.
func fade_away() -> void:
	_lie_down()
	_vanish()


## Cadavere svuotato, o senza bottino: si disfa e sparisce.
func _vanish() -> void:
	gone = true
	if is_in_group(LootContainer.GROUP):
		remove_from_group(LootContainer.GROUP)
	if has_node(^"MapMarker"):
		$MapMarker.remove_from_group(MapMarker.GROUP)   # mentre si disfa non è più sulla minimappa
	state_changed.emit()
	if _ending and _ending.is_running():
		await _ending.finished             # svuotato mentre si sta ancora sgretolando
	Passing.fade(self).chain().tween_callback(queue_free)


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
	_snap(true)
	health.health = 0.0
	_anim.play(clip_dead, 0.0)
	_anim.seek(_anim.current_animation_length, true)
	_model.position.y = -dead_drop
	_lie_flat()
	_snap(true)
	Passing.rest(self, _model)
	_become_corpse({})
	LootContainer.of(self).opened = saved.get("opened", false) == true
	LootContainer.of(self).load_saved(saved.get("loot", []))
	if LootContainer.of(self).is_empty():
		gone = true
		queue_free()
