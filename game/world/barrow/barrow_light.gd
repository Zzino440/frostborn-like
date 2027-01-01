class_name BarrowLight
extends Node3D
## La luce di un tumulo (docs/dungeon.md → «Come è fatta la luce»). I fuochi stanno in due mappe viste dall'alto. Quella che si vede la
## disegna la scheda grafica, fitta e con le ombre (BarrowBake): si ridisegna una stanza solo mentre un suo fuoco cambia. Quella che serve al
## gioco si cuoce qui, un punto ogni mezzo metro: distanze dai muri, buio negli angoli, verso del fuoco, luna, umido. Così torce e candele non
## hanno un numero massimo e non costano. Restano vivi solo i fuochi di un altro colore (tre al più), l'alone del PG, tre luci vere per chi
## cammina e un'ombra morbida sotto ogni piede. Sta dentro `Barrow`: `bake` dopo aver riempito le stanze, `follow` ogni tanto.

const TEXEL := 0.5
const REACH := 7.6                     ## fin dove arriva una torcia (m)
const LIVE := 3
const LAMP_RANGE := 7.5
const LAMP_FADE := 1.1                 ## quanto cala con la distanza (`light_energy` di Godot)
const CHEST := 1.2                     ## da dove si guarda che luce arriva addosso al PG (m)
const DRAWS := 30.0                    ## al più quante volte al secondo si ridisegna una stanza mentre un suo fuoco cambia
const EASE := 9.0                      ## quanto in fretta la luce addosso raggiunge quella giusta (1/s)
const ALONE := 5.0                     ## più lontano di così dal PG (m) un nemico non prende la sua luce: la terza va da lui…
const FILL := Vector3(0.0, 1.0, 1.0)   ## …da sopra e da dove guardiamo, tirata verso i fuochi che ha attorno…
const FILL_FAR := 3.2                  ## …a tanti metri
const LEAP := 3.0                      ## una luce che deve andare più in là di così si spegne, salta e si riaccende (m)
const POUR := 6                        ## punti della mappa in cui si spegne la luce che passa una porta (3 m)
const HAND := Color(1.0, 0.88, 0.76)   ## quella che porta il PG: quasi bianca, il colore lo mettono i suoi vestiti
const NO_KING := -100000.0
const EVERYWHERE := 100000.0
const HIS_HALL := 12.5                 ## metri dal mezzo della sala del re: più in là, attorno alla sala di mezzo, ci sono le ali
const AT_WINGS := 0.8                  ## quanto si è vicini al re nelle ali (`BarrowRoom.near_king`)
const SHADE := preload("res://game/world/barrow/barrow_shade.gdshader")
const MAX_SHADES := 16
const FEET := 0.85                     ## diametro dell'ombra stretta fra i piedi: senza, chi cammina sembra sospeso
const CAST := preload("res://game/world/barrow/barrow_cast.gdshader")
const DIM := Vector2(0.12, 0.2)        ## da quanto è scura l'ombra vera si toglie, e da quanto si mette
const STEPS := 0.35                    ## metri sopra il pavimento: sulla scala l'ombra del PG non ha dove stendersi

var stirred := Vector2(1.0, 0.0)       ## i fuochi adesso: forza (1 = la loro) e quanto li piega un colpo di vento (`stir`)
var bakes: Dictionary[BarrowRoom, Bake] = {}

var _origin := Vector2.ZERO            ## angolo della mappa (mondo XZ)
var _size := Vector2i.ONE              ## in punti
var _light_image: Image
var _way_image: Image
var _light_tex: ImageTexture
var _way_tex: ImageTexture
var _lamps: Array[OmniLight3D] = []
var _shades := MultiMeshInstance3D.new()
static var _casts: Array[ShaderMaterial] = []  ## l'ombra vera (barrow_cast.gdshader): quella del PG e quella di tutti gli altri
var _ripple := Vector3(0.0, 0.0, 1.0)  ## l'anello nella pozza: dove, e a che punto è (1 = finito)
var _to_all := false                   ## nel caricamento l'ombra la portano tutti: il suo shader si prepara lì
var _wait := 0.0
var _goals: Array[Array] = [[], []]    # dove vanno le luci vere dei fuochi, addosso al PG e a chi gli sta lontano: [posto, forza, colore]; vuoto = spenta
var _flat := -1.0                      ## quanto si vede l'ombra a terra del PG
var _player: Node3D
var _cut := 0.0                        # z da cui i pezzi davanti al PG sono dissolti
var _cut_goal := INF                   # il filo più vicino al PG, dove va a fermarsi
var _aside := Vector2.ZERO             # il PG è in una stanza di lato: z del passaggio, e quanto ci è entrato (−1 a ovest, 1 a est)
var _rooms: Array[BarrowRoom] = []
var _tasks: Array[Array] = []          ## [lavoro, stanza]: fuochi appena presi da aggiungere alla mappa
var _paste := -1                       ## il lavoro che riporta nella mappa le stanze appena ricotte (−1 = nessuno)…
var _pasted: Array[Bake] = []          ## …e quali
var _bake := BarrowBake.new()          ## la mappa che si vede
var _seen: Dictionary[BarrowRoom, bool] = {}       ## le stanze già aperte: solo da queste la luce passa nelle vicine
var _drawn: Dictionary[BarrowRoom, PackedFloat32Array] = {}    ## quanto è forte ogni loro fuoco nella mappa
var _stale: Array[BarrowRoom] = []     ## da ridisegnare
var _rest := 0.0                       ## secondi prima di poter ridisegnare ancora
var _was := []                         ## quello che i materiali hanno già (`_burn`)


func _ready() -> void:
	add_child(_bake)
	for i in 3:
		var lamp := BarrowKit.lamp(LAMP_RANGE)
		add_child(lamp)
		_lamps.append(lamp)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = SHADE
	_shades.multimesh = MultiMesh.new()
	_shades.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shades.multimesh.mesh = quad
	_shades.multimesh.instance_count = MAX_SHADES
	_shades.multimesh.visible_instance_count = 0
	_shades.material_override = material
	_shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shades.custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 40, 1000))
	add_child(_shades)
	if _casts.is_empty():
		for i in 2:
			var cast := ShaderMaterial.new()
			cast.shader = CAST
			cast.render_priority = -4      # sul pavimento, sotto foschia e bagliori
			_casts.append(cast)


func _exit_tree() -> void:
	(CharacterModel.XRAY.next_pass as Material).next_pass = null
	_wait_for_tasks()


func _wait_for_tasks() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task[0])
	_tasks.clear()
	if _paste >= 0:
		WorkerThreadPool.wait_for_task_completion(_paste)
		_paste = -1


## Cuoce le torce accese di tutte le stanze, una stanza per filo. `night` = quanto fanno luce i fuochi (prova «Buio»).
func bake(rooms: Array[BarrowRoom], night := 1.0) -> void:
	_wait_for_tasks()
	var hub := rooms[0].is_hub()
	_rooms = rooms
	if hub:                                # ogni mappa passa sopra a quelle prima: le ali su quella della sala di mezzo e su quella del re
		_rooms = rooms.duplicate()
		_rooms.insert(1, _rooms.pop_back())
	bakes.clear()
	var all: Array[Bake] = []
	var box := Rect2()
	for room in _rooms:
		var job := Bake.new(room)
		bakes[room] = job
		all.append(job)
		box = job.area if all.size() == 1 else box.merge(job.area)
		if not room.fire_settled.is_connected(_settle):
			room.fire_settled.connect(_settle.bind(room))
			room.fire_waking.connect(_wake.bind(room))
			room.opened_up.connect(_bake_again.bind(room))
	var group := WorkerThreadPool.add_group_task(func(i: int) -> void: all[i].run(), all.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(group)
	_origin = box.position
	var king := NO_KING                    # da qui verso nord comincia la sala del re, col suo fuoco
	var his := Vector2(0.0, EVERYWHERE)
	var road := rooms.duplicate()
	for room in rooms:
		if room is BarrowHall:
			king = bakes[room].area.end.y
			if hub:
				his = Vector2(room.global_position.x, HIS_HALL)
			road.erase(room)
	var last: BarrowRoom = road[0] if hub else road[-1]
	var from := bakes[road[0]].area.end.y
	var grow := Vector4(from, 1.0 / (from - bakes[last].area.position.y), road[0].grown(1.0), last.grown(1.0))
	if hub:                                # dalla scala alla porta ad anelli: le ali stanno ai lati
		grow.z = BarrowRoom.near_king(0.0)
		grow.w = BarrowRoom.near_king(AT_WINGS)
	_size = Vector2i((box.size / TEXEL).ceil()) + Vector2i.ONE
	_light_image = Image.create_empty(_size.x, _size.y, false, Image.FORMAT_RGBAH)
	_light_image.fill(Color(0, 0, 1, 0))
	_way_image = Image.create_empty(_size.x, _size.y, false, Image.FORMAT_RGBAH)
	for job in all:
		_place(job)
		job.settle()
	for job in all:
		_pour(job)
	_light_tex = ImageTexture.create_from_image(_light_image)
	_way_tex = ImageTexture.create_from_image(_way_image)
	var place := Rect2(_origin, Vector2(_size) * TEXEL)
	_bake.build(_rooms, place)
	_seen = {rooms[0]: true}
	_drawn.clear()
	_stale.clear()
	_was.clear()
	_draw_fires(_rooms)
	for material in BarrowKit.reading():
		material.set_shader_parameter(&"light_map", _bake.map)
		material.set_shader_parameter(&"map_rect", _bake.rect())
		material.set_shader_parameter(&"king_from", king)
	for material: ShaderMaterial in BarrowKit.lit() + _casts:
		material.set_shader_parameter(&"edge_map", _light_tex)
		material.set_shader_parameter(&"way_map", _way_tex)
		material.set_shader_parameter(&"edge_rect", Vector4(place.position.x, place.position.y, 1.0 / place.size.x, 1.0 / place.size.y))
	for material in BarrowKit.lit():
		material.set_shader_parameter(&"night", night)
		material.set_shader_parameter(&"king_at", his)
		material.set_shader_parameter(&"grow", grow)
	stir(Vector2(1.0, 0.0))
	_aside = Vector2.ZERO
	for material in BarrowKit.waking():
		material.set_shader_parameter(&"aside", _aside)
	BarrowAir.dress().set_shader_parameter(&"night", night)
	for lamp in _lamps:
		lamp.light_color = HAND
		lamp.set_meta(&"night", night)
	_show_wake()


## Tutti i fuochi insieme: `how.x` la loro forza, `how.y` quanto si piegano (i segni del re, BarrowOmen).
func stir(how: Vector2) -> void:
	stirred = how
	for material in BarrowKit.reading():
		material.set_shader_parameter(&"stir", how.x)
	BarrowAir.dress().set_shader_parameter(&"stir", how)


func _place(job: Bake) -> void:
	job.copy_into(_light_image, _way_image, _corner(job))


func _corner(job: Bake) -> Vector2i:
	return Vector2i(((job.area.position - _origin) / TEXEL).round())


## Ogni stanza è cotta per conto suo, e sul confine le torce accanto alla porta finivano tagliate con una riga dritta. Quello che arriva in
## fondo al passaggio entra nella stanza dopo (`job`, già messa nella mappa) e lì si allarga e si spegne.
func _pour(job: Bake) -> void:
	var at := _corner(job)
	var south := at.y + job.light.get_height()
	if job.room.before == null or south >= _size.y:
		return
	var from := maxi(at.x, 1)
	var wide := mini(at.x + job.light.get_width(), _size.x - 1) - from
	var flow: Array[Vector2] = []          # quanta ne passa: a terra e sui muri
	for x in wide:
		var c := _light_image.get_pixel(from + x, south)
		flow.append(Vector2(c.r, c.g))
	for k in POUR:
		var next: Array[Vector2] = []
		for x in wide:
			next.append((flow[maxi(x - 1, 0)] + flow[x] * 2.0 + flow[mini(x + 1, wide - 1)]) * 0.19)
		flow = next
		var left := 1.0 - float(k) / POUR
		for x in wide:
			var more := flow[x] * left
			if more.x < 0.002:
				continue
			var spot := Vector2i(from + x, south - 1 - k)
			var c := _light_image.get_pixelv(spot)
			var way := _way_image.get_pixelv(spot)
			var back := _way_image.get_pixel(from + x, south)          # viene da dove sta il fuoco: da sud
			var share := more.x / (c.r + more.x + 0.02)
			_light_image.set_pixelv(spot, Color(c.r + more.x, c.g + more.y, c.b, c.a))
			_way_image.set_pixelv(spot, Color(lerpf(way.r, back.r, share), lerpf(way.g, back.g, share), way.b, way.a))


## Un braciere ha preso: d'ora in poi è una torcia ferma come le altre. Il conto si fa su un altro filo, la mappa si aggiorna dopo.
func _settle(i: int, room: BarrowRoom) -> void:
	var job: Bake = bakes.get(room)
	if job == null:
		return
	var at := room.to_global(room.torches[i])
	var power := room.powers[i]
	job.pending.append(i)
	_tasks.append([WorkerThreadPool.add_task(func() -> void: job.add(at, power)), job])


## Una stanza cambiata (il muro crepato è caduto): si ricuoce da capo, su un altro filo.
func _bake_again(room: BarrowRoom) -> void:
	var job := Bake.new(room)
	bakes[room] = job
	_tasks.append([WorkerThreadPool.add_task(job.run), job])
	_bake.dig(room)
	_mark_stale(bakes[room].area)


## Anche riportarle nella mappa si fa su un altro filo, una volta per volta: sono migliaia di punti, e i bracieri di un re prendono uno dietro
## l'altro proprio mentre si alza.
func _finish_tasks() -> void:
	if _paste >= 0:
		if not WorkerThreadPool.is_task_completed(_paste):
			return
		WorkerThreadPool.wait_for_task_completion(_paste)
		_paste = -1
		_light_tex.update(_light_image)
		_way_tex.update(_way_image)
		for job in _pasted:
			if not _busy(job):
				job.settle()
	var changed: Array[Bake] = []
	while not _tasks.is_empty() and WorkerThreadPool.is_task_completed(_tasks[0][0]):
		var task: Array = _tasks.pop_front()
		WorkerThreadPool.wait_for_task_completion(task[0])
		if not _busy(task[1]):
			changed.append(task[1])
	if changed.is_empty():
		return
	var again: Array[Bake] = []                        # la luce che passa le porte: della stanza cambiata e di quelle dopo
	for room in _rooms:
		if room.before and (bakes[room] in changed or bakes[room.before] in changed) and not _busy(bakes[room]):
			again.append(bakes[room])
	_pasted = changed
	_paste = WorkerThreadPool.add_task(func() -> void:
			for job in changed:
				_place(job)
			for job in again:
				_place(job)                            # di nuovo: la mappa della sala di mezzo passa sopra all'ala bassa
				_pour(job))


## Un altro fuoco di questa stanza sta ancora scrivendo.
func _busy(job: Bake) -> bool:
	return _tasks.any(func(other: Array) -> bool: return other[1] == job)


# --- i fuochi nella mappa che si vede --------------------------------------------------------------------------------------------------------

## Un fuoco di un altro colore (le trappole), o che si sposta: non sta nella mappa, lo legge ogni vertice (`_burn`).
func _apart(room: BarrowRoom, k: int) -> bool:
	return room.tints[k] == BarrowAir.TRAP or k == room.runner


## Quanto è forte adesso nella mappa.
func _strength(room: BarrowRoom, k: int) -> float:
	return 0.0 if _apart(room, k) or room.covers(room.torches[k]) else room.powers[k]


## Le stanze vicine a questo posto (mondo XZ) si ridisegnano.
func _mark_stale(near: Rect2) -> void:
	for room in _rooms:
		if not room in _stale and is_instance_valid(room) and bakes[room].area.grow(REACH).intersects(near):
			_stale.append(room)


## Chi ha un fuoco che è cambiato si ridisegna, una o due stanze per volta.
func _follow_fires(delta: float) -> void:
	_rest -= delta
	if _rest > 0.0:
		return
	for room in _rooms:
		if not is_instance_valid(room) or not room.visible:
			continue
		var known := _drawn[room]
		for k in room.powers.size():
			if k >= known.size() or absf(_strength(room, k) - known[k]) > 0.01:
				_mark_stale(Rect2(room.global_position.x + room.torches[k].x, room.global_position.z + room.torches[k].z, 0.0, 0.0))
	if not _stale.is_empty():
		_draw_fires(_stale.slice(0, 2))
		_stale = _stale.slice(2)
		_rest = 1.0 / DRAWS


## Ridisegna queste stanze: coi loro fuochi, e con quelli che ci arrivano dalle vicine già aperte.
func _draw_fires(rooms: Array[BarrowRoom]) -> void:
	var changed: Dictionary[BarrowRoom, PackedVector4Array] = {}
	for room in rooms:
		var place := bakes[room].area
		var near: Array[Vector4] = []
		for other in _rooms:
			if not is_instance_valid(other) or other != room and not (_seen.has(other) and bakes[other].area.grow(REACH).intersects(place)):
				continue
			for k in other.torches.size():
				var power := _strength(other, k)
				var at := other.to_global(other.torches[k])
				if power > 0.01 and place.grow(REACH).has_point(Vector2(at.x, at.z)):
					near.append(Vector4(at.x, at.y, at.z, power))
		if near.size() > BarrowBake.FIRES:             # restano quelli che pesano di più in questa stanza
			var middle := place.get_center()
			near.sort_custom(func(a: Vector4, b: Vector4) -> bool:
				return Vector2(a.x, a.z).distance_squared_to(middle) < Vector2(b.x, b.z).distance_squared_to(middle))
		changed[room] = PackedVector4Array(near)
		var known := PackedFloat32Array()
		for k in room.powers.size():
			known.append(_strength(room, k))
		_drawn[room] = known
	_bake.light(changed)


## La stanza si accende: da adesso la sua luce passa anche dalle porte.
func _wake(room: BarrowRoom) -> void:
	if not _seen.has(room):
		_seen[room] = true
		_mark_stale(bakes[room].area)
	_show_wake()


# --- la stanza che si accende ------------------------------------------------------------------------------------------------------------

## La prima stanza ancora al buio decide dov'è spento: lei, e quello che ha dietro (`BarrowRoom.region`).
func _show_wake() -> void:
	var wake := Vector4(0.0, 0.0, 100.0, -EVERYWHERE)
	var box := Vector3(-EVERYWHERE, EVERYWHERE, -EVERYWHERE)
	for room in _rooms:
		if is_instance_valid(room) and room.awake < BarrowRoom.FULL:
			var from := room.wake_point
			wake = Vector4(from.x, from.z, room.awake, bakes[room].area.end.y)
			if room.before:
				box = Vector3(room.region.position.x, room.region.end.x, room.region.position.y)
			break
	for material in BarrowKit.waking():
		material.set_shader_parameter(&"wake", wake)
		material.set_shader_parameter(&"wake_box", box)


# --- ogni fotogramma -----------------------------------------------------------------------------------------------------------------------

func follow(player: Node3D) -> void:
	_player = player
	_follow_cut(INF)


## I pezzi davanti al PG si dissolvono in mezzo metro, dal loro perno, e i perni stanno ogni mezzo metro (barrow_lit): andando a
## scatti da un filo all'altro la dissolvenza finisce sempre. Seguendo il PG passo passo, da fermo restavano muri a puntini.
func _follow_cut(delta: float) -> void:
	var z := _player.global_position.z
	if absf(z - _cut_goal) > 0.3:          # un filo dura un po' più di metà strada: sul confine esatto andava avanti e indietro
		_cut_goal = snappedf(z - 0.25, 0.5) + 0.25
	_cut = lerpf(_cut, _cut_goal, 1.0 - exp(-20.0 * delta))
	if absf(_cut - _cut_goal) < 0.004:
		_cut = _cut_goal


## La roccia davanti al passaggio di una stanza di lato si toglie quando il PG ci entra, e torna quando ne esce.
func _follow_aside(delta: float) -> void:
	var goal := Vector2.ZERO
	for room in _rooms:
		if goal == Vector2.ZERO and is_instance_valid(room) and room.is_visible_in_tree():
			goal = room.aside(_player.global_position)
	if goal.y == 0.0 and _aside.y == 0.0:
		return
	_aside = Vector2(goal.x if goal.y != 0.0 else _aside.x, move_toward(_aside.y, goal.y, delta * 5.0))
	for material in BarrowKit.waking():
		material.set_shader_parameter(&"aside", _aside)


func _process(delta: float) -> void:
	if _paste >= 0 or not _tasks.is_empty():
		_finish_tasks()
	if not is_instance_valid(_player):
		return
	_set_shades()
	_follow_cut(delta)
	_follow_aside(delta)
	_follow_fires(delta)
	_burn()
	if _ripple.z < 1.0:
		_ripple.z += delta * 0.85
		BarrowKit.POOL.set_shader_parameter(&"ripple", _ripple)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.12
		_light_walkers()
		_cast_shadows()
	_move_lamps(delta)


## I fuochi che non stanno nella mappa, i tre più vicini al PG; e fin dove i pezzi davanti a lui sono dissolti.
func _burn() -> void:
	var near: Array = []
	for room in _rooms:
		if not is_instance_valid(room) or not room.is_visible_in_tree():
			continue
		for k in room.torches.size():
			if room.powers[k] > 0.01 and _apart(room, k) and not room.covers(room.torches[k]):
				var at := room.to_global(room.torches[k])
				near.append([at.distance_squared_to(_player.global_position), at, room.powers[k], room.tints[k]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var at := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)          # una colonna per fuoco
	var tints := at
	var power := Vector3.ZERO
	for k in mini(LIVE, near.size()):
		at[k] = near[k][1]
		power[k] = near[k][2]
		var tint: Color = (near[k][3] as Color).srgb_to_linear()
		tints[k] = Vector3(tint.r, tint.g, tint.b)
	if _was != [at, power, _cut]:          # da fermi, senza trappole accese, non cambia niente
		_was = [at, power, _cut]
		at = at.transposed()               # lo shader li vuole per componente
		for material in BarrowKit.lit():
			material.set_shader_parameter(&"live_x", at.x)
			material.set_shader_parameter(&"live_y", at.y)
			material.set_shader_parameter(&"live_z", at.z)
			material.set_shader_parameter(&"live_power", power)
			material.set_shader_parameter(&"live_color", tints)
			material.set_shader_parameter(&"cut_z", _cut)


## Delle luci vere una sta sul PG (la torcia che porta), una dove stanno i fuochi vicini, e la terza da chi è fuori da quelle due: fra due
## torce accese, visto da lontano, un nemico era una sagoma nera. La pietra non le vede.
func _light_walkers() -> void:
	var chest := _player.global_position + Vector3.UP * CHEST
	var fires := _fires_at(chest)
	_goals[0] = [chest + fires[0], fires[1] / _lamp_reach(fires[0].length()) * 1.6, fires[2]] if fires else []
	var foe := _alone()
	fires = _fires_at(foe.global_position + Vector3.UP * CHEST) if foe else []
	_goals[1] = [foe.global_position + Vector3.UP * CHEST + (fires[0].normalized() * 0.4 + FILL).normalized() * FILL_FAR, fires[1] / _lamp_reach(FILL_FAR) * 1.6, fires[2]] if fires else []


## Che luce dei fuochi arriva qui: [verso dove, quanta, di che colore], vuoto = nessuna. Ogni fuoco pesa per quanta ne dà lì, col quadrato,
## così accanto a una torcia la luce è la sua e a metà strada fra due sta in mezzo, e in alto. Prima saltava sul fuoco più vicino
## spegnendosi, e in quei punti il PG andava al buio e tornava.
func _fires_at(from: Vector3) -> Array:
	var sum := 0.0
	var way := Vector3.ZERO
	var far := 0.0
	var power := 0.0
	var tint := Vector3.ZERO
	for room in _rooms:
		if not is_instance_valid(room) or not room.is_visible_in_tree():
			continue
		for k in room.torches.size():
			var strength := room.powers[k] * room.lit_at(room.torches[k])
			if strength <= 0.05 or k == room.runner:
				continue
			var to := room.to_global(room.torches[k]) + Vector3.UP * 0.4 - from
			var away := maxf(to.length(), 0.6)
			var here := strength * _lamp_reach(away)
			var weight := here * here
			sum += weight
			way += to / away * weight
			far += away * weight
			power += here * weight
			tint += Vector3(room.tints[k].r, room.tints[k].g, room.tints[k].b) * weight
	if sum < 0.000001:
		return []
	way /= sum
	return [(way + Vector3.UP * (1.0 - minf(way.length(), 1.0))).normalized() * far / sum, power / sum, Color(tint.x / sum, tint.y / sum, tint.z / sum).lerp(Color.WHITE, 0.25)]


## Il nemico sveglio più vicino fra quelli a cui la luce del PG non arriva.
func _alone() -> Enemy:
	var best: Enemy = null
	var least := INF
	for room in _rooms:
		if is_instance_valid(room) and room.is_visible_in_tree():
			for enemy in room.enemies:
				if is_instance_valid(enemy) and enemy is Enemy and not enemy.asleep and enemy.state != Enemy.State.DEAD and enemy.is_visible_in_tree():
					var away: float = enemy.global_position.distance_to(_player.global_position)
					if away > ALONE and away < least:
						best = enemy
						least = away
	return best


## Quanto resta di una luce vera a quella distanza (la formula di Godot).
static func _lamp_reach(far: float) -> float:
	var cut := maxf(1.0 - pow(far / LAMP_RANGE, 4.0), 0.0)
	return cut * cut * pow(far, -LAMP_FADE)


func _move_lamps(delta: float) -> void:
	_lamps[0].global_position = _player.global_position + Vector3(0.0, 2.8, 2.0)       # a ogni fotogramma: a scatti, correndo, il PG tremolava
	_lamps[0].light_energy = 2.2
	var ease := 1.0 - exp(-EASE * delta)
	for i in 2:
		var lamp := _lamps[i + 1]
		var power := 0.0
		if _goals[i]:
			var far := lamp.global_position.distance_to(_goals[i][0])
			if lamp.light_energy < 0.01 or i == 0 and far > 6.0:       # quella del PG salta subito: lui al buio non resta
				lamp.global_position = _goals[i][0]
				lamp.light_color = _goals[i][2]
				far = 0.0
			if i == 0 or far < LEAP:
				power = _goals[i][1] * stirred.x * float(lamp.get_meta(&"night", 1.0))
				lamp.global_position = lamp.global_position.lerp(_goals[i][0], ease)
				lamp.light_color = lamp.light_color.lerp(_goals[i][2], ease)
		lamp.light_energy = lerpf(lamp.light_energy, power, ease)


## Un anello che si allarga da qui, in una pozza.
func ripple(at: Vector3) -> void:
	_ripple = Vector3(at.x, at.z, 0.0)


func give_shadows(to_all: bool) -> void:
	_to_all = to_all
	_cast_shadows()


## L'ombra vera è un passaggio in più di tutte le mesh di un corpo (barrow_cast.gdshader): la porta solo chi sta dove si vede.
func _cast_shadows() -> void:
	var seen := _to_all or is_instance_valid(_player) and _casts_at(_player.global_position) > DIM.x
	(CharacterModel.XRAY.next_pass as Material).next_pass = _casts[0] if seen else null
	for room in _rooms:
		if is_instance_valid(room) and room.is_visible_in_tree():
			for enemy in room.enemies:
				if is_instance_valid(enemy) and enemy is Enemy:
					enemy.shade = _casts[1] if _to_all or _casts_at(enemy.global_position) > (DIM.x if enemy.shade else DIM.y) else null


func _casts_at(point: Vector3) -> float:
	return bakes.values().reduce(func(most: float, job: Bake) -> float: return maxf(most, job.casts(point)), 0.0)


## Una macchia morbida fra i piedi di ognuno; la sua figura a terra se la porta addosso lui (`_cast_shadows`).
func _set_shades() -> void:
	var mesh := _shades.multimesh
	var here := _shades.global_transform.affine_inverse()
	_put_shade(0, _player, here)
	var n := 1
	for room in _rooms:
		if is_instance_valid(room) and room.is_visible_in_tree():
			for enemy in room.enemies:
				if is_instance_valid(enemy) and enemy.is_visible_in_tree() and n < MAX_SHADES:
					_put_shade(n, enemy, here)
					n += 1
	mesh.visible_instance_count = n
	var flat := 1.0 - smoothstep(0.1, STEPS, absf(_player.global_position.y - global_position.y))
	if flat != _flat:
		_flat = flat
		_casts[0].set_shader_parameter(&"strength", flat)


func _put_shade(n: int, who: Node3D, here: Transform3D) -> void:
	_shades.multimesh.set_instance_transform(n, here * Transform3D(Basis.from_scale(Vector3.ONE * FEET), who.global_position + Vector3.UP * 0.04))


# --- cottura --------------------------------------------------------------------------------------------------------------------------------

## Una stanza cotta: lavora solo su numeri suoi, così può stare su un altro filo.
class Bake:
	var room: BarrowRoom
	var area: Rect2                    ## nel mondo, XZ
	var light: Image
	var way: Image
	var pending: Array[int] = []       ## fuochi che smettono di essere vivi quando questa cottura arriva nella mappa

	var _w := 0
	var _h := 0
	var _low := PackedFloat32Array()   ## luce a terra
	var _high := PackedFloat32Array()  ## luce ad altezza d'uomo, sui muri
	var _dir := PackedVector2Array()
	var _near := PackedFloat32Array()  ## buio negli angoli e contro le cose
	var _seen := PackedFloat32Array()  ## quanto si vede: si perde verso la camera e dentro la roccia
	var _edge := PackedFloat32Array()  ## metri dal muro più vicino, sotto zero nella roccia
	var _solid := PackedByteArray()
	var _moon := PackedFloat32Array()
	var _wet := PackedFloat32Array()
	var _base := Vector3.ZERO          ## la stanza nel mondo
	var _fires: Array[Vector4] = []
	var _lock := Mutex.new()


	func _init(of: BarrowRoom) -> void:
		room = of
		_base = of.global_position
		var local := of.light_area()
		# sulla griglia comune, che parte da zero: le stanze si incastrano senza mezzi punti
		var from := (Vector2(_base.x, _base.z) + local.position).snapped(Vector2.ONE * TEXEL)
		var to := (Vector2(_base.x, _base.z) + local.end).snapped(Vector2.ONE * TEXEL)
		area = Rect2(from, to - from)
		_w = roundi(area.size.x / TEXEL)
		_h = roundi(area.size.y / TEXEL)
		for k in of.torches.size():
			if of.steady[k] and of.powers[k] > 0.01 and not of.covers(of.torches[k]):
				pending.append(k)
				var at := of.to_global(of.torches[k])
				_fires.append(Vector4(at.x, at.y, at.z, of.powers[k]))


	func settle() -> void:
		for i in pending:
			room.settled[i] = true
		pending.clear()


	func run() -> void:
		_lock.lock()                       # un fuoco che prende intanto aspetta che ci sia una mappa a cui aggiungersi
		_cook()
		_lock.unlock()


	func _cook() -> void:
		var n := _w * _h
		for list: Variant in [_low, _high, _near, _seen, _edge, _moon, _wet]:
			list.resize(n)
		_dir.resize(n)
		_solid.resize(n)
		var clouds := FastNoiseLite.new()
		clouds.seed = 7
		clouds.frequency = 0.16
		clouds.fractal_octaves = 3
		for y in _h:
			for x in _w:
				var i := y * _w + x
				var p := Vector3(area.position.x + (x + 0.5) * TEXEL, 0.0, area.position.y + (y + 0.5) * TEXEL)
				var edge := room.edges(p - _base)
				_edge[i] = edge.x
				_solid[i] = 1 if edge.x < 0.0 else 0
				_near[i] = 0.4 + 0.6 * smoothstep(-0.1, 1.15, edge.x) if edge.x >= 0.0 else 0.4
				_seen[i] = 1.0 - 0.55 * (1.0 - smoothstep(0.0, 1.3, edge.y)) if edge.x >= 0.0 else 0.5 * exp(edge.x * 1.5)
				_wet[i] = clampf(clouds.get_noise_2d(p.x, p.z) * 0.9 + 0.5, 0.0, 1.0)
		for post in room.shades:
			_shade(post)
		for shaft in room.shafts:
			_shine(shaft)
		for glim in room.glims:                # i lumini hanno un colore loro: stanno nello stesso canale della luna, col meno
			_shine(Vector4(glim.x, glim.z, 1.3 + glim.w * 0.9, -glim.w * 1.1))
		for fire in _fires:
			_add(Vector3(fire.x, fire.y, fire.z), fire.w)
		draw()


	## Cose in piedi (x, z, raggio, 1 = ferma la luce): buio al piede, e dietro ai pilastri la torcia non arriva.
	func _shade(post: Vector4) -> void:
		var at := (Vector2(post.x + _base.x, post.y + _base.z) - area.position) / TEXEL
		var reach := ceili((post.z + 0.8) / TEXEL)
		for y in range(maxi(int(at.y) - reach, 0), mini(int(at.y) + reach + 1, _h)):
			for x in range(maxi(int(at.x) - reach, 0), mini(int(at.x) + reach + 1, _w)):
				var far := Vector2(x + 0.5, y + 0.5).distance_to(at) * TEXEL
				_near[y * _w + x] *= 0.45 + 0.55 * smoothstep(post.z * 0.6, post.z + 0.7, far)
				if post.w > 0.5 and far < post.z:
					_solid[y * _w + x] = 2


	## Chiazza di luna sotto una crepa del soffitto (x, z, raggio, forza).
	func _shine(shaft: Vector4) -> void:
		var at := (Vector2(shaft.x + _base.x, shaft.y + _base.z) - area.position) / TEXEL
		var reach := ceili(shaft.z * 2.2 / TEXEL)
		for y in range(maxi(int(at.y) - reach, 0), mini(int(at.y) + reach + 1, _h)):
			for x in range(maxi(int(at.x) - reach, 0), mini(int(at.x) + reach + 1, _w)):
				var far := Vector2(x + 0.5, y + 0.5).distance_to(at) * TEXEL / shaft.z
				_moon[y * _w + x] += shaft.w * exp(-far * far * 1.4)


	## Porta la stanza nelle due mappe grandi, col suo angolo in `at`.
	func copy_into(lights: Image, ways: Image, at: Vector2i) -> void:
		_lock.lock()                       # un fuoco che prende proprio adesso rifà le due immagini
		var whole := Rect2i(Vector2i.ZERO, light.get_size())
		lights.blit_rect(light, whole, at)
		ways.blit_rect(way, whole, at)
		_lock.unlock()


	## Un fuoco in più (nel mondo), dopo la prima cottura.
	func add(at: Vector3, power: float) -> void:
		_lock.lock()                       # due bracieri della stessa stanza possono prendere insieme
		if _low.is_empty():                # arrivato prima di `run`: lo cuoce lei
			_fires.append(Vector4(at.x, at.y, at.z, power))
		else:
			_add(at, power)
			draw()
		_lock.unlock()


	func _add(at: Vector3, power: float) -> void:
		var fx := (at.x - area.position.x) / TEXEL
		var fy := (at.z - area.position.y) / TEXEL
		var reach := ceili(REACH / TEXEL)
		var y0 := maxi(int(fy) - reach, 0)
		var y1 := mini(int(fy) + reach + 1, _h)
		var x0 := maxi(int(fx) - reach, 0)
		var x1 := mini(int(fx) + reach + 1, _w)
		var up := at.y - _base.y
		var limit := REACH * REACH
		for y in range(y0, y1):
			for x in range(x0, x1):
				var i := y * _w + x
				var dx := fx - x - 0.5
				var dy := fy - y - 0.5
				var flat := (dx * dx + dy * dy) * TEXEL * TEXEL
				if flat >= limit:
					continue
				var through := 1.0
				var steps := int(sqrt(dx * dx + dy * dy))
				if steps > 1:
					var blocked := 0
					for s in range(1, steps):
						var t := float(s) / steps
						var what := _solid[int(y + 0.5 + dy * t) * _w + int(x + 0.5 + dx * t)]
						if what == 2 or (what == 1 and s > 1 and s < steps - 1):
							blocked += 1
					through = maxf(0.0, 1.0 - blocked * 0.5)
					if through == 0.0:
						continue
				var fade := 1.0 - flat / limit
				fade *= fade * through * power
				var d2 := flat + up * up
				var floor_light := fade * 1.35 / pow(1.0 + flat * 0.2, 1.5)      # chiazza larga e morbida, poi buio
				_low[i] += floor_light
				_high[i] += fade * 1.15 / (0.5 + flat * 0.3)              # all'altezza del fuoco: più su e più giù la toglie lo shader
				_dir[i] += Vector2(dx, dy) * TEXEL / sqrt(d2 + 0.01) * floor_light


	func draw() -> void:
		var n := _w * _h
		var a := PackedFloat32Array()
		var b := PackedFloat32Array()
		a.resize(n * 4)
		b.resize(n * 4)
		for i in n:
			var k := i * 4
			a[k] = _low[i]
			a[k + 1] = _high[i]
			a[k + 2] = _near[i]
			a[k + 3] = _seen[i]
			var dir := _dir[i] / (_low[i] + 0.02)
			b[k] = dir.x
			b[k + 1] = dir.y
			b[k + 2] = _moon[i]
			b[k + 3] = _wet[i]
		light = Image.create_from_data(_w, _h, false, Image.FORMAT_RGBAF, a.to_byte_array())
		light.convert(Image.FORMAT_RGBAH)
		way = Image.create_from_data(_w, _h, false, Image.FORMAT_RGBAF, b.to_byte_array())
		way.convert(Image.FORMAT_RGBAH)


	## Metri dal muro più vicino e luce a terra in un punto fra quattro della mappa (metri dal suo angolo), per chi scava attorno (BarrowRift).
	func edge_at(x: float, z: float) -> float:
		return _mean(_edge, x, z)


	func floor_light(x: float, z: float) -> float:
		var power := _mean(_low, x, z)
		return power / (1.0 + power * 0.62)


	## Luce a terra in un punto del mondo.
	func lit(point: Vector3) -> float:
		return floor_light(point.x - area.position.x, point.z - area.position.y)


	func _mean(list: PackedFloat32Array, x: float, z: float) -> float:
		var x0 := clampi(roundi(x / TEXEL) - 1, 0, _w - 1)
		var y0 := clampi(roundi(z / TEXEL) - 1, 0, _h - 1)
		var x1 := mini(x0 + 1, _w - 1)
		var y1 := mini(y0 + 1, _h - 1)
		return (list[y0 * _w + x0] + list[y0 * _w + x1] + list[y1 * _w + x0] + list[y1 * _w + x1]) * 0.25


	## Quanto è scura l'ombra di chi sta lì (barrow_cast.gdshader): poca in mezzo alla stanza, dove la luce viene da ogni parte, niente in un loculo.
	func casts(point: Vector3) -> float:
		var x := int((point.x - area.position.x) / TEXEL)
		var y := int((point.z - area.position.y) / TEXEL)
		if x < 0 or y < 0 or x >= _w or y >= _h or _low.is_empty():
			return 0.0
		var i := y * _w + x
		return smoothstep(0.08, 0.45, _dir[i].length() / (_low[i] + 0.02)) * _low[i] / (_low[i] + 0.12) * smoothstep(0.4, 0.55, _near[i])
