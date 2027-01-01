class_name EnemyData
extends Resource
## Definizione di un nemico (data/enemies/*.tres): vita, movimento, morso e bottino. Lo legge game/world/enemies/enemy.gd.
## docs/gameplay.md → «Primo mostro: lupo e pressione».

enum Rank { COMMON, ELITE, NAMED, BOSS }   ## comune, forte (anello suo), con un nome, signore di un luogo

@export var id := &""                  ## es. enemy_wolf: lo stesso del file (saga, richieste, conti delle uccisioni)
@export var display_name := ""
@export var rank := Rank.COMMON
@export var fame := 20                 ## Fama di chi lo uccide (docs/progression.md → «Fama»)
@export var biped := false             ## cammina su due piedi (runa Mannaz)
@export var max_health := 90.0
@export var bar_height := 1.5          ## metri sopra la base del corpo dove sta la barra della vita
@export var speed := 3.0               ## m/s inseguendo (tornando cammina più piano, Enemy.return_speed)
@export var detect_range := 10.0       ## vede il PG entro questi metri
@export var leash_range := 30.0        ## oltre questi metri dal suo punto lascia perdere e torna (riattacca se il PG rientra)
@export var attack: AttackData         ## danno, portata e arco del morso (Melee.hit)
@export var attack_interval := 1.6     ## secondi tra l'inizio di un morso e il successivo
@export var windup := 0.38             ## secondi dall'inizio della clip del morso all'impatto
@export_group("Mosse")                 ## docs/gameplay.md → «Nemici: gradini»
@export var moves: Array[EnemyMoveData] = []   ## vuoto = il solo attacco qui sopra (`all_moves`)
@export var keep := Vector2.ZERO       ## distanza che tiene dal PG, da–a in metri (arciere): più vicino scappa, più lontano si avvicina
@export var phases := PackedFloat32Array()     ## quote di vita (0,5…) sotto cui cambia ritmo e aggiunge mosse (re)
@export var phase_pace := 0.8          ## a ogni fase le pause tra una mossa e l'altra si accorciano così
@export_range(0.0, 0.75) var guard := 0.0      ## quota dei colpi che ferma tenendo lo scudo verso il PG; scoperto dopo un suo colpo e di fianco
@export var guard_arc := 150.0         ## gradi davanti a sé coperti dallo scudo
@export var aura_radius := 0.0         ## cerchio di freddo che si porta addosso (m, 0 = niente): si vede a terra e dentro si va piano
@export_range(0.0, 0.8) var aura_slow := 0.25
@export var death_move: EnemyMoveData  ## cerchio che lascia morendo (draugr di brina: scoppio di gelo)
@export_group("Bottino")
@export var drops: Dictionary[ItemData, int] = {}   ## bottino nel cadavere
@export var chance_drops: Dictionary[ItemData, float] = {}   ## in più nel cadavere, 1 pezzo con questa probabilità (0–1)
@export_group("Suoni")                 ## bus SFX; docs/gameplay.md → «Suoni del lupo»
@export var alert_sound: AudioStream    ## ti avvista e parte (ringhio)
@export var attack_sound: AudioStream   ## parte col morso, impatto a `windup`
@export var bite_hit_sound: AudioStream ## sul PG, solo se il morso lo prende (carne)
@export var hit_sound: AudioStream      ## colpito ma vivo: solo la voce, il colpo lo suona chi lo dà
@export var body_sound: AudioStream     ## di che cosa è fatto, sotto l'arma che lo colpisce (carne, osso, ferro, ghiaccio)
@export var death_sound: AudioStream    ## morte, già montata a tempo con la caduta della clip
@export var step_sound: AudioStream     ## zampe a terra, ai tempi `Enemy.run_step_times` / `walk_step_times`
@export var idle_sound: AudioStream     ## ogni tanto da fermo, con la clip `Enemy.clip_idle_call` (ululato)
@export var guard_sound: AudioStream    ## colpo fermato dallo scudo
@export var phase_sound: AudioStream    ## cambio di fase (re)
## Altezza della voce (avviso, lamento, morte, verso da fermo): sotto 1 più grosso, sopra più piccolo. I suoni dei colpi restano com'erano.
@export_range(0.5, 1.5) var voice_pitch := 1.0
@export var idle_sound_every := Vector2(25.0, 50.0)   ## secondi tra un verso da fermo e l'altro (a caso nell'intervallo)


## Le mosse che usa: le sue, o il solo attacco qui sopra detto come mossa. L'elenco è una copia: due EnemyData nati da `duplicate()`
## hanno lo stesso `moves`, e chi lo cambia per uno lo toglierebbe di mano agli altri già in gioco.
func all_moves() -> Array[EnemyMoveData]:
	if not moves.is_empty():
		return moves.duplicate()
	var blow := EnemyMoveData.new()
	blow.id = &"blow"
	blow.windup = windup
	blow.recover = 0.9
	blow.damage = attack.damage
	blow.reach = attack.reach
	blow.lunge = attack.lunge
	blow.arc_deg = attack.arc_deg
	blow.distance = Vector2(0.0, attack.reach + attack.lunge - 0.4)
	blow.sound = attack_sound
	return [blow]
