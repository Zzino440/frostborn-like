extends CanvasLayer
## HUD di gioco (bozza "Esplorazione" kit D del canvas UI, docs/ui.md): vita in alto a sinistra, joystick dinamico sulla fascia sinistra,
## Attacco, Raccogli, Zaino, Crafting e 5 slot rapidi in basso a destra, Impostazioni e Costruisci in alto a destra. Si aggiorna coi segnali del giocatore, mai a ogni frame.
## Slot rapidi provvisori: i primi 5 oggetti da impugnare dello zaino, in ordine (assegnarli a mano: da fare).
## Pulsante contestuale (Gather): compare vicino a un nodo risorsa se l'attrezzo giusto è nello zaino, ne mostra l'icona;
## tenuto premuto ripete i colpi.
## Attacco e Raccogli tenuti premuti fanno colpi di fila senza pause.
## Zaino, Crafting, Impostazioni e Costruzione (docs/ui.md) non sono mai aperti insieme: aprirne uno chiude gli altri.
## In costruzione spariscono joystick, Attacco, slot rapidi e pulsanti, il PG sta fermo e i tasti di gioco non contano.
## Tastiera: I/Tab zaino, C crafting, B costruzione, Esc impostazioni (o chiude il pannello aperto), Spazio attacco, E raccogli (tenuti premuti: colpi di fila), 1–5 slot rapidi, 0 mani vuote.
## Solo nelle build di debug: pulsante Cheat in alto e F1 (game/ui/cheat/).

const QUICK_COUNT := 5
const HAND_ICON := preload("res://assets/third_party/game_icons/hand_pinch.svg")  ## raccolta a mano (rami, sassi)
## Raccolta: icone del materiale che saltano fuori dal punto colpito e volano nello Zaino (docs/gameplay.md → "Sensazione del colpo").
const FLY_MAX := 2                     ## icone a raccolta, anche se ne entrano di più
const FLY_SIZE := Vector2(44, 44)
const FLY_UP := 0.2                    ## salita fino al punto più alto (rallenta, come un lancio)
const FLY_DOWN := 0.34                 ## caduta nello Zaino (accelera), sfumando alla fine
const FLY_STAGGER := 0.06              ## una dopo l'altra

var _player: Node
var _quick: Array[ItemSlot] = []
var _bump: Tween

@onready var _attack: Button = %Attack
@onready var _gather: Button = %Gather
@onready var _inventory: Control = %InventoryPanel
@onready var _crafting: Control = %CraftingPanel
@onready var _settings: Control = %SettingsPanel
@onready var _build: Control = %BuildPanel
@onready var _cheat: Control = %CheatPanel


func _ready() -> void:
	_inventory.hide()
	_crafting.hide()
	_settings.hide()
	_build.hide()
	_cheat.hide()
	%Cheat.visible = OS.is_debug_build()
	%Cheat.pressed.connect(_toggle.bind(_cheat, true))
	_build.visibility_changed.connect(_on_build_toggled)
	%Backpack.pressed.connect(_toggle.bind(_inventory, true))
	%Crafting.pressed.connect(_toggle.bind(_crafting, true))
	%Settings.pressed.connect(_toggle.bind(_settings, true))
	%Build.pressed.connect(_toggle.bind(_build, true))
	for i in QUICK_COUNT:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(64, 64)
		slot.on_hud = true
		slot.pressed.connect(_use_quick.bind(i))
		%QuickSlots.add_child(slot)
		_quick.append(slot)


func bind(player: Node) -> void:
	_player = player
	_attack.button_down.connect(func(): player.attacking = true)
	_attack.button_up.connect(func(): player.attacking = false)
	_gather.button_down.connect(func(): player.gathering = true)
	_gather.button_up.connect(func():
		player.gathering = false
		_refresh())   # tenuto premuto restava visibile anche senza bersaglio: ora si può nascondere
	player.target_changed.connect(_refresh.unbind(1))
	player.inventory.changed.connect(_refresh)
	player.held_changed.connect(_refresh.unbind(1))
	player.health.health_changed.connect(_show_health)
	player.enemy_target_changed.connect(%TargetBar.show_target)
	_show_health(player.health.health, player.health.max_health)
	_inventory.bind(player)
	_crafting.bind(player)
	_build.bind(player)
	_cheat.bind(player)
	_crafting.crafted.connect(func(item: ItemData, quantity: int): %ItemToasts.show_item(item, quantity, "Creato"))
	player.gathered.connect(func(item: ItemData, quantity: int, _at: Vector3): %ItemToasts.show_item(item, quantity, "Raccolto", true))
	player.gathered.connect(_fly_to_backpack)
	_refresh()


func _show_health(health: float, max_health: float) -> void:
	%HealthBar.max_value = max_health
	%HealthBar.value = health
	%HealthText.text = "%d / %d" % [ceili(health), ceili(max_health)]


func _unhandled_input(event: InputEvent) -> void:
	if _is_tap(event) and _player and not _build.visible:
		_pick_target(event.position)
		return
	var key := event as InputEventKey
	if not key or key.echo or not _player:
		return
	if _build.visible and key.keycode not in [KEY_B, KEY_ESCAPE, KEY_I, KEY_TAB, KEY_C]:
		return
	if key.keycode == KEY_E:
		_player.gathering = key.pressed
		if not key.pressed:
			_refresh()
		return
	if key.keycode == KEY_SPACE:
		_player.attacking = key.pressed
		return
	if not key.pressed:
		return
	match key.keycode:
		KEY_I, KEY_TAB:
			_toggle(_inventory, not _inventory.visible)
		KEY_C:
			_toggle(_crafting, not _crafting.visible)
		KEY_B:
			_toggle(_build, not _build.visible)
		KEY_F1:
			if OS.is_debug_build():
				_toggle(_cheat, not _cheat.visible)
		KEY_ESCAPE:
			var any_open := _inventory.visible or _crafting.visible or _settings.visible or _build.visible or _cheat.visible
			_toggle(_settings, not any_open)
		KEY_0:
			_player.hold_item(null)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_use_quick(key.keycode - KEY_1)


## Tocco (qualunque dito, anche col joystick tenuto) o clic sinistro sul mondo: i pulsanti dell'HUD lo prendono prima.
## Il clic che Godot finge da un tocco (DEVICE_ID_EMULATION) si salta: il tocco è già arrivato.
func _is_tap(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and click.device != InputEvent.DEVICE_ID_EMULATION


## Tocco su un nemico = lo aggancia. Tocco altrove: niente (se un pulsante lasciasse passare il tocco
## si perderebbe il bersaglio scelto); quello scelto si perde allontanandosi (Player.lose_range).
func _pick_target(screen_pos: Vector2) -> void:
	var health := Targeting.at_screen(get_viewport(), screen_pos)
	if health:
		_player.set_enemy_target(health, true)


## Apre (o chiude) un pannello a schermo intero; aperto uno, l'altro si chiude.
func _toggle(panel: Control, open: bool) -> void:
	_inventory.hide()
	_crafting.hide()
	_settings.hide()
	_build.hide()
	_cheat.hide()
	panel.visible = open


## Costruzione aperta o chiusa: via i comandi di gioco, PG fermo.
func _on_build_toggled() -> void:
	var on := _build.visible
	for node: CanvasItem in [$Joystick, $Root/Vitals, %Backpack, %Build, %Crafting, %Settings, %Attack, %QuickSlots]:
		node.visible = not on
	%Cheat.visible = not on and OS.is_debug_build()
	if _player:
		_player.frozen = on
		_player.attacking = false
		_player.gathering = false
		_refresh()


## Tocco su uno slot rapido: impugna l'oggetto, o lo ripone se è già in mano.
func _use_quick(index: int) -> void:
	var item := _quick[index].item
	if item:
		_player.hold_item(null if item == _player.held else item)


func _refresh() -> void:
	var items: Array[ItemData] = []
	if _player.held:
		items.append(_player.held)     # in mano non è più nello zaino: resta nel primo slot rapido
	for slot in _player.inventory.slots:
		if slot.item and slot.item.can_equip() and slot.item not in items:
			items.append(slot.item)
	for i in QUICK_COUNT:
		var item: ItemData = items[i] if i < items.size() else null
		_quick[i].show_item(item, 1, item != null and item == _player.held)
	# Con un'arma in mano il pulsante mostra solo la sua icona, grande; senza arma è un cerchio vuoto.
	var armed: bool = _player.can_attack()
	_attack.disabled = not armed
	_attack.icon = _player.held.icon if armed else null
	var tool: ItemData = _player.tool_for(_player.target)
	var by_hand: bool = _player.target != null and _player.target.tool == null
	# Tenuto premuto non si nasconde (sotto il dito il tocco si perderebbe): si nasconde quando si lascia.
	var shown := tool != null or by_hand
	_gather.visible = (shown or (_gather.visible and _player.gathering)) and not _build.visible
	if shown:
		_gather.icon = HAND_ICON if by_hand else tool.icon
	if not _gather.visible:
		_player.gathering = false  # il bersaglio è sparito sotto il dito: button_up potrebbe non arrivare


## Icone dal punto colpito allo Zaino, in un movimento solo come un oggetto lanciato: salgono rallentando e crescendo,
## al punto più alto ricadono accelerando verso lo Zaino rimpicciolendo e sfumano; arrivate, lo Zaino sobbalza.
## Niente pause tra una fase e l'altra: la velocità è zero solo in cima, come per un lancio vero.
func _fly_to_backpack(item: ItemData, quantity: int, at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var backpack: Control = %Backpack
	if not item.icon or not cam or cam.is_position_behind(at) or not backpack.is_visible_in_tree():
		return
	var from := cam.unproject_position(at) - FLY_SIZE / 2
	var to := backpack.get_global_rect().get_center() - FLY_SIZE / 2
	for i in mini(quantity, FLY_MAX):
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size = FLY_SIZE
		icon.pivot_offset = FLY_SIZE / 2
		icon.scale = Vector2(0.5, 0.5)
		icon.modulate.a = 0.0
		$Root.add_child(icon)
		var start := from + Vector2(randf_range(-16.0, 16.0), randf_range(-10.0, 6.0))
		var peak := start + Vector2(randf_range(-40.0, 40.0), -randf_range(55.0, 85.0))
		icon.global_position = start
		var tween := icon.create_tween()
		tween.tween_interval(i * FLY_STAGGER)
		tween.tween_property(icon, ^"global_position", peak, FLY_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(icon, ^"scale", Vector2.ONE, FLY_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(icon, ^"modulate:a", 1.0, FLY_UP * 0.4)
		tween.tween_property(icon, ^"global_position", to, FLY_DOWN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(icon, ^"scale", Vector2(0.45, 0.45), FLY_DOWN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(icon, ^"modulate:a", 0.0, FLY_DOWN * 0.3).set_delay(FLY_DOWN * 0.7)
		tween.tween_callback(_bump_backpack)
		tween.tween_callback(icon.queue_free)


func _bump_backpack() -> void:
	var backpack: Control = %Backpack
	backpack.pivot_offset = backpack.size / 2
	if _bump:
		_bump.kill()
	_bump = backpack.create_tween()
	_bump.tween_property(backpack, ^"scale", Vector2(1.12, 1.12), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bump.tween_property(backpack, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
