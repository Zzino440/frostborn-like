extends Control
## Effetti attivi, sempre qui sotto la vita (cibo, riposo, galdr, rune, abilità dell'armatura, rallentato): prima quelli lunghi, che
## stanno fermi, poi quelli del momento. Uno nuovo (o lungo e rinnovato) dice per tre secondi come si chiama e cosa dà; toccandone uno, tenendoci il
## dito o passandoci sopra si apre la scheda con tutti (BuffCard). Quelli lunghi lasciano una riga nel Diario della Saga. Il gioco intanto
## va avanti.
## È un pezzo solo che disegna tutto: una chiamata per i segni, una per le scritte, più le icone degli oggetti.

const MOST := 7
const PITCH := 56.0                    ## da un effetto al dopo
const APART := 10.0                    ## in più fra quelli lunghi e quelli del momento
const LONG := 60.0                     ## secondi da cui un effetto sta fra quelli lunghi
const TOP := 20.0                      ## centro dei tondi
const TICK := 0.25
const NAMED := 3.0                     ## secondi in cui un effetto nuovo si presenta…
const FRESH := 2.0                     ## …ma non appena si entra in gioco: quelli ritrovati si conoscono già
const POP := 0.3
const HOVER := 0.2                     ## secondi col mouse fermo su un effetto prima che si apra la scheda
const NAME_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const TEXT_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")

var shown: Array[PlayerStats.Buff] = []       ## quelli in fila, da sinistra

var _player: Node
var _known := {}                              ## id → effetto: cosa c'era un attimo fa
var _pops := {}                               ## id → 1…0: quelli che sobbalzano
var _newest: PlayerStats.Buff
var _gives := ""                             ## cosa dà, in poche parole: l'elenco intero sta nella scheda
var _name_left := 0.0
var _since := 0
var _next := 0.0
var _over := -1                               ## effetto sotto il mouse…
var _over_time := 0.0                         ## …e da quanto
var _ink := Ink.new()

@onready var _card: BuffCard = %BuffCard


func _ready() -> void:
	set_process(false)
	mouse_exited.connect(func() -> void:
		_over = -1
		_card.held = false)


func bind(player: Node) -> void:
	_player = player
	_since = Time.get_ticks_msec()
	player.stats.buffs_changed.connect(_refresh)
	player.equipment.changed.connect(_refresh)
	Hearth.oaths.changed.connect(_refresh, CONNECT_DEFERRED)       # petto nudo: le abilità dell'armatura si spengono subito dopo il segnale
	set_process(true)
	_refresh()


func _refresh() -> void:
	var all: Array[PlayerStats.Buff] = _player.stats.buffs() + _player.armor.ready_skills()
	var long := all.filter(_is_long)
	shown.assign((long + all.filter(func(buff: PlayerStats.Buff) -> bool: return not _is_long(buff))).slice(0, MOST))
	var before := _known
	_known = {}
	for buff in shown:
		_known[buff.id] = buff
		var old: PlayerStats.Buff = before.get(buff.id)
		if old == buff:
			continue
		if not old or old.title != buff.title or (buff.duration >= LONG and old.time_left < buff.duration * 0.5):   # nuovo, o rinnovato
			_present(buff)
		elif old.badge != buff.badge or (buff.kind == PlayerStats.Kind.READY and old.kind != buff.kind):   # cresce, o è di nuovo pronta
			_pops[buff.id] = 1.0
	if _newest and not _known.has(_newest.id):
		_name_left = 0.0
	custom_minimum_size.x = _x(shown.size()) if shown else 0.0
	size.x = custom_minimum_size.x
	visible = not shown.is_empty()
	_card.show_buffs(shown)
	queue_redraw()


## Le abilità dell'armatura stanno ferme anche mentre si ricaricano.
func _is_long(buff: PlayerStats.Buff) -> bool:
	return buff.duration >= LONG or buff.kind in [PlayerStats.Kind.WAIT, PlayerStats.Kind.READY]


func _present(buff: PlayerStats.Buff) -> void:
	if Time.get_ticks_msec() - _since < FRESH * 1000.0:
		return
	_newest = buff
	var gives := buff.words().split(", ")
	_gives = buff.words() if gives.size() < 3 else "%s e altri %d vantaggi" % [gives[0], gives.size() - 1]
	_name_left = NAMED
	_pops[buff.id] = 1.0
	if buff.duration >= LONG:
		MessageLog.add(buff.icon, buff.title, "%s per %d minuti" % [_gives, roundi(buff.duration / 60.0)])


func _process(delta: float) -> void:
	_next -= delta
	if _over >= 0:
		_over_time += delta
		if _over_time >= HOVER or _card.visible:
			_card.look(_over)
	if _name_left > 0.0:
		_name_left -= delta
		if _name_left < 0.3:
			queue_redraw()
	for id: StringName in _pops.keys():
		_pops[id] -= delta / POP
		if _pops[id] <= 0.0:
			_pops.erase(id)
		queue_redraw()
	if _next <= 0.0:
		_next = TICK
		if visible:
			queue_redraw()


## Dove comincia l'effetto numero `i`.
func _x(i: int) -> float:
	var long := shown.filter(_is_long).size()
	return i * PITCH + (APART if i >= long and long > 0 else 0.0)


func _center(i: int) -> Vector2:
	return Vector2(_x(i) + BuffChip.SIDE * 0.5, TOP)


## Quale effetto sta sotto quel punto; -1 = nessuno. La colonna intera, col tempo sotto: il dito non deve mirare.
func at(point: Vector2) -> int:
	for i in shown.size():
		if absf(point.x - _center(i).x) <= PITCH * 0.5:
			return i
	return -1


## Il dito arriva come tocco (anche il secondo, col joystick tenuto); il mouse che Godot finge dal primo dito si salta.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_card.held = event.pressed
		if event.pressed:
			_card.toggle(at(event.position))
	elif event is InputEventScreenDrag:
		if _card.visible:
			_card.look(at(event.position))                       # scorrendo si cambia riga
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseMotion:                             # col mouse basta passarci sopra
		_card.held = true
		_over_time = _over_time if at(event.position) == _over else 0.0
		_over = at(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_card.toggle(at(event.position))
		if not _card.visible:
			_over_time = -INF                                       # chiusa col clic: lì sopra non si riapre da sola


func _draw() -> void:
	var others: Array[int] = []
	for i in shown.size():
		var grow := 1.0 + 0.3 * sin(PI * _pops.get(shown[i].id, 0.0))
		if not BuffChip.ink(_ink, shown[i], _center(i), BuffChip.SIDE * grow):
			others.append(i)
	_ink.draw(self)
	for i in others:
		BuffChip.icon(self, shown[i], _center(i))
	for i in shown.size():
		var from := Vector2(_center(i).x - PITCH * 0.5, 0.0)
		var waits := shown[i].kind == PlayerStats.Kind.WAIT
		Ink.write(self, NAME_FONT, from + Vector2(0.0, 57.0), BuffChip.time(shown[i]), 18, BuffChip.WAIT_TEXT if waits else Ink.TEXT, HORIZONTAL_ALIGNMENT_CENTER, PITCH)
		if shown[i].badge:
			Ink.write(self, NAME_FONT, from + Vector2(0.0, -4.0), shown[i].badge, 18, Ink.TEXT, HORIZONTAL_ALIGNMENT_CENTER, PITCH)
	if _name_left > 0.0 and not _card.visible:
		var fade := clampf(_name_left / 0.3, 0.0, 1.0)
		var from := _center(shown.size() - 1) + Vector2(BuffChip.SIDE * 0.5 + 14.0, 0.0)
		Ink.write(self, NAME_FONT, from + Vector2(0.0, -3.0), _newest.title, 19, Color(Ink.TEXT, fade))
		Ink.write(self, TEXT_FONT, from + Vector2(0.0, 17.0), _gives, 18, Color(BuffChip.text_color(_newest), fade))
