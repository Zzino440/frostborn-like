extends Control
## Cosa fare adesso, a sinistra sotto la vita (docs/progression.md → «Sempre un obiettivo vicino, uno medio, uno lontano»):
## il passo della saga col suo contatore e come si fa, quello che il giocatore ha segnato con cosa manca e dove si trova, la
## richiesta dei corvi che conta adesso (`Ravens.now`), il prossimo re (o, giurando, il giuramento con la Fama messa da parte). Un tocco sulla prima riga lo riduce a quella sola (`Saga.tracker_open`, salvato). Il resto lascia passare i
## tocchi: sotto c'è il joystick. Un contatore che sale sobbalza; un passo finito lampeggia col segno di fatto ed esce.

const DONE_ICON := preload("res://assets/ui/icons/ui_check_base_icon_v01.svg")
const KING_ICON := preload("res://assets/third_party/game_icons/dungeon_gate.svg")
const ICE := Color("8fd6f2")
const DONE_SECONDS := 1.3
const GAP_BELOW := 8.0                          ## tra il segnalatore e la striscia degli effetti
const HINT_MOST := 74                           ## lettere che stanno in due righe: oltre si accorcia coi puntini

var _player: Node
var _finished: Array[ObjectiveData] = []        ## da salutare, uno alla volta
var _saluting := false
var _dirty := false
var _counts := {}                               ## riga → ultimo conto mostrato, per far sobbalzare solo quello che cambia
var _tweens := {}

@onready var _rows: Array[Control] = [%Step, %Pinned, %Raven, %King]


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
	%Panel.resized.connect(_push_below)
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
	%Arrow.rotation = PI / 2.0 if Saga.tracker_open else 0.0
	visible = _rows.any(func(row: Control) -> bool: return row.visible)
	%Panel.reset_size.call_deferred()


## Il passo della saga; a storia finita, la richiesta dei corvi: c'è sempre qualcosa da fare.
func _show_step(objective: ObjectiveData) -> void:
	var shown := objective if objective else Saga.ravens.now()
	%Step.visible = shown != null
	if not shown:
		return
	var count: int = Saga.count(shown) if objective else Saga.ravens.count(shown)
	_fill(%Step, Saga.icon_of(shown), shown.title, "%d/%d" % [count, shown.quantity] if shown.quantity > 1 else "",
			(Saga.hint(shown) if objective else _raven_hint(shown)) if Saga.tracker_open else "", shown.id)


func _show_pinned() -> void:
	var state: Dictionary = Saga.pin_state() if Saga.tracker_open else {}
	%Pinned.visible = not state.is_empty()
	if state.is_empty():
		return
	var missing: ItemData = state.item
	if missing:
		_fill(%Pinned, state.icon, state.title, "%d/%d" % [state.have, state.need],
				"%s · %s" % [missing.display_name, state.hint] if state.hint else missing.display_name, Saga.pinned.resource_path)
	else:
		_fill(%Pinned, state.icon, state.title, "", state.hint, Saga.pinned.resource_path)


## La richiesta dei corvi, finché la prima riga è della saga.
func _show_raven() -> void:
	var request: ObjectiveData = Saga.ravens.now() if Saga.tracker_open and Saga.current() else null
	%Raven.visible = request != null
	if request:
		_fill(%Raven, Ravens.ICON, request.title, "%d/%d" % [Saga.ravens.count(request), request.quantity] if request.quantity > 1 else "",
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
		%King.visible = Saga.tracker_open
		_fill(%King, Oaths.ICON, oaths.names(), "+%d" % roundi(oaths.earned) if oaths.out else "", oaths.hint(), &"oath")
		return
	var state: Dictionary = Saga.next_king() if Saga.tracker_open else {}
	var step := Saga.current()
	%King.visible = not state.is_empty() and (state.have > 0 or (step != null and step.chapter > 0)) \
			and not (step and step.target in [state.place.id, state.place.king])
	if %King.visible:
		_fill(%King, KING_ICON, state.place.title, "" if state.have >= state.need else "%d/%d" % [state.have, state.need],
				_king_hint(state, step), state.place.id)


## Cosa fare per il re: entrare, aprire la porta, abbattere chi porta un sigillo se è in questa terra, o andarlo a cercare.
func _king_hint(state: Dictionary, step: ObjectiveData) -> String:
	if state.open:
		return "La porta è aperta: %s ti aspetta in fondo." % Saga.king_name(state.place.king)
	var needs := SealBearer.needs(state.place)
	if needs.is_empty():
		return "Hai i sigilli: toccalo sulla mappa del mondo e apri la porta."
	var bearer := get_tree().get_first_node_in_group(SealBearer.GROUP) as SealBearer
	if bearer and Progress.wants_seal(state.place, bearer.land):
		return "Un sigillo è qui: %s, col chiarore azzurro ai piedi." % bearer.get_parent().data.display_name
	return "" if step and step.event == &"seal" and not Progress.hearth_missing(state.place) else needs[0]


## Scrive una riga; se il conto di quella stessa cosa è cambiato, sobbalza e per un attimo si schiarisce.
func _fill(row: Control, icon: Texture2D, title: String, count: String, hint: String, what: Variant) -> void:
	(row.get_node(^"Icon") as TextureRect).texture = icon
	(row.get_node(^"Text/Line/Title") as Label).text = title
	var counter := row.get_node(^"Text/Line/Count") as Label
	var under := row.get_node(^"Text/Hint") as Label
	under.text = hint if hint.length() <= HINT_MOST else hint.left(hint.rfind(" ", HINT_MOST)).rstrip(" ,:·") + "…"
	under.visible = hint != ""
	counter.text = count
	var before: Array = _counts.get(row, [null, ""])
	_counts[row] = [what, count]
	if before[0] == what and before[1] != count and count != "":
		counter.pivot_offset = counter.size * 0.5
		counter.scale = Vector2(1.35, 1.35)
		counter.modulate = Color(1.6, 1.6, 1.6)
		var tween := _tween(row)
		tween.tween_property(counter, ^"scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(counter, ^"modulate", Color.WHITE, 0.5)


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
		%Step.show()
		show()
		%Step.modulate.a = 1.0                    # quello di prima è uscito sfumando: anche questo si deve vedere
		%Panel.position.x = 0.0
		_fill(%Step, DONE_ICON, objective.title, "", "Fatto · +%d Fama" % Progress.worth(objective.fame) if Saga.tracker_open else "", &"done")
		%Flash.color.a = 0.55
		var tween := _tween(%Step)
		tween.tween_property(%Flash, ^"color:a", 0.0, 0.7)
		tween.tween_interval(DONE_SECONDS - 0.7)
		tween.tween_property(%Step, ^"modulate:a", 0.0, 0.22)
		tween.parallel().tween_property(%Panel, ^"position:x", -26.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tween.finished
	_saluting = false
	_refresh()
	var enter := _tween(%Step)
	enter.tween_property(%Panel, ^"position:x", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	enter.parallel().tween_property(%Step, ^"modulate:a", 1.0, 0.3)


func _tween(row: Control) -> Tween:
	if _tweens.get(row):
		_tweens[row].kill()
	_tweens[row] = create_tween()
	return _tweens[row]


## La striscia degli effetti sta sempre sotto, qualunque altezza abbia il segnalatore.
func _push_below() -> void:
	var strip := get_node_or_null(^"../BuffStrip") as Control
	if strip:
		strip.position.y = position.y + %Panel.size.y + GAP_BELOW
