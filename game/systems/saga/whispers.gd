class_name Whispers
extends Node
## I sussurri di Ásta (docs/progression.md → «La storia»): una riga in basso nei momenti che contano, ognuna una volta sola
## nella partita (`Saga.tell`). Corte, asciutte, mai un ordine: cosa fare lo dice il segnalatore. Figlio dell'autoload Saga.

const LINES := {
	&"wake": "Hai aperto gli occhi. Lì davanti c'è un cerchio di pietre fredde: comincia da quello.",
	&"fire_1": "Nessun draugr ha mai acceso un fuoco. Me lo segno.",
	&"fire_2": "Adesso il fumo si vede da lontano.\nI corvi hanno già smesso di litigare.",
	&"fire_4": "Un fuoco così non è più un riparo. È una casa.",
	&"fire_7": "Questo non si spegne più. Nemmeno se te ne vai.",
	&"rune": "La prima runa si taglia piano. Le altre vengono da sole.",
	&"draugr": "Era un cacciatore. Il nome l'ha perso prima delle gambe.",
	&"seal": "Un pezzo di porta. Con tre, la collina ti sente bussare.",
	&"stone": "Quella mano è la mia. Ne ho lasciate altre, in giro.",
	&"death": "Sei tornato al fuoco. Anche i draugr si rialzano, ma non tornano mai a casa.",
	&"snow": "Nevica. Qualche uscita e passa: la terra si copre, non cambia idea.",
	&"before_enemy_king_hunter": "Vemund non rincorre: prende la mira. Quando abbassa la testa, spostati.",
	&"before_enemy_king_smith": "Ketill colpisce la terra. Stai dove la terra non si accende.",
	&"before_enemy_king_frost": "Skarde aspetta che tu stia fermo. Non stare fermo.",
	&"before_enemy_king_nameless": "Non ti dico chi è. Guarda come tiene l'arma.",
	&"after_enemy_king_hunter": "Vemund è giù. Stanotte i cacciatori della valle si ricordano chi erano.",
	&"after_enemy_king_smith": "Senti? Sotto la gola non batte più nessuno.",
	&"after_enemy_king_frost": "Skarde è acqua. Restano una porta e una domanda.",
	&"fourth_door": "Guarda i segni sulla pietra. Questa porta l'hanno aperta da dentro.",
	&"home_named": "La pietra davanti a casa ha qualcosa da farti leggere. Nessuna fretta.",
}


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


func _on_happened(what: StringName, _target: StringName) -> void:
	if what in [&"rune", &"seal", &"stone"]:
		Saga.tell(what)
