class_name Woodcutter
extends HomeWork
## Il capanno del taglialegna (docs/gameplay.md → «La casa che lavora»): Bersi fa un legno ogni `every` s finché la catasta ha
## posto. Chi ha mangiato lavora a passo pieno e ogni legno costa un punto della ciotola (Homestead.fed); a ciotola vuota si serve
## da solo di carne cruda dai bauli, e se non può lavora lo stesso, a due terzi del passo. Mai fermo per il cibo.
## Il conto va a tratti, un legno alla volta: così passo e cibo sono giusti anche per una settimana a gioco chiuso.
## Ceppo grande e tettoia sono altri pezzi del recinto: accorciano `every` e alzano `cap_wood`. Tutti e due si salvano: rileggendo
## la partita il tempo passato si conta con quelli, perché gli aiuti possono essere caricati dopo il capanno.

const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const EVERY := 1200.0        ## secondi per legno a passo pieno
const QUICK := 0.8           ## quota del tempo col ceppo grande
const HUNGRY := 1.5          ## quante volte il tempo a ciotola vuota: due terzi del passo
const STACK := 20            ## la catasta
const SHED := 12             ## legni in più con la tettoia
const BLOCK_PIECE := &"build_chopping_block"
const SHED_PIECE := &"build_woodshed"

var every := EVERY
var cap_wood := STACK
var at := 0.0                ## ora della casa fino a cui il lavoro è contato; 0 = mai cominciato
var done := 0.0              ## parte già fatta del prossimo legno (0–1)
var _counting := false       ## prendere la carne avvisa il baule: chi lo ascolta può richiamare `update` a metà del conto


func _ready() -> void:
	super()
	var plot := get_parent()
	if collision_layer != 0 and plot.has_method(&"has_piece"):
		plot.changed.connect(_read_helpers, CONNECT_DEFERRED)   # a recinto tutto caricato


func most() -> int:
	return cap_wood


func update() -> void:
	if _counting:
		return
	var t := home_now()
	if at <= 0.0:   # appena messo, o la partita non è ancora stata riletta: niente da contare, e niente carne da prendere
		at = t
		return
	at = minf(at, t)
	var house := get_node(^"/root/Homestead")
	if not house.has_woodcutter() or collision_layer == 0:
		at = t
		return
	_counting = true
	var had: int = house.fed
	var made := 0
	var room := cap_wood - stock()
	while made < room:
		var fed: bool = house.eat()
		var left := (1.0 - done) * pace_when(fed)
		if t - at + SLACK < left:
			done += (t - at) / pace_when(fed)
			break
		at += left
		done = 0.0
		made += 1
		if fed:
			house.pay()
	at = t   # catasta piena: il tempo non si accumula
	_counting = false
	if made > 0:
		output.inventory.add_item(WOOD, made)
		_changed()
	if made > 0 or house.fed != had:
		house.touched()


## Secondi per legno, da sazio o no.
func pace_when(fed: bool) -> float:
	return every * (1.0 if fed else HUNGRY)


## Secondi per legno adesso: «Un legno ogni 16 min».
func wood_time() -> float:
	return pace_when(get_node(^"/root/Homestead").fed > 0)


## Ceppo e tettoia messi o tolti: quello che è già fatto resta contato col passo di prima.
func _read_helpers() -> void:
	if is_queued_for_deletion():
		return   # smantellato adesso: un legno finito qui sparirebbe con lui
	update()
	var plot := get_parent()
	var new_every := EVERY * (QUICK if plot.has_piece(BLOCK_PIECE) else 1.0)
	var new_cap := STACK + (SHED if plot.has_piece(SHED_PIECE) else 0)
	if new_every != every or new_cap != cap_wood:
		every = new_every
		cap_wood = new_cap
		_changed()


func removal_text() -> String:
	return "Ritira prima la legna"


func to_save() -> Dictionary:
	return {"items": output.to_save(), "at": at, "done": done, "every": every, "cap": cap_wood}


func load_saved(data: Dictionary) -> void:
	at = float(data.get("at", 0.0))
	done = clampf(float(data.get("done", 0.0)), 0.0, 1.0)
	every = clampf(float(data.get("every", EVERY)), EVERY * QUICK, EVERY)
	cap_wood = clampi(int(data.get("cap", STACK)), STACK, STACK + SHED)
	if data.get("items") is Array:
		output.load_saved(data["items"])
	update()
	_changed()
