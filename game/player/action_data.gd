class_name ActionData
extends Resource
## Un gesto del personaggio (picconata, taglio, affondo, raccolta da terra): la clip con i suoi tempi e le sue misure.
## Un .tres per gesto in data/actions/; gli oggetti lo puntano (ItemData.action), così più oggetti condividono lo stesso
## gesto e i numeri stanno in un posto solo. Le misure valgono per il corpo su cui la clip è cotta (tools/animations.json).

@export var clip: Animation
## Lo stesso gesto per chi ha in mano un'arma a due mani: stesse gambe, busto e tempi, cambiano arma e braccia
## (tools/godot/bake_two_handed_gesture.gd). Vuoto = va bene `clip`.
@export var two_handed: Animation
## A che velocità si suona la clip (1 = com'è). Tutti i tempi qui sotto sono secondi della clip a velocità 1, come li stampano
## gli script che la cuociono; in gioco passano `speed` volte più in fretta (`seconds`).
@export var speed := 1.0
@export var impact_time := 0.0         ## secondi dall'inizio in cui l'attrezzo (o la mano) tocca il bersaglio
## Dove sta il centro del bersaglio rispetto ai piedi (x, z locali, il PG guarda verso -z): il gesto è cotto
## su quella distanza (tools/godot/bake_work_clip.gd stampa il punto d'impatto), quindi prima il PG si mette lì.
@export var target_offset := Vector2(0.0, -0.8)
## Colpi di fila (pulsante tenuto premuto): a `chain_at` secondi, dopo l'impatto, il colpo riparte da `chain_from`
## sfumando, invece di finire nella posa di partenza. Punti scelti dove le pose di mani e testa si somigliano.
## chain_at = 0: riparte dall'inizio appena prima della dissolvenza finale.
@export var chain_from := 0.0
@export var chain_at := 0.0
@export var fade_in := 0.25            ## dissolvenza dalla locomozione al gesto, secondi
@export var fade_out := 0.23           ## dissolvenza dal gesto alla locomozione, secondi
@export var linger := 0.0             ## gesti fatti camminando: da fermi, secondi in cui la posa resta prima di sfumare (si è già liberi)
## Peso del colpo, 0–1: quanto spinge chi lo prende e quanto scuote la camera (lancia leggera, ascia a due mani piena).
@export_range(0.0, 1.0) var weight := 0.0
## Fruscio dell'arma nell'aria (null = niente; gli attrezzi non ce l'hanno) e secondo della clip in cui parte: il suono ha il
## suo massimo a metà, che deve cadere appena prima di `impact_time`. Il colpo a segno lo suona chi lo prende.
@export var swing_sound: AudioStream
@export var swing_at := 0.0
@export var thrust := false            ## affondo: la scia è una striscia corta e dritta, non un ventaglio (WeaponTrail)
@export_group("Catena")
## Tenendo premuto Attacco dopo questo colpo vengono questi, in ordine, poi si ricomincia (docs/combat.md → «Catena di tre colpi»).
## Vuoto = si ripete questo. Di ognuno valgono clip, tempi, peso, fruscio e i numeri qui sotto: `chain_from` = da dove entra,
## `chain_at` = da dove passa al prossimo. `ItemData.action` resta il primo: è anche il gesto dei nemici con la stessa arma.
@export var then: Array[ActionData] = []
@export var power := 1.0               ## quanto fa questo colpo rispetto al danno dell'arma
@export var arc_deg := 0.0             ## ventaglio di questo colpo (0 = quello dell'arma, AttackData; tutt'attorno = 400: chi sta dietro è a 180° esatti)
@export var more_reach := 0.0          ## metri di portata in più di quelli dell'arma
@export var golden := false            ## colpo forte: scia, numero e scintille d'oro quando va a segno (la runa a terra solo per le mosse)
@export_group("Mosse")
## Le mosse che si fanno con l'arma di questo gesto (docs/combat.md → «Giro e Balzo»): possono entrare a colpo in corso.
@export var moves: Array[WeaponMoveData] = []
@export var whirl := 0.0               ## giro: secondi della clip, da `impact_time`, in cui la lama fa il giro in senso orario; prende ognuno quando gli passa davanti
@export var leap := 0.0                ## salto: metri che può fare verso il bersaglio, al posto del passo dell'arma; negativo = via da lui
@export var airborne := Vector2.ZERO   ## salto via: secondi della clip in cui i piedi sono staccati da terra
@export var stun := 0.0                ## secondi in cui il bersaglio resta stordito
@export var crowd := 1.0               ## quanto fa a chi non è il bersaglio
@export var ring := 0.0                ## bastone: secondi in cui resta acceso il cerchio di fuoco attorno al PG (EmberRing)
@export var arrows := 1                ## arco: quante frecce insieme, a ventaglio (Bow.fan)


## Secondi veri fra due punti della clip.
func seconds(from: float, to: float) -> float:
	return maxf(to - from, 0.0) / speed


## Secondi veri fra un colpo e il successivo, tenendo premuto.
func cycle() -> float:
	return seconds(chain_from, chain_at) if chain_at > 0.0 else seconds(0.0, clip.length)


## Tutti i colpi della catena, da questo in poi.
func links() -> Array[ActionData]:
	var out: Array[ActionData] = [self]
	out.append_array(then)
	return out


## Tutti i gesti che possono partire con quest'arma in mano: la catena e le mosse.
func strikes() -> Array[ActionData]:
	var out := links()
	for move in moves:
		out.append(move.action)
	return out


## Quante volte al secondo chi tiene premuto fa il danno dell'arma: con la catena, la media dei suoi colpi.
func blows_per_second() -> float:
	var dealt := 0.0
	var spent := 0.0
	for step in links():
		dealt += step.power
		spent += step.cycle()
	return dealt / spent
