class_name ObjectiveData
extends Resource
## Un passo della saga, o una richiesta dei corvi (docs/progression.md → «Sempre un obiettivo vicino…»): conta un fatto di
## gioco (`event` con il suo `target`) fino a `quantity`. Un .tres per obiettivo in data/saga/ e data/requests/.

@export var id: StringName
@export var chapter := 0                      ## 0 prologo e primo anno, 1 secondo… (richieste: da quale anno compaiono)
@export var order := 0                        ## posto dentro il capitolo
@export var title := ""
@export_multiline var text := ""              ## cosa fare e dove, una riga
@export var event: StringName                 ## fatto che conta: chiave di `Saga.tally` (&"gathered", &"crafted", &"place"…)
@export var target: StringName                ## id di oggetto, pezzo, nemico, luogo…; vuoto = qualunque
@export var quantity := 1
@export var fame := 50
@export var rewards: Dictionary[ItemData, int] = {}
@export var icon: Texture2D
