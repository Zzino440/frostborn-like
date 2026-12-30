extends Control
## «Carica partita» (schermata del titolo): tutte le partite, dall'ultima giocata, quella di «Continua» in azzurro.

signal chosen(path: String)

const ROW := 88.0
const SHOWN := 4   ## righe in vista, poi si scorre


func _ready() -> void:
	%Cancel.pressed.connect(hide)


func open() -> void:
	for row in %Rows.get_children():
		row.free()
	var games := SaveGame.games()
	for game in games:
		%Rows.add_child(_row(game))
	var gap: int = %Rows.get_theme_constant(&"separation")
	%Scroll.custom_minimum_size.y = mini(games.size(), SHOWN) * (ROW + gap) - gap
	show()


func _row(game: Dictionary) -> Button:
	var row := Button.new()
	row.custom_minimum_size.y = ROW
	row.focus_mode = Control.FOCUS_NONE
	row.mouse_filter = Control.MOUSE_FILTER_PASS   # l'elenco scorre anche trascinando sulle righe
	row.theme_type_variation = &"AccentButton" if game.path == SaveGame.path else &"SecondaryButton"
	var when := Time.get_datetime_dict_from_unix_time(game.at + Time.get_time_zone_from_system().bias * 60)
	row.text = "Livello %d%s · Giornata %d\n%s" % [game.level, " · " + game.name if game.name else "", game.days + 1,
			"Di una versione più nuova del gioco" if game.newer else "Giocata il %d/%d alle %02d:%02d" % [when.day, when.month, when.hour, when.minute]]
	row.disabled = game.newer
	row.pressed.connect(func() -> void:
		hide()
		chosen.emit(game.path))
	return row
