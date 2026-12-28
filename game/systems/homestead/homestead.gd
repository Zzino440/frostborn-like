extends Node
## La casa che lavora (autoload Homestead, docs/gameplay.md): la ciotola del taglialegna e i semi che si trovano raccogliendo.
## I pezzi che lavorano stanno nel recinto (HomeWork: orto, capanno); qui sta quello che resta anche smontandoli.
## Il cibo non è mai un compito: a ciotola vuota Bersi prende da solo carne cruda dai bauli e ne lascia sempre MEAT_LEFT; il
## giocatore può dirgli di no (`takes_meat`) o dargli qualcosa di meglio (`feed`).

signal changed

const WOODCUTTER := &"folk_bersi"      ## chi lavora al capanno (data/folk/)
const MEAT: ItemData = preload("res://data/items/resources/res_meat_wolf.tres")
const MEAT_LEFT := 5                   ## carne cruda che resta nei bauli
const BOWL := 72                       ## legni al massimo già pagati
## Quanti legni paga un cibo: cuocere la carne ne raddoppia la resa.
const FOOD := {&"res_meat_wolf": 6, &"con_meat_roast": 12, &"con_broth_bone": 12, &"con_stew_hunter": 24, &"con_smoked_meat": 24}
## Semi: il primo alla prima presa, poi uno ogni SEED_EVERY; dal numero SEED_MANY in poi, uno ogni SEED_RARE.
const SEED_EVERY := 4
const SEED_MANY := 8
const SEED_RARE := 20
const GARDEN_FROM := 2                 ## gradino del focolare che apre l'orto

var fed := 0                           ## legni già pagati
var takes_meat := true                 ## può servirsi di carne cruda dai bauli
var picks := {}                        ## id del seme → prese dall'ultimo seme trovato
var found := {}                        ## id del seme → semi trovati in tutto


func _ready() -> void:
	SaveGame.register_part(&"homestead", func() -> Dictionary:
		return {"fed": fed, "takes_meat": takes_meat, "picks": picks.duplicate(), "found": found.duplicate()}, _load)


# --- il taglialegna -------------------------------------------------------

func has_woodcutter() -> bool:
	return Folk.is_here(WOODCUTTER)


## Il primo capanno nel recinto; null = non c'è, o la base non è caricata.
func hut() -> Woodcutter:
	var all := huts()
	return all[0] if not all.is_empty() else null


## I capanni nel recinto: due dal focolare 5. Bersi li manda avanti tutti, ognuno col suo conto e la sua catasta; la ciotola è una.
func huts() -> Array[Woodcutter]:
	var out: Array[Woodcutter] = []
	for body in get_tree().get_nodes_in_group(LootContainer.GROUP):
		if body is Woodcutter and not body.is_queued_for_deletion():
			out.append(body)
	return out


## &"no_hut" = gli serve un tetto; &"no_one" = il capanno c'è, lui non ancora; &"full" = cataste piene; &"slow" = lavora a due
## terzi, senza cibo; &"working" = a passo pieno.
func state() -> StringName:
	var here := huts()
	if here.is_empty():
		return &"no_hut"
	if not has_woodcutter():
		return &"no_one"
	if here.all(func(one: Woodcutter) -> bool: return one.stock() >= one.most()):
		return &"full"
	return &"working" if fed > 0 else &"slow"


## Legni che paga quel cibo; 0 = non è cibo per lui.
func value_of(food: ItemData) -> int:
	return FOOD.get(food.id, 0) if food else 0


## Ci sta ancora nella ciotola.
func can_feed(food: ItemData) -> bool:
	return value_of(food) > 0 and fed + value_of(food) <= BOWL


## Il giocatore gliene dà uno, dallo zaino o dai bauli. Falso se non entra o manca.
func feed(food: ItemData, player: Node) -> bool:
	_count_so_far()   # prima di togliere: il tempo già passato si paga con quello che c'era
	if not can_feed(food) or Supplies.count(food, player) < 1:
		return false
	Supplies.take(food, 1, player)
	fed += value_of(food)
	touched()
	return true


func set_takes_meat(on: bool) -> void:
	_count_so_far()
	takes_meat = on
	touched()


## Il capanno chiede se il prossimo legno è pagato: a ciotola vuota, se può, prende un pezzo di carne cruda dai bauli.
func eat() -> bool:
	if fed <= 0 and takes_meat and Supplies.take_spare(MEAT, MEAT_LEFT, get_tree()):
		fed += value_of(MEAT)
	return fed > 0


## Un legno fatto a passo pieno.
func pay() -> void:
	fed = maxi(fed - 1, 0)


func _count_so_far() -> void:
	for one in huts():
		one.update()


## La ciotola è cambiata: si salva e chi la mostra si aggiorna. `eat` e `pay` non avvisano, lo fa il capanno a conto finito.
func touched() -> void:
	SaveGame.save_soon()
	changed.emit()


# --- i semi ---------------------------------------------------------------

## Raccolto a mano un cespuglio o un ciuffo: ogni tanto c'è un seme. Contatore, non dado; a zaino pieno esce alla presa dopo.
func on_plant_picked(node: ResourceNode, player: Node) -> void:
	if node.tool:
		return
	for plant in PlantData.all():
		if plant.gives != node.drop:
			continue
		var key := String(plant.seed_item.id)
		var had := int(found.get(key, 0))
		picks[key] = int(picks.get(key, 0)) + 1
		var wait := 1 if had == 0 else (SEED_EVERY if had < SEED_MANY else SEED_RARE)
		if picks[key] >= wait and player.inventory.add_item(plant.seed_item, 1) == 0:
			picks[key] = 0
			found[key] = had + 1
			if found.size() == 1 and had == 0:
				GameEvents.notice.emit(plant.seed_item.icon, "Un seme", _seed_text())
			else:
				player.gathered.emit(plant.seed_item, 1)
		SaveGame.save_soon()


## Cosa farne, secondo a che punto è la casa.
func _seed_text() -> String:
	if SaveGame.has_built("build_garden"):
		return "Mettilo in un solco dell'orto."
	return "Cresce in un orto: si crea dal Crafting." if Hearth.level >= GARDEN_FROM else "Da solo qui non cresce. Serve un orto, col focolare %d." % GARDEN_FROM


func _load(saved: Dictionary) -> void:
	fed = clampi(int(saved.get("fed", 0)), 0, BOWL)
	takes_meat = bool(saved.get("takes_meat", true))
	picks = _counts(saved.get("picks"))
	found = _counts(saved.get("found"))
	changed.emit()


static func _counts(saved: Variant) -> Dictionary:
	var out := {}
	for key: Variant in saved if saved is Dictionary else {}:
		out[str(key)] = maxi(int(saved[key]), 0)
	return out
