extends CraftingPlace
## Banco delle riparazioni (docs/gameplay.md → «Usura e riparazione»): finché non c'è lui nella base non si ripara niente
## (Mending.unlocked). Toccato, apre lo Zaino, dove stanno «Ripara tutto» e il suo costo.


func _open(player: Node3D) -> void:
	get_tree().current_scene.get_node(^"Hud").open_panel(&"InventoryPanel")
	if Mending.due(player).is_empty():
		GameEvents.notice.emit(icon, "Tutto in ordine", "Niente da riparare, per ora")
