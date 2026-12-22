extends PanelContainer
## Primi passi: una riga accanto al comando che serve in quel momento (joystick, Raccogli, Crafting, Attacco, Schivata, Eroe, Zaino). Una sola
## alla volta, sparisce appena la cosa è fatta e non torna più (parte `hints` del salvataggio). Dice *come* si fa: *cosa* fare
## lo dice la saga, e un aiuto non la scavalca mai: il Crafting si indica solo a fuoco acceso, lo Zaino dopo il Crafting.
## Sta in Root/Play dell'HUD: sotto i pannelli e in costruzione non si vede.

const LOOK_EVERY := 0.25               ## secondi tra un controllo e l'altro
const STEPS := 2.5                     ## metri camminati: il joystick è imparato
const FULL_BAG := 3                    ## caselle occupate nello zaino perché valga la pena di aprirlo
const GAP := 14.0                      ## dal comando
const MARGIN := 16.0                   ## dal bordo dello schermo

## id → testo; l'ordine è la precedenza.
const HINTS := {
	&"move": "Trascina qui per muoverti",
	&"weapon": "A mani nude non si combatte: serve un'arma",
	&"attack": "Tieni premuto per colpire",
	&"dodge": "Schiva quando sta per colpirti",
	&"gather": "Tieni premuto per raccogliere",
	&"craft": "Qui puoi creare un attrezzo",
	&"rune": "Qui si incide la runa nuova",
	&"bag": "Qui si indossa e si mangia",
}

var _player: Node
var _done := {}                        ## id → true
var _now := &""
var _enemy: Health                     ## bersaglio agganciato
var _hurt := false                     ## colpito almeno una volta: la schivata serve
var _last := Vector3.INF
var _walked := 0.0
var _left := 0.0
var _fade: Tween

@onready var _text: Label = $Text
@onready var _controls := {
	&"move": owner.get_node(^"Joystick"), &"gather": owner.get_node(^"%Gather"), &"craft": owner.get_node(^"%Crafting"),
	&"rune": owner.get_node(^"%Hero"), &"bag": owner.get_node(^"%Backpack"), &"weapon": owner.get_node(^"%Attack"), &"attack": owner.get_node(^"%Attack"), &"dodge": owner.get_node(^"%DodgeButton"),
}


func _ready() -> void:
	hide()
	set_process(false)


func bind(player: Node) -> void:
	_player = player
	SaveGame.register_part(&"hints", func() -> Dictionary: return {"done": _done.keys()}, _restore)
	tree_exiting.connect(SaveGame.unregister_part.bind(&"hints"))
	player.enemy_target_changed.connect(func(health: Health) -> void: _enemy = health)
	player.health.damaged.connect(func(_amount: float, _from: Vector3) -> void: _hurt = true)
	player.gathered.connect(func(_item: ItemData, _quantity: int) -> void: _finish(&"gather"))
	if player.has_signal(&"dodged"):
		player.connect(&"dodged", func(_wait: float) -> void: _finish(&"dodge"))
	else:
		_done[&"dodge"] = true
	var panels := {&"craft": owner.get_node(^"%CraftingPanel"), &"rune": owner.get_node(^"%HeroPanel"), &"bag": owner.get_node(^"%InventoryPanel")}
	for id: StringName in panels:
		panels[id].visibility_changed.connect(func() -> void:
			if panels[id].visible and not _loading():   # sotto la schermata di caricamento i pannelli si aprono da soli (warm_up)
				_finish(id))
	set_process(_done.size() < HINTS.size())


## Chi aveva già una partita prima che esistessero sa già muoversi: gli resta solo la schivata, che è nuova.
func _restore(state: Dictionary) -> void:
	_done.clear()
	for id: String in state.get("done", []):
		_done[StringName(id)] = true
	if state.is_empty() and SaveGame.has_progress():
		for id: StringName in HINTS:
			_done[id] = id != &"dodge"
		_done.erase(&"dodge")


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or _loading():
		return
	_left = LOOK_EVERY
	_walk()
	if _player.can_attack():
		_finish(&"weapon")
	if _enemy and _player.attacking:
		_finish(&"attack")
	var next := &""
	for id: StringName in HINTS:
		if not _done.has(id) and _wanted(id):
			next = id
			break
	if next != _now:
		_show_hint(next)


## Durante il caricamento il PG è fermo (LoadingScreen).
func _loading() -> bool:
	return _player.process_mode == PROCESS_MODE_DISABLED


func _walk() -> void:
	var at: Vector3 = _player.global_position
	if _last != Vector3.INF and not _done.has(&"move"):
		_walked += minf(_last.distance_to(at), 2.0)   # un viaggio non è una camminata
		if _walked >= STEPS:
			_finish(&"move")
	_last = at


func _wanted(id: StringName) -> bool:
	if not _controls[id].is_visible_in_tree() or _player.dead:
		return false
	if id in [&"craft", &"bag"] and Saga.stage.is_whispering():   # il sussurro passa proprio lì
		return false
	match id:
		&"weapon":
			return _enemy != null and not _enemy.harmless
		&"attack":
			return _enemy != null and _player.can_attack()
		&"dodge":
			return _hurt and _enemy != null
		&"craft":
			return Hearth.is_lit() and RecipeBook.by_hand().any(_can_make)
		&"rune":
			return Progress.rune_points() > 0 and _enemy == null
		&"bag":
			return _done.has(&"craft") and _player.inventory.slots.filter(func(s: Inventory.Slot) -> bool: return s.item != null).size() >= FULL_BAG
	return true


func _can_make(recipe: RecipeData) -> bool:
	return recipe.category == RecipeData.Category.TOOLS and recipe.station == &"" and recipe.level <= Progress.level \
			and recipe.ingredients.keys().all(func(item: ItemData) -> bool: return _player.inventory.has_item(item, recipe.ingredients[item]))


## Fatto: non si mostra più. Vale anche se la riga non era ancora uscita (chi ha capito da solo non viene interrotto).
func _finish(id: StringName) -> void:
	if _done.has(id):
		return
	_done[id] = true
	SaveGame.save_soon()
	if id == _now:
		_show_hint(&"")
	set_process(_done.size() < HINTS.size())


func _show_hint(id: StringName) -> void:
	_now = id
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if id == &"":
		_fade.tween_property(self, ^"modulate:a", 0.0, 0.2)
		_fade.tween_callback(hide)
		return
	_text.text = HINTS[id]
	show()
	reset_size()
	var target := _rect_of(id)
	var above := target.position.y - GAP - size.y
	var place := Vector2(target.get_center().x - size.x / 2.0, above if above >= MARGIN else target.end.y + GAP)   # in alto: sotto il pulsante
	position = place.clamp(Vector2.ONE * MARGIN, get_parent_area_size() - size - Vector2.ONE * MARGIN)
	modulate.a = 0.0
	_fade.tween_property(self, ^"modulate:a", 1.0, 0.25)


## Il joystick è una fascia larga: conta il cerchio che si vede.
func _rect_of(id: StringName) -> Rect2:
	var rect: Rect2 = _controls[id].get_global_rect()
	if id == &"move":
		var side: float = _controls[id].joystick_size
		return Rect2(rect.position + rect.size * _controls[id].initial_offset_ratio - Vector2.ONE * side / 2.0, Vector2.ONE * side)
	return rect
