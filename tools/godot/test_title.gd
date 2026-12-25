extends SceneTree
## Prova headless della schermata del titolo: senza salvataggio c'è solo «Nuova partita», con un salvataggio «Continua» coi numeri
## giusti; la conferma di «Nuova partita» tiene una copia; si entra in gioco e con «Torna al titolo» si ritrova tutto;
## impostazioni nuove (vibrazione, scossoni) salvate e lette da chi le usa.
## Uso: godot --headless --path . --script tools/godot/test_title.gd → TITLE ok

const DIR := "user://test_title/"
const SAVE := DIR + "character.json"
const TITLE := "res://game/main/title/title_screen.tscn"

var _fails := 0
var _title: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var save := root.get_node(^"SaveGame")
	var progress := root.get_node(^"Progress")
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + file))
	save.path = SAVE
	save.enabled = true
	_check(ProjectSettings.get_setting("application/run/main_scene") == TITLE, "il gioco si apre sul titolo")

	# 1. Primo avvio: niente da continuare
	await _open_title()
	_check(not _title.get_node("%Continue").visible and not _title.get_node("%Summary").visible, "primo avvio: niente «Continua»")
	_title._on_new_game()
	_check(not _title.get_node("%Confirm").visible, "senza una partita non si chiede conferma")
	var main := await _in_game()
	_check(FileAccess.file_exists(SAVE), "in gioco, col file già scritto")

	# 2. Si gioca un po', poi «Torna al titolo»
	var player = main.get_node("Player")
	var sword: ItemData = load("res://data/items/weapons/weapon_sword_steel.tres")
	player.inventory.add_item(sword)
	player.hold_item(sword)
	progress.level = 6
	main.get_node("Hud").open_panel(&"SettingsPanel")
	await process_frame
	main.get_node("Hud/Root/SettingsPanel").get_node("%ToTitle").pressed.emit()
	await _wait_title()
	_check(not root.disable_3d, "tornando al titolo il 3D non resta spento")
	_check(_title.get_node("%Continue").visible, "con una partita c'è «Continua»")
	var text: String = _title.get_node("%Summary").text
	_check("Livello 6" in text and "Giornata 1" in text and "Forza %d" % (6 + sword.power) in text, "riassunto: %s" % text.replace("\n", " / "))

	# 3. Finestre: Indietro chiude la più in alto; Impostazioni senza «Torna al titolo»
	_title.get_node("%Settings").pressed.emit()
	var settings_panel: Control = _title.get_node("%SettingsPanel")
	_check(settings_panel.visible and not settings_panel.get_node("%ToTitle").visible, "Impostazioni dal titolo")
	_title._go_back()
	_check(not settings_panel.visible, "Indietro la chiude")
	_title.get_node("%Credits").pressed.emit()
	var rows: Array = _title.get_node("%CreditsPanel").get_node("%Rows").get_children().map(func(l: Label) -> String: return l.text)
	_check(rows.any(func(t: String) -> bool: return "CC BY 3.0" in t) and rows.any(func(t: String) -> bool: return "Lorc" in t), "Riconoscimenti con autori e licenza")
	_title._go_back()

	# 4. «Continua» riporta in gioco com'era
	_title.get_node("%Continue").pressed.emit()
	main = await _in_game()
	_check(main.get_node("Player").held == sword and progress.level == 6, "Continua: spada in mano, livello 6")

	# 5. App dietro a un'altra: fermo e zitto, poi come prima
	var master := AudioServer.get_bus_index(&"Master")
	var silent := AudioServer.is_bus_mute(master)   # l'audio può essere già spento nelle impostazioni di chi lancia la prova
	main._set_away(true)
	_check(paused and AudioServer.is_bus_mute(master), "in secondo piano: fermo e zitto")
	main._set_away(false)
	_check(not paused and AudioServer.is_bus_mute(master) == silent, "al ritorno riparte")

	# 6. Nuova partita: conferma, copia tenuta, tutto da zero
	save.leave()
	await _open_title()
	_title.get_node("%NewGame").pressed.emit()
	_check(_title.get_node("%Confirm").visible, "con una partita si chiede conferma")
	_title.get_node("%Confirm").get_node("%Yes").pressed.emit()
	main = await _in_game()
	_check(main.get_node("Player").held == null and progress.level == 1, "nuova partita: mani nude, livello 1")
	var copies := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.begins_with("character.2"))
	_check(copies.size() == 1, "la partita di prima è tenuta in una copia")

	# 7. Impostazioni del gioco
	var settings := root.get_node(^"Settings")
	settings.vibration = false
	settings.camera_shake = false
	_check(not Haptics.on and settings.get("camera_shake") == false, "vibrazione e scossoni spenti")
	settings.reset()
	_check(Haptics.on and settings.get("camera_shake") == true, "predefinite: accesi")

	print("TITLE ok" if _fails == 0 else "TITLE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _open_title() -> void:
	change_scene_to_file(TITLE)
	await _wait_title()


func _wait_title() -> void:
	await process_frame
	while current_scene == null or not current_scene.has_node("%Continue"):
		await process_frame
	_title = current_scene
	await process_frame


func _in_game() -> Node:
	while current_scene == null or not current_scene.has_node("LoadingScreen") or current_scene.get_node("LoadingScreen").visible:
		await process_frame
	for i in 5:
		await process_frame
	return current_scene
