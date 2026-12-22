class_name ActionData
extends Resource
## Un gesto del personaggio (picconata, taglio, affondo, raccolta da terra): la clip con i suoi tempi e le sue misure.
## Un .tres per gesto in data/actions/; gli oggetti lo puntano (ItemData.action), così più oggetti condividono lo stesso
## gesto e i numeri stanno in un posto solo. Le misure valgono per il corpo su cui la clip è cotta (tools/animations.json).

@export var clip: Animation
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
## Peso del colpo, 0–1: quanto spinge chi lo prende e quanto scuote la camera (lancia leggera, ascia a due mani piena).
@export_range(0.0, 1.0) var weight := 0.0
## Fruscio dell'arma nell'aria (null = niente; gli attrezzi non ce l'hanno) e secondo della clip in cui parte: il suono ha il
## suo massimo a metà, che deve cadere appena prima di `impact_time`. Il colpo a segno lo suona chi lo prende.
@export var swing_sound: AudioStream
@export var swing_at := 0.0
@export var thrust := false            ## affondo: la scia è una striscia corta e dritta, non un ventaglio (WeaponTrail)


## Secondi veri fra due punti della clip.
func seconds(from: float, to: float) -> float:
	return maxf(to - from, 0.0) / speed


## Secondi veri fra un colpo e il successivo, tenendo premuto.
func cycle() -> float:
	return seconds(chain_from, chain_at) if chain_at > 0.0 else seconds(0.0, clip.length)
