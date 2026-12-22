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
@export var more_impacts := PackedFloat32Array()   ## altri impatti nella stessa clip, in secondi dall'inizio (pugni alternati)
@export var ranged := false            ## tira invece di colpire: `attack.reach` = distanza di tiro
@export var projectile: PackedScene    ## modello della freccia (punta verso −Z)
@export var drops: Dictionary[ItemData, int] = {}   ## bottino nel cadavere
@export var chance_drops: Dictionary[ItemData, float] = {}   ## in più nel cadavere, 1 pezzo con questa probabilità (0–1)
@export_group("Suoni")                 ## bus SFX; docs/gameplay.md → «Suoni del lupo»
@export var alert_sound: AudioStream    ## ti avvista e parte (ringhio)
@export var attack_sound: AudioStream   ## parte col morso, impatto a `windup`
@export var bite_hit_sound: AudioStream ## sul PG, solo se il morso lo prende (carne)
@export var hit_sound: AudioStream      ## colpito ma vivo
@export var death_sound: AudioStream    ## morte, già montata a tempo con la caduta della clip
@export var step_sound: AudioStream     ## zampe a terra, ai tempi `Enemy.run_step_times` / `walk_step_times`
@export var idle_sound: AudioStream     ## ogni tanto da fermo, con la clip `Enemy.clip_idle_call` (ululato)
@export var idle_sound_every := Vector2(25.0, 50.0)   ## secondi tra un verso da fermo e l'altro (a caso nell'intervallo)
