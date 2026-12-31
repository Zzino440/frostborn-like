class_name BarrowRoom
extends Node3D
## Una stanza dei tumuli (docs/dungeon.md → «Le stanze»). La scena porta solo la **pianta**: un carattere = 2 m, il nord (−Z, verso
## cui si avanza) in alto. Da lì `build` cuce i pezzi del kit in una mesh sola, mette le collisioni, le torce e i segnaposti, che
## `Barrow` riempie (nemici, bauli, trappole). Una stanza nuova è un testo nuovo.
##   #  roccia piena          E  ingresso (sud)       X  uscita (nord)          .  pavimento        spazio  vuoto
##   T  muro con la torcia    S  loculi coi morti     N  nicchia con un draugr che dorme   n  nicchia vuota   F  fregio
##   K  lastra con un segno   V  muso che sputa dardi H  muro crepato           P  pilastro  p  spezzato       l  mozzato
##   B  braciere              D  sarcofago            C  contenitore (`keeps`)  u  urne      o  macerie        t  stele
##   g  guardiano  a  arciere  w  chi porta l'ascia   v  sfiato del fuoco       d  lastra a scatto  A  ascia a pendolo
##   1 2 3  pilastri da girare  *  stanza nascosta dietro H, col baule in $ e un braciere in b (coperta finché non si sfonda)
##   G  porta di una cameretta (muro est o ovest), + il suo pavimento, & il suo centro: coperta finché non la si apre, e non c'è a ogni
##      discesa (`with_side`)
##   q  roccia senza muro: lì c'è già la cornice della porta ad anelli
##   Y  porta di un'ala (muro nord)   J  passaggio a sud da cui un'ala ritorna   f  braciere spento   (la sala di mezzo: BarrowCross)
##   4 5  il posto di una scena (BarrowTale): la prima voce di `tales`, la seconda. Più caselle con lo stesso numero = quanto spazio prende
##   OO bocca della fornace (muro nord, due caselle)   ~  canale col metallo fuso: non ci si cammina   -  ponte di pietra   =  ponte di grate, con le
##      vampate   m  letto degli stampi   i  incudine   c  forziere con roba tolta da quello del re   (la fonderia: BarrowForge)
## Una riga vuota di roccia attorno la mette `build` da sé. I muri non seguono la griglia: ogni spigolo fra pavimento e roccia si sposta un
## po' (`_bend`), e con lui muri, collisioni, luce e quello che ci sta appeso (`wall_at`).

signal cleared                         ## niente più nemici vivi: la sbarra della porta si ritira
signal fire_settled(i: int)            ## un fuoco acceso dopo ha preso del tutto (BarrowLight lo cuoce con gli altri)
signal fire_waking                     ## la stanza si sta accendendo (`light_up_from`) o si è spenta (`dim`)
signal opened_up                       ## la stanza nascosta è entrata nella pianta

enum Made { GROUND, STONE, PROP, IRON }      ## di che cosa è fatto un pezzo cucito: ognuno ha il suo materiale (`_stitch`)

const CELL := 2.0
const SOLID := "#TSNnFKVqO"
const HIDDEN := "H*$b"
const FULL := 100.0                    ## `awake` di una stanza tutta accesa
const SIDE := "G+&"
const CHANNEL := "~-="                  ## caselle col canale sotto
const VEIL := 0.35                     ## secondi dalla spinta a quando la roccia sul passaggio comincia a scendere…
const SINKS := Vector2(1.3, 0.3)       ## …di quanto, e in quanto: più giù passerebbe davanti agli occhi nel vano della porta
const GROUPS: Array[StringName] = [Targeting.GROUP, LootContainer.GROUP, MapMarker.GROUP]     ## quello che il giocatore può trovare
const ALWAYS := 5000.0                 ## (UV2) sempre basso; col meno, sempre intero
const ALONE := -9000.0                 ## (UV2) sempre intero, e legge la luce dal filo del muro in dentro: gli speroni di roccia in mezzo alla stanza (il doppio: la stanza sta a est)
const SQUAT := -6000.0                 ## (UV2) sempre intero, e non si prende tutto il buio che ha al piede: i massi
const LOW := -2000.0                   ## (UV2) lo stesso per le cose stese a terra, senza la schiaritura della roccia alta: la foschia le faceva azzurre
const STILL := -3000.0                 ## (UV2) sempre intero, con la luce di tutto il resto: quello che sta in piedi staccato dai muri
const TRAP_COALS := -500.0             ## (UV2, x) la brace degli sfiati: del colore della vampata, non di quello del tumulo
const ASIDE := 10000.0                 ## (UV2) la roccia davanti al passaggio di una stanza di lato: intera finché il PG non ci entra (a est il doppio)
const PASSAGE := "HG"                  ## da qui si entra in una stanza di lato
const SINK := Vector2(0.0, 0.5)        ## un muro a nord si abbassa quando il PG è già sulla soglia, non quando l'ha passata
const LANDING := 2.4                   ## altezza del pianerottolo della scala d'ingresso
const DAWN := 2.2                      ## secondi in cui arriva il giorno, quando la via d'uscita si apre
const NORTH := Vector2i(0, -1)
const EAST := Vector2i(1, 0)
const SOUTH := Vector2i(0, 1)
const WEST := Vector2i(-1, 0)
const FLAME := Vector2(1.08, 1.15)      ## la fiamma rispetto alla misura del fuoco: cresce solo il disegno, non la luce
const WALL_GLOW := Vector3(0.0, 2.7575, 0.58)     ## da dove illumina un fuoco al muro: più in alto e più avanti della fiamma, che è piccola
const BRAZIER_GLOW := 1.315            ## e un braciere, metri da terra
## Cosa regge il fuoco ai muri (`BarrowData.sconce`) → piede della fiamma (altezza e metri dal muro), misura, lingua di nero che lascia sopra.
## Una fiamma è grande quanto quello che brucia: 45 cm su una torcia, 55 su una cesta.
const SCONCES: Dictionary[StringName, Array] = {
	&"torch": [Vector2(2.03, 0.30), Vector2(0.27, 0.50), Vector2(0.55, 1.1)],
	&"torch_basket": [Vector2(1.94, 0.30), Vector2(0.38, 0.62), Vector2(0.6, 1.2)],
}
## Candele e lampade → dove nasce ogni fiammella, nelle misure del pezzo (righe STOPPINO di tools/blender/make_barrow_lights.py), e quanto è alta.
const WICKS: Dictionary[StringName, Array] = {
	&"candles": [Vector4(0.002, 0.325, -0.042, 0.1), Vector4(0.102, 0.21, 0.035, 0.09), Vector4(-0.092, 0.26, 0.027, 0.09),
			Vector4(0.039, 0.12, 0.094, 0.09), Vector4(-0.148, 0.14, -0.061, 0.08), Vector4(0.156, 0.28, -0.066, 0.08)],
	&"lamp_clay": [Vector4(0.0, 0.081, 0.094, 0.09)],
	&"chain_lamp": [Vector4(0.015, 1.759, -0.087, 0.09), Vector4(-0.083, 1.759, 0.03, 0.1), Vector4(0.067, 1.759, 0.057, 0.09)],
	&"offering_table": [Vector4(-0.95, 1.028, -0.24, 0.1), Vector4(0.95, 0.968, -0.22, 0.09), Vector4(0.86, 1.068, -0.28, 0.1)],
	&"feast_table": [Vector4(-0.02, 0.879, 0.21, 0.09), Vector4(0.72, 0.908, -0.02, 0.09)],
}
const FIXED := "EXYJGHqO*$b+&~-="       ## accanto a porte, stanze chiuse e canale i muri restano sulla griglia
const PATCH := Vector2(20.0, 12.0)     ## metri di un riquadro della sala di mezzo, da ovest a est e da nord a sud (`_put`)
const CARPET := 7                      ## caselle per lato del tappeto di terra e lastre (tools/blender/barrow_kit/bedrock.py)
const LOOSE := ["statue", "standing_stone", "carved_post", "weapon_rack", "great_hammer", "king_tusk", "chain_lamp", "chain_hook", "ladle"]     ## alti e staccati dai muri: restano interi come i pilastri (dietro c'è la sagoma del PG)
const PROUD := 0.2                     ## quanto sporge un muro di pietra grezza (m)
const GHOSTS: Array[String] = ["ground_", "floor_", "roots_", "banner", "cobweb", "grate", "chain", "torch", "litter_"]     ## non fermano la luce: la fanno passare, o stanno contro il muro
const RISING := 1.5                    ## secondi in cui qualcosa sale dal pavimento (`_raise`)
const HOOD := 3.25                     ## altezza della roccia che copre una stanza nascosta: appena sopra i suoi muri

@export_multiline var plan := ""
@export var corridor := false          ## ci si passa e basta: la porta in fondo è già pronta
@export var night := 1.0               ## forza delle torce (meno di 1 = stanza più buia)
@export var way_in := false            ## prima stanza: l'ingresso è la scala che scende da fuori
@export var ring_door := false         ## l'uscita è la porta ad anelli: niente portale
@export var way_up := false            ## ultima stanza di una cripta: oltre l'uscita la scala risale alla luce
@export var keeps := &"altar"         ## C: in che cosa sta il bottino (BarrowContainer.SHAPES)
@export var tales: Array[String] = []  ## le scene dei posti 4, 5…: una fra quelle divise da `|` (BarrowTale.TALES; `*` = il re di questo tumulo)

var cells: Dictionary[Vector2i, String] = {}
var exit_cell := Vector2i.ZERO         ## casella dell'uscita, con l'ingresso in (0, 0)
var torches: Array[Vector3] = []       ## punti luce nello spazio della stanza (torce e bracieri accesi)
var powers: Array[float] = []
var flames: Array[int] = []            ## la fiamma di ogni punto luce in `air`, stesso ordine
var tints: Array[Color] = []           ## e il suo colore (quello delle trappole è sempre arancione)
var steady: Array[bool] = []           ## acceso e fermo: si può cuocere (chi sta prendendo e le trappole no)
var settled: Array[bool] = []          ## già cotto nella mappa della luce (BarrowLight), o ancora vivo
var glims: Array[Vector4] = []         ## lumini fissi (posizione, forza): solo cotti, non costano niente
var shades: Array[Vector4] = []        ## cose in piedi: x, z, raggio, 1 = ferma la luce
var shafts: Array[Vector4] = []        ## luce dalle crepe: x, z, raggio, forza
var air := BarrowAir.new()             ## fiamme, braci, pulviscolo, gocce
var melt := BarrowMelt.new()           ## metallo fuso: crepe, canali, colate (se non ce n'è si toglie da sé)
var deep := 0.5                        ## 0 = appena scesi, 1 = davanti alla porta del re (da dire prima di `build`)
var awake := FULL                      ## fin dove si è accesa (m da `wake_point`): più in là è buio
var wake_point := Vector3.ZERO
var spots: Dictionary[String, Array] = {}   ## carattere → caselle, per chi riempie la stanza
var drains: Array[Vector2i] = []       ## caselle con la griglia di ferro: niente ci corre sopra
var pools: Array[Vector2i] = []        ## caselle con una pozza, il ghiaccio o la griglia: niente orme
var runner := -1                       ## il fuoco che corre col metallo (BarrowForge): le luci vere non lo inseguono
var casts: Array[Array] = []           ## quello che sta in piedi e ferma la luce: [mesh, posto nella stanza], e il pilastro se può cadere (BarrowBake)
var enemies: Array[Node3D] = []        ## vivi o addormentati
var returning := 0                     ## caduti che si stanno rialzando (prova «Ritorno»): la stanza non è ancora vuota
var secret: BarrowSecret               ## muro crepato, se la stanza ne ha uno
var present := true                    ## la stanza c'è e si muove (`set_awake`)
var with_side := false                 ## la cameretta segnata nella pianta c'è davvero (da dire prima di `build`)
var told := {}                         ## scene già viste in questa discesa: `Barrow` dà a tutte le stanze lo stesso (da dire prima di `build`)
var shown := {}                        ## scene di questa stanza → dove
var flipped := false                   ## specchiata
var side: BarrowSide                   ## cameretta di lato, se c'è
var solved := true                     ## falso finché l'enigma della stanza aspetta
var beyond: Node3D                     ## la scala oltre l'uscita, dove ce n'è una: si vede solo a porta aperta
var day: BarrowDay                     ## il giorno in cima alla scala d'uscita, dove ce n'è una
var way_out := Vector3.ZERO            ## in cima alla scala d'uscita, dove ce n'è una (`add_ascent`)
var before: BarrowRoom                 ## la stanza da cui ci si entra (null = la prima)
var region := Rect2()                  ## il suo posto nella discesa, con quello che ha dietro (mondo XZ): chi è qui dentro è in questa stanza
var dead_end := false                  ## in fondo a un'ala: al posto dell'uscita c'è una nicchia per la lastra (da dire prima di `build`)
var loops := false                     ## l'uscita riporta in una stanza già vista: oltre la porta niente buio (da dire prima di `build`)
var body := StaticBody3D.new()

var _away: Array = []                  ## (nodo, gruppo) tolti dal gioco mentre è spenta
var _plugs: Dictionary[Vector2i, MeshInstance3D] = {}      ## passaggio con la porta chiusa → la roccia che lo copre
var _gaps: Array[Vector2i] = []        ## caselle oltre le porte: lì il muro non c'è
var _cover: MeshInstance3D             ## la roccia sulla stanza nascosta
var _covered := false
var _sky := -1                         ## il fascio di luce in cima alla scala, spento finché la porta è chiusa
var _waking: Tween
var _unlit: Array[Node3D] = []         ## chi non legge la luce della stanza: compare quando ci arriva
var _parts: Dictionary[Vector3i, Array] = {}       ## quello che si cuce (`_put`), a riquadri; z = di che cosa è (`Made`) → [quanto sta a sud, mesh, posto]
var _drawn := SurfaceTool.new()        ## facce scritte a mano: orme, pareti del canale…
var _wet := SurfaceTool.new()          ## …pozze e ghiaccio
var waters: Array[Vector3] = []        ## l'acqua in cui si mettono i piedi: dove (x, z) e fin dove
var _bands: Array[Transform3D] = []    ## fasce scolpite
var _holds: Array[float] = []          ## e quando se ne vanno col loro muro (`hold`)
var _roads: AStarGrid2D                ## le caselle dove si cammina, se c'è un canale di mezzo (`way`)
var _rng := RandomNumberGenerator.new()
var _bent: Dictionary[Vector2i, Vector2] = {}      ## spigolo della griglia (a nord-ovest della sua casella) → di quanto è spostato (m)
var _quads: Dictionary[Vector2i, PackedVector2Array] = {}      ## caselle con uno spigolo spostato, coi loro quattro angoli
var _lines: Dictionary[Vector2i, PackedVector2Array] = {}      ## casella → i tratti di contorno vicini, a coppie di punti
var _waves := FastNoiseLite.new()      ## chiazze larghe qualche casella: contorno, lastre, pietra grezza
var _laid := Vector3i.ZERO             ## da dove comincia il tappeto (caselle) e quanti quarti di giro
var _craggy: Dictionary[Vector4i, bool] = {}       ## muri di pietra grezza (casella e lato)


## Costruisce la stanza. `mirrored` = specchiata sull'asse nord–sud: la stessa pianta non si riconosce.
func build(seed_value: int, mirrored := false) -> void:
	_rng.seed = seed_value
	flipped = mirrored
	add_child(air)
	add_child(melt)
	_read(mirrored)
	_lay(seed_value)
	_drawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wet.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bend()
	for cell in cells:
		if not is_solid(cell):
			_floor(cell)
	for cell in cells:
		if not is_solid(cell):
			for side: Vector2i in [NORTH, EAST, SOUTH, WEST]:
				if cells.has(cell + side) and is_solid(cell + side):
					_wall(cell, side)
				elif cells.get(cell + side) == "H" and not cells[cell] in HIDDEN:
					_hide(cell, side)
				elif cells.get(cell + side) == "G" and not cells[cell] in SIDE:
					_close_side(cell, side)
			_corners(cell)
			_furnish(cell)
	var doorways := spot("Y").duplicate()
	if exit_cell != Vector2i.ZERO and not dead_end:
		if ring_door:
			add_piece("sill", at(exit_cell) + Vector3(0.0, 0.012, 1.0))
		else:
			doorways.append(exit_cell)
	for cell: Vector2i in doorways:
		add_piece("door_frame", at(cell) + Vector3(0.0, 0.0, 1.0))
		add_piece("sill", at(cell) + Vector3(0.0, 0.012, 1.0))
	if way_in:
		_stairs()
	BarrowTale.tell(self, seed_value)
	BarrowDecor.dress(self, seed_value)
	if spots.has("O"):
		var forge := BarrowForge.new()
		forge.name = "Forge"
		forge.room = self
		add_child(forge)
		forge.build(seed_value)
	else:
		melt.run_veins(self, seed_value)
	melt.finish()
	_stitch()
	_stitch_drawn()
	if way_up:
		_way_to_light()
	_sew_bands()
	_collide()
	_trace()
	for cell: Vector2i in doorways:
		if cell != exit_cell or not loops:
			_plugs[cell] = _plug(at(cell))


## La pianta senza costruirla: per chi deve ancora decidere dove metterla (BarrowCross).
func sketch(mirrored: bool) -> void:
	flipped = mirrored
	_read(mirrored)


## Quante caselle prende a ovest e a est del suo ingresso, muri compresi.
func span() -> Vector2i:
	var low := 0
	var high := 0
	for cell in cells:
		low = mini(low, cell.x)
		high = maxi(high, cell.x)
	return Vector2i(-low, high)


## La sala di mezzo: da qui partono le ali.
func is_hub() -> bool:
	return spots.has("Y")


func is_solid(cell: Vector2i) -> bool:
	return not cells.has(cell) or cells[cell] in SOLID


## Quanto c'è qui di quello che viene dal re: quasi niente appena scesi, il doppio davanti alla sua porta. Nella sua sala, e nelle cripte
## che un re non ce l'hanno, quanto dicono i dati.
func grown(amount: float) -> float:
	return amount * near_king(deep)


static func near_king(how_deep: float) -> float:
	return lerpf(0.1, 1.9, how_deep) if BarrowKit.look.tale else 1.0


## C'è qualcuno in piedi che si è accorto del PG.
func roused() -> bool:
	return enemies.any(func(e: Variant) -> bool:
		return is_instance_valid(e) and e.is_in_group(Targeting.GROUP) and Health.of(e).is_alive() and not e.unaware())


# --- accesa e spenta --------------------------------------------------------------------------------------------------------------

## Spenta, per il giocatore non c'è: non si vede, non si muove, non sta sulla minimappa, niente da agganciare o da toccare. Restano
## solo pavimento e muri, che nessuno possa cadere.
func set_awake(on: bool) -> void:
	if on == present:
		return
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	present = on
	if on:
		bring_back(_away)
	else:
		_away = put_away(self)


## Toglie dai gruppi del gioco tutto quello che sta sotto `root`: restituisce cosa, per `bring_back`.
static func put_away(root: Node) -> Array:
	var out := []
	for group in GROUPS:
		for node in root.get_tree().get_nodes_in_group(group):
			if root.is_ancestor_of(node):
				node.remove_from_group(group)
				out.append([node, group])
	return out


static func bring_back(away: Array) -> void:
	for pair in away:
		if is_instance_valid(pair[0]):
			pair[0].add_to_group(pair[1])
	away.clear()


## Casella coperta finché qualcuno non sfonda il muro o apre la porta.
func is_hidden(cell: Vector2i) -> bool:
	return cells[cell] in HIDDEN or cells[cell] in SIDE


## Il punto (mondo) sta sul pavimento di questa stanza.
func holds(point: Vector3) -> bool:
	var p := to_local(point) / CELL
	return not is_solid(cell_at(p * CELL))


## Da `from` a `to` (mondo) senza finire nel canale: INF se la strada è dritta, altrimenti fin dove si va dritti sulla via più corta, ponti
## compresi. Lo chiedono i nemici (Enemy.ford).
func way(from: Vector3, to: Vector3) -> Vector3:
	var a := to_local(from)
	var b := to_local(to)
	if _dry(a, b):
		return Vector3.INF
	if _roads == null:
		_roads = AStarGrid2D.new()
		_roads.region = Rect2i(light_area().position / CELL, light_area().size / CELL).grow(1)
		_roads.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_roads.update()
		for x in range(_roads.region.position.x, _roads.region.end.x):
			for y in range(_roads.region.position.y, _roads.region.end.y):
				_roads.set_point_solid(Vector2i(x, y), is_solid(Vector2i(x, y)) or cells[Vector2i(x, y)] == "~")
	var ends: Array[Vector2i] = []
	for p: Vector3 in [a, b]:              # chi sta oltre una porta conta come sulla soglia
		var cell := exit_cell if p.z < exit_cell.y * CELL else Vector2i.ZERO if p.z > 0.0 else Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))
		if not _roads.is_in_boundsv(cell) or _roads.is_point_solid(cell):
			return Vector3.INF
		ends.append(cell)
	var steps := _roads.get_id_path(ends[0], ends[1])
	for i in range(steps.size() - 1, 0, -1):
		if _dry(a, at(steps[i])):
			return to_global(Vector3(at(steps[i]).x, a.y, at(steps[i]).z))
	return Vector3.INF if steps.is_empty() else to_global(Vector3(at(steps[0]).x, a.y, at(steps[0]).z))


## Il corridoio largo un corpo fra due punti non tocca il canale.
func _dry(a: Vector3, b: Vector3) -> bool:
	var line := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var beside := line.normalized().cross(Vector3.UP) * 0.7
	var many := ceili(line.length() / 0.5)
	for i in range(1, many + 1):
		var p := a + line * (float(i) / many)
		for q: Vector3 in [p - beside, p + beside]:
			if cells.get(Vector2i(roundi(q.x / CELL), roundi(q.z / CELL)), "") == "~":
				return false
	return true


## Centro della casella nello spazio della stanza.
func at(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0.0, cell.y * CELL)


func spot(mark: String) -> Array:
	return spots.get(mark, [])


# --- contorno -----------------------------------------------------------------------------------------------------------------------------

## Sposta gli spigoli della griglia fra pavimento e roccia: gli angoli si aprono, i muri rientrano a onde, le sporgenze si arrotondano. Meno
## dove nella casella c'è qualcosa, per niente accanto a porte e canale.
func _bend() -> void:
	var under: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		for corner: Vector2i in [cell, cell + EAST, cell + SOUTH, cell + Vector2i.ONE]:
			if _bent.has(corner):
				continue
			_bent[corner] = Vector2.ZERO
			var open := Vector2.ZERO           # verso il pavimento
			var many := 0
			var room_for := 1.0
			for k: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO]:
				var mark: String = cells.get(corner + k, "E")
				if mark in FIXED:
					room_for = 0.0
				elif not mark in SOLID:
					many += 1
					open += Vector2(k) + Vector2(0.5, 0.5)
					room_for = minf(room_for, 1.0 if mark == "." else 0.35)
			if room_for == 0.0 or many in [0, 4] or open == Vector2.ZERO:
				continue
			var wave := _waves.get_noise_2d(corner.x, corner.y)
			var along := _waves.get_noise_2d(corner.x + 40.0, corner.y) * 0.45
			match many:
				1:
					_bent[corner] = open * 2.0 * (0.72 + 0.3 * wave) * room_for
				2:
					_bent[corner] = (open * maxf(0.24 + 0.5 * wave, 0.0) + Vector2(open.y, open.x) * along) * room_for
				3:
					_bent[corner] = -open * 2.0 * (0.42 + 0.2 * wave)
					under[corner + Vector2i(-open - Vector2(0.5, 0.5))] = true
	for cell in under:                 # una sporgenza smussata: lì il pavimento va avanti sotto la roccia
		_ground(at(cell), cell, 0)
	for cell in cells:
		var ring := PackedVector2Array([knot(cell), knot(cell + EAST), knot(cell + Vector2i.ONE), knot(cell + SOUTH)])
		if [cell, cell + EAST, cell + Vector2i.ONE, cell + SOUTH].any(func(corner: Vector2i) -> bool: return _bent[corner] != Vector2.ZERO):
			_quads[cell] = ring


## Dov'è davvero uno spigolo della griglia (XZ).
func knot(corner: Vector2i) -> Vector2:
	return (Vector2(corner) - Vector2(0.5, 0.5)) * CELL + _bent.get(corner, Vector2.ZERO)


## I due capi del lato `side` di una casella di pavimento: a sinistra e a destra di chi lo guarda da dentro.
func ends_of(cell: Vector2i, side: Vector2i) -> PackedVector2Array:
	var across := Vector2i(-side.y, side.x)
	var corner := cell + Vector2i(maxi(side.x, 0) + maxi(-across.x, 0), maxi(side.y, 0) + maxi(-across.y, 0))
	return PackedVector2Array([knot(corner), knot(corner + across)])


## Il muro fra una casella e la roccia da quella parte, com'è dopo `_bend`: origine a terra sul filo (davanti alle pietre grezze, che
## sporgono), X lungo il muro, Z verso la stanza.
func wall_at(cell: Vector2i, side: Vector2i) -> Transform3D:
	var ends := ends_of(cell, side)
	var along := ends[1] - ends[0]
	var middle := (ends[0] + ends[1]) * 0.5
	var place := Transform3D(Basis(Vector3.UP, atan2(-along.y, along.x)), Vector3(middle.x, 0.0, middle.y))
	return place.translated_local(Vector3(0.0, 0.0, PROUD)) if _craggy.has(Vector4i(cell.x, cell.y, side.x, side.y)) else place


## Lo stesso per i muri del kit: non si girano, si stirano fra i due spigoli, così combaciano sempre coi vicini.
func _span(cell: Vector2i, side: Vector2i) -> Transform3D:
	var ends := ends_of(cell, side)
	var along := (ends[1] - ends[0]) * 0.5
	var middle := (ends[0] + ends[1]) * 0.5
	return Transform3D(Basis(Vector3(along.x, 0.0, along.y), Vector3.UP, Vector3(-side.x, 0.0, -side.y)), Vector3(middle.x, 0.0, middle.y))


## La casella in cui sta un punto della stanza, coi muri dove sono davvero.
func cell_at(p: Vector3) -> Vector2i:
	var cell := Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))
	if _quads.has(cell):
		var q := Vector2(p.x, p.z)
		for way: Vector2i in [Vector2i.ZERO, NORTH, EAST, SOUTH, WEST, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i.ONE]:
			if _quads.has(cell + way) and Geometry2D.is_point_in_polygon(q, _quads[cell + way]):
				return cell + way
	return cell


## Segna i tratti di contorno vicini a ogni casella: da rifare quando si apre una parte chiusa.
func _trace() -> void:
	var lines: Dictionary[Vector2i, PackedVector2Array] = {}
	for cell in cells:
		if _shut(cell):
			continue
		for side: Vector2i in [NORTH, EAST, SOUTH, WEST]:
			if _shut(cell + side):
				var ends := ends_of(cell, side)
				for x in range(-2, 3):
					for y in range(-2, 3):
						var near := cell + Vector2i(x, y)
						if not lines.has(near):
							lines[near] = PackedVector2Array()
						lines[near].append_array(ends)
	_lines = lines


# --- pezzi --------------------------------------------------------------------------------------------------------------------------------

## Mesh del kit cucita nella stanza (`turn` in gradi attorno a Y). `low` = come un masso: non si prende tutto il buio che ha al piede.
func add_piece(piece: String, where: Vector3, turn := 0.0, iron := false, size := 1.0, low := false) -> void:
	_sew(piece, Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), where), where, turn, iron, low)


## Un pezzo che sta su un muro (`_span`: è il muro, `wall_at`: ci sta appeso). Si abbassa con tutta la sua fila, quindi dal filo della griglia.
func add_wall(piece: String, place: Transform3D, cell: Vector2i, side: Vector2i) -> void:
	_sew(piece, place, at(cell) + Vector3(side.x, 0.0, side.y), 0.0 if side == NORTH else 90.0 if side == WEST else -90.0 if side == EAST else 180.0, false)


func _sew(piece: String, place: Transform3D, where: Vector3, turn: float, iron: bool, low := false) -> void:
	if piece in BarrowKit.POOLS:
		add_puddle(where)
		return
	var mesh := BarrowKit.mesh(piece)
	if BarrowKit.is_prop(piece) and _faces_south(piece) and mesh.get_aabb().position.y > 0.5:
		mesh = hung(mesh)
	if turn == 0.0 and _faces_south(piece):
		mesh = pinned(mesh, north_pin(where))
	elif absf(turn) == 90.0 and _faces_south(piece):
		var side := WEST if turn > 0.0 else EAST
		var pin := _side_pin(where, side)
		var juts := pin.y == where.z or (pin.y > ASIDE * 0.5 and not is_solid(_beside(where, side) + side * 2))      # dietro c'è altro pavimento da vedere
		mesh = pinned(mesh, pin if not piece.begins_with("wall_spur") else Vector2(where.x, ALONE if side == EAST else ALONE * 2.0), juts)
	elif piece.begins_with("pillar"):
		mesh = pinned(mesh, Vector2(where.x, -ALWAYS))      # resta intera: dietro si vede la sagoma del PG, come dietro gli alberi
	elif low:
		mesh = pinned(mesh, Vector2(where.x, LOW))
	elif piece.begins_with("boulder"):
		mesh = pinned(mesh, Vector2(where.x, SQUAT))
	elif piece == "wall_corner":
		mesh = pinned(mesh, north_pin(where + (Vector3.RIGHT if turn == 0.0 else Vector3.LEFT)))      # sta su uno spigolo: conta la sua casella
	elif piece in LOOSE:
		mesh = pinned(mesh, Vector2(where.x, STILL))
	elif piece == "vent_coals":
		mesh = pinned(mesh, Vector2(TRAP_COALS, 0.0))
	elif piece == "coals":
		mesh = _hot(mesh)
	var made := Made.IRON if iron else Made.PROP if BarrowKit.is_prop(piece) else Made.GROUND if piece.begins_with("ground_") or piece.begins_with("floor_") or piece.begins_with("litter_") else Made.STONE
	_put(made, mesh, place)
	if piece == "door_frame":              # vista dall'alto chiuderebbe il passaggio: contano i due stipiti
		for side: float in [-1.0, 1.0]:
			casts.append([BarrowKit.post, place.translated_local(Vector3(1.4 * side, 1.4, -0.1))])
	elif not iron and not GHOSTS.any(func(ghost: String) -> bool: return piece.begins_with(ghost)):
		casts.append([BarrowKit.mesh(piece), place])


## Mette in lista un pezzo da cucire (`_stitch`). In una mesh sola la stanza si disegnerebbe tutta anche vista da un angolo: pietra e
## pavimento vanno a fasce da nord a sud, la sala di mezzo a riquadri. Quelli fuori dall'inquadratura il motore li salta.
func _put(made: Made, mesh: Mesh, place: Transform3D, where := place.origin) -> void:
	var key := Vector3i(0, 0, made)
	if made in [Made.STONE, Made.GROUND] or is_hub() and made == Made.PROP:
		key.y = roundi((where.z - at(exit_cell).z) / PATCH.y)
		if is_hub():
			key.x = roundi(where.x / PATCH.x)
	if not _parts.has(key):
		_parts[key] = []
	_parts[key].append([where.z, mesh, place])


## Cuce tutto quello che è in lista, da sud a nord: la camera guarda da lì, e quello che sta davanti si disegna prima di quello che copre.
func _stitch(parent: Node3D = self) -> void:
	var keys := _parts.keys()
	keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y > b.y)
	for key: Vector3i in keys:
		var list := _parts[key]
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: Array in list:
			tool.append_from(part[1], 0, part[2])
		_finish(tool, [BarrowKit.GROUND, BarrowKit.STONE, BarrowKit.PROP, BarrowKit.IRON][key.z], ["Ground", "Stone", "Props", "Iron"][key.z], parent)
	_parts.clear()


## Le facce scritte a mano.
func _stitch_drawn() -> void:
	_finish(_drawn, BarrowKit.STONE, "Drawn")
	_finish(_wet, BarrowKit.POOL, "Pools")


## Le cose di un muro (a nord senza giro, di lato con 90°) si abbassano intere, col muro: mentre il PG passa la porta, vertice per vertice
## le pietre si stiravano in punte. Quando: `north_pin` e `_side_pin`.
func _faces_south(piece: String) -> bool:
	return piece.begins_with("wall_") or piece.begins_with("roots_") or piece.begins_with("forge_") or piece in ["niche", "shelves", "frieze", "slab", "dart_face", "banner", "antlers", "icicles", "cobweb", "door_frame", "wall_corner"]


## Un muro a nord si abbassa quando il PG gli passa dietro. Se dietro, in quella fila di caselle, non c'è pavimento che possa coprire, sta su
## finché il PG non esce dalla stanza: allora scende con la porta. Nella sala di mezzo dietro ai muri ci sono le ali: ognuno per conto suo.
func north_pin(where: Vector3) -> Vector2:
	var cell := Vector2i(roundi(where.x / CELL), roundi((where.z + 1.0) / CELL))
	if exit_cell != Vector2i.ZERO and cell.y > exit_cell.y and not is_hub() and range(1, 4).all(func(n: int) -> bool: return is_solid(cell + NORTH * n)):
		return Vector2(where.x, at(exit_cell).z + 1.0) + SINK
	return Vector2(where.x, where.z) + SINK


## I muri di lato non coprono mai il PG (la camera guarda verso nord): si muovono il meno possibile. Quelli in fondo alla riga restano
## interi, sempre; quelli del passaggio a nord, e della parte stretta che lo precede, si abbassano con la porta, tutti insieme; quelli del
## passaggio a sud sono bassi e basta.
## Una stanza chiusa di lato conta come roccia: il suo passaggio, e il muro da lì in giù, si abbassano insieme quando il PG ci entra
## (`aside`). Il resto (blocchi in mezzo alla stanza) si abbassa pezzo per pezzo, ognuno intero.
func _side_pin(where: Vector3, side: Vector2i) -> Vector2:
	var row := roundi(where.z / CELL)
	match cells.get(_beside(where, side), ""):
		"Y":
			return Vector2(where.x, row * CELL + 1.0) + SINK
		"J":
			return Vector2(where.x, ALWAYS)
	if exit_cell != Vector2i.ZERO and row <= exit_cell.y:
		return Vector2(where.x, at(exit_cell).z + 1.0) + SINK
	if row >= 0:                       # il passaggio a sud e la scala d'ingresso
		return Vector2(where.x, ALWAYS)
	var cell := _beside(where, side)
	for near in cells:
		if cells[near] in PASSAGE and _lies_below(cell, side, near):
			return Vector2(where.x, at(near).z + _aside_mark(-side if is_hidden(cell) else side))
	if _stands(where):
		if exit_cell != Vector2i.ZERO and _widens(cell, side):
			return Vector2(where.x, at(exit_cell).z + 1.0) + SINK
		return Vector2(where.x, -ALWAYS)
	return Vector2(where.x, -ALWAYS if _to_spur(cell, side) >= 0 else where.z)


## Andando a sud lungo questo muro la stanza si allarga? Allora lì c'è un muro che scende con la porta, e a nord pure: in mezzo questo
## restava in piedi da solo, un lastrone sottile con la schiena vuota.
func _widens(cell: Vector2i, side: Vector2i) -> bool:
	var rock := func(at_cell: Vector2i) -> bool: return is_solid(at_cell) or is_hidden(at_cell)
	while not rock.call(cell) and rock.call(cell + side):
		cell += SOUTH
	return not rock.call(cell)


## Questo muro sta a sud del passaggio `near` di una stanza di lato? Da lì dentro lo si guarda da dietro, e i pezzi del kit sono gusci aperti:
## se restava su si vedeva attraverso. Della stanza di lato conta solo il muro accanto al passaggio.
func _lies_below(cell: Vector2i, side: Vector2i, near: Vector2i) -> bool:
	if is_hidden(cell):
		return near in [cell + side, cell + side + NORTH]
	return near.y <= cell.y and absi(near.x - cell.x - side.x) < 3 and not is_solid(near - side) and not is_hidden(near - side)


## Il segno in UV2 dei pezzi che si abbassano con chi entra in una stanza di lato, a ovest o a est.
static func _aside_mark(way: Vector2i) -> float:
	return ASIDE if way == WEST else ASIDE * 2.0


## Il PG (mondo) è in una stanza di lato, o sulla sua soglia: a che z (mondo) sta il passaggio, e da che parte (−1 ovest, 1 est). Zero = no.
func aside(point: Vector3) -> Vector2:
	var p := to_local(point)
	for near: float in [0.0, -0.2, 0.2]:       # un passo prima: quando ci arriva la roccia è già giù
		var mark: String = cells.get(cell_at(p + Vector3(near, 0.0, 0.0)), "#")
		var from := HIDDEN if mark in HIDDEN else SIDE if mark in SIDE else ""
		if from and not _unseen(mark):
			var door: Vector2i = spot(from[0])[0]
			for way: Vector2i in [WEST, EAST]:
				if not is_solid(door - way) and not is_hidden(door - way):
					return Vector2(global_position.z + at(door).z, way.x)
	return Vector2.ZERO


## Lo stesso perno per quello che sta in `air` e per i segni incisi: quanti metri più a nord del suo posto deve arrivare il PG perché sparisca.
static func hold(pin: Vector2, line: float) -> float:
	if pin.y > ASIDE * 1.5:
		return BarrowAir.EAST
	if pin.y > ASIDE * 0.5:
		return BarrowAir.WEST
	return BarrowAir.STAYS if pin.y < STILL * 0.5 else maxf(line + SINK.y - pin.y, 0.0)


## Il perno del muro fra una casella e la roccia da quella parte.
func pin_of(cell: Vector2i, side: Vector2i) -> Vector2:
	var line := at(cell) + Vector3(side.x, 0.0, side.y)
	return north_pin(line) if side == NORTH else _side_pin(line, side)


## La casella di pavimento di un muro di lato, dal punto sul suo filo.
func _beside(where: Vector3, side: Vector2i) -> Vector2i:
	return Vector2i(roundi((where.x - side.x) / CELL), roundi(where.z / CELL))


## Quante caselle mancano, andando a nord lungo questo muro di lato, a dove il blocco di roccia finisce contro altro pavimento: lì il muro
## scende a massi (`wall_spur`) e non copre niente. −1 se non finisce così, o se in quell'ultimo tratto c'è appeso qualcosa.
func _to_spur(cell: Vector2i, side: Vector2i) -> int:
	var many := 0
	while cells.has(cell) and not is_solid(cell + NORTH) and is_solid(cell + NORTH + side):
		cell += NORTH
		many += 1
	for near: Vector2i in [cell, cell + NORTH, cell + NORTH + side]:
		if is_solid(near) or is_hidden(near):
			return -1
	return many if cells.get(cell + side) == "#" else -1


## Muro di lato oltre il quale la stanza è finita, in questa riga e nelle due più a nord. Quelle chiuse sono altre stanze: contandole i
## muri accanto andavano e venivano a ogni passo.
func _stands(where: Vector3) -> bool:
	var row := roundi(where.z / CELL)
	if row >= 0:
		return false
	var edge := where.x / CELL
	for way: int in [-1, 1]:
		if cells.keys().all(func(cell: Vector2i) -> bool: return (cell.x - edge) * way < 0.0 or cell.y > row or cell.y < row - 2 or is_solid(cell) or is_hidden(cell)):
			return true
	return false


## Copia del pezzo col suo punto sul pavimento in UV2: davanti al PG si abbassa tutto insieme. Vertice per vertice (come i muri
## lunghi) un pilastro diventava una piramide nera. `juts` = muro di un blocco in mezzo alla stanza: la cima di roccia scende subito
## dietro il muro; piatta, larga quasi due metri, copriva di nero il pavimento alle sue spalle.
static func pinned(mesh: Mesh, where: Vector2, juts := false) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var pins := PackedVector2Array()
	pins.resize(points.size())
	pins.fill(where)
	arrays[Mesh.ARRAY_TEX_UV2] = pins
	if juts:
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in points.size():
			if colors[i].a < 0.25:
				points[i].y -= maxf(-points[i].z - 0.35, 0.0) * 2.6
		arrays[Mesh.ARRAY_VERTEX] = points
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Quello che sta appeso al muro più in alto del piede che resta (corna, stendardi), e i battenti aperti, se ne vanno del tutto: schiacciati
## sul moncone erano rametti e graffi neri.
static func hung(mesh: Mesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		colors[i].a = 0.0
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Il carbone dei bracieri: nero da spento, si arrossa con la luce del suo fuoco (UV2 nello shader della pietra).
func _hot(mesh: Mesh) -> ArrayMesh:
	return pinned(mesh, Vector2(-1000.0, 0.0))


## Un fuoco: fiamma, alone, scintille, filo di fumo e punto luce. Con `power` 0 è spento e aspetta `light_flame` (o chi gli cambia la forza a mano).
## `lift` = quanto la fiamma sta sopra il punto, senza spostare la luce; `stays` = quando se ne va col suo muro (`hold`); `kind` = PYRE per un
## letto di brace largo. Se la fiamma è più piccola della luce che deve fare, il punto luce si corregge subito dopo (`torches[-1]`).
func add_torch(where: Vector3, power: float, size: Vector2, tint := BarrowKit.torch, lift := 0.0, stays := 0.0, kind := BarrowAir.Kind.FLAME) -> void:
	var on := 1.0 if power > 0.0 else 0.0
	var smoke := air.put(BarrowAir.Kind.SMOKE, where + Vector3.UP * size.y * 0.5, Vector2(0.6, 1.33) * size.y, tint, on, 0.0, randf(), stays) if size.y > 0.7 else -1       # prima della fiamma: le sta dietro
	var flame := air.put(kind, where + Vector3.UP * lift, size * FLAME, tint, on, 1.0, randf(), stays)
	flames.append(flame)
	if smoke >= 0:
		air.follow(flame, smoke, 1.0)
	torches.append(where + Vector3.UP * size.y * 0.35)
	powers.append(power * night)
	tints.append(tint)
	steady.append(power > 0.0)
	settled.append(false)
	for i in maxi(roundi(grown(BarrowKit.look.embers) * 8.0 * size.y), 3 if size.y > 0.7 else 0):
		air.follow(flame, air.put(BarrowAir.Kind.EMBER, where + Vector3.UP * 0.1, Vector2.ONE * randf_range(0.022, 0.045), tint, on * 1.6, size.x * 0.5, randf(), stays), 1.6)


## Una torcia al muro, o la cesta di ferro: quella sta anche ai lati della porta ad anelli, in ogni tumulo. Nessuna è infilata dritta come
## un'altra: il caso viene dalla casella e non da `_rng`, che cambierebbe stanze e bottino. La luce resta dove è sempre stata.
func _add_sconce(cell: Vector2i, side: Vector2i, wall: Transform3D) -> void:
	var at_door := ring_door and (cell + side).y == exit_cell.y and absi(cell.x - exit_cell.x) == 3
	var kind: StringName = &"torch_basket" if at_door else BarrowKit.look.sconce
	var fire: Array = SCONCES[kind]
	var draw := hash([cell, side])
	var turn := Vector3(0.0, deg_to_rad(draw % 17 - 8), deg_to_rad(0.0 if kind != &"torch" else draw / 17 % 11 - 5))
	var size := 0.94 + 0.12 * (draw / 187 % 13) / 12.0
	var foot := Vector3(0.0, 1.6, 0.0)             # dov'è piantato il chiodo: gira attorno a quello
	var held := wall * Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * size), foot) * Transform3D(Basis(), -foot)
	var pin := pin_of(cell, side)
	_put(Made.PROP, pinned(BarrowKit.mesh(kind), pin), held)
	var stays := hold(pin, at(cell).z + side.y) - wall.basis.z.z * WALL_GLOW.z      # tutto insieme al muro, come se stesse dov'è la luce
	air.stain(wall * Vector3(0.0, 2.62, 0.18), wall.basis.z, fire[2], 0.6, stays + wall.basis.z.z * 0.18)
	add_torch(held * Vector3(0.0, fire[0].x, fire[0].y), 1.9, fire[1] * size, BarrowKit.torch, 0.0, stays + wall.basis.z.z * fire[0].y)
	torches[-1] = wall * WALL_GLOW


## Un braciere: la conca di pietra, il carbone e il fuoco largo che ci cammina sopra (0 = spento, aspetta). `glow` = da dove illumina.
func add_brazier(where: Vector3, power: float, size := Vector2(0.70, 0.68), tint := BarrowKit.torch, glow := BRAZIER_GLOW) -> void:
	add_piece("brazier", where)
	add_piece("coals", where)
	add_post(where, 0.4, 1.2)
	var way := -1.0 if hash(Vector3i(where * 4.0)) % 2 else 1.0                  # una lingua alta e una bassa più avanti: il fuoco prende tutta la conca senza crescere
	add_torch(where + Vector3(-0.09 * way, 0.93, 0.0), power, size, tint, 0.0, 0.0, BarrowAir.Kind.PYRE)
	air.follow(flames[-1], air.put(BarrowAir.Kind.PYRE, where + Vector3(0.13 * way, 0.92, 0.1), size * FLAME * 0.74, tint, 1.0 if power > 0.0 else 0.0), 1.0)
	torches[-1] = where + Vector3.UP * glow


## La luce di quello che scotta senza fiamma (il metallo nel canale): aspetta spenta, la accende `light_flame`. Ritorna il suo numero.
func add_heat(where: Vector3) -> int:
	flames.append(-1)
	torches.append(where)
	powers.append(0.0)
	tints.append(BarrowKit.fire)
	steady.append(false)
	settled.append(false)
	return torches.size() - 1


## Un lumino: una luce piccola già cotta e la sua fiammella, alta `size` (0 = le mette `add_wicks`, una per stoppino).
func add_glim(where: Vector3, power := 0.5, size := 0.1) -> void:
	if size > 0.0:
		_add_wick(where, size)
	glims.append(Vector4(where.x, where.y + 0.1, where.z, power * night))


## Una fiammella per ogni stoppino di questo pezzo (candele, lampade, tavole apparecchiate), messo in `stand`.
func add_wicks(piece: StringName, stand: Transform3D) -> void:
	for wick: Vector4 in WICKS.get(piece, []):
		_add_wick(stand * Vector3(wick.x, wick.y, wick.z), wick.w)


func _add_wick(where: Vector3, size: float) -> void:
	air.put(BarrowAir.Kind.FLAME, where, Vector2(0.6, 1.0) * size, BarrowKit.look.glim, 1.0, 1.5, randf(), BarrowAir.STAYS)


## Luce di fuori: una chiazza azzurra sul pavimento, cotta nella mappa della luce, e il fascio che scende.
## `level` 0 = il fascio aspetta (`unveil`).
func add_daylight(where: Vector3, level := 0.32) -> int:
	shafts.append(Vector4(where.x, where.z, 1.9, 1.5))
	return air.put(BarrowAir.Kind.SHAFT, where, Vector2(3.0, 4.2), BarrowKit.look.shaft_color, level)


## Oltre l'uscita la scala continua a scendere, nel buio (tumulo senza fondo).
func add_descent() -> void:
	_new_beyond()
	var top := at(exit_cell) + Vector3(0.0, 0.0, -1.0)
	var steps := BarrowKit.piece("stairs")
	steps.layers = 2
	beyond.add_child(steps)
	steps.position = top + Vector3.DOWN * LANDING
	for side in [-1.0, 1.0]:
		for i in 2:
			var wall := BarrowKit.piece("wall_%d" % i)
			wall.layers = 2
			beyond.add_child(wall)
			wall.position = top + Vector3(1.1 * side, -1.6, -1.0 - 2.0 * i)
			wall.rotation_degrees.y = -90.0 * side
	_block(top + Vector3(0.0, 0.0, -0.9), Vector3(4.0, 3.0, 1.0))


func _new_beyond() -> void:
	beyond = Node3D.new()
	beyond.name = "Beyond"
	beyond.visible = false
	add_child(beyond)


## Ultima stanza di una cripta: la scala verso la luce, in una mesh sua che si scopre con la porta.
func _way_to_light() -> void:
	_new_beyond()
	add_ascent(at(exit_cell) + Vector3(0.0, 0.0, -1.0))
	_stitch(beyond)


## La scala che risale alla luce: due metri di passaggio da `from` verso nord, poi i gradini. Da chiamare mentre si costruisce.
func add_ascent(from: Vector3) -> void:
	add_piece("deck_1", from + Vector3(0.0, 0.0, -1.0))
	add_piece("stairs", from + Vector3(0.0, 0.0, -5.6), 180.0)
	add_piece("deck_0", from + Vector3(0.0, LANDING, -6.35), 0.0, false, 1.22)
	add_piece("way_up", from + Vector3(0.0, LANDING, -7.5))
	day = BarrowDay.new(true)
	(beyond if beyond else self).add_child(day)
	day.position = from + Vector3(0.0, LANDING, -7.5)
	_sky = add_daylight(from + Vector3(0.0, LANDING, -6.9), 0.0)
	for step in 3:                         # giù per i gradini la luce si perde
		shafts.append(Vector4(from.x, from.z - 5.2 + 1.7 * step, 1.4, 1.3 - 0.35 * step))
	for side in [-1.0, 1.0]:
		for i in 3:
			for level in 2:
				add_piece("wall_%d" % _rng.randi_range(0, 2), from + Vector3(1.2 * side, 2.4 * level, -1.35 - 2.0 * i), -90.0 * side)
	var ramp := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([from + Vector3(-1.4, 0, -1.8), from + Vector3(1.4, 0, -1.8), from + Vector3(-1.4, LANDING, -5.5),
			from + Vector3(1.4, LANDING, -5.5), from + Vector3(-1.4, LANDING, -9.0), from + Vector3(1.4, LANDING, -9.0),
			from + Vector3(-1.4, 0, -9.0), from + Vector3(1.4, 0, -9.0)])
	ramp.shape = slope
	body.add_child(ramp)
	_block(from + Vector3(-1.7, 0.0, -5.0), Vector3(1.0, 6.0, 7.4))
	_block(from + Vector3(1.7, 0.0, -5.0), Vector3(1.0, 6.0, 7.4))
	way_out = from + Vector3(0.0, LANDING, -6.4)


# --- quello che la stanza tira fuori ----------------------------------------------------------------------------------------------------

## Una cosa sale dal pavimento: il baule di chi è caduto, la pietra del canto.
func _raise(node: Node3D, where: Vector3, turn: float) -> void:
	add_child(node)
	node.position = where + Vector3.DOWN * 1.8
	node.rotation_degrees.y = turn
	BarrowKit.dust(to_global(where) + Vector3.UP * 0.1, Vector3(0.6, 0.05, 0.5), 20)
	BarrowKit.works(self, BarrowKit.SLIDE, to_global(where), 1.0, 0.92)
	create_tween().tween_property(node, ^"position:y", 0.0, RISING).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Una luce su quello che sale: per la pietra e per chi ci cammina, che quella dietro al PG non arriva fin lì.
func _shine(where: Vector3, power := 2.2) -> void:
	var lamp := BarrowKit.lamp(6.5)
	add_child(lamp)
	lamp.position = where
	create_tween().tween_property(lamp, ^"light_energy", power, RISING)
	light_flame(add_heat(where), power)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout


func _read(mirrored: bool) -> void:
	cells.clear()
	spots.clear()
	_gaps.clear()
	var rows := plan.split("\n", false)
	var origin := Vector2i.ZERO
	var read: Dictionary[Vector2i, String] = {}
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	for r in rows.size():
		var row := rows[r].rpad(width)
		if mirrored:
			row = row.reverse()
		for c in row.length():
			if row[c] == " ":
				continue
			if row[c] in SIDE and not with_side:
				if row[c] == "G":
					read[Vector2i(c, r)] = "#"
				continue
			read[Vector2i(c, r)] = row[c]
			if row[c] == "E":
				origin = Vector2i(c, r)
	for cell in read:
		cells[cell - origin] = read[cell]
	for cell in cells:
		match cells[cell]:
			"X" when not dead_end:
				_gaps.append(cell + NORTH)
			"Y":
				_gaps.append(cell + NORTH)
			"J":
				_gaps.append(cell + SOUTH)
	for cell in cells.keys():
		if not is_solid(cell):
			for x in [-1, 0, 1]:
				for y in [-1, 0, 1]:
					var near: Vector2i = cell + Vector2i(x, y)
					if not cells.has(near) and near != SOUTH and not near in _gaps:
						cells[near] = "#"
	for cell in cells:
		var mark := cells[cell]
		if mark == "X":
			exit_cell = cell
		if not spots.has(mark):
			spots[mark] = []
		spots[mark].append(cell)


## Una faccia di roccia scritta a mano (`a` in alto a sinistra, poi in senso orario visto da davanti): le pareti del canale. `high` e `low`:
## quanto arde in cima e al piede, col metallo sotto.
func add_rock(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tint: float, high: float, low: float) -> void:
	_drawn.set_normal(out)
	_drawn.set_color(Color(1.0, tint, 0.0, 0.5))
	for v: Vector3 in [a, b, c, a, c, d]:
		_drawn.set_uv(Vector2(high if v == a or v == b else low, 0.0))
		_drawn.add_vertex(v)


## Terra battuta con le lastre che restano. Nelle caselle vuote, ogni tanto, una pozza o una griglia.
func _floor(cell: Vector2i) -> void:
	var c := at(cell)
	match cells[cell]:
		"~":
			return
		"=":
			add_piece("bridge_grate", c, 0.0, true)
			return
		"-":
			add_piece("deck_%d" % _rng.randi_range(0, 1), c, 90.0 * _rng.randi_range(0, 3))
			return
	var other := _other(BarrowKit.look.floors, grown(1.0)) if cells[cell] in ".og" else ""
	if other == "floor_drain":
		if not drains.is_empty():
			other = ""
		else:
			drains.append(cell)
			var turn := _rng.randf_range(0.0, 360.0)
			add_piece("floor_bars", c, turn, true)
			add_piece(other, c, turn)
	elif other:
		add_piece(other, c)
	if other:
		pools.append(cell)
	_ground(c, cell, 0 if other else _paving(cell))


## Prima di tutto il resto: le chiazze di questa stanza, e il pezzo di tappeto che le tocca.
func _lay(seed_value: int) -> void:
	_waves.seed = hash([seed_value, "contorno"])
	_waves.frequency = 0.3
	_laid = Vector3i(_rng.randi_range(0, CARPET - 1), _rng.randi_range(0, CARPET - 1), _rng.randi_range(0, 3))


## Una casella del tappeto di terra e lastre, che gira tutto insieme: le vicine combaciano, qualunque sia `many` (0 terra nuda, 1 poche
## lastre, 2 quasi tutte).
func _ground(where: Vector3, cell: Vector2i, many: int) -> void:
	var from := cell
	for i in _laid.z:
		from = Vector2i(-from.y, from.x)
	var piece := "ground_%d_%d_%d" % [many, posmod(from.x + _laid.x, CARPET), posmod(from.y + _laid.y, CARPET)]
	var turned := Basis(Vector3.UP, deg_to_rad(90.0 * _laid.z))
	var mesh := BarrowKit.mesh(piece)
	for side: Vector2i in [Vector2i.ZERO, NORTH, EAST, SOUTH, WEST]:        # anche accanto a uno sfiato: le lastre passano il bordo della casella
		if cells.get(cell + side) == "v":
			mesh = _dug(mesh, turned.inverse() * Vector3(side.x, 0.0, side.y) * CELL)
	if mesh != BarrowKit.mesh(piece):
		_put(Made.GROUND, mesh, Transform3D(turned, where))
	else:
		add_piece(piece, where, 90.0 * _laid.z)


## Un pezzo di pavimento col buco: sotto la grata di uno sfiato c'è la buca coi carboni (`vent`, `vent_coals`), non altra terra. Ogni
## triangolo si taglia lungo il quadrato, e colori e normali dei punti nuovi vengono dai suoi tre.
func _dug(mesh: Mesh, middle: Vector3) -> Mesh:
	const HOLE := 0.7
	var hole := Rect2(middle.x - HOLE, middle.z - HOLE, HOLE * 2.0, HOLE * 2.0)
	var wide := mesh.get_aabb()
	if not hole.intersects(Rect2(wide.position.x, wide.position.z, wide.size.x, wide.size.z)):
		return mesh
	var square := PackedVector2Array([hole.position, Vector2(hole.end.x, hole.position.y), hole.end, Vector2(hole.position.x, hole.end.y)])
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, index.size(), 3):
		var three := index.slice(i, i + 3)
		var flat := PackedVector2Array()
		for n in three:
			flat.append(Vector2(points[n].x, points[n].z))
		var turn := (flat[1] - flat[0]).cross(flat[2] - flat[0])
		var parts := [flat]
		if absf(turn) < 0.0001:                              # il fianco di una lastra, da sopra, è una riga: o resta o se ne va
			if hole.has_point((flat[0] + flat[1] + flat[2]) / 3.0):
				continue
		elif hole.intersects(Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])):
			parts = Geometry2D.clip_polygons(flat, square)
		for part: PackedVector2Array in parts:
			var order := PackedInt32Array([0, 1, 2]) if part == flat else Geometry2D.triangulate_polygon(part)
			for k in range(0, order.size(), 3):
				var corners := [order[k], order[k + 1], order[k + 2]]
				if (part[corners[1]] - part[corners[0]]).cross(part[corners[2]] - part[corners[0]]) * turn < 0.0:
					corners.reverse()
				for corner: int in corners:
					var share := Vector3(int(corner == 0), int(corner == 1), int(corner == 2))
					if part != flat:
						var to := [flat[0] - part[corner], flat[1] - part[corner], flat[2] - part[corner]]
						share = Vector3(to[1].cross(to[2]), to[2].cross(to[0]), to[0].cross(to[1])) / turn
					tool.set_normal((normals[three[0]] * share.x + normals[three[1]] * share.y + normals[three[2]] * share.z).normalized())
					tool.set_color(colors[three[0]] * share.x + colors[three[1]] * share.y + colors[three[2]] * share.z)
					tool.add_vertex(points[three[0]] * share.x + points[three[1]] * share.y + points[three[2]] * share.z)
	tool.index()                                              # `_stitch` cuce gli indici: senza, il pezzo sparisce
	return tool.commit()


## Quante lastre in questa casella: tante dove si passa, poche lungo i muri, nessuna accanto a un canale (sporgerebbero sul metallo).
func _paving(cell: Vector2i) -> int:
	var walls := 0
	for x in range(-1, 2):
		for y in range(-1, 2):
			var near: String = cells.get(cell + Vector2i(x, y), "#")
			if near in CHANNEL:
				return 0
			walls += int(near in SOLID)
	var lane := Geometry2D.get_closest_point_to_segment(Vector2(cell), Vector2.ZERO, Vector2(exit_cell)).distance_to(Vector2(cell))
	for door: Vector2i in spot("Y") + spot("J"):                # e verso le ali
		var turn := Vector2(0.0, door.y + (1 if cells[door] == "Y" else -1))
		lane = minf(lane, Geometry2D.get_closest_point_to_segment(Vector2(cell), turn, Vector2(door.x, turn.y)).distance_to(Vector2(cell)))
	return _worn(cell, BarrowKit.look.paved + 0.2 - 0.09 * lane - 0.05 * walls)


## Da quante lastre restano lì attorno (0–1) a una delle tre versioni, a chiazze.
func _worn(cell: Vector2i, left: float) -> int:
	left += _waves.get_noise_2d(cell.x + 300.0, cell.y) * 0.8
	return 2 if left > 0.55 else 1 if left > 0.25 else 0


## Acqua ferma in una conca, o ghiaccio dove c'è brina: una macchia di terra che verso il centro è sempre più fonda (UV.x, col meno). Dove
## finisce l'acqua lo decide la trama (barrow_pool.gdshader), quindi il bordo è frastagliato, mai quello della mesh. `deep` sotto 0,35 =
## solo terra bagnata.
func add_puddle(where: Vector3, size := 1.0, deep := 1.0) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = hash([where.snappedf(0.1), cells.size()])
	var phase := chance.randf() * TAU
	var wide := Vector2(chance.randf_range(0.85, 1.25), chance.randf_range(0.7, 1.0)) * size
	if deep > 0.5 and BarrowKit.look.glitter == 0.0:       # gelata no
		waters.append(Vector3(where.x, where.z, minf(wide.x, wide.y) * 0.85))
	const SIDES := 20
	const RINGS: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.72, 0.42), Vector2(0.36, 0.85), Vector2(0.0, 1.0)]       # raggio, quanto è fonda
	_wet.set_normal(Vector3.UP)
	_wet.set_color(Color(1.0, 0.3, 0.95, 0.5))
	for r in RINGS.size() - 1:
		for k in SIDES:
			var corners: Array[Vector3] = []
			for q: Vector2i in [Vector2i(k, r), Vector2i(k + 1, r), Vector2i(k + 1, r + 1), Vector2i(k, r + 1)]:
				var a := TAU * (q.x % SIDES) / SIDES
				var far := RINGS[q.y].x * (1.0 + 0.2 * sin(a * 2.0 + phase) + 0.13 * sin(a * 3.0 - phase * 2.0) + 0.08 * sin(a * 5.0 + phase * 3.0))
				var p := (Vector2(cos(a), sin(a)) * wide * far).rotated(phase)
				corners.append(where + Vector3(p.x, 0.012 if q.y > 0 else -0.02, p.y))
			for i: int in [0, 1, 2, 0, 2, 3]:
				_wet.set_uv(Vector2(-RINGS[r + (1 if i > 1 else 0)].y * deep, 0.0))
				_wet.add_vertex(corners[i])


## Una vena di ghiaccio lungo `path`, larga `half` da ogni parte: lo stesso delle pozze gelate, dentro un solco di terra fra le lastre.
func add_ice(path: PackedVector3Array, half: PackedFloat32Array) -> void:
	const ACROSS: Array[Vector3] = [Vector3(-1.0, -0.02, 0.0), Vector3(-0.6, 0.022, 0.5), Vector3(0.0, 0.026, 1.0), Vector3(0.6, 0.022, 0.5), Vector3(1.0, -0.02, 0.0)]     # di lato, in alto, quanto è fonda
	_wet.set_normal(Vector3.UP)
	_wet.set_color(Color(1.0, 0.3, 0.95, 0.5))
	for i in path.size() - 1:
		var side := _side_of(path, i) * half[i]
		var ahead := _side_of(path, i + 1) * half[i + 1]
		for k in ACROSS.size() - 1:
			var a := ACROSS[k]
			var b := ACROSS[k + 1]
			for corner: Array in [[path[i] + side * a.x, a], [path[i + 1] + ahead * a.x, a], [path[i + 1] + ahead * b.x, b],
					[path[i] + side * a.x, a], [path[i + 1] + ahead * b.x, b], [path[i] + side * b.x, b]]:      # orario visto da sopra
				_wet.set_uv(Vector2(-corner[1].z, 0.0))
				_wet.add_vertex(Vector3(corner[0].x, corner[1].y, corner[0].z))


## L'orma di uno stivale che va verso `yaw` (radianti, 0 = nord): suola e tacco, scuri nella polvere.
func add_print(where: Vector3, yaw: float) -> void:
	_drawn.set_normal(Vector3.UP)
	_drawn.set_color(Color(0.3, 0.3, 0.95, 0.5))
	_drawn.set_uv(Vector2.ZERO)
	for part: Rect2 in [Rect2(0.0, -0.075, 0.052, 0.09), Rect2(0.0, 0.09, 0.04, 0.045)]:         # centro e mezze misure
		for k in 8:
			for a: float in [-1.0, TAU * k / 8.0, TAU * (k + 1) / 8.0]:
				var out := Vector2.ZERO if a < 0.0 else Vector2(cos(a), sin(a)) * part.size
				var p := (part.position + out).rotated(-yaw)
				_drawn.add_vertex(where + Vector3(p.x, 0.024, p.y))


## Una radice che striscia lungo `path`: mezzo tubo con la corteccia dell'atlante, che ogni tanto rientra nella terra.
func add_root(path: PackedVector3Array, half: PackedFloat32Array) -> void:
	const ROUND := 5
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in path.size():
		var side := _side_of(path, i)
		along += path[i].distance_to(path[i - 1]) if i else 0.0
		var sunk := half[i] * (0.25 + 0.45 * sin(along * 2.3 + path[0].x * 5.0))
		for k in ROUND + 1:
			var a := PI * k / ROUND
			var out := side * -cos(a) + Vector3.UP * sin(a)
			bark.set_normal(out)
			bark.set_color(Color(0.55 + 0.45 * sin(a), 0.5, 0.0, 0.5))
			bark.set_uv(Vector2(3.05 + 0.9 * k / ROUND, 2.05 + 0.9 * pingpong(along, 1.0)) / 4.0)
			bark.add_vertex(Vector3(path[i].x, -sunk, path[i].z) + out * half[i])
	for i in path.size() - 1:
		for k in ROUND:
			var a := i * (ROUND + 1) + k
			for corner: int in [a, a + ROUND + 1, a + ROUND + 2, a, a + ROUND + 2, a + 1]:
				bark.add_index(corner)
	_put(Made.PROP, bark.commit(), Transform3D(), path[0])


## A destra di chi cammina lungo `path`, nel suo punto `i`.
static func _side_of(path: PackedVector3Array, i: int) -> Vector3:
	var way := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
	return Vector3(way.x, 0.0, way.z).normalized().cross(Vector3.UP)


## La roccia che chiude gli angoli, dove due muri lasciano un buco dietro.
func _corners(cell: Vector2i) -> void:
	for turn: int in 4:
		var side: Vector2i = [NORTH, WEST, SOUTH, EAST][turn]
		var other: Vector2i = [WEST, SOUTH, EAST, NORTH][turn]
		if is_solid(cell + side) and is_solid(cell + other) and is_solid(cell + side + other) and _shut(cell + side) and _shut(cell + other) \
				and not "q" in [cells.get(cell + side), cells.get(cell + other), cells.get(cell + side + other)]:
			var piece := "rock_edge_corner" if SOUTH in [side, other] else "wall_corner"
			if BarrowKit.has_piece(piece):
				var knot := ends_of(cell, side)[0]
				add_piece(piece, Vector3(knot.x, 0.0, knot.y), 90.0 * turn)


## Un pezzo diverso dal solito, ogni tanto ("" = quello normale). Chi non è nel kit si salta.
func _other(list: Dictionary[StringName, float], many := 1.0) -> String:
	var draw := _rng.randf()
	for name in list:
		draw -= list[name] * many
		if draw < 0.0:
			return name if BarrowKit.has_piece(name) else ""
	return ""


func _wall(cell: Vector2i, side: Vector2i) -> void:
	var span := _span(cell, side)
	if side == SOUTH or ((cell == Vector2i.ZERO or cells[cell] == "J") and side != NORTH):       # anche ai lati dell'ingresso, che un muro coprirebbe
		add_wall("verge_%d" % _rng.randi_range(0, 2), span, cell, side)
		return
	if side != NORTH and _to_spur(cell, side) == 0:
		add_wall("wall_spur_%s_%d" % ["r" if side == WEST else "l", _rng.randi_range(0, 1)], span, cell, side)
		return
	var mark := cells[cell + side]
	if ((cells[cell] in "XY" or cells[cell] in HIDDEN) and mark in "NnT") or cells[cell] in SIDE:
		mark = "#"                     # nicchie e torce accanto all'uscita, o alla stanza nascosta, guardano solo la stanza
	match mark:
		"N", "n":
			add_wall("niche", span, cell, side)
		"S":
			add_wall("shelves", span, cell, side)
		"q", "O":
			return
		_:
			var other := _other(BarrowKit.look.walls) if mark == "#" else ""
			add_wall(other if other else _bare(cell, side, mark), span, cell, side)
			if other:
				return
	var wall := wall_at(cell, side)
	match mark:
		"N":                           # un lumino ai piedi di chi dorme: senza, col muro abbassato, sembrava appeso nel vuoto
			add_glim(wall * Vector3(-0.4, 0.12, -0.1), 0.55, 0.0)
			var stand := wall * Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * 0.6), Vector3(-0.33, 0.092, 0.0))
			_put(Made.PROP, BarrowKit.mesh("lamp_clay"), stand)
			add_wicks(&"lamp_clay", stand)
		"T":
			_add_sconce(cell, side, wall)
		"F":
			add_wall("frieze", wall, cell, side)
			_carve(Vector2(1.8, 0.45), wall * Transform3D(Basis(), Vector3(0.0, 1.5, 0.115)), hold(pin_of(cell, side), at(cell).z + side.y))
		"K":
			add_wall("slab", wall, cell, side)
		"V":
			add_wall("dart_face", wall, cell, side)
		"#":
			if _rng.randf() < grown(BarrowKit.look.roots):
				add_wall("roots_%d" % _rng.randi_range(0, 1), wall, cell, side)


## Un muro nudo: a secco o, a tratti, di pietra grezza. Sempre a secco dove ci sta appeso qualcosa e accanto alle porte.
func _bare(cell: Vector2i, side: Vector2i, mark: String) -> String:
	var wave := 0.5 + _waves.get_noise_2d(cell.x + side.x * 0.5 + 70.0, cell.y + side.y * 0.5)
	if mark != "#" or cells[cell] in "EXYJ" or wave > BarrowKit.look.rough:
		return "wall_%d" % _rng.randi_range(0, 2)
	_craggy[Vector4i(cell.x, cell.y, side.x, side.y)] = true
	return ("wall_rock_%d" if wave < BarrowKit.look.rough * 0.6 else "wall_upright_%d") % _rng.randi_range(0, 2)


## Muro crepato fra la stanza e quella nascosta, che resta sotto un tetto nero finché non lo si sfonda.
func _hide(cell: Vector2i, side: Vector2i) -> void:
	secret = BarrowSecret.new()
	secret.pin = _aside_mark(side) if side != NORTH else 0.0
	add_child(secret)
	secret.position = at(cell) + Vector3(side.x, 0.0, side.y)
	secret.rotation_degrees.y = 0.0 if side == NORTH else 90.0 if side == WEST else -90.0
	secret.found.connect(_reveal)
	_cover = _cover_cells(HIDDEN, cell)
	_covered = true


## Una porta si apre: via il buio, e in fondo si vede la scala se dietro c'è quella. Non subito: a battenti ancora chiusi spunterebbe
## sopra l'architrave.
func unveil(cell := exit_cell) -> void:
	await _wait(VEIL)
	if _plugs.has(cell):                   # la roccia scende dietro l'architrave, non sparisce
		var sinking := create_tween()
		sinking.tween_property(_plugs[cell], ^"position:y", -SINKS.x, SINKS.y).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		sinking.tween_callback(_plugs[cell].queue_free)
		_plugs.erase(cell)
	if cell != exit_cell:
		return
	if beyond:
		beyond.show()
	if day:
		let_day_in()


## La via d'uscita è aperta: da in cima alla scala arriva il giorno.
func let_day_in() -> void:
	day.rise(DAWN)
	create_tween().tween_method(func(level: float) -> void: air.set_level(_sky, level), 0.0, 0.32, DAWN)


## Roccia piena sul passaggio di una porta chiusa: fin dietro l'architrave e sopra i muri del passaggio, che se no spuntano. È quella della
## spaccatura, che ha ai lati e che si perde nella stessa nebbia.
func _plug(where: Vector3) -> MeshInstance3D:
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	rock.set_smooth_group(-1)
	rock.set_color(Color(0.9, 0.5, 0.0))
	_crag(rock, where + Vector3(-2.6, HOOD, -2.4), Vector3(5.2, 0.0, 0.0), Vector3(0.0, 0.0, 2.95))
	rock.generate_normals()
	return _finish(rock, BarrowRift.dress(), "Plug")


## Porta chiusa e, dietro, la cameretta al buio.
func _close_side(cell: Vector2i, way: Vector2i) -> void:
	side = BarrowSide.new()
	side.name = "Side"
	side.room = self
	side.heart = at(spot("&")[0])
	var all := spot("+") + spot("&")
	for inside: Vector2i in all:
		side.middle += at(inside) / all.size()
	add_child(side)
	var where := at(cell) + Vector3(way.x, 0.0, way.y)
	var turn := 90.0 if way == WEST else -90.0
	add_piece("door_frame", where, turn)
	side.door.pin = _aside_mark(way)
	add_child(side.door)
	side.door.position = where
	side.door.rotation_degrees.y = turn
	side.cover = _cover_cells(SIDE, cell)
	side.found.connect(_open_up)              # la luce si ricuoce con dentro anche lei


## Roccia piena sulle caselle di questi segni, tetto e fianchi: da fuori la stanza non c'è. `cell` = la casella da cui ci si entra.
func _cover_cells(marks: String, cell: Vector2i) -> MeshInstance3D:
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	rock.set_smooth_group(-1)
	rock.set_color(Color(1.0, 0.5, 0.0, 0.5))
	for hidden in cells:
		if not cells[hidden] in marks:
			continue
		var c := at(hidden)
		_crag(rock, c + Vector3(-1.0, HOOD, -1.6), Vector3(2.0, 0.0, 0.0), Vector3(0.0, 0.0, 3.02))
		for way: Vector2i in [SOUTH, EAST, WEST]:       # e i fianchi, che da sud si vedrebbe dentro
			if cells.get(hidden + way, "?") in marks:
				continue
			var out := Vector3(way.x, 0.0, way.y)
			var across := out.cross(Vector3.UP)
			var face := c + out * (0.7 if hidden + way == cell else 1.42 if way == SOUTH else 1.0)     # dietro il muro crepato, davanti al bordo basso
			var south := maxf(across.z, 0.0) - maxf(-across.z, 0.0)      # i fianchi arrivano fin dove arriva il tetto
			var a := face - across * (1.42 if south < 0.0 else 1.0)
			var b := face + across * (1.42 if south > 0.0 else 1.0)
			_crag(rock, b + Vector3.UP * HOOD, a - b, Vector3.DOWN * (HOOD + 0.4))
	rock.generate_normals()
	return _finish(rock, BarrowKit.STONE, "Cover")


## Una faccia di roccia da `corner`, larga `u` e lunga `v`: smossa punto per punto a seconda di dove sta, così le vicine combaciano.
func _crag(rock: SurfaceTool, corner: Vector3, u: Vector3, v: Vector3) -> void:
	var many := Vector2i(ceili(u.length() / 0.6), ceili(v.length() / 0.6))
	for x in many.x:
		for y in many.y:
			for bit: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var p := corner + u * (float(x + bit.x) / many.x) + v * (float(y + bit.y) / many.y)
				rock.add_vertex(p + Vector3(_waves.get_noise_3dv(p * 4.0), 0.5 * _waves.get_noise_3dv(p * 4.0 + Vector3.ONE * 40.0), _waves.get_noise_3dv(p * 4.0 - Vector3.ONE * 40.0)) * 0.5)


## Il muro è caduto: via il tetto, il braciere prende.
func _reveal() -> void:
	_cover.free()
	_covered = false
	_open_up()
	for i in flames.size():
		if cells.get(Vector2i((torches[i] / CELL).round().x, (torches[i] / CELL).round().z)) == "b":
			await get_tree().create_timer(0.5, false).timeout
			light_flame(i, 2.4)


func _open_up() -> void:
	_trace()
	opened_up.emit()


## Il fuoco che sta in questa casella (indice in `torches`), −1 = nessuno.
func fire_at(cell: Vector2i) -> int:
	for i in torches.size():
		if BarrowTrap.flat(torches[i], at(cell)) < 0.3:
			return i
	return -1


## Un fuoco spento prende: fiamma e luce salgono insieme.
func light_flame(i: int, power: float) -> void:
	if flames[i] >= 0:
		BarrowKit.sound(self, BarrowKit.IGNITE, to_global(torches[i]), -3.0, randf_range(0.9, 1.1))
	var grow := create_tween()
	grow.tween_method(func(v: float) -> void:
			if flames[i] >= 0:
				air.set_level(flames[i], v)
			powers[i] = v * power * night, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(func() -> void:
			steady[i] = true
			fire_settled.emit(i))


## I fuochi si abbassano tutti insieme, come se mancasse l'aria, poi divampano e tornano com'erano: qualcosa si è svegliato.
func gasp() -> void:
	var base := powers.duplicate()
	var set_all := func(v: float) -> void:
		for i in flames.size():
			if flames[i] >= 0 and i < steady.size() and steady[i]:
				air.set_level(flames[i], v)
				powers[i] = base[i] * v
	var tween := create_tween()
	tween.tween_method(set_all, 1.0, 0.3, 0.14)
	tween.tween_method(set_all, 0.3, 1.45, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(set_all, 1.45, 1.0, 1.1).set_trans(Tween.TRANS_SINE)


## Al buio finché qualcuno non la accende (`light_up_from`).
func dim() -> void:
	awake = 0.0
	wake_point = global_position
	fire_waking.emit()


## La stanza si sveglia: la luce corre da `point` (mondo) verso il fondo e i fuochi prendono uno dopo l'altro al suo passaggio.
func light_up_from(point: Vector3, seconds: float) -> void:
	if _waking:
		_waking.kill()
	wake_point = point
	var far := 0.0
	var order: Array = []
	for k in torches.size():
		if powers[k] > 0.01 and not covers(torches[k]):
			var away := BarrowTrap.flat(to_global(torches[k]), point)
			far = maxf(far, away)
			order.append(away)
	order.sort()
	var floor_area := light_area()
	for corner: Vector2 in [floor_area.position, floor_area.end, Vector2(floor_area.position.x, floor_area.end.y), Vector2(floor_area.end.x, floor_area.position.y)]:
		far = maxf(far, BarrowTrap.flat(to_global(Vector3(corner.x, 0.0, corner.y)), point))
	far = minf(far, 24.0) + 4.0                # fino in fondo: alla fine non deve saltare fuori niente di colpo
	awake = 0.0
	_hide_unlit()
	fire_waking.emit()
	_waking = get_parent().create_tween()      # non suo: mentre i battenti girano la stanza è ancora ferma, la luce no
	_waking.tween_method(func(reach: float) -> void:
			awake = reach
			_show_unlit()
			fire_waking.emit(), 0.0, far, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_waking.tween_callback(func() -> void:
			awake = FULL
			_show_unlit()
			fire_waking.emit())
	for n in mini(order.size(), 3):            # si sentono i primi, gli altri si vedono e basta
		get_tree().create_timer(seconds * (0.15 + 0.7 * order[n] / far), false).timeout.connect(func() -> void:
				if is_inside_tree():
					BarrowKit.sound(get_parent(), BarrowKit.IGNITE, point, -6.0 - 3.0 * n, 0.9 + 0.12 * n))


## Corpi, fili di luce sotto le porte e quello che sta nel gruppo «unlit» non passano dallo shader della pietra: nel buio
## pieno galleggerebbero.
func _hide_unlit() -> void:
	for node in get_children():
		var shown := (node.gleaming() if node is BarrowDoor else node) as Node3D
		if is_instance_valid(shown) and shown.visible and (node is BarrowDoor or node is CharacterBody3D or node.is_in_group(&"unlit")):
			shown.visible = false
			_unlit.append(shown)


func _show_unlit() -> void:
	for i in range(_unlit.size() - 1, -1, -1):
		var node: Variant = _unlit[i]
		if is_instance_valid(node):
			if awake < FULL and awake < BarrowTrap.flat(node.global_position, wake_point) + 1.5:
				continue
			node.visible = true
		_unlit.remove_at(i)


## Quanto è già accesa la stanza in quel punto (stesso conto degli shader).
func lit_at(where: Vector3) -> float:
	return 0.0 if covers(where) else 1.0 if awake >= FULL else lerpf(0.1, 1.0, smoothstep(0.0, 3.5, awake - BarrowTrap.flat(to_global(where), wake_point)))


## Sta sotto il tetto della stanza nascosta, che nessuno ha ancora trovato.
func covers(where: Vector3) -> bool:
	return _unseen(cells.get(Vector2i(roundi(where.x / CELL), roundi(where.z / CELL)), "#"))


## Segno di una parte ancora chiusa: la stanza nascosta non trovata, la cameretta con la porta chiusa.
func _unseen(mark: String) -> bool:
	return (_covered and mark in HIDDEN) or (side != null and side.door.is_shut and mark in SIDE)


## Dove finisce la stanza, a nord: la soglia della porta in fondo.
func far_end() -> Vector3:
	return at(exit_cell) + Vector3(0.0, 0.0, -1.0)


## Il rettangolo di stanza che la mappa della luce copre (XZ locale). Non passa le porte: là comincia quella dopo.
func light_area() -> Rect2:
	var low := 1000
	var high := -1000
	for cell in cells:
		low = mini(low, cell.x)
		high = maxi(high, cell.x)
	var from := Vector2(low * CELL - 1.0, exit_cell.y * CELL - 1.0 - (11.0 if way_up else CELL if dead_end else 0.0))
	return Rect2(from, Vector2(high * CELL + 1.0, 10.0 if way_in else 1.0) - from)


## Una casella che per la luce è roccia piena, fino al soffitto: i muri, e quello che non si è ancora trovato.
func blocks_light(cell: Vector2i) -> bool:
	return _shut(cell)


## I quattro spigoli di una casella, dove sono davvero (XZ locale; in senso orario visti da sopra).
func ring_of(cell: Vector2i) -> PackedVector2Array:
	return PackedVector2Array([knot(cell), knot(cell + EAST), knot(cell + Vector2i.ONE), knot(cell + SOUTH)])


## Dove la mappa dei fuochi serve: il pavimento e una casella di roccia attorno, a strisce, più le scale (XZ locale).
func lit_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var need: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		if not is_solid(cell):
			for x in range(-1, 2):
				for y in range(-1, 2):
					need[cell + Vector2i(x, y)] = true
	for cell in need:
		if need.has(cell + WEST):
			continue
		var end := cell
		while need.has(end + EAST):
			end += EAST
		out.append(Rect2(Vector2(cell) * CELL - Vector2.ONE, Vector2((end.x - cell.x + 1) * CELL, CELL)))
	if way_in:
		out.append(Rect2(-3.0, 1.0, 6.0, 9.0))
	if way_up:
		out.append(Rect2(at(exit_cell).x - 3.0, at(exit_cell).z - 12.0, 6.0, 11.0))
	return out


## Metri dal muro più vicino (meno di zero = dentro la roccia) e dal bordo verso la camera, per chi cuoce la luce.
func edges(p: Vector3) -> Vector2:
	if (way_in and p.z > 1.0) or (way_up and p.z < exit_cell.y * CELL - 1.0):
		var flare := maxf(p.z - 6.9, 0.0) if p.z > 0.0 else 0.0                    # fuori dalla porta il giorno prende anche le pietre ai lati
		return Vector2(1.2 + flare - absf(p.x - (exit_cell.x * CELL if p.z < 0.0 else 0.0)), 5.0)
	var cell := cell_at(p)
	var inside := not _shut(cell)
	var q := Vector2(p.x, p.z)
	var best := 2.0
	var near: PackedVector2Array = _lines.get(cell, PackedVector2Array())
	for i in range(0, near.size(), 2):
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, near[i], near[i + 1]).distance_to(q))
	var south := 5.0
	for under: Vector2i in [cell, cell + SOUTH]:
		if inside and _shut(under + SOUTH):
			var ends := ends_of(under, SOUTH)
			south = lerpf(ends[0].y, ends[1].y, clampf((q.x - ends[0].x) / (ends[1].x - ends[0].x), 0.0, 1.0)) - q.y
			break
	return Vector2(best if inside else -best * (0.12 if _in_niche(cell, p, best) else 1.0), south)


## Dentro l'arco di una nicchia, non nella roccia attorno: chi ci dorme si vede anche col muro abbassato.
func _in_niche(cell: Vector2i, p: Vector3, deep: float) -> bool:
	if deep > 1.3 or cells.get(cell, "#") != "N":
		return false
	var off := p - at(cell)
	return (absf(off.x) < 0.85 and not (_shut(cell + NORTH) and _shut(cell + SOUTH))) or (absf(off.z) < 0.85 and not (_shut(cell + EAST) and _shut(cell + WEST)))


func _shut(cell: Vector2i) -> bool:
	if cell == SOUTH or cell in _gaps:       # le porte
		return false
	return is_solid(cell) or _unseen(cells[cell])


## Fascia a catena scolpita (larga `size`): tutte quelle della stanza in un MultiMesh solo. `stays` = quando se ne va col suo muro (`hold`).
func _carve(size: Vector2, place: Transform3D, stays := 0.0) -> void:
	_bands.append(place.scaled_local(Vector3(size.x, size.y, 1.0)))
	_holds.append(stays)


func _sew_bands() -> void:
	if _bands.is_empty():
		return
	var one := BarrowKit.carving(BarrowKit.BAND, Vector2.ONE)
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = one.mesh
	all.instance_count = _bands.size()
	for i in _bands.size():
		all.set_instance_transform(i, _bands[i])
		all.set_instance_custom_data(i, Color(_holds[i], 0.0, 0.0, 0.0))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	shown.material_override = one.material_override
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	one.free()


func _furnish(cell: Vector2i) -> void:
	var c := at(cell)
	match cells[cell]:
		"P":
			add_pillar(c)
		"p":
			add_piece("pillar_broken", c, _rng.randf_range(0.0, 360.0))
			add_post(c, 0.5, 1.4)
		"l":
			add_piece("pillar_low", c, _rng.randf_range(0.0, 360.0))
			add_post(c, 0.5, 1.4)
		"B":
			add_brazier(c, 2.5)
		"D":                               # lo mette `Barrow._fill`: si apre
			_rng.randf()
		"v":
			add_piece("vent", c)
			add_piece("vent_coals", c, 90.0 * posmod(cell.x * 7 + cell.y * 3, 4))
		"b", "f":
			add_brazier(c, 0.0)
		"~":                               # ferma chi cammina; le frecce e lo sguardo passano più in alto
			var low := c - Vector3(1.0, 0.0, 1.0)
			var high := c + Vector3(1.0, 0.0, 1.0)
			for side: Vector2i in [NORTH, EAST, SOUTH, WEST]:       # anche l'orlo di pietra, che sta sulla riva
				if not is_solid(cell + side) and cells[cell + side] != "~":
					low += Vector3(minf(side.x, 0.0), 0.0, minf(side.y, 0.0)) * 0.3
					high += Vector3(maxf(side.x, 0.0), 0.0, maxf(side.y, 0.0)) * 0.3
			_block((low + high) * 0.5, Vector3(high.x - low.x, 0.9, high.z - low.z))
		"m":
			add_piece("cast_bed", c)
			_block(c, Vector3(2.6, 0.5, 1.6))
		"i":
			add_piece("anvil", c, -12.0)
			_block(c, Vector3(0.9, 1.0, 0.6))
		"o":
			add_piece("rubble", c + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3)), _rng.randf_range(0.0, 360.0), false, 0.85)


## Un pilastro di questo tumulo. Quelli grezzi non sono mai girati uguali; la pietra fitta guarda la camera, con la sua fascia scolpita.
func add_pillar(where: Vector3) -> void:
	var piece := BarrowKit.look.pillars[_rng.randi_range(0, BarrowKit.look.pillars.size() - 1)]
	if piece == &"pillar_stone":
		_carve(Vector2(0.62, 0.155), Transform3D(Basis(), where + Vector3(0.0, 1.78, 0.34)), BarrowAir.STAYS)
	add_piece(piece, where, 0.0 if piece == &"pillar_stone" else _rng.randf_range(0.0, 360.0))
	add_post(where, 0.5, 3.0)


## Scala d'ingresso: dal pianerottolo (2,4 m più in alto, con la luce di fuori) giù fino alla prima casella.
func _stairs() -> void:
	add_piece("stairs", Vector3(0.0, 0.0, 4.75))
	_ground(at(SOUTH), SOUTH, 0)           # la terra passa sotto il primo gradino: finiva prima, e nella fessura si vedeva il fondo della spaccatura
	for side in [-1.0, 1.0]:
		for i in 3:
			for level in 2:
				add_piece("wall_%d" % _rng.randi_range(0, 2), Vector3(1.2 * side, 2.4 * level, 1.95 + 2.0 * i), -90.0 * side)
	add_piece("deck_0", Vector3(0.0, LANDING, 5.85), 0.0, false, 1.22)
	add_piece("deck_1", Vector3(0.0, LANDING, 8.1), 90.0, false, 1.22)
	add_piece("way_down", Vector3(0.0, LANDING, 7.55))
	add_daylight(Vector3(0.0, LANDING, 6.6))
	shafts.append(Vector4(0.0, 8.3, 2.0, 1.3))
	var day := BarrowDay.new(false)
	add_child(day)
	day.position = Vector3(0.0, LANDING, 7.55)
	var ramp := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([Vector3(-1.4, 0, 0.9), Vector3(1.4, 0, 0.9), Vector3(-1.4, LANDING, 4.6), Vector3(1.4, LANDING, 4.6),
			Vector3(-1.4, LANDING, 9.2), Vector3(1.4, LANDING, 9.2), Vector3(-1.4, 0, 9.2), Vector3(1.4, 0, 9.2)])
	ramp.shape = slope
	body.add_child(ramp)
	_block(Vector3(-1.7, 0.0, 5.0), Vector3(1.0, 6.0, 8.4))
	_block(Vector3(1.7, 0.0, 5.0), Vector3(1.0, 6.0, 8.4))
	_block(Vector3(0.0, 0.0, 9.6), Vector3(4.0, 6.0, 1.0))


func _block(where: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = where + Vector3.UP * size.y * 0.5
	body.add_child(shape)
	if size.x < 1.9 and size.z < 3.4:      # sarcofagi, statue: buio al piede, e quelli alti fermano la luce
		shades.append(Vector4(where.x, where.z, size.x * 0.55, 1.0 if size.y > 2.0 else 0.0))


## Una vasca di pietra grande `size` volte il suo pezzo, che si aggira tutta intorno (BarrowCoffin).
func add_box(piece: String, where: Vector3, size: Vector3) -> void:
	_sew(piece, Transform3D(Basis.from_scale(size), where), where, 0.0, false)
	_block(where, Vector3(1.4, 1.6, 2.6) * size)


## Un ingombro tondo (pilastri, bracieri, massi): chi cammina ci scivola attorno senza piantarsi in uno spigolo. `dark` = buio al suo piede.
func add_post(where: Vector3, radius: float, height: float, dark := true) -> void:
	var shape := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = radius
	trunk.height = height
	shape.shape = trunk
	shape.position = where + Vector3.UP * height * 0.5
	body.add_child(shape)
	if dark:
		shades.append(Vector4(where.x, where.z, radius, 1.0 if height > 2.0 else 0.0))


func _finish(tool_used: SurfaceTool, material: Material, called: String, parent: Node3D = self) -> MeshInstance3D:
	var mesh := tool_used.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var node := MeshInstance3D.new()
	node.name = called
	node.mesh = mesh
	node.material_override = material
	node.layers = 2                        # la pietra ha le torce nello shader: le luci vere sono per chi ci cammina
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Un blocco di roccia coi suoi quattro spigoli spostati.
func _boulder(ring: PackedVector2Array) -> void:
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner in ring:
		points.append(Vector3(corner.x, 0.0, corner.y))
		points.append(Vector3(corner.x, 3.0, corner.y))
	hull.points = points
	shape.shape = hull
	body.add_child(shape)


## Roccia piena a file (una scatola per ogni tratto; una a una le caselle con gli spigoli spostati) e un pavimento solo.
func _collide() -> void:
	body.name = "Body"
	body.set_meta(&"surface", &"stone")
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE     # anche spenta tiene su chi ci passa
	add_child(body)
	var low := Vector2i(1000, 1000)
	var high := Vector2i(-1000, -1000)
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	for z in range(low.y, high.y + 1):
		var start := low.x
		while start <= high.x:
			if not (cells.has(Vector2i(start, z)) and is_solid(Vector2i(start, z))):
				start += 1
				continue
			if _quads.has(Vector2i(start, z)):
				_boulder(_quads[Vector2i(start, z)])
				start += 1
				continue
			var end := start
			while end < high.x and cells.has(Vector2i(end + 1, z)) and is_solid(Vector2i(end + 1, z)) and not _quads.has(Vector2i(end + 1, z)):
				end += 1
			_block((at(Vector2i(start, z)) + at(Vector2i(end, z))) * 0.5, Vector3((end - start + 1) * CELL, 3.0, CELL))
			start = end + 1
	var size := Vector2(high - low + Vector2i.ONE) * CELL
	var middle := (at(low) + at(high)) * 0.5
	_block(middle + Vector3.DOWN, Vector3(size.x, 1.0, size.y))


## Il pavimento in pianta, una striscia per ogni tratto di riga (minimappa; piano XZ del mondo, metri). La stanza nascosta c'è
## solo dopo aver sfondato il muro, la cameretta a porta aperta.
func floor_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for cell in cells:
		if not _on_plan(cell) or _on_plan(cell + WEST):
			continue
		var end := cell
		while _on_plan(end + EAST):
			end += EAST
		var corner := to_global(at(cell)) - Vector3(CELL, 0.0, CELL) * 0.5
		out.append(Rect2(corner.x, corner.z, (end.x - cell.x + 1) * CELL, CELL))
	return out


func _on_plan(cell: Vector2i) -> bool:
	return not is_solid(cell) and not _unseen(cells[cell]) and cells[cell] != "~"


func alive() -> int:
	var n := returning
	for enemy in enemies:
		if is_instance_valid(enemy) and Health.of(enemy).is_alive():
			n += 1
	return n
