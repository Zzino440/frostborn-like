extends SceneTree
## Prova headless del suono del tocco (docs/ui.md → «Il suono del tocco»): ogni oggetto suona della sua famiglia, i pulsanti di
## cuoio, mai due suoni insieme, zitti i comandi di gioco e il rilascio dopo la scheda.
## godot --headless --fixed-fps 60 --path . --script tools/godot/test_tap_sounds.gd → TAPS ok

const ITEMS := {
	"res://data/items/resources/res_wood_base.tres": ItemData.Sound.MATERIAL,
	"res://data/items/weapons/weapon_sword_steel.tres": ItemData.Sound.TOOL,
	"res://data/items/wear/wear_coat_explorer.tres": ItemData.Sound.CLOTH,
	"res://data/items/wear/wear_coat_raven.tres": ItemData.Sound.METAL,
}

var _fails := 0
var _taps: Node
var _voice: AudioStreamPlayer


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])


## Tocca e dice che suono è partito (null = nessuno).
func _tap(button: BaseButton) -> AudioStream:
	for player: AudioStreamPlayer in _taps._others:       # i suoni di prima non c'entrano con questo tocco
		if player.bus == &"SFX":
			player.stop()
	_voice.stop()
	_voice.stream = null
	button.button_down.emit()
	button.button_up.emit()
	button.pressed.emit()
	await process_frame
	await process_frame
	return _voice.stream


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node(^"SaveGame").enabled = false
	root.get_node(^"Saga").plays_scenes = false
	_taps = root.get_node(^"TapSounds")
	_voice = _taps._voice
	_check(_taps.button and _taps.main_button and _taps.items.size() == 4, "i suoni ci sono tutti")
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or current_scene.name != "Main":
		await process_frame
	var hud: Node = current_scene.get_node(^"Hud")
	var player: Node = current_scene.get_node(^"Player")
	while current_scene.get_node(^"LoadingScreen").visible:
		await process_frame

	var box := Control.new()
	hud.get_node(^"Root").add_child(box)
	var slot := ItemSlot.new()
	box.add_child(slot)
	for path: String in ITEMS:
		var item: ItemData = load(path)
		slot.show_item(item, 1, false)
		_check(await _tap(slot) == _taps.items[ITEMS[path]], "%s suona della sua famiglia" % item.display_name)
	slot.button_down.emit()
	slot.long_pressed.emit()
	_voice.stream = null
	slot.pressed.emit()
	await process_frame
	await process_frame
	_check(_voice.stream == null, "aperta la scheda, il rilascio tace")
	slot.show_item(null, 0, false)
	_check(await _tap(slot) == _taps.button, "casella vuota: come un pulsante")

	var plain := Button.new()
	box.add_child(plain)
	_check(await _tap(plain) == _taps.button, "pulsante")
	plain.theme_type_variation = &"AccentButton"
	_check(await _tap(plain) == _taps.main_button, "pulsante principale")
	box.remove_child(plain)
	box.add_child(plain)
	_check(plain.pressed.get_connections().size() == 1, "rientrato in scena, un collegamento solo")

	# Chi suona già di suo, prima o dopo di noi, anche creando il suono al momento
	var own := Button.new()
	var sound: AudioStream = load("res://game/ui/sounds/inv_reject.tres")
	own.pressed.connect(func() -> void:
		var shot := AudioStreamPlayer.new()
		shot.bus = &"SFX"
		shot.stream = sound
		shot.finished.connect(shot.queue_free)
		box.add_child(shot)
		shot.play())
	box.add_child(own)
	_check(await _tap(own) == null, "il tocco che ha già un suono suo non ne aggiunge")

	# Nel gioco
	for name: String in ["Attack", "Gather"]:
		_check(await _tap(hud.get_node("%" + name)) == null, "%s zitto" % name)
	for skill: Node in hud.find_children("*", "SkillButton", true, false):
		_check(await _tap(skill) == null, "mossa %s zitta" % skill.name)
	for quick: ItemSlot in hud.find_children("*", "ItemSlot", true, false).filter(func(s: ItemSlot) -> bool: return s.on_hud):
		if quick.is_visible_in_tree():
			_check(await _tap(quick) == null, "slot rapido zitto")
	var bag: Control = hud.get_node(^"%InventoryPanel")
	hud._toggle(bag, false)
	player.inventory.clear()
	player.inventory.add_item(load("res://data/items/resources/res_wood_base.tres"), 3)
	await process_frame
	_voice.stream = null
	hud._toggle(bag, true)
	for i in 40:
		await process_frame
	var full: Array = bag.find_children("*", "ItemSlot", true, false).filter(func(s: ItemSlot) -> bool: return s.is_visible_in_tree() and s.item and s.item.id == &"res_wood_base")
	_check(not full.is_empty() and await _tap(full[0]) == _taps.items[ItemData.Sound.MATERIAL], "il legno nello Zaino vero suona di materiale")

	print("TAPS ok" if _fails == 0 else "TAPS: %d errori" % _fails)
	quit(mini(_fails, 1))
