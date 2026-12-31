extends Control
## Cosa fare adesso, a sinistra sotto gli effetti (docs/progression.md → «Sempre un obiettivo vicino, uno medio, uno lontano»):
## il passo della saga col suo contatore e come si fa, quello che il giocatore ha segnato con cosa manca e dove si trova, la
## richiesta dei corvi che conta adesso (`Ravens.now`), il prossimo re (o, giurando, il giuramento con la Fama messa da parte). Un tocco sulla prima riga lo riduce a quella sola (`Saga.tracker_open`, salvato). Il resto lascia passare i
## tocchi: sotto c'è il joystick. Un contatore che sale sobbalza; un passo finito lampeggia col segno di fatto ed esce.
## Niente riquadro: la losanga di ghiaccio segna la prima riga, un segno a tratto le altre. Disegna tutto qui, in quattro chiamate.

const DONE_ICON := preload("res://assets/ui/icons/ui_check.tres")
const KING_ICON := preload("res://assets/ui/icons/ui_gate.tres")
const GEM := preload("res://assets/ui/kit/kit_gem.tres")
const BOLD := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const PLAIN := preload("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")
const DONE_SECONDS := 1.3
const HINT_MOST := 74                           ## lettere che stanno in due righe: oltre si accorcia coi puntini
const TEXT_X := 39.0
const SIGN_X := 19.0
const ICON_PX := 24.0
const HINT_SIZE := 18
const GAP := 7.0                                ## fra una riga e l'altra


## Una riga: cosa mostra e come sta entrando o uscendo.
class Row extends RefCounted:
	var shown := false
	var what: Variant                             ## di cosa parla: se il suo conto cambia, sobbalza
	var icon: Texture2D                           ## null = la losanga
	var title := ""
	var count := ""
	var hint := ""
	var size := 19                                ## corpo del titolo
	var pop := 0.0                                ## 1 → 0: il conto è appena cambiato
	var alpha := 1.0
	var slide := 0.0
	var flash := 0.0
	var top := 0.0
	var name := TextLine.new()
	var under := TextParagraph.new()
	var tween: Tween


var _player: Node
var _finished: Array[ObjectiveData] = []        ## da salutare, uno alla volta
var _saluting := false
var _dirty := false
var _ink := Ink.new()

var step := Row.new()
var pinned := Row.new()
var raven := Row.new()
var king := Row.new()
var _rows: Array[Row] = [step, pinned, raven, king]


func _init() -> void:
	step.size = 22


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
	Saga.changed.connect(_later)
	Saga.completed.connect(func(objective: ObjectiveData) -> void:
		_finished.append(objective)
		_salute.call_deferred())
	Progress.changed.connect(_later)
	Progress.seals_changed.connect(_later)
	Hearth.changed.connect(_later)
	Saga.ravens.changed.connect(_later)
	Hearth.oaths.changed.connect(_later)
	GameEvents.place_entered.connect(_later.unbind(1))
	player.inventory.changed.connect(_later)
	%Tap.pressed.connect(func() -> void:
		Saga.tracker_open = not Saga.tracker_open
		SaveGame.save_soon()
		_refresh())
	(get_node(^"../BuffStrip/BuffCard") as BuffCard).opened.connect(func(on: bool) -> void:
		modulate.a = 0.0 if on else 1.0
		%Tap.set_deferred(&"mouse_filter", MOUSE_FILTER_IGNORE if on else MOUSE_FILTER_STOP))   # rimandato: il tocco che chiude la scheda non preme qui
	_refresh()


## Più cambiamenti nello stesso fotogramma: un aggiornamento solo.
func _later() -> void:
	if not _dirty:
		_dirty = true
		_refresh.call_deferred()


func _refresh() -> void:
	_dirty = false
	if not _saluting:
		_show_step(Saga.current())
	_show_pinned()
	_show_raven()
	_show_king()
	visible = _rows.any(func(row: Row) -> bool: return row.shown)
	_place()


## Il passo della saga; a storia finita, la richiesta dei corvi: c'è sempre qualcosa da fare.
func _show_step(objective: ObjectiveData) -> void:
	var shown := objective if objective else Saga.ravens.now()
	step.shown = shown != null
	if not shown:
		return
	var count: int = Saga.count(shown) if objective else Saga.ravens.count(shown)
	_fill(step, null, shown.title, "%d/%d" % [count, shown.quantity] if shown.quantity > 1 else "",
			(Saga.hint(shown) if objective else _raven_hint(shown)) if Saga.tracker_open else "", shown.id)


func _show_pinned() -> void:
	var state: Dictionary = Saga.pin_state() if Saga.tracker_open else {}
	pinned.shown = not state.is_empty()
	if state.is_empty():
		return
	var missing: ItemData = state.item
	if missing:
		_fill(pinned, state.icon, state.title, "%d/%d" % [state.have, state.need],
				"%s · %s" % [missing.display_name, state.hint] if state.hint else missing.display_name, Saga.pinned.resource_path)
	else:
		_fill(pinned, state.icon, state.title, "", state.hint, Saga.pinned.resource_path)


## La richiesta dei corvi, finché la prima riga è della saga.
func _show_raven() -> void:
	var request: ObjectiveData = Saga.ravens.now() if Saga.tracker_open and Saga.current() else null
	raven.shown = request != null
	if request:
		_fill(raven, Ravens.ICON, request.title, "%d/%d" % [Saga.ravens.count(request), request.quantity] if request.quantity > 1 else "",
				_raven_hint(request), request.id)


## Cosa chiede e, se si fa altrove e non lo dice già lei, in quale terra: «Due orsi. Le pellicce tienile · Bosco cupo».
func _raven_hint(request: ObjectiveData) -> String:
	var place := Catalog.place(request.place)
	if not place or place.title in request.text or SaveGame.place.get_file().get_basename() == request.place:
		return request.text
	return "%s · %s" % [request.text.trim_suffix("."), place.title]


## Il re compare quando la sua porta comincia a contare: dal secondo atto, o al primo sigillo. Se il passo della saga è già
## andare da lui, basta quello.
func _show_king() -> void:
	var oaths: Oaths = Hearth.oaths
	if not oaths.sworn.is_empty():         # chi ha giurato cerca un sigillo: le due righe direbbero la stessa cosa
		king.shown = Saga.tracker_open
		_fill(king, Oaths.ICON, oaths.names(), "+%d" % roundi(oaths.earned) if oaths.out else "", oaths.hint(), &"oath")
		return
	var state: Dictionary = Saga.next_king() if Saga.tracker_open else {}
	var now := Saga.current()
	king.shown = not state.is_empty() and (state.have > 0 or (now != null and now.chapter > 0)) \
			and not (now and now.target in [state.place.id, state.place.king])
	if king.shown:
		_fill(king, KING_ICON, state.place.title, "" if state.have >= state.need else "%d/%d" % [state.have, state.need],
				_king_hint(state, now), state.place.id)


## Cosa fare per il re: entrare, aprire la porta, abbattere chi porta un sigillo se è in questa terra, o andarlo a cercare.
func _king_hint(state: Dictionary, now: ObjectiveData) -> String:
	if state.open:
		return "La porta è aperta: %s ti aspetta in fondo." % Saga.king_name(state.place.king)
	var needs := SealBearer.needs(state.place)
	if needs.is_empty():
		return "Hai i sigilli: toccalo sulla mappa del mondo e apri la porta."
	var bearer := get_tree().get_first_node_in_group(SealBearer.GROUP) as SealBearer
	if bearer and Progress.wants_seal(state.place, bearer.land):
		return "Un sigillo è qui: %s, col chiarore azzurro ai piedi." % bearer.get_parent().data.display_name
	return "" if now and now.event == &"seal" and not Progress.hearth_missing(state.place) else needs[0]


## Scrive una riga; se il conto di quella stessa cosa è cambiato, sobbalza e per un attimo si schiarisce.
func _fill(row: Row, icon: Texture2D, title: String, count: String, hint: String, what: Variant) -> void:
	var grown: bool = row.what == what and row.count != count and count != ""
	row.what = what
	row.icon = icon
	row.title = title
	row.count = count
	row.hint = hint if hint.length() <= HINT_MOST else hint.left(hint.rfind(" ", HINT_MOST)).rstrip(" ,:·") + "…"
	row.name.clear()
	row.name.width = -1.0                      # quella di prima resta anche dopo clear: misurerebbe il testo tagliato
	row.name.add_string(title, BOLD, row.size)
	row.name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.name.width = minf(row.name.get_line_width(), size.x - TEXT_X - 26.0 - _wide(row))
	row.under.clear()
	row.under.width = size.x - TEXT_X
	row.under.max_lines_visible = 2
	row.under.add_string(row.hint, PLAIN, HINT_SIZE)
	if grown:
		if row == step:
			_move(0.0)                             # stava ancora entrando: resterebbe a metà
		_restart(row).tween_method(func(value: float) -> void:
			row.pop = value
			queue_redraw(), 1.0, 0.0, 0.4)


## Quanto prende il conto, col suo spazio.
func _wide(row: Row) -> float:
	return BOLD.get_string_size(row.count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, row.size).x + 12.0 if row.count else 0.0


func _place() -> void:
	var y := 4.0
	for row in _rows:
		if row.shown:
			row.top = y
			y += row.size * 1.2 + (minf(row.under.get_line_count(), 2.0) * HINT_SIZE * 1.2 if row.hint else 0.0) + GAP
	size.y = y
	queue_redraw()


## Il passo finito resta un momento col segno di fatto, poi scivola via ed entra il prossimo. Se se ne chiudono molti
## insieme (partita che ritrova cose già fatte) si saluta solo l'ultimo.
func _salute() -> void:
	if _saluting or _finished.is_empty() or not is_inside_tree():
		return
	_saluting = true
	while not _finished.is_empty():
		var objective: ObjectiveData = _finished.back() if _finished.size() > 2 else _finished.front()
		if _finished.size() > 2:
			_finished.clear()
		else:
			_finished.pop_front()
		show()
		step.shown = true
		_move(0.0)                                 # quello di prima è uscito sfumando: anche questo si deve vedere
		_fill(step, DONE_ICON, objective.title, "", "Fatto · +%d Fama" % Progress.worth(objective.fame) if Saga.tracker_open else "", &"done")
		_place()
		var tween := _restart(step)
		tween.tween_method(func(value: float) -> void:
			step.flash = value
			queue_redraw(), 0.5, 0.0, 0.7)
		tween.tween_interval(DONE_SECONDS - 0.7)
		tween.tween_method(_move, 0.0, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tween.finished
	_saluting = false
	_refresh()
	_restart(step).tween_method(_move, 1.0, 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## La prima riga esce verso sinistra (0 = al suo posto, 1 = sparita).
func _move(away: float) -> void:
	step.alpha = 1.0 - away
	step.slide = -26.0 * away
	queue_redraw()


func _restart(row: Row) -> Tween:
	if row.tween:
		row.tween.kill()
		row.pop = 0.0
	row.tween = create_tween()
	return row.tween


## Prima tutti i segni, poi tutti i nomi, poi tutto il resto: chi usa la stessa texture sta di seguito, e costa una chiamata sola.
func _draw() -> void:
	var seen := _rows.filter(func(row: Row) -> bool: return row.shown)
	for row: Row in seen:
		var center := Vector2(SIGN_X + row.slide, row.top + row.size * 0.62)
		if row.flash > 0.0:
			_ink.bar(Rect2(0.0, row.top - 3.0, size.x, row.size * 1.2 + 6.0), 0.0, Color(Ink.ICE, row.flash), Color(Ink.ICE, 0.0))
		if not row.icon:
			_ink.picture(GEM, Rect2(center - Vector2.ONE * 17.0, Vector2.ONE * 34.0), Color(1.0, 1.0, 1.0, row.alpha))
		elif Ink.has(row.icon):
			_ink.picture(row.icon, Rect2(center - Vector2.ONE * ICON_PX * 0.5, Vector2.ONE * ICON_PX), Color(1.0, 1.0, 1.0, row.alpha))
	if step.shown:                              # la freccia che dice se il resto è aperto o chiuso
		var at := Vector2(TEXT_X + step.name.width + _wide(step) + 16.0, step.top + step.size * 0.66)
		var way := Vector2(0.0, 2.6) if Saga.tracker_open else Vector2(2.6, 0.0)
		var side := way.orthogonal() * 1.9
		for end: Vector2 in [side, -side]:
			_ink.line(at - way + end, at + way, 2.0, Color(Ink.DIM, 0.9 * step.alpha))
	_ink.draw(self)
	for row: Row in seen:
		if row.icon and not Ink.has(row.icon):
			draw_texture_rect(row.icon, Rect2(Vector2(SIGN_X - 15.0, row.top + row.size * 0.62 - 15.0), Vector2.ONE * 30.0), false)
	for row: Row in seen:
		Ink.lay(self, row.name, Vector2(TEXT_X + row.slide, row.top), Color(Ink.TEXT, row.alpha))
		if row.count:
			var from := Vector2(TEXT_X + row.slide + row.name.width + 9.0, row.top + row.size)
			var middle := from + Vector2((_wide(row) - 12.0) * 0.5, -row.size * 0.35)
			if row.pop > 0.0:
				draw_set_transform(middle * -0.35 * row.pop, 0.0, Vector2.ONE * (1.0 + 0.35 * row.pop))
			Ink.write(self, BOLD, from, row.count, row.size, Color(Ink.ICE.lerp(Color.WHITE, row.pop), row.alpha))
			if row.pop > 0.0:
				draw_set_transform(Vector2.ZERO)
	for row: Row in seen:
		if row.hint:
			Ink.lay(self, row.under, Vector2(TEXT_X + row.slide, row.top + row.size * 1.2 + 1.0), Color(Ink.DIM, row.alpha))
