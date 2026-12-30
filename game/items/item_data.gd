class_name ItemData
extends Resource
## Definizione di un oggetto da inventario: un .tres per oggetto + variante in data/items/<categoria>/.
## Gli oggetti si confrontano per riferimento (Godot tiene in cache i .tres caricati): mai duplicate() a runtime.

## WEAPON va sul pulsante Attacco; TOOL solo sul pulsante contestuale (accanto a un albero, una roccia…), docs/ui.md.
## WEAR si indossa in uno slot del corpo (Zaino), uno per slot: un'armatura futura sostituisce il vestito.
enum Kind { RESOURCE, TOOL, WEAPON, WEAR }
## Slot del corpo per i vestiti (docs/character.md). In BACK va lo zaino.
enum Slot { HEAD, CHEST, HANDS, LEGS, FEET, BACK }
## Rarità (docs/gameplay.md → "Rarità degli oggetti"): negli slot COMMON non ha fondo, le altre il fondo colorato del tema (tipo Rarity).
enum Rarity { COMMON, UNCOMMON, RARE, EPIC }
## Famiglia dei suoni nello Zaino (docs/ui.md → "Suoni dello Zaino"). AUTO = dal kind: risorse MATERIAL,
## attrezzi e armi TOOL, vestiti CLOTH; si cambia solo per le eccezioni (cotta di maglia = METAL).
enum Sound { AUTO, MATERIAL, TOOL, CLOTH, METAL }
## Famiglia dell'attrezzo: un nodo risorsa chiede una famiglia e un livello minimo (docs/gameplay.md → «Stazioni e metallo»).
enum ToolFamily { NONE, PICKAXE, AXE }
## Tipo di armatura: a 3 e a 5 capi dello stesso tipo si ha un bonus (ArmorKind, docs/balance.md → «Armature per tipo»).
enum Armor { NONE, HUNTER, WARRIOR, SEER }

@export var id := &""                  ## es. tool_pickaxe_base: lo stesso id di catalogo e asset
@export var kind := Kind.RESOURCE
@export var display_name := ""
@export_multiline var description := ""
@export var icon: Texture2D            ## render del modello (art/catalog.md); null = segnaposto col nome
@export var rarity := Rarity.COMMON    ## per i vestiti è quella dell'outfit (docs/character.md)
@export var max_stack := 1             ## 1 per attrezzi e armi
@export var power := 0                 ## Forza che dà addosso o in mano (Player.power, docs/progression.md → «Equipaggiamento»)
@export var fame := 2                  ## Fama per ogni colpo o presa che lo raccoglie da un nodo (docs/progression.md → «Fama»)
@export_multiline var found := ""      ## dove si trova, per chi lo cerca («Pietraia · Gola delle rocce»); vuoto = si crea
@export var sound := Sound.AUTO
@export var held_scene: PackedScene    ## modello da mettere in mano; null = non si impugna
## Seconda parte dell'arma, nella mano sinistra (es. lo scudo di «spada e scudo»): l'arma resta un oggetto solo,
## in un solo slot (docs/gameplay.md → "Slot arma unico"). null = la sinistra resta libera.
@export var off_hand_scene: PackedScene
## Gesto con l'oggetto in mano: clip, impatto, distanza dal bersaglio, colpi di fila (data/actions/*.tres,
## game/player/action_data.gd); null = nessun colpo. Più oggetti possono puntare allo stesso gesto.
@export var action: ActionData
## Danno, portata e passo verso il bersaglio dell'arma (game/systems/combat/attack_data.gd); null = non fa danni (attrezzi).
@export var attack: AttackData
@export var bow: BowData               ## arco: si porta e si tira con la sinistra (game/systems/combat/bow.gd); null = arma da mischia
@export var staff: StaffData           ## bastone da mago: lancia fuoco dalla brace in cima (game/systems/combat/staff.gd); null = non lo è

@export_group("Attrezzo")
@export var tool_family := ToolFamily.NONE
@export var tool_tier := 1             ## scava/taglia i nodi di livello uguale o più basso (pietra 1, ferro 2)

@export_group("Usura")
## Usi prima di consumarsi del tutto (docs/balance.md → «Regole», 4). Attrezzi e armi: un colpo a segno = un uso, a zero si rompono.
## Vestiti: un colpo preso = un uso (Equipment.next_hit), a zero sono logori e danno la metà. 0 = non si consuma.
@export var durability := 0
## Con cosa si ripara a casa, e quanti ne servono da tutto consumato a nuovo (Mending); null = non si ripara.
@export var mend_with: ItemData
@export var mend_count := 0

@export_group("Indossabile")
@export var slot := Slot.CHEST
@export var armor := Armor.NONE
## Mesh con i pesi sullo scheletro del corpo, una per corpo; null = nessun modello (cambia solo le statistiche).
@export var wear_male: PackedScene
@export var wear_female: PackedScene
## Parti del corpo nascoste quando è indossato: regioni `body_<regione>` (CharacterModel.BODY_REGIONS).
@export var hides: PackedStringArray = []
@export var bag_size := 0              ## zaino (slot BACK): quante caselle ha lo Zaino finché lo si porta (0 = non è uno zaino)
@export var pack_scene: PackedScene    ## zaino: il modello da tools/blender/make_pack.py, uno per tutti i corpi (PackFit)
## Statistiche che aggiunge al personaggio finché è indossato.
@export var modifiers: Array[StatModifier] = []

@export_group("Consumabile")
@export var heal := 0.0                ## vita resa usandolo (0 = non cura)
@export var heal_time := 5.0           ## secondi in cui la rende, man mano (0 = subito: la pozione di gelo, docs/combat.md)
@export var is_food := false           ## si mangia (pulsante «Mangia»); falso = si usa (bende, unguento)
@export var is_drink := false          ## è un cibo che si beve (idromele, infusi, zuppe): cambia solo il suono
@export var thaw := 0.0                ## gelo tolto dalla barra della vita (0,3 = 30% della vita massima; cibi caldi)
## Effetto a tempo dopo averlo usato: statistiche in più per `buff_time` secondi. Un cibo nuovo sostituisce quello di prima.
@export var buffs: Array[StatModifier] = []
@export var buff_time := 0.0


## Arma che colpisce da lontano: arco o bastone.
func from_afar() -> bool:
	return bow != null or staff != null


func can_hold() -> bool:
	return held_scene != null


## Solo le armi si impugnano dal giocatore (slot rapidi, zaino). Gli attrezzi basta averli nello zaino:
## li prende in mano da solo il pulsante contestuale, il tempo del gesto.
func can_equip() -> bool:
	return kind == Kind.WEAPON and can_hold()


## Vestiti e (più avanti) armature: si indossano dallo Zaino nel loro slot, anche senza modello.
func can_wear() -> bool:
	return kind == Kind.WEAR


## Si usa dallo Zaino (pulsante «Mangia» / «Usa»): il cibo e le cure.
func can_use() -> bool:
	return heal > 0.0 or thaw > 0.0 or not buffs.is_empty()


## Arredo da piazzare nella base (Costruzione → Arredi): l'oggetto ha lo stesso id del pezzo (BuildPieceData).
func is_furniture() -> bool:
	return id.begins_with("build_")


## Si consuma: attrezzi e armi colpendo, vestiti coi colpi presi.
func wears_out() -> bool:
	return durability > 0


## Un pezzo raro o epico da portare addosso, in mano o in casa: trovarlo o crearlo è una festa (suono, avviso che resta di
## più). I materiali rari no: argento e schegge arrivano a manciate.
func is_treasure() -> bool:
	return rarity >= Rarity.RARE and (kind != Kind.RESOURCE or is_furniture())


func sound_family() -> Sound:
	if sound != Sound.AUTO:
		return sound
	match kind:
		Kind.RESOURCE:
			return Sound.MATERIAL
		Kind.WEAR:
			return Sound.METAL if armor == Armor.WARRIOR else Sound.CLOTH
	return Sound.TOOL
