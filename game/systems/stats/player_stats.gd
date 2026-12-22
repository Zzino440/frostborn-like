class_name PlayerStats
extends Node
## Statistiche del personaggio, sommate da più fonti: vestiti (Equipment), livello e rune (Progress), effetti a tempo di
## cibo e galdr (`add_buff`). Chi le usa legge `value(stat)` e ascolta `changed`; chi le dà si registra con `add_source`.
## docs/progression.md → «Statistiche». Figlio del Player.

signal changed
signal buffs_changed   ## un effetto a tempo è partito, si è rinnovato o è finito (icone dell'HUD)

const PART := &"buffs"          ## parte del salvataggio
const KEPT_FROM := 60.0         ## da questa durata in su (cibo, «Riposato») un effetto resta anche chiudendo il gioco; un galdr no

## Un effetto a tempo (cibo, unguento, galdr, «Riposato»): lo stesso `id` si rinnova, non si somma.
class Buff extends RefCounted:
	var id: StringName
	var title := ""
	var icon: Texture2D
	var modifiers: Array[StatModifier] = []
	var time_left := 0.0
	var duration := 0.0

var _sources: Dictionary[StringName, Callable] = {}   ## id → func(stat: StatModifier.Stat) -> float
var _buffs: Dictionary[StringName, Buff] = {}


## Una fonte di statistiche: `give(stat) -> float`. Quando cambia, la fonte chiama `refresh`.
func add_source(id: StringName, give: Callable) -> void:
	_sources[id] = give
	changed.emit()


func refresh() -> void:
	changed.emit()


## Somma di tutte le fonti per quella statistica (0 = nessuna).
func value(stat: StatModifier.Stat) -> float:
	var total := 0.0
	for id in _sources:
		if _sources[id].is_valid():
			total += _sources[id].call(stat)
	for id in _buffs:
		for modifier in _buffs[id].modifiers:
			if modifier.stat == stat:
				total += modifier.value
	return total


## Moltiplicatore per le statistiche in frazione: 1 + somma (mai sotto 0,1).
func factor(stat: StatModifier.Stat) -> float:
	return maxf(1.0 + value(stat), 0.1)


func add_buff(id: StringName, title: String, icon: Texture2D, modifiers: Array[StatModifier], seconds: float) -> void:
	var buff := Buff.new()
	buff.id = id
	buff.title = title
	buff.icon = icon
	buff.modifiers = modifiers
	buff.time_left = seconds
	buff.duration = seconds
	_buffs[id] = buff
	buffs_changed.emit()
	changed.emit()


func remove_buff(id: StringName) -> void:
	if _buffs.erase(id):
		buffs_changed.emit()
		changed.emit()


func has_buff(id: StringName) -> bool:
	return _buffs.has(id)


## Effetti attivi, dal primo messo.
func buffs() -> Array[Buff]:
	var out: Array[Buff] = []
	out.assign(_buffs.values())
	return out


func clear_buffs() -> void:
	if not _buffs.is_empty():
		_buffs.clear()
		buffs_changed.emit()
		changed.emit()


func _process(delta: float) -> void:
	for id in _buffs.keys():
		var buff := _buffs[id]
		buff.time_left -= delta
		if buff.time_left <= 0.0:
			remove_buff(id)


# --- Salvataggio: conta solo il tempo giocato ----------------------------------------------------------------

func _enter_tree() -> void:
	SaveGame.register_part(PART, _save, _load)


func _exit_tree() -> void:
	SaveGame.unregister_part(PART)


func _save() -> Dictionary:
	var out := []
	for buff: Buff in _buffs.values():
		if buff.duration >= KEPT_FROM:
			out.append({"id": buff.id, "title": buff.title, "icon": buff.icon.resource_path if buff.icon else "",
					"left": buff.time_left, "time": buff.duration,
					"stats": buff.modifiers.map(func(m: StatModifier) -> Array: return [m.stat, m.value])})
	return {"active": out}


## {} = partita nuova: nessun effetto.
func _load(saved: Dictionary) -> void:
	clear_buffs()
	var active: Variant = saved.get("active")
	for entry: Variant in active if active is Array else []:
		if not entry is Dictionary or not entry.get("stats") is Array or float(entry.get("left", 0.0)) <= 0.0:
			continue
		var modifiers: Array[StatModifier] = []
		for pair: Variant in entry.stats:
			if pair is Array and pair.size() == 2 and int(pair[0]) in StatModifier.Stat.values():
				modifiers.append(StatModifier.make(int(pair[0]), float(pair[1])))
		var icon := str(entry.get("icon", "")).simplify_path()
		add_buff(StringName(str(entry.get("id", ""))), str(entry.get("title", "")),
				load(icon) as Texture2D if icon.begins_with("res://assets/") and ResourceLoader.exists(icon) else null,
				modifiers, float(entry.get("time", 0.0)))
		_buffs[StringName(str(entry.get("id", "")))].time_left = float(entry.left)
