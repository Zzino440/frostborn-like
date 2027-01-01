class_name ArmorSet
extends Node
## Cosa danno i capi dello stesso tipo addosso (docs/balance.md → «Armature per tipo»): il numero dei tre capi è una fonte di
## PlayerStats, le abilità dei cinque le chiama il Player quando prende un colpo e quando ne schiva uno; il veggente guarda da sé
## chi sta per colpire. Figlio del Player.

const WALL := &"iron_wall"             ## finché l'effetto si vede sotto la vita, il muro deve ancora tornare
const WALL_TIME := 12.0
const WALL_LETS := 0.5                 ## quanto passa del colpo parato
const WALL_OPEN := 1.0                 ## secondi in cui chi l'ha dato resta scoperto (chi è schivato 2,4)
const WALL_PUSH := 2.0                 ## m/s: chi l'ha dato fa un passo indietro
const STEP := &"wolf_step"
const STEP_SPEED := 0.2
const STEP_TIME := 3.0
const SIGHT := &"seer_sight"           ## come WALL: finché si vede, deve ancora tornare
const SIGHT_TIME := 12.0
const SIGHT_SLOW := Vector2(0.6, 0.35)     ## x = secondi veri in cui rallenta, y = velocità del gioco: il lampo dura 1 s invece di 0,6
const WALL_ICON := preload("res://assets/ui/icons/ui_shield.tres")
const STEP_ICON := preload("res://assets/ui/icons/ui_paws.tres")
const SIGHT_ICON := preload("res://assets/ui/icons/ui_foresight.tres")
const WALL_SOUND := preload("res://assets/third_party/freesound/fight/shield_block_02.ogg")
const SIGHT_SOUND := preload("res://assets/third_party/freesound/galdr/song_ready.ogg")
const WAITS := {                       ## quelle che si ricaricano: effetto, icona, secondi, cosa fa in poche parole (ArmorKind.SKILLS lo dice per intero)
	ItemData.Armor.WARRIOR: [WALL, WALL_ICON, WALL_TIME, "dimezza un colpo e scopre chi l'ha dato"],
	ItemData.Armor.SEER: [SIGHT, SIGHT_ICON, SIGHT_TIME, "rallenta il tempo quando un colpo ti prende"],
}
const IRON := Color("d5dde3")
const AMBER := Color("f0b660")

var off := false                       ## petto nudo (Oaths): i bonus di tipo non contano

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	set_physics_process(false)
	_player.equipment.changed.connect(func() -> void: set_physics_process(ArmorKind.count(_player.equipment, ItemData.Armor.SEER) >= ArmorKind.FULL))


## Vede prima: si accende il lampo di un colpo che lo prenderebbe, e il tempo rallenta. Non mentre rotola: quel colpo l'ha già schivato.
func _physics_process(_delta: float) -> void:
	if off or _player.stats.has_buff(SIGHT) or _player.health.invulnerable or not _player.health.is_alive():
		return
	var foe := Enemy.next_striker()
	if foe and foe.blow_left(true) <= EnemyMoveData.READ:
		_foresee()


func _foresee() -> void:
	_recharge(ItemData.Armor.SEER)
	var at := _player.global_position + Vector3.UP
	Burst.spawn(_player.get_parent(), at + Vector3.UP * 0.7, {count = 10, color = Color(1.0, 0.74, 0.36, 0.9), size = 0.07, speed = 1.6, seconds = 0.5,
			fall = 0.6, radius = 0.35, glow = true})
	_player.sound_at(SIGHT_SOUND, at)
	DamageNumber.word(_player.get_parent(), at + Vector3.UP * 1.3, "Visto!", AMBER)
	Melee.hitstop(get_tree(), SIGHT_SLOW.x, SIGHT_SLOW.y)


## Usata: deve tornare. Finché l'effetto c'è, `has_buff` dice che non è pronta.
func _recharge(kind: ItemData.Armor) -> void:
	_player.stats.add_buff(WAITS[kind][0], ArmorKind.SKILLS[kind][0], WAITS[kind][1], [] as Array[StatModifier], WAITS[kind][2], "",
			WAITS[kind][3], PlayerStats.Kind.WAIT)


## Muro di ferro e Vede prima quando proteggono: stanno accese fra gli effetti (BuffStrip); mentre si ricaricano ci pensa `_recharge`.
func ready_skills() -> Array[PlayerStats.Buff]:
	var out: Array[PlayerStats.Buff] = []
	for kind: ItemData.Armor in WAITS:
		if _has(kind, ArmorKind.FULL) and not _player.stats.has_buff(WAITS[kind][0]):
			var buff := PlayerStats.Buff.new()
			buff.id = WAITS[kind][0]
			buff.title = ArmorKind.SKILLS[kind][0]
			buff.icon = WAITS[kind][1]
			buff.text = WAITS[kind][3]
			buff.kind = PlayerStats.Kind.READY
			out.append(buff)
	return out


## Fonte di PlayerStats: quello che danno tre capi dello stesso tipo.
func give(stat: StatModifier.Stat) -> float:
	var total := 0.0
	for kind: ItemData.Armor in ArmorKind.GIVES:
		if ArmorKind.GIVES[kind][0] == stat and _has(kind, ArmorKind.SOME):
			total += ArmorKind.GIVES[kind][1]
	return total


## Muro di ferro: è pronto e il colpo l'ha dato qualcuno (trappole e braci no).
func can_parry() -> bool:
	return _has(ItemData.Armor.WARRIOR, ArmorKind.FULL) and not _player.stats.has_buff(WALL) and is_instance_valid(_player.health.attacker)


## Para il colpo: quanto ne passa. Lui resta dov'è, anche sotto un colpo pesante; chi l'ha dato fa un passo indietro e resta scoperto
## un attimo, un re no.
func parry(amount: float) -> float:
	_recharge(ItemData.Armor.WARRIOR)
	_player.health.heavy = false       # il muro regge: non lo sposta niente
	var at := _player.global_position + Vector3.UP
	Burst.spawn(_player.get_parent(), at, {count = 14, color = Color(1.0, 0.86, 0.6, 0.95), size = 0.12, speed = 4.5, seconds = 0.4,
			fall = -6.0, radius = 0.4, glow = true})
	_player.sound_at(WALL_SOUND, at)
	DamageNumber.word(_player.get_parent(), at + Vector3.UP * 1.3, "Parato!", IRON)
	var foe := _player.health.attacker as Enemy
	if foe and foe.data.rank != EnemyData.Rank.BOSS:
		foe.overreach(WALL_OPEN, true)
		foe.push(foe.global_position - _player.global_position, WALL_PUSH)
	return amount * WALL_LETS


## Passo di lupo: ha schivato davvero un colpo. Vero = la schivata è di nuovo pronta.
func slipped() -> bool:
	if not _has(ItemData.Armor.HUNTER, ArmorKind.FULL):
		return false
	_player.stats.add_buff(STEP, ArmorKind.SKILLS[ItemData.Armor.HUNTER][0], STEP_ICON,
			[StatModifier.make(StatModifier.Stat.MOVE_SPEED, STEP_SPEED)] as Array[StatModifier], STEP_TIME)
	return true


func _has(kind: ItemData.Armor, pieces: int) -> bool:
	return not off and ArmorKind.count(_player.equipment, kind) >= pieces
