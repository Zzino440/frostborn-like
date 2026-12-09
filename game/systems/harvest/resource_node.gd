class_name ResourceNode
extends StaticBody3D
## Nodo risorsa nella mappa (albero, roccia…): si colpisce con l'attrezzo giusto e a ogni colpo dà una parte del materiale.
## Lo script sta sulla radice della scena (tree_pine*.tscn, rock.tscn): tutte le istanze nelle mappe lo ereditano.
## Il PG lo trova con la sua area Reach e lo colpisce dal pulsante contestuale (player.gd → gather).

signal depleted

@export var tool: ItemData             ## attrezzo che serve (per ora l'oggetto esatto; con le varianti servirà un tipo di attrezzo);
									   ## null = si raccoglie a mano (rami e sassi a terra, game/world/pickup/: livello di collisione 2,
									   ## il PG ci cammina sopra ma la sua ricerca dei bersagli li vede)
@export var drop: ItemData             ## cosa dà
@export var drop_per_hit := 2
@export var extra_drop: ItemData       ## dato in più a ogni colpo (null = niente), es. la pietra di un giacimento di ferro
@export var extra_per_hit := 0
@export var hits := 4                  ## colpi prima che sparisca
@export var falls := false             ## all'ultimo colpo il modello cade, lontano da chi colpisce, e sprofonda
@export var stump: PackedScene         ## resta al suo posto dopo l'ultimo colpo (null = niente)


## Un colpo da `from` (posizione di chi colpisce): restituisce quante unità di `drop` dà.
## All'ultimo colpo il nodo sparisce subito (niente più bersaglio né collisione); il modello cade a parte
## e al suo posto resta il ceppo. Niente ricrescita sul posto (docs/gameplay.md).
func hit(from := Vector3.ZERO) -> int:
	if hits <= 0:
		return 0
	hits -= 1
	if hits == 0:
		depleted.emit()
		if falls:
			_fall(from)
		if stump:
			var s := stump.instantiate() as Node3D
			get_parent().add_child(s)
			s.global_transform = global_transform
		queue_free()
	return drop_per_hit


## Il modello passa a un nodo suo (sopravvive al nodo risorsa): ruota attorno alla base come un albero
## che cade (accelera, piccolo rimbalzo a terra), poi sprofonda nel terreno e viene tolto.
## Solo tween di proprietà: nessuna funzione di questo nodo, che intanto non esiste più.
func _fall(from: Vector3) -> void:
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = Vector3.FORWARD
	var log := Node3D.new()
	log.name = name + "Falling"
	get_parent().add_child(log)
	log.global_position = global_position
	log.rotation.y = atan2(-away.x, -away.z)  # -z locale = lontano da chi colpisce
	var pivot := Node3D.new()
	log.add_child(pivot)
	$Model.reparent(pivot)  # tiene posa e scala dell'istanza
	var tween := log.create_tween()
	tween.tween_property(pivot, "rotation:x", -1.48, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(pivot, "rotation:x", -1.36, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(pivot, "rotation:x", -1.48, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.6)
	tween.tween_property(log, "position:y", log.position.y - 1.6, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(log.queue_free)
