class_name ResourceNode
extends StaticBody3D
## Nodo risorsa nella mappa (albero, roccia…): si colpisce con l'attrezzo giusto e a ogni colpo dà una parte del materiale.
## Lo script sta sulla radice della scena (tree_pine*.tscn, rock.tscn): tutte le istanze nelle mappe lo ereditano. Le specie nuove
## d'albero (tree_fir.tscn) usano tree_node.gd, che cambia tacca, caduta e ceppo.
## Il PG lo trova con la sua area Reach e lo colpisce dal pulsante contestuale (player.gd → gather).

signal struck(hits_left: int)    ## a ogni colpo tranne l'ultimo
signal depleted(stump: Node3D)   ## all'ultimo colpo, col ceppo appena messo (null = niente ceppo)

const FEWEST := 3                      ## sotto questi colpi la via di Freyr non toglie niente

@export var tool: ItemData             ## attrezzo che serve: conta la sua famiglia (`ItemData.tool_family`), con livello almeno `tier`;
									   ## null = si raccoglie a mano (rami e sassi a terra, game/world/pickup/: livello di collisione 2,
									   ## il PG ci cammina sopra ma la sua ricerca dei bersagli li vede)
@export var tier := 1                  ## livello minimo dell'attrezzo (calcare e ferro 1, rame 2: docs/gameplay.md → «Stazioni e metallo»)
@export var drop: ItemData             ## cosa dà
@export var drop_per_hit := 2
@export var extra_drop: ItemData       ## dato in più a ogni colpo (null = niente), es. la pietra di un giacimento di ferro
@export var extra_per_hit := 0
@export var hits := 4                  ## colpi prima che sparisca
@export var falls := false             ## all'ultimo colpo il modello cade, lontano da chi colpisce, e sprofonda
@export var stump: PackedScene         ## resta al suo posto dopo l'ultimo colpo (null = niente)
@export var break_fx: PackedScene      ## all'ultimo colpo, al posto del nodo e girato lontano da chi colpisce (shatter_fx_stone; null = niente)
@export var hit_fx: PackedScene        ## particelle a ogni colpo (hit_fx_wood / hit_fx_stone; null = niente)
@export var hit_height := 0.5          ## altezza dai piedi del nodo a cui l'attrezzo tocca (dove partono le particelle)
@export var hit_radius := 0.3          ## distanza dal centro della superficie colpita (tronco, fianco della roccia)
@export var hit_sound: AudioStream     ## suono di ogni colpo, dal punto colpito, bus SFX (AudioStreamRandomizer con le varianti; null = niente)
@export var debris_sound: AudioStream  ## sassolini che cadono dopo il colpo, sfumati sotto (non all'ultimo: lì c'è break_fx; null = niente)
@export var debris_volume_db := -14.0  ## quanto sotto il colpo
@export var fall_sound: AudioStream    ## con `falls`: scricchiolio, fruscio e schianto, già montato a tempo con _fall (dura 2,4 s, la chioma tocca terra verso 2 s; null = niente)
@export var fall_volume_db := 0.0
@export_range(0.0, 5.0) var sway_deg := 0.0  ## a ogni colpo (non l'ultimo) il modello si inclina di tanto lontano da chi colpisce e torna oscillando

var whole := true                      ## nessuno l'ha ancora colpito (via di Freyr: il primo gesto vale un colpo in più)

var _sway: Tween
var _heard_at := -1                    ## fotogramma dell'ultimo colpo sentito: più colpi in un gesto solo fanno un suono
var _rustled := false                  ## chi lo coglie si è già sentito (`rustle`)
var _spare := 0.0                      ## mezzi colpi avanzati da un attrezzo migliore del necessario
var _model_basis: Basis


func _ready() -> void:
	if scene_file_path.get_file() in SnowLay.LEAFY:
		add_to_group(SnowLay.GROUP)


## Quanti colpi vale il gesto che sta arrivando con quell'attrezzo: uno, più mezzo per ogni livello oltre `tier`. Un pino da 4
## cade in 3 gesti col ferro e in 2 col rinforzato: stesso materiale, meno fatica (docs/balance.md → «Attrezzi»).
func blows(with: ItemData) -> int:
	_spare += 0.5 * maxi(0, with.tool_tier - tier)
	var n := 1 + int(_spare)
	_spare -= int(_spare)
	return mini(n, hits)


## Un colpo da `from` (posizione di chi colpisce): restituisce quante unità di `drop` dà.
## All'ultimo colpo il nodo sparisce subito (niente più bersaglio né collisione); il modello cade a parte
## e al suo posto resta il ceppo. Niente ricrescita: nella base lo stato resta salvato (GameMap, docs/gameplay.md).
func hit(from := Vector3.ZERO) -> int:
	if hits <= 0:
		return 0
	hits -= 1
	whole = false
	_hit_fx(from)
	var heard := _heard_at == Engine.get_process_frames()
	_heard_at = Engine.get_process_frames()
	if not heard and not _rustled:
		_play(hit_sound)
	_shed()   # prima di `_fall`, che porta via il modello
	if hits > 0:
		if not heard:
			_play(debris_sound, debris_volume_db, 0.06)
		struck.emit(hits)
	if hits > 0 and sway_deg > 0.0:
		_sway_from(from)
	if hits == 0:
		if _sway:
			_sway.kill()
			$Model.basis = _model_basis
		if falls:
			_fall(from)
		if break_fx:
			var away := global_position - from
			away.y = 0.0
			var fx := break_fx.instantiate() as Node3D
			var parent := get_parent() as Node3D
			fx.transform = parent.global_transform.affine_inverse() * Transform3D(Basis.looking_at(away) if away.length_squared() > 0.0001 else Basis(), global_position)
			parent.add_child(fx)
		var s := _add_stump()
		queue_free()
		depleted.emit(s)
	return drop_per_hit


## La mano lo coglie fra `left` secondi: quello che si fruga prima di strappare si sente già (meta `lands` del suono: a che secondo
## viene via).
func rustle(left: float) -> void:
	var lands: float = hit_sound.get_meta(&"lands", 0.0) if hit_sound else 0.0
	if lands > 0.0:
		_rustled = true
		_play(hit_sound, 0.0, left - lands)


## Cosa dà un colpo: oggetto → quantità.
func yield_per_hit() -> Dictionary[ItemData, int]:
	var out: Dictionary[ItemData, int] = {}
	if drop:
		out[drop] = drop_per_hit
	if extra_drop and extra_per_hit > 0:
		out[extra_drop] = out.get(extra_drop, 0) + extra_per_hit
	return out


## Ripristino da salvataggio (GameMap): già colpito, restano `left` colpi (mai più di quanti ne ha adesso).
func restore_hits(left: int) -> void:
	whole = left >= hits
	hits = clampi(left, 1, hits)


## Ripristino da salvataggio (GameMap): già tagliato, resta solo il ceppo; niente effetti, suoni né materiale.
## Restituisce il ceppo (null = niente).
func restore_cut() -> Node3D:
	hits = 0
	var s := _add_stump()
	queue_free()
	return s


func _add_stump() -> Node3D:
	if not stump:
		return null
	var s := stump.instantiate() as Node3D
	_place_stump(s)
	s.add_to_group(&"stump")
	return s


## Mette il ceppo/moncone al posto del nodo; Deposit lo allinea al suo modello (rotazione, scala, tinta).
func _place_stump(s: Node3D) -> void:
	get_parent().add_child(s)
	s.global_transform = global_transform


## La neve che scende dai rami a ogni colpo; all'ultimo se ne va tutta.
func _shed() -> void:
	SnowShed.shake(self, 0.3 if hits > 0 else 1.0)


## Particelle sulla superficie verso chi colpisce, a `hit_height`: la scena guarda (-z) verso di lui.
## Vanno nel genitore, così restano anche quando il nodo sparisce all'ultimo colpo.
func _hit_fx(from: Vector3) -> void:
	if hit_fx == null:
		return
	var toward := from - global_position
	toward.y = 0.0
	toward = toward.normalized() if toward.length_squared() > 0.0001 else Vector3.BACK
	var at := global_position + toward * hit_radius * global_basis.get_scale().x + Vector3.UP * hit_height
	var fx := hit_fx.instantiate() as Node3D
	var parent := get_parent() as Node3D
	fx.transform = parent.global_transform.affine_inverse() * Transform3D(Basis.looking_at(toward), at)  # prima di entrare: le particelle partono subito
	parent.add_child(fx)


## Il suono parte da un player usa e getta nel genitore, all'altezza del colpo: resta anche quando il nodo sparisce.
func _play(stream: AudioStream, volume_db := 0.0, delay := 0.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.unit_size = 6.0                      # la camera di gioco sta a ~14 m: senza, il colpo arriva troppo basso
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = global_position + Vector3.UP * hit_height
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(p.play)
	else:
		p.play()
		p.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)   # subito, insieme agli altri suoni del colpo (Player._play_at)


## Oscillazione smorzata attorno alla base: si inclina lontano da chi colpisce e torna in ~0,45 s.
func _sway_from(from: Vector3) -> void:
	var model := $Model as Node3D
	if _sway:
		_sway.kill()
		model.basis = _model_basis
	else:
		_model_basis = model.basis
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		return
	var axis := global_basis.inverse() * Vector3.UP.cross(away.normalized())  # +angolo = cima verso `away`
	axis = axis.normalized()
	var base := _model_basis
	var amp := deg_to_rad(sway_deg)
	_sway = create_tween()
	_sway.tween_method(func(t: float) -> void:
		model.basis = Basis(axis, amp * exp(-5.0 * t) * sin(t * TAU * 2.6)) * base, 0.0, 0.45, 0.45)
	_sway.tween_callback(func() -> void: model.basis = base)


## Il modello passa a un nodo suo (sopravvive al nodo risorsa): ruota attorno alla base come un albero
## che cade (accelera, piccolo rimbalzo a terra), poi sprofonda nel terreno e viene tolto.
## Solo tween di proprietà: nessuna funzione di questo nodo, che intanto non esiste più.
func _fall(from: Vector3) -> void:
	_play(fall_sound, fall_volume_db)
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
	tween.tween_property(pivot, "rotation:x", -1.48, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(SnowShed.felled.bind(global_position, away, scene_file_path.get_file()))
	tween.tween_property(pivot, "rotation:x", -1.36, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(pivot, "rotation:x", -1.48, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.6)
	tween.tween_property(log, "position:y", log.position.y - 1.6, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(log.queue_free)
	for mi: GeometryInstance3D in log.find_children("*", "GeometryInstance3D", true, false):  # a terra il vento non lo muove (wind_sway.gdshader)
		var weight: Variant = mi.get_instance_shader_parameter(&"wind_weight")
		mi.set_instance_shader_parameter(&"wind_weight", 1.0 if weight == null else weight)   # senza, il tween non trova la proprietà
		log.create_tween().tween_property(mi, "instance_shader_parameters/wind_weight", 0.0, 1.5)
