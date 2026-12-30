extends Node
## Il suono del tocco nei menu (autoload; docs/ui.md → «Il suono del tocco»). Vale da solo per ogni pulsante che entra in scena:
## un oggetto suona della sua famiglia (ItemData.sound_family), un pulsante di cuoio, uno principale più pieno.
## Se il tocco ha già fatto partire un suono suo (equipaggiare, aprire, rifiutare) questo tace: mai due insieme.
## Comandi di gioco zitti: mosse (SkillButton), caselle sull'HUD (ItemSlot.on_hud) e chi ha `set_meta(TapSounds.SILENT, true)`.

const SILENT := &"silent_tap"
const BUZZ_MS := 10                     ## vibrazione toccando un oggetto (Impostazioni → Vibrazione)
const VOLUME_DB := -10.0                ## come i suoni dello Zaino; che sia più piano del posare lo dicono i file
const JUST_NOW := 0.05                  ## un suono a meno di così dall'inizio è partito con questo tocco
const MAIN: Array[StringName] = [&"AccentButton", &"DangerButton"]

var items: Dictionary[ItemData.Sound, AudioStream] = {
	ItemData.Sound.MATERIAL: preload("res://game/ui/sounds/tap_material.tres"),
	ItemData.Sound.TOOL: preload("res://game/ui/sounds/tap_tool.tres"),
	ItemData.Sound.CLOTH: preload("res://game/ui/sounds/tap_cloth.tres"),
	ItemData.Sound.METAL: preload("res://game/ui/sounds/tap_metal.tres"),
}
var button: AudioStream = preload("res://game/ui/sounds/tap_button.tres")
var main_button: AudioStream = preload("res://game/ui/sounds/tap_main.tres")

var _voice := AudioStreamPlayer.new()
var _others: Dictionary[AudioStreamPlayer, bool] = {}   ## i suoni senza posto nel mondo: quelli dei pannelli
var _item: ItemData                     ## cosa c'era nella casella quando il dito è sceso: il tocco può spostarlo
var _held := false                      ## tenuto premuto fino alla scheda: il rilascio non è un tocco


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS     # i pannelli possono fermare il gioco
	_voice.bus = &"SFX"
	_voice.volume_db = VOLUME_DB
	add_child(_voice)
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().root.find_children("*", "", true, false):
		_on_node_added(node)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var tap := _on_pressed.bind(node)
		if node.pressed.is_connected(tap):   # uscito e rientrato in scena
			return
		node.pressed.connect(tap)
		if node is ItemSlot:
			node.button_down.connect(_on_slot_down.bind(node))
			node.long_pressed.connect(func() -> void: _held = true)
	elif node is AudioStreamPlayer and node != _voice:
		var player := node as AudioStreamPlayer
		if not _others.has(player):
			_others[player] = true
			player.tree_exiting.connect(func() -> void: _others.erase(player), CONNECT_ONE_SHOT)


func _on_slot_down(slot: ItemSlot) -> void:
	_item = slot.item
	_held = false


func _on_pressed(pressed: BaseButton) -> void:
	var slot := pressed as ItemSlot
	if pressed is SkillButton or pressed.has_meta(SILENT) or (slot and (slot.on_hud or _held)):
		return
	var sound := main_button if pressed.theme_type_variation in MAIN else button
	if slot and _item:
		sound = items.get(_item.sound_family())
		Haptics.buzz(BUZZ_MS)
	# Rimandato due volte: i pannelli suonano rimandando una volta (ScreenPanel), e questo guarda dopo di loro, nello stesso fotogramma.
	(func() -> void: _play.call_deferred(sound)).call_deferred()


func _play(sound: AudioStream) -> void:
	for other in _others:
		if other.playing and other.bus == &"SFX" and other.get_playback_position() < JUST_NOW:
			return
	_voice.stream = sound
	_voice.play()
