class_name EnemyData
extends Resource
## Definizione di un nemico (data/enemies/*.tres): vita, movimento, morso e bottino. Lo legge game/world/enemies/enemy.gd.
## docs/gameplay.md → «Primo mostro: lupo e pressione».

@export var display_name := ""
@export var max_health := 90.0
@export var bar_height := 1.5          ## metri sopra la base del corpo dove sta la barra della vita
@export var speed := 3.0               ## m/s inseguendo (tornando cammina più piano, Enemy.return_speed)
@export var detect_range := 10.0       ## vede il PG entro questi metri
@export var leash_range := 30.0        ## oltre questi metri dal suo punto lascia perdere e torna (riattacca se il PG rientra)
@export var attack: AttackData         ## danno, portata e arco del morso (Melee.hit)
@export var attack_interval := 1.6     ## secondi tra l'inizio di un morso e il successivo
@export var windup := 0.38             ## secondi dall'inizio della clip del morso all'impatto
@export var drops: Dictionary[ItemData, int] = {}   ## bottino nel cadavere
@export var hit_sound: AudioStream
