class_name Whispers
extends Node
## I sussurri di Ásta (docs/progression.md → «La storia»): una riga in basso nei momenti che contano, ognuna una volta sola
## nella partita (`Saga.tell`). Corte, asciutte, mai un ordine: cosa fare lo dice il segnalatore. Figlio dell'autoload Saga.

const LINES := {
	&"wake": "Hai aperto gli occhi. Qui accanto c'è un cerchio di pietre fredde: comincia da quello.",
	&"fire_1": "Nessun draugr ha mai acceso un fuoco. Me lo segno.",
	&"fire_2": "Adesso il fumo si vede da lontano.\nI corvi hanno già smesso di litigare.",
	&"fire_4": "Un fuoco così non è più un riparo. È una casa.",
	&"fire_7": "Questo non si spegne più. Nemmeno se te ne vai.",
	&"rune": "La prima runa si taglia piano. Le altre vengono da sole.",
	&"draugr": "Era un cacciatore, uno di cinquanta. Come si chiamava, non me lo chiedere.",
	&"seal": "Un pezzo di porta. Con tre, la collina ti sente bussare.",
	&"stone": "Quella mano è la mia. Ne ho lasciate altre, in giro.",
	&"old_verse": "È anche nella tua saga, sì. Speravo non te ne accorgessi.",
	&"death": "Ti sei rialzato. Lo fanno anche i draugr, ma loro non hanno un fuoco a cui tornare.",
	&"snow": "Nevica. Qualche uscita e passa: la terra si copre, non cambia idea.",
	&"before_enemy_king_hunter": "Vemund non rincorre: prende la mira. Quando abbassa la testa, spostati.",
	&"before_enemy_king_smith": "Ketill colpisce la terra. Stai dove la terra non si accende.",
	&"before_enemy_king_frost": "Skarde aspetta che tu stia fermo. Non stare fermo.",
	&"before_enemy_king_nameless": "Guarda come tiene l'arma. È il mio lavoro migliore.",
	&"after_enemy_king_hunter": "Vemund è giù. Stanotte cinquanta persone si svegliano sapendo come si chiamano.",
	&"after_enemy_king_smith": "Senti? Sotto la gola non batte più nessuno.",
	&"after_enemy_king_frost": "Skarde è acqua. Adesso li conto di nuovo: undici, dodici.",
	&"fourth_door": "Questa porta l'hanno aperta da dentro. Sì, sei stato tu. Il resto te lo dico in fondo.",
	&"home_named": "La pietra davanti a casa ha qualcosa da farti leggere. Nessuna fretta.",
	&"stair": "Sotto il quarto tumulo la scala scende ancora.\nQuella non l'ho scritta io.",
	&"first_name": "Uno. Ne mancano quarantasette. Se ti va.",
	&"fifty": "Cinquanta. Li ho riscritti tutti, uno sotto l'altro.",
	&"landmark_place_pine_forest": "Di questo pino si diceva che reggesse il cielo.\nÈ caduto una notte, e il cielo niente.",
	&"landmark_place_stone_field": "È Vemund. Se lo fece scolpire da vivo, alto come la canzone.\nLa testa è venuta giù per prima.",
	&"landmark_place_dark_wood": "Vengono da fuori valle. Dicono che qui si lavora bene:\nnessuno si ricorda le facce.",
	&"landmark_place_rock_gorge": "Ketill giurava di averlo ammazzato lui, col martello.\nEra già ossa quando mia nonna era bambina.",
	&"landmark_place_dead_forest": "Qui la valle si riuniva ad ascoltarmi.\nIl posto in mezzo era per uno solo.",
	&"landmark_place_iron_peaks": "Skarde volle una nave, per l'ultimo viaggio.\nNessuno ebbe cuore di dirgli dov'era il mare.",
}
const OLD_VERSE := &"stone_dark_1"            ## la pietra col verso già usato


## Metodi e non lambda: questi segnali durano quanto il gioco, e all'uscita una lambda resterebbe appesa a uno script già tolto.
func _ready() -> void:
	Hearth.raised.connect(_on_hearth_raised)
	Seasons.day_passed.connect(_on_day_passed)
	Progress.king_beaten.connect(_on_king_beaten)
	GameEvents.boss_started.connect(_on_boss_started)
	GameEvents.player_respawned.connect(Saga.tell.bind(&"death"))
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.place_entered.connect(_on_place_entered)
	GameEvents.happened.connect(_on_happened)
	Saga.notches.carved.connect(_on_carved)


func _on_hearth_raised(level: int) -> void:
	Saga.tell("fire_%d" % level)


func _on_day_passed(_day: int) -> void:
	if Seasons.is_winter():
		Saga.tell(&"snow")


func _on_king_beaten(king: StringName) -> void:
	Saga.tell("after_" + king)


func _on_boss_started(enemy: Node3D) -> void:
	var data: Resource = enemy.get(&"data") if enemy else null
	if data:
		Saga.tell("before_" + data.id)


func _on_enemy_killed(data: Resource, _enemy: Node3D) -> void:
	if data.id == &"enemy_draugr":
		Saga.tell(&"draugr")


func _on_place_entered(place: PlaceData) -> void:
	if place.king == Saga.LAST_KING:
		Saga.tell(&"fourth_door")


func _on_happened(what: StringName, target: StringName) -> void:
	if what in [&"rune", &"seal", &"stone"]:
		Saga.tell(what)
	if target == OLD_VERSE:
		Saga.tell(&"old_verse")


## Trovato il luogo unico di una terra: cos'era, detto da chi c'era.
func _on_carved(place: PlaceData, notch: NotchData) -> void:
	if notch.id == &"landmark":
		Saga.tell("landmark_" + place.id)
