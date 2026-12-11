class_name ItemData
extends Resource
## Definizione di un oggetto da inventario: un .tres per oggetto + variante in data/items/<categoria>/.
## Gli oggetti si confrontano per riferimento (Godot tiene in cache i .tres caricati): mai duplicate() a runtime.

## WEAPON va sul pulsante Attacco; TOOL solo sul pulsante contestuale (accanto a un albero, una roccia…), docs/ui.md.
## WEAR si indossa in uno slot del corpo (Zaino), uno per slot: un'armatura futura sostituisce il vestito.
enum Kind { RESOURCE, TOOL, WEAPON, WEAR }
## Slot del corpo per i vestiti (docs/character.md). BACK non è ancora attivo nello Zaino.
enum Slot { HEAD, CHEST, HANDS, LEGS, FEET, BACK }

@export var id := &""                  ## es. tool_pickaxe_base: lo stesso id di catalogo e asset
@export var kind := Kind.RESOURCE
@export var display_name := ""
@export_multiline var description := ""
@export var icon: Texture2D            ## render del modello (art/catalog.md); null = segnaposto col nome
@export var max_stack := 1             ## 1 per attrezzi e armi
@export var held_scene: PackedScene    ## modello da mettere in mano; null = non si impugna
## Seconda parte dell'arma, nella mano sinistra (es. lo scudo di «spada e scudo»): l'arma resta un oggetto solo,
## in un solo slot (docs/gameplay.md → "Slot arma unico"). null = la sinistra resta libera.
@export var off_hand_scene: PackedScene
@export var strike: Animation          ## colpo con l'oggetto in mano (assets/third_party/human_pack/strike_*.tres); null = nessun colpo
@export var impact_time := 0.0         ## secondi dall'inizio del colpo in cui l'attrezzo tocca il bersaglio
## Dove sta il centro del bersaglio rispetto ai piedi (x, z locali, il PG guarda verso -z): il colpo è cotto
## su quella distanza (tools/godot/bake_work_clip.gd stampa il punto d'impatto), quindi prima di colpire il PG si mette lì.
@export var target_offset := Vector2(0.0, -0.8)
## Colpi di fila (pulsante tenuto premuto): a `chain_at` secondi, dopo l'impatto, il colpo riparte da `chain_from`
## sfumando, invece di finire nella posa di partenza. Punti scelti dove le pose di mani e testa si somigliano.
## chain_at = 0: riparte dall'inizio appena prima della dissolvenza finale.
@export var chain_from := 0.0
@export var chain_at := 0.0
## Danno, portata e passo verso il bersaglio dell'arma (game/systems/combat/attack_data.gd); null = non fa danni (attrezzi).
@export var attack: AttackData

@export_group("Indossabile")
@export var slot := Slot.CHEST
## Mesh con i pesi sullo scheletro del corpo, una per corpo; null = nessun modello (cambia solo le statistiche).
@export var wear_male: PackedScene
@export var wear_female: PackedScene
## Parti del corpo nascoste quando è indossato: regioni `body_<regione>` (CharacterModel.BODY_REGIONS).
@export var hides: PackedStringArray = []
## Statistiche che aggiunge al personaggio finché è indossato.
@export var modifiers: Array[StatModifier] = []


func can_hold() -> bool:
	return held_scene != null


## Solo le armi si impugnano dal giocatore (slot rapidi, zaino). Gli attrezzi basta averli nello zaino:
## li prende in mano da solo il pulsante contestuale, il tempo del gesto.
func can_equip() -> bool:
	return kind == Kind.WEAPON and can_hold()


## Vestiti e (più avanti) armature: si indossano dallo Zaino nel loro slot, anche senza modello.
func can_wear() -> bool:
	return kind == Kind.WEAR
