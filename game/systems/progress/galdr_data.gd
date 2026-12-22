class_name GaldrData
extends Resource
## Un galdr: canto breve che si impara da una pietra runica e si lancia con un pulsante (docs/progression.md → «Galdr»).
## Cosa succede quando lo si canta sta in `effect` (uno script che estende GaldrEffect), i numeri qui.

@export var id: StringName
@export var title := ""
@export_multiline var text := ""
@export_multiline var verse := ""          ## i due versi incisi sulla pietra, uno per riga
@export var icon: Texture2D
@export var recharge := 30.0               ## secondi
@export var power := 45.0                  ## danno (o riduzione, secondo l'effetto)
@export var reach := 3.5                   ## raggio in metri
@export var seconds := 0.0                 ## durata dell'effetto
@export var aim_range := 0.0               ## vuole un bersaglio entro tanti metri (0 = parte dal PG, senza bersaglio)
@export var place: StringName              ## luogo dove sta la sua pietra (PlaceData.id)
@export var sound: AudioStream
@export var effect: Script
