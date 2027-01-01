class_name CharacterModel
extends Node3D
## Monta corpo, capelli e barba su un solo scheletro e ne guida le animazioni.
## I modelli sono importati col retarget sul profilo umanoide di Godot: scheletro %GeneralSkeleton, ossa con nomi standard
## (docs/character.md), quindi corpo e animazioni si sostituiscono senza toccare questo script.

## Le clip non stanno qui: fermo, passi, variazioni e dita vengono dal corpo (BodyProfile), i gesti dagli oggetti
## (ItemData.action) o da chi li lancia (set_action).
const XRAY := preload("res://game/player/xray_silhouette.tres")
const OUTLINE_GAP := 0.3               ## `min_gap` di xray_silhouette.gdshader
const FIDGET_WAIT := Vector2(5.0, 10.0)   ## secondi da fermo prima di una variazione (a caso tra i due)
const FIDGET_FADE := 0.4
const IDLE_SPEED := 0.05                   ## sotto questa velocità (m/s) il personaggio è fermo
## Ossa su cui agisce il colpo subito: le gambe restano della locomozione o del gesto in corso (niente piedi che scivolano).
const HIT_BONES := ["Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm",
	"LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const HIT_FADE := 0.08
const REEL_BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
const REEL_FADE := Vector2(0.0, 0.16) ## entra di colpo (è già piegato quando il tempo si ferma), esce morbido
const DEATH_FADE := 0.15
## Quanto il braccio destro resta nella posa del fermo quando porta un oggetto a una mano (0 = dondola come a mani vuote):
## con le braccia ampie della corsa la punta della lancia andava da terra al viso.
const HELD_STILL := 0.6
## Col giacco addosso maniche e falda tengono le braccia un po' più in fuori: a torso nudo le mani sfiorano il fianco e
## nella falda entrerebbero. Mai durante i gesti.
const COAT_ARMS_OUT := deg_to_rad(4.0)
## Aspetto del movimento (_show_move): la posa raggiunge la velocità in ~3 volte questi secondi (il corpo si muove subito), poi
## il corpo si piega nelle curve e in avanti o indietro quando parte e frena. Mai mentre un gesto è in corso.
const BLEND_UP := 0.05
const BLEND_DOWN := 0.035
const SLOW_WALK := 1.2                     ## da qui alla camminata piena (m/s) è la camminata rallentata, non mischiata al fermo: il piede non scivola
const LEAN_TURN := 0.04                    ## radianti di piega per ogni radiante al secondo di svolta
const LEAN_MAX := deg_to_rad(9.0)
const LEAN_PUSH := deg_to_rad(8.0)         ## da fermo alla corsa piena
const LEAN_EASE := 0.08
const RIGHT_ARM := ["RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const LEFT_ARM := ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]
## Arma a due mani, portata davanti al corpo (HaftBlend). Secondi in cui busto e braccia entrano in un gesto, meno se arriva prima
## l'impatto, e in cui tornano a portarla. Dopo un colpo ci tornano da HAFT_EARLY secondi prima che finisca, mentre le gambe lo
## finiscono: mai prima di `chain_at`, dove la catena prosegue.
const HAFT_IN := Vector2(0.12, 0.3)
const HAFT_BACK := 0.4
const HAFT_EARLY := 0.28
## Parti del corpo diviso: mesh `body_<regione>` (L e R nella stessa mesh) che i vestiti nascondono (ItemData.hides).
const BODY_REGIONS := ["head", "torso", "upperarm", "forearm", "hands", "pelvis", "thigh", "shin", "feet"]
## Quanto arde la brace dei vestiti che ce l'hanno (texture di emissione): respira piano attorno a questo valore.
const EMBER_GLOW := 1.15
## Parti dei vestiti che un altro capo copre: mesh `wear_part_<zona>` nel modello del capo (tools/blender/split_wear.py),
## spente quando un capo indossato ha la zona in hides (es. i guanti spengono la fine della manica, "sleeve_end").
const WEAR_PART := "wear_part_"
@export var appearance: CharacterAppearance

var body: BodyProfile                  ## il corpo scelto nell'aspetto, con la sua taratura
var skeleton: Skeleton3D
var hand_r: BoneAttachment3D           ## qui si agganciano attrezzi e armi tenuti in una mano
var hand_l: BoneAttachment3D           ## seconda parte dell'arma (scudo)
var bow_hand: BoneAttachment3D         ## l'arco
var back: BoneAttachment3D             ## la faretra e lo zaino
var model: Node3D                      ## il corpo istanziato

var _wear: Dictionary[int, Array] = {}                  ## slot → mesh del vestito montate sullo scheletro
var _embers: Array[BaseMaterial3D] = []                 ## i materiali dei vestiti che ardono
var _wear_hides: Dictionary[int, PackedStringArray] = {} ## slot → parti del corpo che il vestito nasconde
var hair_meshes: Array[MeshInstance3D] = [] ## mesh dei capelli: spariscono sotto un capo con "hair" in hides (cuffia, elmi)

var _tree: AnimationTree
var _held: Node3D
var _off_hand: Node3D
var _quiver: Node3D
var _pack: PackFit                     ## lo zaino nello slot Schiena; i suoi spallacci sono in _wear
var _fading := false                   ## colpo interrotto che sta sfumando: non conta più come colpo in corso
var _reeling := false                  ## barcolla per un colpo pesante (`reel`)
var _step: ActionData                  ## il gesto che sta suonando: uno della catena di _action
var _blend: PoseBlend                  ## raccorda i gesti che si interrompono a vicenda
var _haft: HaftBlend                   ## con un'arma a due mani, raccorda busto e braccia
var _stance := ""                      ## con che clip sta fermo e cammina: "" a mani libere, "weapon_" arma a due mani, "staff_" bastone
var _heavy: ActionData                 ## i colpi dell'arma a due mani che ha in mano; null = una mano, un attrezzo, niente
var _blow_left := INF                  ## secondi alla fine del colpo in corso con quell'arma
var _chain_input := 0                  ## quale delle due copie della clip del colpo sta suonando
var _speed := 0.0
var _shown_speed := 0.0                ## quella della posa: insegue _speed
var _late_speed := 0.0                 ## la insegue più piano: la differenza è quanto sta spingendo o frenando
var _last_yaw := 0.0
var _turning := 0.0                    ## radianti al secondo di svolta, smorzati
var _lean := Vector2.ZERO              ## inclinazione del corpo: x avanti, y a sinistra
var _upright: Basis                    ## orientamento di `model` senza inclinazione
var _idle_wait := 0.0                  ## secondi da fermo che mancano alla prossima variazione
var _last_fidget := -1
var _action: ActionData                ## il gesto scelto (set_action)
var _paced_clips := {}                 ## [clip, velocità] → copia coi tempi accorciati
var _body_clips: Dictionary[Animation, Animation] = {}  ## clip → copia con B-handProp scalato per la mano del corpo

const CHAIN_XFADE := 0.2

## `from` > 0 = il colpo parte già a metà clip (salta la carica: primo colpo degli attrezzi, player.gd → gather).
## `link` = un altro colpo della catena del gesto scelto (ActionData.then; null = il primo).
func strike(from := 0.0, link: ActionData = null) -> void:
	if not is_striking():
		_join()
		_fading = false
		_load_strike(link if link else _action, from)
		if _heavy:
			_haft.catch_pose(clampf(_step.seconds(from, _step.impact_time), HAFT_IN.x, HAFT_IN.y))
		_tree["parameters/strike/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Interrompe il colpo sfumando verso la locomozione (fadeout del OneShot).
func stop_strike() -> void:
	if _blow_left < INF:
		_leave_blow()
	_fading = true
	_tree["parameters/strike/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT


## Il gesto è finito e chi l'ha fatto è già libero, ma da fermo la posa resta ancora un attimo prima di sfumare (ActionData.linger).
func ease_off() -> void:
	_fading = true
	var mine := _step
	var left := mine.linger
	while left > 0.0 and _speed < SLOW_WALK:
		await get_tree().process_frame
		left -= get_process_delta_time()
		if not _fading or _step != mine:
			return                     # nel frattempo è partito altro
	stop_strike()


## Busto e braccia lasciano il colpo con l'arma a due mani e tornano a portarla; le gambe restano sue.
func _leave_blow() -> void:
	var clip := _tree.get_animation(_strike_clip(_chain_input).animation)
	_haft.leave(clip, clip.length - _blow_left, HAFT_BACK)
	_blow_left = INF
	_give_arms(false)


func _give_arms(on: bool) -> void:
	for bone: StringName in HaftBlend.BONES:
		_strike_node().set_filter_path(NodePath("%GeneralSkeleton:" + bone), on)


## Un gesto sta ancora sfumando e ne parte un altro: niente scatto.
func _join() -> void:
	if _tree["parameters/strike/active"]:
		_blend.catch_pose()


## Colpi di fila (player.gd → _strike_loop): a colpo in corso fa ripartire la clip, o quella del prossimo colpo della catena
## (`link`), dal secondo `from` con una dissolvenza incrociata (CHAIN_XFADE) dalla posa attuale, senza ripassare dalla posa di
## partenza. Due copie in un AnimationNodeTransition: una sfuma via mentre l'altra riparte.
func chain_strike(from: float, link: ActionData = null) -> void:
	if _haft.active:                       # le braccia stavano già lasciando il colpo
		_haft.catch_pose(CHAIN_XFADE)
	_chain_input = 1 - _chain_input
	_load_strike(link if link else _action, from)
	_tree["parameters/chain/transition_request"] = str(_chain_input)


## Mette nella copia di turno la clip di `step`, dal secondo `from`. La partenza a metà clip usa la timeline personalizzata del
## nodo: un TimeSeek farebbe chiudere il OneShot.
func _load_strike(step: ActionData, from: float) -> void:
	_step = step
	var strike_node := _strike_node()
	strike_node.fadein_time = step.fade_in
	strike_node.fadeout_time = step.fade_out
	from /= step.speed
	var clip := _strike_clip(_chain_input)
	clip.animation = _strike_name(step)
	clip.use_custom_timeline = from > 0.0
	clip.start_offset = from
	clip.timeline_length = _tree.get_animation(clip.animation).length - from
	clip.stretch_time_scale = false
	_blow_left = clip.timeline_length if _heavy and (_action == _heavy or step.two_handed) else INF
	if _blow_left < INF:
		_give_arms(true)                   # anche l'osso dell'arma, che le clip dei colpi non muovono: torna con la destra su `Grip`


## Il modello in mano (null = mani vuote): la scia dell'arma ne segue impugnatura e punta.
func held_model() -> Node3D:
	return _held if is_instance_valid(_held) and not _held.is_queued_for_deletion() else null


func _strike_clip(index: int) -> AnimationNodeAnimation:
	return (_tree.tree_root as AnimationNodeBlendTree).get_node(StringName("strike_clip_%d" % index))


func _strike_node() -> AnimationNodeOneShot:
	return (_tree.tree_root as AnimationNodeBlendTree).get_node(&"strike")


## Dissolvenza d'uscita del colpo attuale: per ripartire prima che il corpo torni in posa.
func strike_fadeout() -> float:
	return _strike_node().fadeout_time

## Colpo subito: un sussulto di busto, testa e braccia sopra quello che il corpo sta facendo. Solo aspetto:
## non interrompe il gesto in corso né il movimento.
func hit() -> void:
	if body.hit:
		_tree["parameters/hit/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Un colpo pesante lo sposta: gambe e busto barcollano (`backwards` = preso da davanti), le braccia restano sull'arma. Chi cammina o
## colpisce di nuovo lo lascia a metà (_process).
func reel(backwards: bool) -> void:
	if not body.reel or not body.reel_on:
		return
	((_tree.tree_root as AnimationNodeBlendTree).get_node(&"reel_clip") as AnimationNodeAnimation).animation = \
			&"body/reel" if backwards else &"body/reel_on"
	_tree["parameters/reel/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
	_reeling = true
	_speed = 0.0                           # la corsa di un attimo fa non è «riparte»


## Morte: la clip del corpo prende tutto lo scheletro e resta sull'ultimo fotogramma; false = torna in piedi.
func set_dead(dead: bool) -> void:
	if _heavy:
		_haft.catch_pose(HAFT_IN.y)
	if body.death:
		_tree["parameters/life/transition_request"] = "dead" if dead else "alive"


func is_striking() -> bool:
	if _fading:
		return false
	return _tree["parameters/strike/active"] or _tree["parameters/strike/request"] == AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Sceglie il gesto che strike() suonerà (colpo dell'oggetto in mano, raccolta da terra…), con la sua catena e le mosse. Agisce solo sulle
## ossa che le clip contengono: quelle che mancano (es. le dita nelle animazioni di HY-Motion) restano della presa.
func set_action(action: ActionData) -> void:
	if action == _action:
		return
	_join()
	for step in _action.strikes() if _action else [] as Array[ActionData]:
		_filter_strike(step, false)
	_strike_node().set_filter_path(NodePath("%GeneralSkeleton:" + body.hand_bone), false)   # lo accende _load_strike
	_action = action
	for step in action.strikes():
		_filter_strike(step, true)
	_strike_node().filter_enabled = true
	for i in 2:
		_strike_clip(i).animation = _strike_name(action)


func _filter_strike(step: ActionData, on: bool) -> void:
	for clip: Animation in [_clip_of(step)] if on else [step.clip, step.two_handed]:   # l'arma può essere cambiata nel frattempo
		for track in clip.get_track_count() if clip else 0:
			_strike_node().set_filter_path(clip.track_get_path(track), on)


## La clip di quel gesto per quello che ha in mano.
func _clip_of(step: ActionData) -> Animation:
	return step.two_handed if _heavy and step.two_handed else step.clip


## Nome nella libreria della clip di quel colpo, che ci entra la prima volta. Ogni clip ha un nome suo: sostituendola sotto lo
## stesso nome l'AnimationTree ne terrebbe la durata vecchia.
func _strike_name(step: ActionData) -> StringName:
	var library := _tree.get_animation_library(&"body")
	var clip := _at_pace(for_body(_clip_of(step)), step.speed)
	for name in library.get_animation_list():
		if library.get_animation(name) == clip:
			return StringName("body/" + name)
	var clip_name := StringName("strike_%d" % library.get_animation_list().size())
	library.add_animation(clip_name, clip)
	return StringName("body/" + clip_name)


## La clip suonata `speed` volte più in fretta (ActionData.speed): una copia coi tempi accorciati, sempre la stessa. Così fine,
## dissolvenze e colpi di fila dell'AnimationTree restano in secondi veri.
func _at_pace(clip: Animation, speed: float) -> Animation:
	if is_equal_approx(speed, 1.0):
		return clip
	var key := [clip, speed]
	if not _paced_clips.has(key):
		var copy := clip.duplicate() as Animation
		for track in copy.get_track_count():
			for i in copy.track_get_key_count(track):
				var at := i if speed > 1.0 else copy.track_get_key_count(track) - 1 - i   # le chiavi non si scavalcano mai
				copy.track_set_key_time(track, at, copy.track_get_key_time(track, at) / speed)
		copy.length = clip.length / speed
		_paced_clips[key] = copy
	return _paced_clips[key]


## La clip per la mano di questo corpo: con una mano rimpicciolita (BodyProfile.hand_scale) le posizioni di B-handProp,
## nello spazio dell'osso della mano, si scalano allo stesso modo. Una copia per clip, sempre la stessa.
func for_body(clip: Animation) -> Animation:
	if is_equal_approx(body.hand_scale, 1.0):
		return clip
	if not _body_clips.has(clip):
		var copy := clip.duplicate() as Animation
		for track in copy.get_track_count():
			if copy.track_get_type(track) == Animation.TYPE_POSITION_3D and "handProp" in str(copy.track_get_path(track)):
				for key in copy.track_get_key_count(track):
					copy.track_set_key_value(track, key, copy.track_get_key_value(track, key) * body.hand_scale)
		_body_clips[clip] = copy
	return _body_clips[clip]


func _ready() -> void:
	body = appearance.body
	model = body.scene.instantiate() as Node3D
	model.rotation.y = PI              # i modelli glTF guardano verso +Z, il gioco verso -Z
	_upright = model.basis
	add_child(model)
	skeleton = model.get_node("%GeneralSkeleton")
	var head := skeleton.find_bone("Head")
	skeleton.set_bone_rest(head, skeleton.get_bone_rest(head).scaled_local(Vector3.ONE * body.head_scale))
	skeleton.reset_bone_pose(head)

	if appearance.hair:
		hair_meshes = _attach(appearance.hair)
		_tint(hair_meshes, appearance.hair_color, "char_hair")
	if appearance.beard:
		_tint(_attach(appearance.beard), appearance.hair_color, "char_hair")
	_tint(model.find_children("*", "MeshInstance3D", true, false), appearance.skin_color, "char_skin")

	_blend = PoseBlend.new()
	skeleton.add_child(_blend)
	_haft = HaftBlend.new()
	skeleton.add_child(_haft)
	hand_r = BoneAttachment3D.new()
	hand_r.name = "HandR"
	hand_r.bone_name = body.hand_bone
	skeleton.add_child(hand_r)
	hand_l = BoneAttachment3D.new()
	hand_l.name = "HandL"
	hand_l.bone_name = &"LeftHand"
	skeleton.add_child(hand_l)
	bow_hand = BoneAttachment3D.new()
	bow_hand.bone_name = Bow.HAND
	skeleton.add_child(bow_hand)
	back = BoneAttachment3D.new()
	back.bone_name = &"Chest"
	skeleton.add_child(back)

	_setup_animations(model)
	_add_xray(model)
	if body.underwear:
		set_wear(body.underwear.slot, null)


## Velocità orizzontale in m/s: sceglie e fonde fermo, camminata e corsa (_show_move).
func set_move_speed(speed: float) -> void:
	_speed = speed


## Porta la posa verso la velocità vera e inclina il corpo attorno ai piedi. Solo aspetto: tocca `model`, non questo nodo.
func _show_move(delta: float) -> void:
	_shown_speed = lerpf(_shown_speed, _speed, 1.0 - exp(-delta / (BLEND_UP if _speed > _shown_speed else BLEND_DOWN)))
	if absf(_speed - _shown_speed) < 0.01:
		_shown_speed = _speed
	var walking := _shown_speed < body.walk_speed
	var share := minf(_shown_speed / SLOW_WALK, 1.0)   # quanta camminata c'è nella posa: il resto è il fermo
	_tree["parameters/locomotion/blend_position"] = share * body.walk_speed if walking else _shown_speed
	# la fusione dura la media delle due clip: col fermo dentro (un respiro ogni 4 s) i passi piccoli rallentavano e il piede scivolava
	var pace := maxf(_shown_speed, SLOW_WALK) / body.walk_speed * lerpf(body.idle.length, body.walk.length, share) / body.walk.length
	_tree["parameters/pace/scale"] = lerpf(1.0, pace, minf(share * 4.0, 1.0)) if walking else 1.0
	var ease_in := 1.0 - exp(-delta / LEAN_EASE)
	var yaw := global_rotation.y
	if delta > 0.0:
		_turning = lerpf(_turning, angle_difference(_last_yaw, yaw) / delta, ease_in)
	_last_yaw = yaw
	_late_speed = lerpf(_late_speed, _speed, 1.0 - exp(-delta / (LEAN_EASE * 2.0)))
	var goal := Vector2.ZERO
	if not _tree["parameters/strike/active"] and not is_striking():
		goal.x = clampf((_speed - _late_speed) / body.jog_speed, -1.0, 1.0) * LEAN_PUSH
		goal.y = clampf(_turning * LEAN_TURN, -LEAN_MAX, LEAN_MAX) * clampf(_shown_speed / body.walk_speed, 0.0, 1.0)
	_lean = _lean.lerp(goal, ease_in)
	model.basis = Basis.from_euler(Vector3(-_lean.x, 0.0, _lean.y)) * _upright


## Fermo vivo: dopo qualche secondo da fermo suona una variazione a caso; muovendosi o colpendo sfuma via.
func _process(delta: float) -> void:
	if _embers:
		var now := Time.get_ticks_msec() * 0.001
		for ember in _embers:
			ember.emission_energy_multiplier = EMBER_GLOW * (1.0 + 0.16 * sin(now * 1.3) + 0.07 * sin(now * 3.7))
	_show_move(delta)
	if _blow_left <= (HAFT_EARLY if _action == _heavy else _step.fade_out if _step else 0.0):
		_leave_blow()
	_blow_left -= delta
	var busy := _speed > IDLE_SPEED or is_striking()
	if _reeling and busy:                 # riparte: il resto del barcollo non serve più
		_reeling = false
		if _tree["parameters/reel/active"]:
			_tree["parameters/reel/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT
	if busy:
		_idle_wait = randf_range(FIDGET_WAIT.x, FIDGET_WAIT.y)
		if _tree["parameters/fidget/active"]:
			_tree["parameters/fidget/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT
		return
	if _tree["parameters/fidget/active"]:
		return
	_idle_wait -= delta
	if _idle_wait <= 0.0:
		_idle_wait = randf_range(FIDGET_WAIT.x, FIDGET_WAIT.y)
		if body.idle_fidgets.is_empty():
			return
		var choices := range(body.idle_fidgets.size()).filter(func(i): return i != _last_fidget or body.idle_fidgets.size() == 1)
		_last_fidget = choices.pick_random()   # mai la stessa due volte di fila
		_tree["parameters/fidget_pick/transition_request"] = str(_last_fidget)
		_tree["parameters/fidget/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Mette in mano l'oggetto (null = mani vuote): modello nella destra, seconda parte nella sinistra (scudo) e il suo
## gesto pronto per strike(). È l'ingresso per gioco e playground: i pezzi qui sotto (hold, hold_off_hand, set_action)
## servono da soli solo a chi prova un modello o una clip senza oggetto.
func equip(item: ItemData) -> void:
	take(item)
	if not item or item.kind == ItemData.Kind.WEAPON:   # con un attrezzo in mano la faretra resta
		_carry_quiver(item.bow if item else null)
	if item and item.action:
		set_action(item.action)


## Solo l'oggetto nelle mani: il gesto resta quello di prima, che forse sta ancora sfumando.
func take(item: ItemData) -> void:
	hold(Bow.make(item, skeleton) if item and item.bow else Staff.make(item) if item and item.staff else item.held_scene.instantiate() if item and item.held_scene else null,
			item.action if item and item.kind == ItemData.Kind.WEAPON else null)
	hold_off_hand(item.off_hand_scene.instantiate() if item and item.off_hand_scene else null)


## Mette in mano un modello (null = mani vuote): il suo punto "Grip" va sul punto di presa della mano destra.
## Se ha anche "Grip2" è a due mani (docs/character.md → "A due mani"): un'arma, coi suoi colpi in `blows`, si porta davanti al
## corpo con tutte e due (`_stand`); un attrezzo in spalla con la destra (BodyProfile.carry_two_handed), e la sinistra lo
## prende solo nelle animazioni d'azione.
## Le dita si chiudono quanto permette lo spessore del manico ("handle_diameter" nel Grip, da finish_model.py).
## Un arco (`Bow`) sta nella sinistra, col braccio fermo accanto al fianco (BodyProfile.carry_bow); la destra resta libera. Un bastone
## (`Staff`) sta nella destra, piantato a terra a ogni passo (BodyProfile.staff_idle).
func hold(item: Node3D, blows: ActionData = null) -> void:
	if _held:
		_held.queue_free()
	_held = item
	if body.carry_bow:
		_tree["parameters/bow/blend_amount"] = 1.0 if item is Bow else 0.0
	if item is Bow:
		bow_hand.add_child(item)
		_add_xray(item)
		item = null
	var heavy := blows if item and item.has_node("Grip2") and body.weapon_idle else null
	if (heavy == null) != (_heavy == null):
		_haft.catch_pose(HAFT_IN.y, true)
	_stand("weapon_" if heavy else "staff_" if item is Staff and body.staff_idle else "")
	_heavy = heavy
	var grip := item.get_node_or_null("Grip") as Node3D if item else null
	_tree["parameters/grip/blend_amount"] = 1.0 if item else 0.0
	# Con un oggetto in mano le variazioni del fermo non muovono il braccio destro (l'oggetto resta fermo)
	var fidget := (_tree.tree_root as AnimationNodeBlendTree).get_node(&"fidget") as AnimationNodeOneShot
	for bone in RIGHT_ARM:
		fidget.set_filter_path(NodePath("%GeneralSkeleton:" + bone), item == null)
	if body.carry_two_handed:
		_tree["parameters/carry/blend_amount"] = 1.0 if item and item.has_node("Grip2") and not heavy else 0.0
	_tree["parameters/steady/blend_amount"] = HELD_STILL if item and not item.has_node("Grip2") and _stance == "" else 0.0
	if not item:
		return
	hand_r.add_child(item)
	_add_xray(item)
	item.transform = _socket(body.hand_socket(), grip) * (grip.transform.affine_inverse() if grip else Transform3D.IDENTITY)


## Fermo, camminata e corsa di chi ha in mano quell'arma, con le stesse gambe e la stessa durata: "weapon_" = le mani sul manico di
## un'arma a due mani (BodyProfile.weapon_idle), "staff_" = il bastone nella destra, piantato a terra (BodyProfile.staff_idle).
## Variazioni del fermo, colpo subito e giacco non muovono le braccia che la tengono, o la lascerebbero.
func _stand(stance: String) -> void:
	if stance == _stance:
		return
	_stance = stance
	var root := _tree.tree_root as AnimationNodeBlendTree
	var locomotion := root.get_node(&"locomotion") as AnimationNodeBlendSpace1D
	for i in locomotion.get_blend_point_count():
		var clip := locomotion.get_blend_point_node(i) as AnimationNodeAnimation
		clip.animation = StringName("locomotion/%s%s" % [stance, locomotion.get_blend_point_name(i)])
	var loose := {}                        # nodo → le ossa che muove, braccia e mani comprese
	if body.hit:
		loose[&"hit"] = HIT_BONES.map(func(bone: String) -> NodePath: return NodePath("%GeneralSkeleton:" + bone))
	loose[&"fidget"] = []
	for fidget in body.idle_fidgets:
		for track in fidget.get_track_count():
			loose[&"fidget"].append(fidget.track_get_path(track))
	for node: StringName in loose:
		for path: NodePath in loose[node]:
			(root.get_node(node) as AnimationNodeOneShot).set_filter_path(path, not _keeps(path.get_concatenated_subnames(), node == &"fidget"))
	(root.get_node(&"coat") as AnimationNodeAdd2).set_filter_path(^"%GeneralSkeleton:RightUpperArm", stance != "staff_")
	_tree["parameters/coat/add_amount"] = 1.0 if _wear.has(ItemData.Slot.CHEST) and stance != "weapon_" else 0.0


## Quell'osso, con quest'arma in mano, lo muove solo la sua andatura. `still` = nelle variazioni del fermo: col bastone a terra anche
## busto e gambe stanno fermi, o la punta scivolerebbe.
func _keeps(bone: String, still: bool) -> bool:
	var trunk := bone in ["Hips", "Spine", "Chest", "UpperChest"] or "Leg" in bone or "Foot" in bone or "Toe" in bone
	match _stance:
		"weapon_":
			return not trunk and not bone in ["Neck", "Head"]
		"staff_":
			return bone == "B-handProp.R" or (still and trunk) or (bone.begins_with("Right") and not trunk)
	return false


## Seconda parte dell'arma nella mano sinistra (null = sinistra libera). Le variazioni del fermo non muovono più
## il braccio sinistro. Provvisorio finché non c'è il primo scudo: il suo punto "Grip" va sull'origine dell'osso
## LeftHand, senza taratura né posa di trasporto (docs/character.md → "Seconda mano").
func hold_off_hand(item: Node3D) -> void:
	if _off_hand:
		_off_hand.queue_free()
	_off_hand = item
	var fidget := (_tree.tree_root as AnimationNodeBlendTree).get_node(&"fidget") as AnimationNodeOneShot
	for bone in LEFT_ARM:
		fidget.set_filter_path(NodePath("%GeneralSkeleton:" + bone), item == null and not _heavy)
	if not item:
		return
	hand_l.add_child(item)
	_add_xray(item)
	var grip := item.get_node_or_null("Grip") as Node3D
	item.transform = grip.transform.affine_inverse() if grip else Transform3D.IDENTITY


## La faretra sulla schiena (null = nessuna).
func _carry_quiver(bow: BowData) -> void:
	if _quiver:
		_quiver.queue_free()
		_quiver = null
	if bow and bow.quiver:
		_quiver = bow.quiver.instantiate()
		back.add_child(_quiver)
		_add_xray(_quiver)
		_place_quiver()


## La faretra a tracolla o, con uno zaino, legata al suo fianco.
func _place_quiver() -> void:
	if _quiver:
		_quiver.transform = _pack.transform * _pack.quiver_spot if _pack else (_quiver.get_node(^"Back") as Node3D).transform.affine_inverse()


## Mette sulla schiena lo zaino (null = niente), sopra i vestiti che ci sono adesso.
func _carry_pack(item: ItemData) -> void:
	if _pack:
		_pack.queue_free()
		_pack = null
	if item and item.pack_scene:
		_pack = PackFit.new()
		_pack.setup(item.pack_scene, skeleton)
		_add_xray(_pack)
		back.add_child(_pack)
	_fit_pack()


## Lo zaino si appoggia al vestito e gli spallacci ci si tendono sopra: a ogni cambio di zaino, giacca o elmo.
func _fit_pack() -> void:
	for strap: Node in _wear.get(ItemData.Slot.BACK, []):
		strap.queue_free()
	_wear.erase(ItemData.Slot.BACK)
	if _pack:
		var under: Array = _wear.get(ItemData.Slot.CHEST, []).filter(func(mesh: MeshInstance3D) -> bool: return not mesh.has_meta(&"wear_zone"))
		if under.is_empty():
			under = ["torso", "upperarm", "pelvis"].map(func(region: String) -> Node: return model.find_child("body_" + region, true, false)).filter(func(mesh: Node) -> bool: return mesh != null)
		var skin: Skin = under[0].skin
		var chest := range(skin.get_bind_count()).find_custom(func(i: int) -> bool: return skin.get_bind_name(i) == &"Chest")
		var straps := MeshInstance3D.new()
		straps.mesh = _pack.fit(under, _wear.get(ItemData.Slot.HEAD, []), chest)
		straps.skin = skin
		var holder := Node.new()               # _add_xray guarda i figli
		holder.add_child(straps)
		_add_xray(holder)
		holder.remove_child(straps)
		holder.free()
		skeleton.add_child(straps)
		straps.skeleton = NodePath("..")
		_wear[ItemData.Slot.BACK] = [straps]
	_place_quiver()


## Punto di presa della mano per il manico di questo Grip: chiude le dita
## e allontana l'asse dal palmo se il manico è più spesso del pugno chiuso.
func _socket(socket: Transform3D, grip: Node3D) -> Transform3D:
	var diameter: float = grip.get_meta("extras", {}).get("handle_diameter", body.grip_closed_diameter) if grip else body.grip_closed_diameter
	_tree["parameters/curl/blend_amount"] = clampf(inverse_lerp(body.grip_open_diameter, body.grip_closed_diameter, diameter), 0.0, 1.0)
	socket.origin.z += (diameter - body.grip_closed_diameter) / 2.0
	return socket


## Quanti metri dev'essere davanti al corpo una cosa perché compaia la sagoma: di più mentre si china a raccogliere, se no la
## accendono il cespuglio in cui ha infilato la mano e quello che ha appena preso.
func set_outline_gap(metres := OUTLINE_GAP) -> void:
	XRAY.set_shader_parameter(&"min_gap", metres)
	XRAY.next_pass.set_shader_parameter(&"min_gap", metres)


## Copia con lo stencil di ogni materiale, una sola e tenuta viva: una copia nuova a ogni cambio arma faceva
## ricompilare lo shader (Godot lo libera quando l'ultimo materiale che lo usa sparisce), uno scatto a ogni cambio.
static var _stencil_copies := {}
static var _black: Texture2D               ## un punto nero, per `_spare_light_parts`


## Velo e contorno che si vedono quando il personaggio è coperto (xray_silhouette.gdshader, xray_outline.gdshader).
## I pixel dove il personaggio si vede scrivono 1 nello stencil: lì la sagoma non si disegna, così non copre sé stesso.
func _add_xray(root: Node) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = XRAY
		for surface in mesh.get_surface_override_material_count():
			var source := mesh.get_active_material(surface) as BaseMaterial3D
			if source:
				var material: BaseMaterial3D = _stencil_copies.get(source)
				if not material:
					material = source.duplicate()
					material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
					material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
					material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
					material.stencil_reference = 1
					material.next_pass = Weathering.layer(source)
					_stencil_copies[source] = material
				mesh.set_surface_override_material(surface, material)


## Tinta (albedo_color) dei materiali delle mesh il cui nome comincia con `prefix`: capelli e barba hanno la
## texture grigia, la pelle solo i materiali char_skin (le mutande condividono la texture ma restano come sono).
func _tint(meshes: Array, color: Color, prefix := "") -> void:
	for mesh: MeshInstance3D in meshes:
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material and material.resource_name.begins_with(prefix):
				material = material.duplicate()
				material.albedo_color = color
				if maxf(color.r, maxf(color.g, color.b)) > 1.0:
					_spare_light_parts(material)
				mesh.set_surface_override_material(surface, material)


## Una tinta oltre il bianco schiarisce una stoffa scura, ma accende come una lampada gli orli già chiari: si moltiplica per il nero
## dove la texture è chiara (il suo rosso fa da maschera).
static func _spare_light_parts(material: BaseMaterial3D) -> void:
	if not _black:
		_black = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGB8))
	material.detail_enabled = true
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	material.detail_albedo = _black
	material.detail_normal = material.normal_texture
	material.detail_mask = material.albedo_texture


## Veste lo slot (ItemData.Slot) col capo, nella mesh fatta per questo corpo (maschile o femminile), legata allo
## scheletro come i capelli; null = lo svuota.
## Le parti del corpo in `hides` spariscono finché almeno un pezzo indossato le copre; "hair" toglie i capelli; una zona
## dei vestiti ("sleeve_end", "leg_end") spegne la mesh `wear_part_<zona>` degli altri capi. Un corpo senza mesh
## `body_<regione>` (mesh unica, come il v04) non nasconde nulla. Un vestito senza modello non nasconde nulla.
## Nella Schiena va uno zaino: un sacco rigido e gli spallacci (PackFit).
func set_wear(slot: int, item: ItemData) -> void:
	if slot == ItemData.Slot.BACK:
		_carry_pack(item)
		return
	for mesh: Node in _wear.get(slot, []):
		mesh.queue_free()
	_wear.erase(slot)
	_wear_hides.erase(slot)
	if not item and body.underwear and slot == body.underwear.slot:
		item = body.underwear
	var scene: PackedScene = (item.wear_female if body.female else item.wear_male) if item else null
	if scene:
		_wear[slot] = _attach(scene)
		_wear_hides[slot] = item.hides
	_embers.clear()
	for meshes: Array in _wear.values():
		for mesh: MeshInstance3D in meshes:
			for surface in mesh.get_surface_override_material_count():
				var material := mesh.get_active_material(surface) as BaseMaterial3D
				if material and material.emission_enabled and not _embers.has(material):
					_embers.append(material)
	if slot == ItemData.Slot.CHEST:
		_tree["parameters/coat/add_amount"] = 1.0 if scene and _stance != "weapon_" else 0.0
	if _pack and slot in [ItemData.Slot.CHEST, ItemData.Slot.HEAD]:
		_fit_pack()
	var hidden := {}
	for regions in _wear_hides.values():
		for region in regions:
			hidden[region] = true
	if hidden.has("upperarm") and hidden.has("hands"):   # giacco e guanti si sovrappongono: fra i due l'avambraccio bucherebbe la stoffa
		hidden["forearm"] = true
	for mesh in hair_meshes:
		mesh.visible = not hidden.has("hair")
	for meshes: Array in _wear.values():
		for mesh: MeshInstance3D in meshes:
			if mesh.has_meta(&"wear_zone"):
				mesh.visible = not hidden.has(mesh.get_meta(&"wear_zone"))
	var split := model.find_child("body_*", true, false) != null
	for region in BODY_REGIONS:
		var part := model.find_child("body_" + region, true, false) as Node3D
		if part:
			part.visible = not hidden.has(region)
		elif split:
			# corpo diviso ma con una parte dal nome sbagliato (es. `body_feet_001`): si vedrebbe sotto i vestiti
			push_error("CharacterModel: nel corpo manca la mesh body_%s (tools/godot/check_character.gd)" % region)


## Prova addosso tutti i capi, un giro per volta con uno per parte del corpo (venti capi in quattro giri), poi rimette `worn`
## (slot → capo o null): la GPU prepara la loro grafica adesso, o il primo cambio in partita scatta (HUD.warm_up).
## Ogni giro resta almeno `frames` fotogrammi e `seconds`: chi si ridisegna più di rado (il riquadro dello Zaino) deve vederli tutti.
func warm_wear(items: Array[ItemData], worn: Dictionary, frames := 2, seconds := 0.0) -> void:
	var rounds: Array[Dictionary] = []
	for item in items:
		var free := rounds.filter(func(one: Dictionary) -> bool: return not one.has(item.slot))
		if free.is_empty():
			rounds.append({item.slot: item})
		else:
			free[0][item.slot] = item
	var bag := items.find_custom(func(item: ItemData) -> bool: return item.slot == ItemData.Slot.BACK)
	for one in rounds:
		if bag >= 0 and not one.has(ItemData.Slot.BACK):   # gli spallacci misurano ogni giacca una volta sola: adesso (PackFit)
			one[ItemData.Slot.BACK] = items[bag]
		for slot: ItemData.Slot in one:
			set_wear(slot, one[slot])
		for meshes: Array in _wear.values():
			for mesh: MeshInstance3D in meshes:
				mesh.visible = true            # anche i pezzi che un altro capo del giro coprirebbe (fine manica sotto i bracciali)
		var start := Time.get_ticks_msec()
		var drawn := 0
		while drawn < frames or Time.get_ticks_msec() - start < seconds * 1000.0:
			await get_tree().process_frame
			drawn += 1
	for item in items:
		set_wear(item.slot, worn.get(item.slot))


## Sposta le mesh di un pezzo (capelli, barba, vestiti) sullo scheletro del corpo: si legano alle ossa per nome.
## Restituisce le mesh spostate (per toglierle). La sagoma (_add_xray) si mette prima di spostarle: dopo sono figlie dello scheletro.
func _attach(scene: PackedScene) -> Array[MeshInstance3D]:
	var source := scene.instantiate()
	_add_xray(source)
	var meshes: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with(WEAR_PART):  # il nome sotto lo scheletro può cambiare (doppioni): la zona si segna prima
			mesh.set_meta(&"wear_zone", mesh.name.trim_prefix(WEAR_PART))
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
		meshes.append(mesh)
	source.free()
	return meshes


func _setup_animations(model: Node3D) -> void:
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.max_space = body.jog_speed
	locomotion.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE  # passi a tempo mentre fonde camminata e corsa
	for point: Array in [[&"idle", 0.0], [&"walk", body.walk_speed], [&"run", body.jog_speed]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = "locomotion/" + point[0]
		locomotion.add_blend_point(clip, point[1], -1, point[0])

	var root := AnimationNodeBlendTree.new()
	root.add_node(&"locomotion", locomotion)
	root.add_node(&"pace", AnimationNodeTimeScale.new())   # camminata lenta (_show_move)
	root.connect_node(&"pace", 0, &"locomotion")
	# Variazioni del fermo: OneShot sopra la locomozione con un Transition che sceglie la clip (_process).
	# Filtro su tutte le osse delle clip; hold() toglie il braccio destro quando c'è un oggetto in mano.
	var fidget_pick := AnimationNodeTransition.new()
	root.add_node(&"fidget_pick", fidget_pick)
	var fidget := AnimationNodeOneShot.new()
	fidget.fadein_time = FIDGET_FADE
	fidget.fadeout_time = FIDGET_FADE
	fidget.filter_enabled = true
	for i in body.idle_fidgets.size():
		var clip := AnimationNodeAnimation.new()
		clip.animation = "body/idle_%d" % i
		root.add_node(StringName("fidget_%d" % i), clip)
		fidget_pick.add_input(str(i))
		root.connect_node(&"fidget_pick", i, StringName("fidget_%d" % i))
		var anim := body.idle_fidgets[i]
		for track in anim.get_track_count():
			fidget.set_filter_path(anim.track_get_path(track), true)
	root.add_node(&"fidget", fidget)
	root.connect_node(&"fidget", 0, &"pace")
	root.connect_node(&"fidget", 1, &"fidget_pick")
	# Oggetti a una mano: il braccio che li porta si muove meno (HELD_STILL).
	var still := AnimationNodeAnimation.new()
	still.animation = &"locomotion/idle"
	var steady := AnimationNodeBlend2.new()
	steady.filter_enabled = true
	for bone in RIGHT_ARM:
		steady.set_filter_path(NodePath("%GeneralSkeleton:" + bone), true)
	root.add_node(&"still_pose", still)
	root.add_node(&"steady", steady)
	root.connect_node(&"steady", 0, &"fidget")
	root.connect_node(&"steady", 1, &"still_pose")
	# Braccia in fuori col giacco (COAT_ARMS_OUT, acceso da set_wear).
	var out_pose := AnimationNodeAnimation.new()
	out_pose.animation = &"body/coat_arms"
	root.add_node(&"coat_pose", out_pose)
	var coat := AnimationNodeAdd2.new()
	coat.filter_enabled = true
	for bone in ["LeftUpperArm", "RightUpperArm"]:
		coat.set_filter_path(NodePath("%GeneralSkeleton:" + bone), true)
	root.add_node(&"coat", coat)
	root.connect_node(&"coat", 0, &"steady")
	root.connect_node(&"coat", 1, &"coat_pose")
	var previous := &"coat"
	# Oggetti a due mani: la posa di trasporto del corpo sopra la locomozione, solo sulle ossa che la posa muove
	# (spalla e braccio destro); gambe, busto e braccio sinistro restano della locomozione.
	if body.carry_two_handed:
		var pose := AnimationNodeAnimation.new()
		pose.animation = &"body/carry_two_handed"
		var carry := AnimationNodeBlend2.new()
		carry.filter_enabled = true
		for track in body.carry_two_handed.get_track_count():
			carry.set_filter_path(body.carry_two_handed.track_get_path(track), true)
		root.add_node(&"carry_pose", pose)
		root.add_node(&"carry", carry)
		root.connect_node(&"carry", 0, previous)
		root.connect_node(&"carry", 1, &"carry_pose")
		previous = &"carry"
	if body.carry_bow:
		var bow_pose := AnimationNodeAnimation.new()
		bow_pose.animation = &"body/carry_bow"
		var bow := AnimationNodeBlend2.new()
		bow.filter_enabled = true
		for track in body.carry_bow.get_track_count():
			bow.set_filter_path(body.carry_bow.track_get_path(track), true)
		root.add_node(&"bow_pose", bow_pose)
		root.add_node(&"bow", bow)
		root.connect_node(&"bow", 0, previous)
		root.connect_node(&"bow", 1, &"bow_pose")
		previous = &"bow"
	# Dita sul manico: tra mano rilassata (quella del fermo) e chiusa in presa secondo lo spessore, solo sulle ossa delle dita destre.
	for pose: Array in [[&"curl_open", &"locomotion/idle"], [&"curl_closed", &"body/grip_hands"]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = pose[1]
		root.add_node(pose[0], clip)
	var curl := AnimationNodeBlend2.new()
	var grip := AnimationNodeBlend2.new()
	grip.filter_enabled = true
	for bone in ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]:
		grip.set_filter_path(NodePath("%GeneralSkeleton:Right" + bone), true)
	for finger in ["Index", "Middle", "Ring", "Little"]:
		for joint in ["Proximal", "Intermediate", "Distal"]:
			grip.set_filter_path(NodePath("%GeneralSkeleton:Right" + finger + joint), true)
	root.add_node(&"curl", curl)
	root.add_node(&"grip", grip)
	root.connect_node(&"curl", 0, &"curl_open")
	root.connect_node(&"curl", 1, &"curl_closed")
	root.connect_node(&"grip", 0, previous)
	root.connect_node(&"grip", 1, &"curl")
	previous = &"grip"
	# Colpo: due copie della stessa clip in un Transition, per i colpi di fila (chain_strike).
	var chain := AnimationNodeTransition.new()
	chain.xfade_time = CHAIN_XFADE
	root.add_node(&"chain", chain)
	for i in 2:
		var strike_clip := AnimationNodeAnimation.new()
		strike_clip.animation = &"locomotion/idle"   # segnaposto finché set_action non sceglie il gesto
		root.add_node(StringName("strike_clip_%d" % i), strike_clip)
		chain.add_input(str(i))
		root.connect_node(&"chain", i, StringName("strike_clip_%d" % i))
	var strike := AnimationNodeOneShot.new()
	strike.fadein_time = 0.18
	strike.fadeout_time = 0.23
	root.add_node(&"strike", strike)
	root.connect_node(&"strike", 0, previous)
	root.connect_node(&"strike", 1, &"chain")
	previous = &"strike"
	if body.hit:
		var hit_clip := AnimationNodeAnimation.new()
		hit_clip.animation = &"body/hit"
		var hit := AnimationNodeOneShot.new()
		hit.fadein_time = HIT_FADE
		hit.fadeout_time = HIT_FADE * 2.0
		hit.filter_enabled = true
		for bone in HIT_BONES:
			hit.set_filter_path(NodePath("%GeneralSkeleton:" + bone), true)
		root.add_node(&"hit_clip", hit_clip)
		root.add_node(&"hit", hit)
		root.connect_node(&"hit", 0, previous)
		root.connect_node(&"hit", 1, &"hit_clip")
		previous = &"hit"
	if body.reel and body.reel_on:
		var reel_clip := AnimationNodeAnimation.new()
		reel_clip.animation = &"body/reel"
		var reel_shot := AnimationNodeOneShot.new()
		reel_shot.fadein_time = REEL_FADE.x
		reel_shot.fadeout_time = REEL_FADE.y
		reel_shot.filter_enabled = true
		for bone: String in REEL_BONES:
			reel_shot.set_filter_path(NodePath("%GeneralSkeleton:" + bone), true)
		root.add_node(&"reel_clip", reel_clip)
		root.add_node(&"reel", reel_shot)
		root.connect_node(&"reel", 0, previous)
		root.connect_node(&"reel", 1, &"reel_clip")
		previous = &"reel"
	if body.death:
		var death_clip := AnimationNodeAnimation.new()
		death_clip.animation = &"body/death"
		var life := AnimationNodeTransition.new()
		life.xfade_time = DEATH_FADE
		life.add_input("alive")
		life.add_input("dead")
		root.add_node(&"death_clip", death_clip)
		root.add_node(&"life", life)
		root.connect_node(&"life", 0, previous)
		root.connect_node(&"life", 1, &"death_clip")
		previous = &"life"
	root.connect_node(&"output", 0, previous)

	_tree = AnimationTree.new()
	var locomotion_library := AnimationLibrary.new()
	for clip: Array in [[&"idle", body.idle], [&"walk", body.walk], [&"run", body.run]]:
		locomotion_library.add_animation(clip[0], for_body(clip[1]))
	if body.weapon_idle:
		for clip: Array in [[&"weapon_idle", body.weapon_idle], [&"weapon_walk", body.weapon_walk], [&"weapon_run", body.weapon_run]]:
			locomotion_library.add_animation(clip[0], for_body(clip[1]))
	if body.staff_idle:
		for clip: Array in [[&"staff_idle", body.staff_idle], [&"staff_walk", body.staff_walk], [&"staff_run", body.staff_run]]:
			locomotion_library.add_animation(clip[0], for_body(clip[1]))
	_tree.add_animation_library(&"locomotion", locomotion_library)
	var body_library := AnimationLibrary.new()
	body_library.add_animation(&"grip_hands", body.grip_hands)
	var coat_arms := Animation.new()
	for bone in ["LeftUpperArm", "RightUpperArm"]:
		var rest := skeleton.get_bone_rest(skeleton.find_bone(bone)).basis.get_rotation_quaternion()
		coat_arms.track_set_path(coat_arms.add_track(Animation.TYPE_ROTATION_3D), NodePath("%GeneralSkeleton:" + bone))
		coat_arms.rotation_track_insert_key(coat_arms.get_track_count() - 1, 0.0, rest * Quaternion(Vector3.LEFT, COAT_ARMS_OUT))
	body_library.add_animation(&"coat_arms", coat_arms)
	for i in body.idle_fidgets.size():
		body_library.add_animation(StringName("idle_%d" % i), for_body(body.idle_fidgets[i]))
	if body.carry_two_handed:
		body_library.add_animation(&"carry_two_handed", body.carry_two_handed)
	if body.carry_bow:
		body_library.add_animation(&"carry_bow", body.carry_bow)
	if body.hit:
		body_library.add_animation(&"hit", for_body(body.hit))
	if body.reel and body.reel_on:
		body_library.add_animation(&"reel", for_body(body.reel))
		body_library.add_animation(&"reel_on", for_body(body.reel_on))
	if body.death:
		body_library.add_animation(&"death", for_body(body.death))
	_tree.add_animation_library(&"body", body_library)
	_tree.tree_root = root
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(model)
	_tree.active = true
	_tree["parameters/chain/transition_request"] = "0"  # il Transition parte senza stato: senza questo il colpo non suona
	if body.idle_fidgets:
		_tree["parameters/fidget_pick/transition_request"] = "0"
	if body.death:
		_tree["parameters/life/transition_request"] = "alive"
	_idle_wait = randf_range(FIDGET_WAIT.x, FIDGET_WAIT.y)
