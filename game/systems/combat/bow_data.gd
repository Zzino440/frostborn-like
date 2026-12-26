class_name BowData
extends Resource
## Quello che fa di un'arma un arco (ItemData.bow; null = non lo è). Tutto quello che riguarda l'arco del PG sta qui e in `Bow`:
## modello, corda, freccia, faretra e tiro. Danno, portata e tempi restano dove li hanno le altre armi (`attack`, `action`).

@export var arrow: PackedScene         ## punta verso −Z, cocca nell'origine
@export var quiver: PackedScene        ## sulla schiena finché l'arco è l'arma scelta, col suo punto `Back` sull'osso Chest
@export var speed := 22.0              ## m/s della freccia
@export var steer := 1.6               ## radianti al secondo con cui la freccia segue il bersaglio agganciato: si mira da soli
