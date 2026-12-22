class_name ScreenPanel
extends Control
## Base dei pannelli a tutto schermo nuovi (Eroe, Saga, Focolare, Mercante, Dono…): la X, i suoni, l'aggiornamento solo da
## aperto. Chi la estende scrive `_refresh()` (chiamata all'apertura e da `refresh()`) e, se deve collegare segnali al PG,
## `_bound()`. La scena è un figlio di `Hud/Root` nel gruppo `screen_panel`: l'HUD la chiude, la lega e ferma il mondo 3D da sé;
## si apre con `Hud.open_panel(&"NomeDelNodo")` (docs/ui.md → «Aggiungere un pannello»).

const GROUP := &"screen_panel"

var _player: Node
var _was_visible := false


func _ready() -> void:
	%Close.pressed.connect(hide)
	visibility_changed.connect(_on_visibility_changed, CONNECT_DEFERRED)


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
	_bound()


## Collega qui i segnali (del PG, di Progress, di Seasons…) a `refresh`.
func _bound() -> void:
	pass


## Aggiorna solo se si vede: chiuso non costa niente.
func refresh() -> void:
	if _player and is_visible_in_tree():
		_refresh()


func _refresh() -> void:
	pass


func _on_visibility_changed() -> void:
	if visible == _was_visible:
		return
	_was_visible = visible
	(%OpenSound if visible else %CloseSound).play()
	refresh()
