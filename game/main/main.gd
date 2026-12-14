extends Node3D
## Scena di avvio: tiene il personaggio, la camera e l'interfaccia, e carica la mappa in cui si trova.
## Per ora c'è solo la base; uscendo nella nebbia si registra l'evento (la mappa del mondo non c'è ancora).

@export var start_map: PackedScene = preload("res://game/world/base/base.tscn")
## Zaino iniziale (provvisorio): gli attrezzi per raccogliere, un'arma e il primo vestito (5 pezzi, ancora senza modello);
## legno e pietra si raccolgono.
@export var starter_items: Dictionary[ItemData, int] = {
	preload("res://data/items/tools/tool_pickaxe_base.tres"): 1,
	preload("res://data/items/tools/tool_axe_base.tres"): 1,
	preload("res://data/items/weapons/weapon_spear_base.tres"): 1,
	preload("res://data/items/weapons/weapon_sword_steel.tres"): 1,   # spada non comune, per provarla
	preload("res://data/items/wear/wear_cap_base.tres"): 1,
	preload("res://data/items/wear/wear_tunic_base.tres"): 1,
	preload("res://data/items/wear/wear_gloves_base.tres"): 1,
	preload("res://data/items/wear/wear_trousers_base.tres"): 1,
	preload("res://data/items/wear/wear_boots_base.tres"): 1,
	preload("res://data/items/wear/wear_mail_huscarl.tres"): 1,   # armatura rara, per provarla
	preload("res://data/items/resources/res_wood_base.tres"): 20,
	preload("res://data/items/resources/res_stone_base.tres"): 20,
	preload("res://data/items/wear/wear_trousers_huscarl.tres"): 1,
	preload("res://data/items/wear/wear_bracers_huscarl.tres"): 1,
	preload("res://data/items/wear/wear_boots_huscarl.tres"): 1,
	preload("res://data/items/wear/wear_hood_berserker.tres"): 1,
	preload("res://data/items/wear/wear_tunic_seidr.tres"): 1,
	preload("res://data/items/wear/wear_trousers_seidr.tres"): 1,
}

var map: GameMap

@onready var _player: CharacterBody3D = $Player


func _ready() -> void:
	# Salvataggio dei progressi (SaveGame); `-- --new-game` lo ignora e lo sovrascrive.
	var data := {} if OS.get_cmdline_user_args().has("--new-game") else SaveGame.load_data()
	if data.is_empty():
		for item in starter_items:
			_player.inventory.add_item(item, starter_items[item])
	else:
		SaveGame.apply(_player, data)
		if OS.is_debug_build():   # oggetti di prova aggiunti dopo il salvataggio: solo quelli che mancano del tutto
			for item in starter_items:
				if not _player.inventory.has_item(item) and not item in _player.equipment.worn.values() and _player.held != item:
					_player.inventory.add_item(item, starter_items[item])
	$Hud.bind(_player)
	map = start_map.instantiate()
	$World.add_child(map)
	map.enter(_player)
	map.exit_reached.connect(_on_exit_reached)
	var pos: Array = data.get("player", {}).get("pos", [])
	if pos.size() == 2:
		var p := Vector3(pos[0], 0.0, pos[1])
		var height := map.terrain.data.get_height(p)
		if is_finite(height):   # fuori dal terreno (NaN): resta al punto di partenza
			_player.global_position = Vector3(p.x, height + 0.1, p.z)
	SaveGame.track(_player)
	if data.is_empty():
		SaveGame.save()   # primo avvio o partita nuova: il file c'è subito


## Debug: H = colpo da 20 al PG (nulla lo colpisce ancora), per provare vita e protezione dei vestiti.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_H:
		var health: Health = _player.health
		var before := health.health
		health.damage(20.0, _player.global_position)
		print("Colpo da 20: danno %.1f (difesa %.0f, riduzione %.0f%%), vita %.1f / %.0f" % [before - health.health,
				health.defense, health.damage_reduction * 100.0, health.health, health.max_health])


func _on_exit_reached() -> void:
	print("Uscita dalla mappa: qui si aprirà la mappa del mondo")
