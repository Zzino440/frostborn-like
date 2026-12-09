class_name ResourceNode
extends StaticBody3D
## Nodo risorsa nella mappa (albero, roccia…): si colpisce con l'attrezzo giusto e a ogni colpo dà una parte del materiale.
## Lo script sta sulla radice della scena (tree_pine*.tscn, rock.tscn): tutte le istanze nelle mappe lo ereditano.
## Il PG lo trova con la sua area Reach e lo colpisce dal pulsante contestuale (player.gd → gather).

signal depleted

@export var tool: ItemData             ## attrezzo che serve (per ora l'oggetto esatto; con le varianti servirà un tipo di attrezzo)
@export var drop: ItemData             ## cosa dà
@export var drop_per_hit := 2
@export var hits := 4                  ## colpi prima che sparisca


## Un colpo: restituisce quante unità di `drop` dà. All'ultimo colpo il nodo sparisce
## (ceppo e ricrescita quando ci saranno, docs/gameplay.md).
func hit() -> int:
	if hits <= 0:
		return 0
	hits -= 1
	if hits == 0:
		depleted.emit()
		queue_free()
	return drop_per_hit
