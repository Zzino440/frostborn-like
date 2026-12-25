class_name ObjectiveData
extends Resource
## Un passo della saga, o una richiesta dei corvi (docs/progression.md → «Sempre un obiettivo vicino…»): conta un fatto di
## gioco (`event` con il suo `target`) fino a `quantity`. Un .tres per obiettivo in data/saga/ e data/requests/.

@export var id: StringName
@export var chapter := 0                      ## atto, da 0 (richieste: da quanti re abbattuti in poi compaiono)
@export var order := 0                        ## posto dentro il capitolo
@export var title := ""
@export_multiline var text := ""              ## cosa fare e dove, una riga
@export var event: StringName                 ## fatto che conta: chiave di `Saga.tally` (&"gathered", &"made", &"place"…)
@export var target: StringName                ## id di oggetto, pezzo, nemico, luogo…; vuoto = qualunque
@export var or_targets: Array[StringName] = []   ## valgono anche questi (`made`: abiti dello stesso grado fra cui scegliere); vuoto = solo `target`
@export var quantity := 1
@export var place: StringName                 ## luogo dove si fa (richieste: si offre solo se è aperto); vuoto = ovunque
@export var fame := 50
@export var rewards: Dictionary[ItemData, int] = {}
@export var icon: Texture2D                   ## null = quella dell'oggetto o del fatto (Saga.icon_of)
