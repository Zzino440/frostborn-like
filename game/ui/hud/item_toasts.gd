class_name ItemToasts
extends Control
## Gli avvisi dell'HUD (docs/ui.md → «Avvisi»). Due posti, e un avviso resta sempre dov'è nato:
## - quello che si prende compare sopra la testa del PG, trasparente: icona, nome e «+N»; il più nuovo in basso, i vecchi salgono;
## - quello che va letto («Zaino pieno», «Sigillo 2/3», una stazione che ha finito) sta in alto al centro: scritta piccola e testo.
## Con un pannello a tutto schermo aperto quelli dell'HUD aspettano sotto e poi riprendono; i nuovi escono in una scheda in basso a
## destra, dove il pannello non ha titolo né linguette (`stand_aside`).
## Compare, resta HOLD s, svanisce; al massimo MAX insieme, l'oggetto più vecchio se ne va subito. Stesso oggetto e stessa scritta
## mentre è a schermo = si somma lì («+2» → «+4»), sobbalza e riparte il tempo: tenendo premuto Raccogli resta un avviso solo.
## Un avviso da leggere resta il tempo di leggerlo (`reading`) e non lo caccia nessuno: se i posti sono tutti di avvisi così, il
## prossimo aspetta. Resta anche nel Diario della Saga (MessageLog). Non prende i tocchi.
## Presi insieme quattro oggetti diversi o più (`collect`: un «Prendi tutto»), i comuni stanno in un avviso solo, una fila di
## caselle, così se ne vedono sempre tre avvisi e nessun oggetto si perde. Un pezzo raro da indossare, da impugnare o da
## appendere (ItemData.is_treasure) è più grande, col nome del suo colore e un filo di luce che si apre sotto, resta PRIZE_HOLD s e non
## lo caccia nessuno: trovato o creato, non ripreso da un baule di casa o dal proprio sacco (`mark_found`).
## La chiama chi sa cosa è successo (Crafting a creazione finita, Player.gathered), non ogni aggiunta allo zaino:
## anche togliersi un vestito aggiunge allo zaino.

signal stacked         ## la colonna in alto è più alta o più bassa: chi sta sotto fa posto (`bottom`)

enum Place { HAND, NEWS, PANEL }   ## sopra la testa, in alto al centro, sul pannello aperto

const MAX := 3
const HOLD := 2.6      ## secondi a schermo, dopo la comparsa
const PRIZE_HOLD := 3.6
const READ_MOST := 7.0 ## secondi al massimo per un avviso da leggere
const WAITING := 6     ## avvisi in attesa al massimo…
const STALE := 10.0    ## …e secondi dopo i quali uno non si mostra più (è nel Diario)
const MANY := 4        ## tipi insieme da cui i comuni si raggruppano
const ROW := 6         ## caselle della fila; oltre, «+N»
const SHOW := 0.2
const FADE := 0.35
const NEW := 250       ## ms: nato adesso, nessuno l'ha ancora visto
const TOP := 16.0      ## dal bordo in alto
const GAP := 4.0
const HEAD := 2.15     ## metri dai piedi del PG a cui sta l'avviso più nuovo
const LIFT := 14.0     ## …e punti più su
const OLDER := 0.8     ## i più vecchi, più tenui
const ASIDE := Vector2(118, 112)   ## dagli angoli in basso a destra, con un pannello aperto: fuori dalla striscia «Chiudi», sopra i pulsanti
const GLIDE := 16.0    ## quanto in fretta scorrono al posto nuovo


class Toast extends Control:
	const BOLD := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
	const PLAIN := preload("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")
	const GLOW := preload("res://assets/ui/kit/kit_glow.tres")
	const CAPTION := 18
	const TITLE: Array[int] = [21, 24, 22]          ## per posto
	const PRIZE_TITLE := 26
	const ICON: Array[float] = [30.0, 42.0, 42.0]
	const PRIZE_ICON := 48.0
	const SLOT := 44.0
	const MOST := 540.0                             ## poi il testo va a capo…
	const SIDE := 464.0                             ## …prima, su uno schermo stretto: in alto ai lati ci sono i numeri della vita e la Saga
	const PAD: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2(14, 9)]

	var item: ItemData
	var icon: Texture2D   ## avvisi senza oggetto
	var caption := ""
	var title := ""
	var quantity := 0
	var plus := false
	var text := ""        ## avvisi senza oggetto (show_message)
	var row: Dictionary[ItemData, int] = {}   ## la fila di caselle di un «Prendi tutto»
	var place := Place.HAND
	var tween: Tween
	var hold := HOLD
	var prize := false   ## pezzo raro: resta di più e non si toglie per far posto
	var words := false   ## avviso da leggere: non si toglie per far posto
	var since := 0       ## ms da quando aspetta
	var born := 0        ## ms da quando è a schermo
	var lift := -1.0     ## quanto sta lontano dal primo posto; -1 = appena arrivato
	var thread := 0.0:   ## il filo di luce sotto un pezzo raro, da 0 a 1
		set(value):
			thread = value
			queue_redraw()
	var _lines := TextParagraph.new()
	var _slots: Array[ItemSlot] = []
	var _ink := Ink.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func amount() -> String:
		return "" if quantity == 0 else ("+%d" if plus else "×%d") % quantity   # 0 = avviso

	func face() -> Texture2D:
		return item.icon if item else icon

	func _small() -> String:
		return caption if place != Place.HAND and caption != title else ""

	func _title_size() -> int:
		return PRIZE_TITLE if prize else TITLE[place]

	func _icon_side() -> float:
		return 0.0 if not face() else PRIZE_ICON if prize else ICON[place]

	## Misure per il posto in cui sta: si rifà quando cambia la quantità o il posto.
	func measure() -> void:
		_lines.clear()
		_lines.width = -1.0
		_lines.add_string(title, BOLD, _title_size())
		var most := MOST if place != Place.NEWS else minf(MOST, get_parent_control().size.x - SIDE * 2.0 - _icon_side() - 10.0)
		if _lines.get_size().x > most:
			_lines.width = most
		var wide := _lines.get_size().x + (8.0 + BOLD.get_string_size(amount(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _title_size()).x if quantity else 0.0)
		var high := _lines.get_size().y
		if row:
			wide += row.size() * (SLOT + 6.0) - 6.0
			high = SLOT
		if _small():
			wide = maxf(wide, PLAIN.get_string_size(_small(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, CAPTION).x)
			high += CAPTION * 1.15 + (4.0 if row else 0.0)
		size = Vector2(wide + (_icon_side() + 10.0 if face() else 0.0), maxf(high, _icon_side())) + PAD[place] * 2.0
		pivot_offset = size * 0.5
		var from := PAD[place] + Vector2(0.0, size.y - PAD[place].y * 2.0 - SLOT)
		for i in _slots.size():
			_slots[i].position = from + Vector2(i * (SLOT + 6.0), 0.0)
		queue_redraw()

	## Dentro l'albero: i colori della rarità vengono dal tema.
	func fill() -> void:
		for thing in row:
			var slot := ItemSlot.new()
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.size = Vector2(SLOT, SLOT)
			add_child(slot)
			slot.show_item(thing, row[thing], false)
			_slots.append(slot)
		measure()

	func _draw() -> void:
		if place == Place.PANEL:
			draw_style_box(get_theme_stylebox(&"panel", &"DetailPanel"), Rect2(Vector2.ZERO, size))
		else:
			_ink.picture(GLOW, Rect2(Vector2.ZERO, size).grow_individual(54.0, 18.0, 54.0, 18.0), Color(Ink.NIGHT, 0.66))
		var at := PAD[place]
		var tint: Color = Ink.TEXT
		if prize:
			tint = get_theme_color(ItemSlot.RARITY_KEYS[item.rarity] + "_line", &"Rarity").lightened(0.5)
		var side := _icon_side()
		var picture := Rect2(at.x, (size.y - side) * 0.5, side, side)
		if face() and Ink.has(face()):
			_ink.picture(face(), picture)
		if thread > 0.0:
			var middle := size.x * 0.5
			var half := (size.x * 0.5 + 20.0) * minf(thread, 1.0)
			_ink.bar(Rect2(middle - half, size.y + 3.0, half, 2.0), 0.0, Color(tint, 0.0), tint)
			_ink.bar(Rect2(middle, size.y + 3.0, half, 2.0), 0.0, tint, Color(tint, 0.0))
			_ink.gem(Vector2(middle, size.y + 4.0), 4.5, tint)
		_ink.draw(self)
		if face() and not Ink.has(face()):
			draw_texture_rect(face(), picture, false)
		if face():
			at.x += side + 10.0
		if _small():
			Ink.write(self, PLAIN, at + Vector2(0.0, CAPTION), _small(), CAPTION, Ink.DIM)
		var last := Vector2(at.x, size.y - PAD[place].y - _lines.get_size().y)
		if not _small() and not row:
			last.y = (size.y - _lines.get_size().y) * 0.5
		if row:
			last = Vector2(PAD[place].x + row.size() * (SLOT + 6.0) - 6.0, size.y - PAD[place].y - SLOT * 0.5 - _title_size() * 0.6)
		else:
			Ink.lay(self, _lines, last, tint)
		if quantity:
			var base := last + Vector2(_lines.get_size().x + 8.0 if not row else 8.0, _title_size())
			Ink.write(self, BOLD, base, amount(), _title_size(), Ink.ICE)


var _player: Node3D
var _arriving: Dictionary[ItemData, int] = {}   ## presi in questo fotogramma
var _found: Dictionary[ItemData, bool] = {}     ## di quelli, bottino e prodotti: non roba già sua
var _waiting: Array[Toast] = []                 ## non ancora a schermo: i posti sono di avvisi da leggere
var _aside := false
var _bottom := TOP


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(false)


func bind(player: Node3D) -> void:
	_player = player


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for toast in _waiting:
			toast.free()


## Dove finisce la colonna in alto: quello che ci sta sotto parte da qui.
func bottom() -> float:
	return _bottom


## Un pannello a tutto schermo si apre o si chiude. Un avviso non cambia posto sotto gli occhi: quelli dell'HUD si fermano sotto il
## pannello e riprendono da dov'erano quando si chiude, quelli nati sul pannello svaniscono lì. Solo quello nato in
## questo istante (il «Prendi tutto» che chiude il Bottino) va subito dall'altra parte: non si è ancora visto.
func stand_aside(on: bool) -> void:
	_aside = on
	for toast: Toast in get_children():
		if (toast.place == Place.PANEL) == on:
			toast.visible = true
			toast.process_mode = Node.PROCESS_MODE_INHERIT
		elif Time.get_ticks_msec() - toast.born < NEW:
			toast.place = _place_of(toast)
			toast.lift = -1.0
			toast.measure()
		elif on:
			toast.visible = false
			toast.process_mode = Node.PROCESS_MODE_DISABLED   # col nodo si ferma anche il suo tempo
		else:
			_fade(toast)
	_arrange(1.0)


func _place_of(toast: Toast) -> Place:
	return Place.PANEL if _aside else Place.NEWS if toast.words else Place.HAND


## Secondi per leggere `text` mentre si gioca: accorgersene, poi una quindicina di lettere al secondo.
static func reading(text: String) -> float:
	return clampf(1.8 + text.length() / 15.0, HOLD, READ_MOST)


## Oggetti raccolti o presi: quelli dello stesso fotogramma si mostrano insieme.
func collect(item: ItemData, quantity: int) -> void:
	if _arriving.is_empty():
		_show_arrived.call_deferred()
	_arriving[item] = _arriving.get(item, 0) + quantity


## È bottino o un prodotto (GameEvents.looted, produced): arriva subito dopo `collect`, nello stesso fotogramma.
func mark_found(item: ItemData, _quantity: int) -> void:
	_found[item] = true


## Pochi tipi: un avviso l'uno. Tanti: un avviso ai due più rari (mai ai comuni), gli altri tutti nella fila.
## I pezzi rari ancora a schermo tengono il loro posto: meno avvisi a parte, o caccerebbero la fila.
func _show_arrived() -> void:
	var here := _arriving
	_arriving = {}
	var found := _found
	_found = {}
	var items := here.keys()
	if items.size() >= MANY:
		items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
			return [a.is_treasure(), a.rarity, here[a], a.id] > [b.is_treasure(), b.rarity, here[b], b.id])
		var held := _shown().filter(func(toast: Toast) -> bool: return toast.prize and not toast.item in items).size()
		var alone := items.slice(0, maxi(MAX - 1 - held, 0)).filter(func(item: ItemData) -> bool: return item.rarity != ItemData.Rarity.COMMON)
		_show_row(items.slice(alone.size()), here)
		items = alone
	for item: ItemData in items:
		show_item(item, here[item], "Raccolto", true, found.has(item))


func _show_row(items: Array, quantities: Dictionary[ItemData, int]) -> void:
	var toast := _make(null, "Raccolto")
	toast.text = "row"
	toast.hold = PRIZE_HOLD
	for item: ItemData in items.slice(0, ROW):
		toast.row[item] = quantities[item]
	toast.quantity = maxi(items.size() - ROW, 0)
	toast.plus = true
	_put(toast)


## Una stazione ha finito: «Pronto · Fucina» e quanto c'è da ritirare. Se è già a schermo si aggiorna lì;
## `fresh` falso = lo si è appena detto: se non è più a schermo si tace.
func show_ready(station: String, item: ItemData, quantity: int, fresh := true) -> void:
	var caption := "Pronto · " + station
	var old := _same(item, caption)
	if old:
		old.quantity = quantity
		_play(old)
	elif fresh:
		var toast := _make(item, caption)
		toast.quantity = quantity
		_to_read(toast, caption + item.display_name)
		_put(toast)


## plus: quantità come «+N» (raccolta, si somma a vista) invece di «×N» (creazione). feast: è appena
## diventato suo; se è raro, il suo avviso è una festa.
func show_item(item: ItemData, quantity: int, caption: String, plus := false, feast := true) -> void:
	var old := _same(item, caption)
	if old:
		old.quantity += quantity
		_play(old)
		return
	var toast := _make(item, caption)
	toast.quantity = quantity
	toast.plus = plus
	toast.prize = feast and item.is_treasure()
	if toast.prize:
		toast.hold = PRIZE_HOLD
	_put(toast)


## Avviso senza quantità (es. «Troppo duro» / «Serve un piccone migliore» con l'icona dell'attrezzo che si ha):
## lo stesso avviso mentre è a schermo sobbalza e riparte il tempo.
func show_notice(item: ItemData, caption: String, text: String) -> void:
	MessageLog.add(item.icon, caption, text)
	var old := _same(item, caption)
	if old:
		_play(old)
		return
	var toast := _make(item, caption, text)
	_to_read(toast, caption + text)
	_put(toast)


## Avviso senza oggetto (livello, obiettivo, stagione): icona facoltativa, scritta piccola e testo (GameEvents.notice). Lo
## stesso avviso mentre è a schermo sobbalza; testi diversi con la stessa scritta sono avvisi diversi. Senza testo («Zaino
## pieno») la scritta è l'unica riga, grande.
func show_message(icon: Texture2D, caption: String, text: String) -> void:
	MessageLog.add(icon, caption, text)
	var old := _same(null, caption, text)
	if old:
		_play(old)
		return
	var toast := _make(null, caption, text if text else caption)
	toast.icon = icon
	toast.text = text
	_to_read(toast, caption + text)
	_put(toast)


## Lo stesso avviso, a schermo o in attesa. Uno fermo sotto un pannello non conta: lì non si legge.
func _same(item: ItemData, caption: String, text := "") -> Toast:
	for toast: Toast in _shown() + _waiting:
		if toast.item == item and toast.caption == caption and toast.text == text and not toast.is_queued_for_deletion():
			return toast
	return null


func _shown() -> Array[Toast]:
	var out: Array[Toast] = []
	out.assign(get_children().filter(func(toast: Toast) -> bool: return toast.visible))
	return out


func _to_read(toast: Toast, text: String) -> void:
	toast.words = true
	toast.hold = reading(text)


## A schermo. Se i posti sono presi va via l'oggetto più vecchio; se sono tutti di avvisi da leggere o di pezzi rari, aspetta.
func _put(toast: Toast) -> void:
	var here := _shown()
	if here.size() >= MAX:
		var others := here.filter(func(other: Toast) -> bool: return not other.prize and not other.words)
		if others.is_empty():
			toast.since = Time.get_ticks_msec()
			_waiting.append(toast)
			if _waiting.size() > WAITING:
				_waiting.pop_front().free()
			return
		remove_child(others[0])
		others[0].queue_free()
	toast.place = _place_of(toast)
	toast.born = Time.get_ticks_msec()
	add_child(toast)
	toast.fill()
	toast.modulate.a = 0.0
	if toast.prize:
		toast.create_tween().tween_property(toast, ^"thread", 1.0, 0.7).set_delay(SHOW).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_play(toast)
	set_process(true)
	_arrange(0.0)


## Letto: si libera un posto per chi aspetta.
func _leave(toast: Toast) -> void:
	remove_child(toast)
	toast.queue_free()
	while not _waiting.is_empty() and _shown().size() < MAX:
		var next: Toast = _waiting.pop_front()
		if next.words and Time.get_ticks_msec() - next.since > STALE * 1000.0:
			next.free()
		else:
			_put(next)


## (Ri)parte: compare (o sobbalza se c'era già), resta `hold` s e svanisce. Se aspetta, continua ad aspettare; ma con un pannello
## appena aperto i posti sono liberi, e allora esce.
func _play(toast: Toast) -> void:
	if toast in _waiting:
		if _shown().size() < MAX:
			_waiting.erase(toast)
			_put(toast)
		return
	toast.measure()
	toast.scale = Vector2(0.9, 0.9) if toast.modulate.a < 0.5 else Vector2(1.08, 1.08)
	_restart(toast)
	toast.tween.tween_property(toast, ^"modulate:a", 1.0, SHOW)
	toast.tween.parallel().tween_property(toast, ^"scale", Vector2.ONE, SHOW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	toast.tween.tween_interval(toast.hold)
	toast.tween.tween_property(toast, ^"modulate:a", 0.0, FADE)
	toast.tween.tween_callback(_leave.bind(toast))


func _fade(toast: Toast) -> void:
	_restart(toast)
	toast.tween.tween_property(toast, ^"modulate:a", 0.0, 0.15)
	toast.tween.tween_callback(_leave.bind(toast))


func _restart(toast: Toast) -> void:
	if toast.tween:
		toast.tween.kill()
	toast.tween = toast.create_tween()


func _make(item: ItemData, caption: String, title := "") -> Toast:
	var toast := Toast.new()
	toast.item = item
	toast.caption = caption
	toast.title = title if title else item.display_name if item else ""
	return toast


func _process(delta: float) -> void:
	_arrange(1.0 - exp(-GLIDE * delta))


## Ognuno al suo posto; chi c'era già ci scorre (`share` = quanto della strada fa adesso).
func _arrange(share: float) -> void:
	var toasts := _shown()
	set_process(get_child_count() > 0)
	var news := 0.0
	for toast in toasts:                           # in alto: il più vecchio in cima
		if toast.place == Place.NEWS:
			_glide(toast, news, share)
			toast.position = Vector2((size.x - toast.size.x) * 0.5, TOP + toast.lift)
			news += toast.size.y + GAP
	toasts.reverse()
	var head := _over_head()
	var up := 0.0
	var aside := 0.0
	for toast in toasts:                           # sulla testa e sul pannello: il più nuovo in basso
		if toast.place == Place.HAND:
			_glide(toast, up, share)
			toast.position = head - Vector2(toast.size.x * 0.5, toast.size.y + toast.lift)
			toast.self_modulate.a = 1.0 if up == 0.0 else OLDER
			up += toast.size.y + GAP + (10.0 if toast.prize else 0.0)
		elif toast.place == Place.PANEL:
			_glide(toast, aside, share)
			toast.position = size - ASIDE - toast.size - Vector2(0.0, toast.lift)
			aside += toast.size.y + GAP * 2.0
	if TOP + news != _bottom:
		_bottom = TOP + news
		stacked.emit()


static func _glide(toast: Toast, to: float, share: float) -> void:
	toast.lift = to if toast.lift < 0.0 else lerpf(toast.lift, to, share)


func _over_head() -> Vector2:
	var camera := get_viewport().get_camera_3d()
	if not camera or not is_instance_valid(_player):
		return Vector2(size.x * 0.5, size.y * 0.42)
	return (camera.unproject_position(_player.global_position + Vector3.UP * HEAD) - Vector2(0.0, LIFT)).round()
