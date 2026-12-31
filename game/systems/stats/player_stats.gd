class_name PlayerStats
extends Node
## Statistiche del personaggio, sommate da più fonti: vestiti (Equipment), livello e rune (Progress), effetti a tempo di
## cibo e galdr (`add_buff`). Chi le usa legge `value(stat)` e ascolta `changed`; chi le dà si registra con `add_source`.
## docs/progression.md → «Statistiche». Figlio del Player.

signal changed
signal buffs_changed   ## un effetto a tempo è partito, si è rinnovato o è finito (icone dell'HUD)

enum Kind { GOOD, BAD, WAIT, READY }   ## a favore, contro, abilità che si ricarica, abilità pronta (come li mostra BuffStrip)

## Un effetto a tempo (cibo, unguento, galdr, «Riposato»): lo stesso `id` si rinnova, non si somma.
class Buff extends RefCounted:
	var id: StringName
	var title := ""
	var icon: Texture2D
	var modifiers: Array[StatModifier] = []
	var time_left := 0.0
	var duration := 0.0
	var badge := ""                   ## numero sull'icona, se cresce («+12%»)
	var text := ""                    ## cosa fa, quando i modificatori non lo dicono (o non dicono tutto)
	var kind := Kind.GOOD

	## Cosa fa, a parole: per chi tocca la sua icona.
	func words() -> String:
		return text if text else ", ".join(modifiers.map(func(m: StatModifier) -> String: return StatModifier.describe(m.stat, m.value)))

const LASTING := 60.0   ## secondi: gli effetti che durano almeno così restano nel salvataggio
const REDRAWN := {"res://assets/third_party/game_icons/campfire.svg": "res://assets/ui/icons/ui_fire.tres"}   ## «Riposato» nei salvataggi fino al 30/12/2026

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


## Toglie una fonte (gli aiuti del tumulo senza fondo, quando si esce).
func remove_source(id: StringName) -> void:
	if _sources.erase(id):
		refresh()


## Moltiplicatore per le statistiche in frazione: 1 + somma (mai sotto 0,1).
func factor(stat: StatModifier.Stat) -> float:
	return maxf(1.0 + value(stat), 0.1)


func add_buff(id: StringName, title: String, icon: Texture2D, modifiers: Array[StatModifier], seconds: float, badge := "", text := "",
		kind := Kind.GOOD) -> void:
	var buff := Buff.new()
	buff.id = id
	buff.title = title
	buff.icon = icon
	buff.modifiers = modifiers
	buff.time_left = seconds
	buff.duration = seconds
	buff.badge = badge
	buff.text = text
	buff.kind = kind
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


## Gli effetti lunghi (cibo, «Riposato») per il salvataggio: su telefono il gioco si chiude spesso, il pasto non si perde.
func state() -> Dictionary:
	var out := []
	for buff in buffs():
		if buff.duration >= LASTING and buff.time_left > 1.0 and buff.icon:
			out.append({"id": buff.id, "title": buff.title, "icon": buff.icon.resource_path, "left": snappedf(buff.time_left, 0.1), "of": buff.duration,
					"gives": buff.modifiers.map(func(m: StatModifier) -> Array: return [m.stat, m.value])})
	return {"buffs": out} if out else {}


## Rimette gli effetti di state(); {} = nessuno. Le voci rovinate si saltano.
func restore(saved: Dictionary) -> void:
	clear_buffs()
	for entry: Variant in saved.get("buffs", []):
		var icon := str(entry.get("icon", "")) if entry is Dictionary else ""
		icon = REDRAWN.get(icon, icon)
		if not ResourceLoader.exists(icon):
			continue
		var gives: Array[StatModifier] = []
		for pair: Variant in entry.get("gives", []):
			if pair is Array and pair.size() == 2:
				gives.append(StatModifier.make(int(pair[0]) as StatModifier.Stat, float(pair[1])))
		add_buff(StringName(str(entry.get("id", ""))), str(entry.get("title", "")), load(icon), gives, float(entry.get("left", 0.0)))
		_buffs[StringName(str(entry.get("id", "")))].duration = maxf(float(entry.get("of", 0.0)), 1.0)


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
