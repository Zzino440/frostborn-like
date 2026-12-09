class_name ItemData
extends Resource
## Definizione di un oggetto da inventario: un .tres per oggetto + variante in data/items/<categoria>/.
## Gli oggetti si confrontano per riferimento (Godot tiene in cache i .tres caricati): mai duplicate() a runtime.

## WEAPON va sul pulsante Attacco; TOOL solo sul pulsante contestuale (accanto a un albero, una roccia…), docs/ui.md.
enum Kind { RESOURCE, TOOL, WEAPON }

@export var id := &""                  ## es. tool_pickaxe_base: lo stesso id di catalogo e asset
@export var kind := Kind.RESOURCE
@export var display_name := ""
@export_multiline var description := ""
@export var icon: Texture2D            ## render del modello (art/catalog.md); null = segnaposto col nome
@export var max_stack := 1             ## 1 per attrezzi e armi
@export var held_scene: PackedScene    ## modello da mettere in mano; null = non si impugna
@export var strike: Animation          ## colpo con l'oggetto in mano (game/player/*.tres); null = nessun colpo


func can_hold() -> bool:
	return held_scene != null


## Solo le armi si impugnano dal giocatore (slot rapidi, zaino). Gli attrezzi basta averli nello zaino:
## li prende in mano da solo il pulsante contestuale, il tempo del gesto.
func can_equip() -> bool:
	return kind == Kind.WEAPON and can_hold()
